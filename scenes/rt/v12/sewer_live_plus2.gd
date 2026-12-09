extends "res://scenes/rt/v12/sewer_live_plus.gd"
## 77.123 (Will's carry-over picks onto 77.105, part 2):
##   - Sprout = Root Node: the PixelLab seedling sleeps through four growth stages, wakes, then idles / bites / flinches.
##     Grown, it casts a small light, keeps its creep, and a surface root (the supplied root pack) grows on its own to
##     join it to Albi's network; leaves sometimes sprout on those roots.
##   - A Sprout evolves into anything: shooters, tanks, Mender, Wide Maw, Ant Nursery, Suncabbage, Lantern Tower,
##     Heartblooms (data: evolution.groups). Evolved plants keep the Sprout's creep, light and road.
##   - Right sprites: Needle idles on its own loop (sprout_idle_loops_v1), Suncabbage uses its PixelLab idle / absorb,
##     Mender its ready / cast art, Wide Maw its 8-direction sheet, Lantern Trees, Heartbloom garden art; shots use the
##     projectile pack.
##   - Sun energy: Albi standing in a sunbeam + Suncabbages in sunbeams. Lantern towers drain it for permanent light;
##     unpowered they go dark but keep their creep.
##   - Albi's 3 ants: two porters drag bodies only until his rootvines can reach them, one worker harvests root leaves.
##   - More mobs: vents around the map send groups from every direction; mobs only partly overlap.

const SPR := "res://art/cactus_sprout_v1/"
const PFX := "res://art/projectile_fx_v1/"
var PL: Dictionary = {}
var sun := 0.0
var rn: GameRootNetwork
var roads: Dictionary = {}       # link id -> [unit key a, unit key b]
var leaves: Array = []           # {pos, tile}
var leaf_t := 0.0
var road_t := 0.0
var lights: Dictionary = {}      # holder instance id -> PointLight2D
var workers: Array = []          # {holder, sprite, leaf, ft}
var porters_home: Dictionary = {}
var vent_t := 0.0
var vent_every := 0.0
var pfx: Dictionary = {}
var tex_cache: Dictionary = {}
var RK := 1.0   # root network drawing scale (rn space = world / RK)


func _ready() -> void:
	super._ready()
	PL = L["plus"]
	vent_t = float(PL["vent_first"])
	vent_every = float(PL["vent_every"])
	pfx = JSON.parse_string(FileAccess.get_file_as_string(PFX + "atlas_regions.json"))
	# the supplied root pack, routed over the sewer floor
	rn = GameRootNetwork.new()
	RK = float(L["small_scale"]["scale"]) if L.has("small_scale") else 1.0   # 77.127 roots drawn at the small scale too
	rn.grow_speed = 60.0 / RK
	var cs := int(PL["road_cell"])
	var big := Rect2i(Vector2i(-400, -400), Vector2i(int(1600 / RK), int(1600 / RK)))
	rn.configure(big, Vector2i(cs, cs), [] as Array[Vector2i], 77, true)
	rn.solid_fn = func(cell: Vector2i) -> bool: return not walkable_at((Vector2(cell) + Vector2(0.5, 0.5)) * cs * RK)
	rn.scale = Vector2.ONE * RK
	rn.z_index = 0
	ys.add_child(rn)
	ys.move_child(rn, 0)
	# Albi's own ants
	porters_home = {"pos": heart + Vector2(0, 12), "ants": 0, "t": 0.0}
	for k in int(PL["start_porters"]):
		_spawn_ant(porters_home)
	for k2 in int(PL["start_workers"]):
		_spawn_worker()


func _tex(path: String) -> Texture2D:
	if not tex_cache.has(path):
		tex_cache[path] = load(path)
	return tex_cache[path]


func _process(dt: float) -> void:
	super._process(dt)
	_sprout_looks()
	if OS.get_environment("LIVE_PLUS_TEST") == "1":
		_plus_test()
		if frames % 600 == 0:
			print("PT t=%.0f hp=%.0f food=%d sun=%.1f roads=%d leaves=%d mobs=%d ants=%d workers=%d lights=%d vents=%d kills=%d" % [t, hp, food, sun, roads.size(), leaves.size(), mobs.filter(func(m): return not m["dead"]).size(), ants.size(), workers.size(), lights.size(), int(stats.get("vents", 0)), int(stats.get("kills", 0))])
	if over:
		return
	_sun_tick(dt)
	_support_tick(dt)
	_roads_tick(dt)
	_ants_plus(dt)
	_vents(dt)
	_separate()
	_sync_lights()
	_needle_idle()


# ---------------- Sprout = Root Node: stages, wake, idle, bite, hurt ----------------
func _sprout_looks() -> void:
	for s: Dictionary in sprouts:
		var spr: Sprite2D = s["sprite"]
		var k: float = float(s["t"]) / maxf(0.01, float(s["grow"]))
		var sheet := "awake_idle"
		var fr: int = int(float(s["t"]) * 10.0) % 16
		if k < 1.0:
			sheet = "stage%d_sleep" % (1 + mini(3, int(k * 4.0)))
		else:
			var since: float = float(s["t"]) - float(s["grow"])
			if since < 0.85:
				sheet = "wake"
				fr = mini(16, int(since * 20.0))
			elif float(s.get("flash", 0.0)) > 0.0:
				sheet = "combat_review_v1/hurt"
				fr = mini(16, int((0.12 - float(s["flash"])) * 140.0))
		var path := SPR + (sheet + ".png" if sheet.contains("/") else sheet + "/atlas.png")
		spr.texture = _tex(path)
		spr.region_rect = Rect2((fr % 8) * 80, (fr / 8) * 56, 80, 56)
		spr.modulate = Color.WHITE


func _is_node(d: Dictionary) -> bool:
	return sprouts.has(d) and float(d["t"]) >= float(d["grow"]) or d.has("creep_r")


func _ppos(d: Dictionary) -> Vector2:
	return (d["holder"] as Node2D).position if d.has("holder") else d["pos"]


## Small light on every grown Root Node (and everything that grew from one); Lantern towers light by their own rule.
func _sync_lights() -> void:
	var want: Dictionary = {}
	for d: Dictionary in sprouts + defenders + nurseries:
		if not _is_node(d):
			continue
		var key: int = (d["holder"] as Node2D).get_instance_id() if d.has("holder") else int(hash(d["pos"]))
		var rad: float = float(PL["node_light"])
		var en: float = 0.16
		var kind := String(d.get("kind", ""))
		if kind.begins_with("lantern"):
			rad = float(L["plants"][kind]["light"]) if bool(d.get("powered", false)) else 0.0
			en = 0.45
		want[key] = true
		if not lights.has(key):
			var p := _ppos(d)
			lights[key] = eng.add_light({"id": "node_%d" % key, "type": "glow", "falloff": "soft", "pos": [p.x, p.y - 10], "range": rad, "energy": en,
				"color": [1.0, 0.86, 0.5], "height": 10, "actor_shadows": false})
		var l: PointLight2D = lights[key]
		if is_instance_valid(l):
			l.enabled = rad > 0.0
			l.position = _ppos(d) + Vector2(0, -10)
	for k2: int in lights.keys():
		if not want.has(k2):
			var gone: Variant = lights[k2]
			eng.lights = eng.lights.filter(func(e: Dictionary) -> bool: return e["node"] != gone)
			if is_instance_valid(gone):
				(gone as Node).queue_free()
			lights.erase(k2)


# ---------------- sun energy + support plants ----------------
func _sun_tick(dt: float) -> void:
	if in_sun(heart):
		sun += float(PL["albi_sun_rate"]) * dt
	for d: Dictionary in defenders:
		var kind := String(d["kind"])
		if kind == "suncabbage" and in_sun(_ppos(d)):
			sun += float(L["plants"]["suncabbage"]["sun_rate"]) * dt
		elif kind.begins_with("lantern"):
			var need := float(L["plants"][kind]["sun_drain"]) * dt
			var was := bool(d.get("powered", false))
			d["powered"] = sun >= need
			if d["powered"]:
				sun -= need
			if was and not d["powered"]:
				_say("A Lantern tower goes dark: it needs sun energy")


func _support_tick(dt: float) -> void:
	for d: Dictionary in defenders:
		var kind := String(d["kind"])
		var pd: Dictionary = L["plants"][kind]
		var p := _ppos(d)
		var spr: Sprite2D = d["sprite"]
		d["st"] = float(d.get("st", 0.0)) + dt
		match kind:
			"mender":
				if float(d["st"]) >= float(pd["heal_every"]):
					d["st"] = 0.0
					d["cast_t"] = 0.5
					var r := float(pd["heal_radius"])
					for o: Dictionary in sprouts + defenders + nurseries:
						if _ppos(o).distance_to(p) <= r:
							o["hp"] = minf(float(o["max_hp"]), float(o["hp"]) + float(pd["heal"]))
					if heart.distance_to(p) <= r and hp > 0.0:
						hp = minf(float(P["albi"]["hp"]), hp + float(pd["heal"]))
				d["cast_t"] = maxf(0.0, float(d.get("cast_t", 0.0)) - dt)
				spr.texture = _tex("res://art/sprout_forms_v1/mender_%s.png" % ("cast" if float(d["cast_t"]) > 0.0 else ("ready" if float(d["st"]) > float(pd["heal_every"]) * 0.5 else "recharge")))
			"wide_maw":
				if float(d.get("chew", 0.0)) > 0.0:
					d["chew"] = float(d["chew"]) - dt
					spr.region_rect = Rect2(int((0.65 - float(d["chew"])) * 20.0) % 13 * 56, 6 * 48, 56, 48)
				else:
					spr.region_rect = Rect2(0, 6 * 48, 56, 48)
				if float(d["st"]) >= float(pd["eat_every"]):
					d["st"] = 0.0
					var best: Dictionary = {}
					var bd := float(pd["eat_radius"])
					for m: Dictionary in meals:
						if m["claimed"] or not (m["holder"] as Node2D).visible:
							continue
						var dd := (m["holder"] as Node2D).position.distance_to(p)
						if dd < bd:
							bd = dd
							best = m
					if not best.is_empty():
						food += int(round(float(best["food"]) * float(pd["yield"])))
						(best["holder"] as Node2D).hide()
						meals.erase(best)
						d["chew"] = 0.65
						_blood_hit(p + Vector2(0, -10))
			"suncabbage":
				var absorb := in_sun(p)
				spr.texture = _tex("res://art/suncabbage_v1/%s.png" % ("absorb" if absorb else "idle"))
				var n := 17 if absorb else 16
				var fr := int(t * (12.5 if absorb else 10.0)) % n
				spr.region_rect = Rect2((fr % 8) * 80, (fr / 8) * 56, 80, 56)
			"lantern", "lantern_greater":
				var fl: Sprite2D = d.get("flame")
				if fl != null:
					fl.visible = bool(d.get("powered", false))
					var LT: Dictionary = d["lt"]
					fl.region_rect = Rect2((int(t * 7.0) % int(LT["flame_frames"])) * float(LT["flame_cell"][0]), 0, float(LT["flame_cell"][0]), float(LT["flame_cell"][1]))


## Heartblooms buff plants near them (damage, fire rate, range, regrowth).
func pstat(d: Dictionary, stat: String) -> float:
	var v := super.pstat(d, stat)
	if not d.has("holder") and not d.has("pos"):
		return v
	var p := _ppos(d)
	for b: Dictionary in defenders:
		var bk := String(b["kind"])
		if not bk.begins_with("bloom_") or b == d:
			continue
		var bp: Dictionary = L["plants"][bk]
		if String(bp["buff"]) != stat or _ppos(b).distance_to(p) > float(bp["aura"]):
			continue
		if stat == "regen":
			v += float(bp["amount"])
		else:
			v *= 1.0 + float(bp["amount"])
	return v


## Tanks draw bites: a taunting plant near a mob beats a slightly closer target (Albi's Threat ring still wins).
func _plant_targets_near(p: Vector2, r: float) -> Dictionary:
	var best := super._plant_targets_near(p, r)
	if not best.is_empty() and String(best["type"]) == "albi" and heart.distance_to(p) <= threat_r():
		return best
	var bd: float = INF if best.is_empty() else _tpos(best).distance_to(p)
	for d: Dictionary in defenders:
		var tau := float(L["plants"][d["kind"]].get("taunt", 0.0))
		if tau <= 0.0:
			continue
		var dd := _ppos(d).distance_to(p)
		if dd <= r + tau and dd - tau < bd:
			bd = dd - tau
			best = {"type": "def", "ref": d}
	return best


# ---------------- evolve into anything ----------------
func evo_boards(d: Dictionary) -> Array:
	var out: Array = []
	var E: Dictionary = L["evolution"]
	var kind := String(d["kind"])
	var allowed: Array = E.get(kind, [])
	for g: String in E["groups"]:
		for id: String in E["groups"][g]:
			if not allowed.has(id):
				continue
			var diff := int(L["plants"][id]["cost"]) - int(L["plants"][kind]["cost"])
			var b := {"id": id, "label": L["plants"][id]["label"], "role": E["roles"].get(id, ""), "group": g, "current": false,
				"cost": "%d food" % maxi(0, diff), "why": ""}
			if kind == "sprout" and float(d["t"]) < float(d["grow"]):
				b["why"] = "Still growing"
			elif food < diff:
				b["why"] = "Need %d more food" % (diff - food)
			out.append(b)
	return out


func can_evolve(d: Dictionary) -> bool:
	return not (L["evolution"].get(String(d.get("kind", "")), []) as Array).is_empty()


func evolve(d: Dictionary, into: String) -> String:
	var b: Dictionary = {}
	for b0: Dictionary in evo_boards(d):
		if b0["id"] == into:
			b = b0
	if b.is_empty():
		return "Can't evolve"
	if b["why"] != "":
		return String(b["why"])
	var diff := maxi(0, int(L["plants"][into]["cost"]) - int(L["plants"][d["kind"]]["cost"]))
	food -= diff
	var spent := int(d.get("spent", 0)) + diff
	var p := _ppos(d)
	var cr := float(d.get("creep_r", d.get("max_r", L["plants"]["sprout"]["radius"])))
	var key_old := _unit_key(d)
	_kill_fx(p + Vector2(0, -6))
	stats["evolved"] = int(stats.get("evolved", 0)) + 1
	if sprouts.has(d):
		sprouts.erase(d)
		(d["holder"] as Node2D).queue_free()
	elif defenders.has(d):
		defenders.erase(d)
		eng.remove_caster(d["holder"])
		(d["holder"] as Node2D).queue_free()
	elif nurseries.has(d):
		nurseries.erase(d)
		(d["sprite"] as Sprite2D).get_parent().queue_free()
	var nd: Dictionary
	if into == "nursery":
		_nursery(p)
		nd = nurseries[-1]
	else:
		_defender(into, p)
		nd = defenders[-1]
	nd["creep_r"] = maxf(cr, float(L["plants"][into].get("creep", 0.0)))
	nd["spent"] = spent
	nd["ukey"] = key_old   # keeps its root road
	if sel == d:
		sel = nd
	return ""


## New plant kinds get their own art; the rest use 77.105's.
func _defender(kind: String, p: Vector2) -> void:
	var special := ["mender", "wide_maw", "suncabbage", "lantern", "lantern_greater", "bloom_needle", "bloom_thorn", "bloom_seed", "bloom_bark", "bloom_ant"]
	if not special.has(kind):
		super._defender(kind, p)
		return
	var h := Node2D.new()
	h.position = p
	ys.add_child(h)
	var s := Sprite2D.new()
	s.centered = false
	s.light_mask = LightEngine.RAISED_MASK
	var d: Dictionary = L["plants"][kind]
	var rec := {"holder": h, "sprite": s, "kind": kind, "hp": float(d["hp"]), "max_hp": float(d["hp"]), "cd": 0.5,
		"row": 6, "pose_t": 0.0, "flash": 0.0, "ranks": {}, "spent": int(d["cost"])}
	match kind:
		"mender":
			var fj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_forms_v1/forms.json"))
			s.texture = _tex("res://art/sprout_forms_v1/mender_ready.png")
			s.offset = -Vector2(fj["mender_ready"]["pivot"][0], fj["mender_ready"]["pivot"][1])
		"wide_maw":
			var wj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/wide_maw_8d_v1/wide_maw_8d.json"))
			s.texture = _tex("res://art/wide_maw_8d_v1/wide_maw_8d.png")
			s.region_enabled = true
			s.region_rect = Rect2(0, 6 * 48, 56, 48)
			var ra: Array = wj["root_anchors"][6] if wj.has("root_anchors") else [28, 40]
			s.offset = -Vector2(ra[0], ra[1])
		"suncabbage":
			s.texture = _tex("res://art/suncabbage_v1/idle.png")
			s.region_enabled = true
			s.region_rect = Rect2(0, 0, 80, 56)
			s.offset = -Vector2(61, 38)
		"lantern", "lantern_greater":
			var LTJ: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/lantern_tree_v1/lantern_tree.json"))
			var LT: Dictionary = LTJ["lesser" if kind == "lantern" else "greater"]
			s.texture = _tex("res://art/lantern_tree_v1/" + String(LT["body"]))
			s.offset = -Vector2(LT["pivot"][0], LT["pivot"][1])
			var fl := Sprite2D.new()
			fl.centered = false
			fl.texture = _tex("res://art/lantern_tree_v1/" + String(LT["flame"]))
			fl.region_enabled = true
			fl.position = Vector2(LT["wick_from_pivot"][0], LT["wick_from_pivot"][1]) - Vector2(LT["flame_pivot"][0], LT["flame_pivot"][1])
			fl.visible = false
			h.add_child(fl)
			rec["flame"] = fl
			rec["lt"] = LT
			rec["creep_r"] = float(d["creep"])
		_:
			if kind == "bloom_ant":
				s.texture = _tex("res://art/root_surface_v1/Ant_Bloom.png")
				s.offset = -Vector2(16, 28)
			else:
				var gj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/heartbloom_garden_v1/sprites.json"))
				s.texture = _tex("res://art/heartbloom_garden_v1/%s.png" % kind)
				s.offset = -Vector2(gj[kind]["pivot"][0], gj[kind]["pivot"][1])
	h.add_child(s)
	h.move_child(s, 0)
	eng.add_caster(h, s, 12)
	eng.add_contact(p, 14, 0.6)
	defenders.append(rec)


## Needle idles on its own loop between shots (the 8-direction shooting sheet still plays the shot).
func _needle_idle() -> void:
	for d: Dictionary in defenders:
		if String(d["kind"]) != "needle":
			continue
		var spr: Sprite2D = d["sprite"]
		if float(d["pose_t"]) > 0.0:
			spr.texture = _tex("res://art/needle_cactus_8d_v1/needle_cactus_8d.png")
			continue
		spr.texture = _tex("res://art/sprout_idle_loops_v1/needle_cactus_idle.png")
		var tk := int((t + float((d["holder"] as Node2D).get_instance_id() % 97) * 0.1) * 10.0) % 16
		var ticks := [4, 2, 2, 1, 2, 2, 1, 2]
		var fr := 0
		while tk >= ticks[fr]:
			tk -= ticks[fr]
			fr += 1
		spr.region_rect = Rect2(fr * 40, int(d["row"]) * 36, 40, 36)


# ---------------- surface roots (auto, like a creep colony) + leaves ----------------
func _unit_key(d: Dictionary) -> String:
	if d.has("ukey"):
		return String(d["ukey"])
	var k := "u%d" % (d["holder"] as Node2D).get_instance_id() if d.has("holder") else "n%d" % int(hash(d["pos"]))
	d["ukey"] = k
	return k


func _roads_tick(dt: float) -> void:
	rn.tick(dt)
	road_t -= dt
	if road_t <= 0.0:
		road_t = 1.0
		var units: Array = [{"key": "albi", "pos": heart + Vector2(0, 8)}]
		for d: Dictionary in sprouts + defenders + nurseries:
			if _is_node(d):
				units.append({"key": _unit_key(d), "pos": _ppos(d)})
		var live: Dictionary = {}
		for u: Dictionary in units:
			live[u["key"]] = u
		for id: StringName in roads.keys():
			var ab: Array = roads[id]
			if not live.has(ab[0]) or not live.has(ab[1]):
				rn.remove_link(id)
				roads.erase(id)
		var connected: Dictionary = {"albi": true}
		for ab2: Array in roads.values():
			connected[ab2[0]] = true
			connected[ab2[1]] = true
		for u2: Dictionary in units:
			if connected.has(u2["key"]):
				continue
			var best: Dictionary = {}
			var bd := float(PL["road_range"])
			for v: Dictionary in units:
				if v == u2 or not connected.has(v["key"]):
					continue
				var dd := (u2["pos"] as Vector2).distance_to(v["pos"])
				if dd < bd:
					bd = dd
					best = v
			if best.is_empty():
				continue
			var id2 := StringName("road_%s_%s" % [best["key"], u2["key"]])
			if rn.add_link(id2, (best["pos"] as Vector2) / RK, (u2["pos"] as Vector2) / RK, absi(hash(id2)), true, &"root_node", &"root_node"):
				roads[id2] = [best["key"], u2["key"]]
				connected[u2["key"]] = true
				break
	# leaves sometimes sprout on grown roads
	leaf_t -= dt
	if leaf_t <= 0.0:
		leaf_t = float(PL["leaf_every"])
		var grown: Array = roads.keys().filter(func(i: StringName) -> bool: return rn.links.has(i) and rn.links[i].grown >= rn.links[i].length)
		if not grown.is_empty() and leaves.size() < int(PL["leaf_max"]):
			var id3: StringName = grown[rnd.randi() % grown.size()]
			var L3: float = rn.links[id3].length
			var at: Vector2 = rn._at(rn.spine(id3), rnd.randf_range(6.0, maxf(7.0, L3 - 6.0))) * RK
			leaves.append({"pos": at + Vector2(rnd.randf_range(-4, 4), 3), "tile": rnd.randi() % 4, "claimed": false})


func _draw_plus() -> void:
	super._draw_plus()
	var LR := [Rect2(0, 24, 24, 24), Rect2(24, 24, 24, 24), Rect2(48, 24, 24, 24), Rect2(72, 24, 24, 24)]
	for lf: Dictionary in leaves:
		var ls: float = 12.0 * (float(L["small_scale"]["scale"]) if L.has("small_scale") else 1.0)
		plus_ov.draw_texture_rect_region(RootNetwork.SURFACE_ATLAS, Rect2((lf["pos"] as Vector2) - Vector2(ls * 0.5, ls * 0.6), Vector2(ls, ls)), LR[int(lf["tile"])])
	# shots with the projectile pack (travel frames by direction)
	for s: Dictionary in shots:
		var kind := String(s["kind"])
		var pk := "seed" if kind in ["seed", "sap_lobber"] else ("thorn" if kind in ["thorn", "piercing_burr", "bristle", "anchor", "shield"] else "needle")
		var T: Dictionary = pfx["travel"][pk]
		var dv: Vector2 = s.get("dir", Vector2.RIGHT)
		var dirs := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
		var dn: String = dirs[posmod(int(round(dv.angle() / (PI / 4.0))), 8)]
		var fr: Array = T["frames"][dn][int(t * 12.0) % 4]
		var pv := Vector2(T["pivot"][0], T["pivot"][1]) * 0.5
		plus_ov.draw_texture_rect_region(_tex(PFX + String(T["atlas"])), Rect2((s["pos"] as Vector2) - pv, Vector2(fr[2], fr[3]) * 0.5), Rect2(fr[0], fr[1], fr[2], fr[3]))


# ---------------- Albi's ants: porters hand prey to the rootvines, a worker harvests leaves ----------------
func _ants_plus(dt: float) -> void:
	var reach := float(J.get("vine_reach", L["feeders"]["vine_reach"])) * 0.9
	for a: Dictionary in ants:
		if a["home"] != porters_home or a["state"] != "drag" or a["meal"].is_empty():
			continue
		var mh: Node2D = a["meal"]["holder"]
		if mh.position.distance_to(heart) <= reach:
			a["meal"]["claimed"] = false    # the rootvines take it from here
			a["meal"] = {}
			a["state"] = "idle"
			a["path"] = []
	for w: Dictionary in workers:
		var h: Node2D = w["holder"]
		var goal: Vector2 = heart + Vector2(-14, 14)
		if w["leaf"].is_empty():
			var best: Dictionary = {}
			var bd := INF
			for lf: Dictionary in leaves:
				if lf["claimed"]:
					continue
				var dd := (lf["pos"] as Vector2).distance_to(h.position)
				if dd < bd:
					bd = dd
					best = lf
			if not best.is_empty():
				best["claimed"] = true
				w["leaf"] = best
				w["carry"] = false
		if not w["leaf"].is_empty():
			goal = heart + Vector2(0, 14) if w["carry"] else w["leaf"]["pos"]
		var v: Vector2 = goal - h.position
		var spd := float(P["ants"]["speed"]) * (1.0 + _ant_bloom(h.position))
		if v.length() > 2.0:
			h.position += v.normalized() * minf(v.length(), spd * dt)
			var ang := fposmod(atan2(v.y, v.x) * 180.0 / PI, 360.0)
			var row := posmod(int(round((ang - 90.0) / 45.0)), 8)
			w["ft"] = float(w["ft"]) + dt
			(w["sprite"] as Sprite2D).region_rect = Rect2((int(w["ft"] * 10.0) % 8) * 16, row * 16, 16, 16)
		elif not w["leaf"].is_empty():
			if not w["carry"]:
				w["carry"] = true
				leaves.erase(w["leaf"])
			else:
				food += int(PL["leaf_food"])
				w["leaf"] = {}
				w["carry"] = false
		(w["mark"] as Sprite2D).visible = bool(w.get("carry", false))


func _ant_bloom(p: Vector2) -> float:
	for b: Dictionary in defenders:
		if String(b["kind"]) == "bloom_ant" and _ppos(b).distance_to(p) <= float(L["plants"]["bloom_ant"]["aura"]):
			return float(L["plants"]["bloom_ant"]["amount"])
	return 0.0


func _spawn_worker() -> void:
	var h := Node2D.new()
	h.position = heart + Vector2(-14, 14)
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load("res://art/ant_worker_v1/Albi_Ant_Walk_8D.png")
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, 16, 16)
	s.offset = -Vector2(8, 10)
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	var lf := Sprite2D.new()   # the leaf it carries (root pack leaf cell)
	lf.texture = RootNetwork.SURFACE_ATLAS
	lf.region_enabled = true
	lf.region_rect = Rect2(0, 24, 24, 24)
	lf.scale = Vector2(0.5, 0.5)
	lf.position = Vector2(0, -12)
	lf.visible = false
	h.add_child(lf)
	workers.append({"holder": h, "sprite": s, "mark": lf, "leaf": {}, "carry": false, "ft": 0.0})


# ---------------- more mobs from every direction; no stacking ----------------
func _vents(dt: float) -> void:
	vent_t -= dt
	if vent_t > 0.0:
		return
	vent_t = vent_every
	vent_every = maxf(float(PL["vent_every_min"]), vent_every * float(PL["vent_shrink"]))
	if mobs.filter(func(m: Dictionary) -> bool: return not m["dead"] and bool(m.get("vent", false))).size() >= int(PL["vent_cap"]):
		return
	var dist: Array = PL["vent_dist"]
	for tries in 24:
		var a := rnd.randf() * TAU
		var at := heart + Vector2(cos(a), sin(a) * 0.8) * rnd.randf_range(float(dist[0]), float(dist[1]))
		if not walkable_at(at):
			continue
		var g: Array = PL["vent_group"]
		var n := rnd.randi_range(int(g[0]), int(g[1]))
		var kinds: Array = PL["vent_kinds"]
		for k in n:
			var q := at + Vector2(k * 10 - n * 5, (k % 2) * 8)
			if not walkable_at(q):
				q = at
			var m := _make_mob(String(kinds[rnd.randi() % kinds.size()]), q, _brood_tier(), -1, [0, 0, 1, 1])
			m["state"] = "march"
			m["vent"] = true
		stats["vents"] = int(stats.get("vents", 0)) + 1
		return


func _separate() -> void:
	var keep := 1.0 - float(PL["separation"])
	var live: Array = mobs.filter(func(m: Dictionary) -> bool: return not m["dead"])
	for i in live.size():
		var ha: Node2D = live[i]["holder"]
		for j in range(i + 1, live.size()):
			var hb: Node2D = live[j]["holder"]
			var d := hb.position - ha.position
			var want := 14.0 * keep * 2.0
			var Lh := d.length()
			if Lh >= want:
				continue
			var dir := d / Lh if Lh > 0.01 else Vector2(1, 0).rotated(float(i * 7 + j))
			var push := dir * (want - Lh) * 0.3
			if walkable_at(ha.position - push):
				ha.position -= push
			if walkable_at(hb.position + push):
				hb.position += push


# ---------------- evolve screen: every option, grouped ----------------
func _ui_evolve(W: Vector2) -> void:
	var d := sel
	ui.draw_rect(Rect2(Vector2.ZERO, W), Color(0.05, 0.08, 0.07, 0.84))
	button(Rect2(16, 12, 112, 34), "Back", "back", "ESC")
	txt(Vector2(150, 40), "Evolve " + plabel(d), 24, C_TEXT, true)
	txt(Vector2(W.x - 20, 38), "%d FOOD  ·  %d SUN" % [food, int(sun)], 14, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	ui.draw_line(Vector2(16, 56), Vector2(W.x - 16, 56), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.5), 2)
	var boards := evo_boards(d)
	if boards.is_empty():
		txt(Vector2(W.x / 2.0, 120), "This plant can't evolve further.", 18, C_DIM, true, HORIZONTAL_ALIGNMENT_CENTER)
		return
	evo_pick = clampi(evo_pick, 0, boards.size() - 1)
	var cols: int = clampi(int((W.x - 32) / 178.0), 3, 6)
	var cw: float = (W.x - 32 - (cols - 1) * 6) / cols
	var y := 64.0
	var groups: Array = []
	for b: Dictionary in boards:
		if not groups.has(b["group"]):
			groups.append(b["group"])
	for g: String in groups:
		txt(Vector2(20, y + 14), g.to_upper(), 13, C_LEAF, true)
		y += 20
		var n := 0
		for i in boards.size():
			var b2: Dictionary = boards[i]
			if b2["group"] != g:
				continue
			var r := Rect2(Vector2(16 + (n % cols) * (cw + 6), y + (n / cols) * 52), Vector2(cw, 46))
			hit.append([r, "evo%d" % i])
			var ok: bool = String(b2["why"]) == ""
			box(r, C_PANEL_HI if (r.has_point(mouse) or i == evo_pick) else C_PANEL, C_GOLD if i == evo_pick else C_RIM, 6)
			txt(r.position + Vector2(10, 20), String(b2["label"]), 15, C_TEXT if ok else C_DIM, true, HORIZONTAL_ALIGNMENT_LEFT, cw - 20)
			txt(r.position + Vector2(10, 38), "%s  ·  %s" % [String(b2["cost"]), String(b2["role"])], 12, C_GOLD if ok else C_BAD, false, HORIZONTAL_ALIGNMENT_LEFT, cw - 20)
			n += 1
		y += ceilf(float(n) / cols) * 52 + 4
	var bp: Dictionary = boards[evo_pick]
	var en: bool = String(bp["why"]) == ""
	button(Rect2(W.x / 2.0 - 60, 10, 300, 40), "Evolve into " + String(bp["label"]), "evolve_confirm", "", true, en, "evolve")
	if not en:
		txt(Vector2(W.x / 2.0 + 90, y + 18), String(bp["why"]), 15, C_BAD, true, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------- LIVE_PLUS_TEST=1: plant a ring of Sprouts, grow them, evolve each into a different kind ----------------
var _pt_done := false


func _plus_test() -> void:
	if _pt_done or t < 1.5:
		return
	_pt_done = true
	food += 2000
	sun = 30.0
	var kinds: Array = L["evolution"]["sprout"]
	var n := 0
	for i in 60:
		if n >= kinds.size():
			break
		var a := TAU * i / 23.0
		var p := heart + Vector2(cos(a), sin(a) * 0.8) * (48.0 + 22.0 * (i / 23))
		if place("sprout", p) == "":
			var s: Dictionary = sprouts[-1]
			s["t"] = s["grow"]
			n += 1
	var k := 0
	for s2: Dictionary in sprouts.duplicate():
		if k >= kinds.size():
			break
		print("PT evolve ", kinds[k], " -> '", evolve(s2, kinds[k]), "'")
		k += 1
	print("PT sprouts %d defenders %d nurseries %d" % [sprouts.size(), defenders.size(), nurseries.size()])
