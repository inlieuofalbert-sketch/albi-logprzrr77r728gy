extends "res://scenes/rt/v12/sewer_map.gd"
## 77.97 LIVE MAP (Will 2026-12-07: "alby isnt supposed to move"; conquest = "one live map").
## Albi is rooted at the heart and never moves. The player pans the camera and places plants on creep:
##   1 Sprout (grows creep)  2 Needle  3 Thorn  4 Seed  5 Ant Nursery   click creep to place, right-click / Esc cancels
##   WASD / arrows / drag pan, wheel zoom, Space back to Albi, N day/night, T tiers, G gates.
## Room garrisons guard their rooms and attack plants that come close. The Rat King (east edge) and the Roach Queen
## (west edge) breed broods that march on the heart along the tunnels (grid flow field) and fight each other on the way,
## except near Albi's territory, where they team up. A room is taken when its garrison (and lair) is dead.
## 77.98 Dota-style (Will): both sides are Albi's enemies. Each lair sends lane waves at the OTHER lair through the middle,
## both send a big push now and then, neutral room mobs respawn, and each boss spends mana: the side that is behind
## summons reinforcements, the side that is ahead casts Frenzy on its broods.
## Albi eaten = run over (roguelite). Every room taken = B1 cleared.
## Numbers: data/map/sewer_live.json.  Test hooks: LIVE_BOT=1 (scripted player), LIVE_LOG=1, MAP_SHOT / MAP_CAM / MAP_ZOOM.

const LIVE := "res://data/map/sewer_live.json"
const TOOLS := ["sprout", "needle", "thorn", "seed", "nursery"]

var L: Dictionary
var defenders: Array = []      # {holder, sprite, kind, hp, max_hp, cd, row, pose_t, flash}
var shots: Array = []          # {pos, tgt, speed, dmg, kind}
var lairs: Array = []          # mob-like: {holder, sprite, hp, max_hp, dead, is_lair, room, faction, next, alive, ...}
var flow := PackedInt32Array() # BFS steps to the heart per cell (-1 = not walkable / unreachable)
var flows: Dictionary = {}     # "heart" / lair key -> BFS field toward that spot
var start_garrison: Dictionary = {}   # room id -> starting garrison size
var neutral_t := 0.0
var lane_next := 0.0
var push_next := 0.0
var cam_target := Vector2.ZERO
var tool := ""
var over := false
var ov: Node2D
var press_at := Vector2.ZERO
var dragging := false
var press_down := false
var stats := {"kills": 0, "war_kills": 0, "broods": 0, "plants_lost": 0, "placed": 0, "lairs_down": 0}
var bot_t := 0.0
var albi_unit: Dictionary = {}   # 77.102 Albi's own pinwheel (ranks); stats applied by _apply_albi()
var _bot_n := 0


func _ready() -> void:
	L = JSON.parse_string(FileAccess.get_file_as_string(LIVE))
	super._ready()
	food = int(L["start_food"])
	albi_unit = {"kind": "albi", "holder": albi_holder, "ranks": {}, "spent": 0, "hp": hp, "max_hp": hp}
	_apply_albi()
	hp = float(P["albi"]["hp"])
	cam.zoom = Vector2.ONE * float(OS.get_environment("MAP_ZOOM") if OS.get_environment("MAP_ZOOM") != "" else L["camera"]["zoom_start"])
	cam_target = heart + Vector2(0, -12)
	var ce := OS.get_environment("MAP_CAM")
	if ce != "":
		var parts := ce.split(",")
		cam_target = Vector2(float(parts[0]), float(parts[1]))
	cam.position = cam_target
	for m: Dictionary in mobs:
		m["state"] = "guard"
		m["faction"] = ""
		m["think"] = rnd.randf() * 0.3
		m["home"] = m["room"]
	# 77.99 more vermin: extra garrison copies per room (data: garrison.extra_per_room)
	var extra := float(L["garrison"].get("extra_per_room", 0.0))
	for room: Dictionary in M["rooms"]:
		var sps: Array = room.get("spawns", [])
		var n := int(round(sps.size() * extra))
		for i in n:
			var sp: Dictionary = sps[i % sps.size()]
			var q := Vector2(sp["pos"][0], sp["pos"][1]) + Vector2(rnd.randf_range(-24, 24), rnd.randf_range(-16, 16))
			if not walkable_at(q):
				q = Vector2(sp["pos"][0], sp["pos"][1])
			var m2 := _make_mob(String(sp["kind"]), q, int(room["tier"]), int(room["id"]), room["bbox"])
			m2["state"] = "guard"
			m2["speed"] = rnd.randf_range(12, 26)
			room_alive[int(room["id"])] = int(room_alive.get(int(room["id"]), 0)) + 1
	_build_flow()
	flows["heart"] = flow
	_make_lairs()
	for lr: Dictionary in lairs:
		flows[lr["key"]] = _flow_from((lr["holder"] as Node2D).position)
	for rid: int in room_alive:
		start_garrison[rid] = int(room_alive[rid])
	var W: Dictionary = L["waves"]
	lane_next = float(W["lane_first"])
	push_next = float(W["push_first"])
	var layer := CanvasLayer.new()
	layer.layer = 15
	layer.follow_viewport_enabled = true
	add_child(layer)
	ov = Node2D.new()
	ov.draw.connect(_draw_ov)
	layer.add_child(ov)
	_say("Albi is rooted. Grow the creep and take the sewer, room by room.")


# ------------------------------------------------------------------ plants
func _plant(p: Vector2, phase: float) -> void:
	if not walkable_at(p):
		return
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/cactus_sprout_v1/stage1_sleep/manifest.json"))
	var h := Node2D.new()
	h.position = p
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load("res://art/cactus_sprout_v1/stage1_sleep/atlas.png")
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, 80, 56)
	s.offset = -Vector2(man["anchor"][0], man["anchor"][1])
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	eng.add_contact(p, 18, 0.6)
	var cr: Dictionary = eng.rig.get("creep", {})
	var sd: Dictionary = L["plants"]["sprout"]
	sprouts.append({"holder": h, "sprite": s, "t": phase, "max_r": float(sd["radius"]), "grow": float(cr.get("grow_seconds", 8.0)),
		"grow0": float(cr.get("grow_seconds", 8.0)), "hp": float(sd["hp"]), "max_hp": float(sd["hp"]), "flash": 0.0,
		"kind": "sprout", "ranks": {}, "spent": int(sd["cost"]), "sap_t": 0.0})


func _nursery(p: Vector2) -> void:
	var path := "res://art/plant_concepts_v1/ant_nursery_gameplay_test.png"
	var tx: Texture2D = load(path)
	var s := _raised(path, p - Vector2(tx.get_width() / 2.0, tx.get_height() - 3), p.y)
	eng.add_contact(p, tx.get_width() * 0.9, 0.7)
	var hpn := float(L["plants"]["nursery"]["hp"])
	nurseries.append({"pos": p, "ants": 0, "t": 0.0, "sprite": s, "hp": hpn, "max_hp": hpn, "flash": 0.0, "kind": "nursery",
		"ranks": {}, "spent": int(L["plants"]["nursery"]["cost"])})


func _defender(kind: String, p: Vector2) -> void:
	var h := Node2D.new()
	h.position = p
	ys.add_child(h)
	var s := Sprite2D.new()
	s.centered = false
	if kind == "needle":
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/needle_cactus_8d_v1/needle_cactus_8d.json"))
		s.texture = load("res://art/needle_cactus_8d_v1/needle_cactus_8d.png")
		s.region_enabled = true
		s.region_rect = Rect2(0, 6 * 36, 40, 36)
		s.offset = -Vector2(j["root_anchor"][0], j["root_anchor"][1])
	else:
		var fj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_forms_v1/forms.json"))
		s.texture = load("res://art/sprout_forms_v1/%s.png" % kind)
		s.offset = -Vector2(fj[kind]["pivot"][0], fj[kind]["pivot"][1])
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	eng.add_caster(h, s, 12)
	eng.add_contact(p, 14, 0.6)
	var d: Dictionary = L["plants"][kind]
	defenders.append({"holder": h, "sprite": s, "kind": kind, "hp": float(d["hp"]), "max_hp": float(d["hp"]), "cd": 0.5,
		"row": 6, "pose_t": 0.0, "flash": 0.0, "ranks": {}, "spent": int(d["cost"])})


func why_not(kind: String, p: Vector2) -> String:
	var d: Dictionary = L["plants"][kind]
	if food < int(d["cost"]):
		return "Need %d food" % int(d["cost"])
	if not walkable_at(p):
		return "Can't plant there"
	if not _on_creep(p):
		return "Plants grow on creep only"
	if kind == "sprout" and _plant_positions().size() >= int(L["evolution"]["max_plants"]):
		return "Plant limit reached"
	for q: Vector2 in _plant_positions():
		if q.distance_to(p) < 16.0:
			return "Too crowded"
	if p.distance_to(heart) < 26.0:
		return "Too close to Albi"
	return ""


func place(kind: String, p: Vector2) -> String:
	var why := why_not(kind, p)
	if why != "":
		return why
	food -= int(L["plants"][kind]["cost"])
	stats["placed"] += 1
	match kind:
		"sprout":
			_plant(p, 0.0)
		"nursery":
			_nursery(p)
		_:
			_defender(kind, p)
	return ""


func _plant_positions() -> Array:
	var out: Array = []
	for s: Dictionary in sprouts:
		out.append((s["holder"] as Node2D).position)
	for d: Dictionary in defenders:
		out.append((d["holder"] as Node2D).position)
	for n: Dictionary in nurseries:
		out.append(n["pos"])
	return out


# ------------------------------------------------------------------ 77.99 per-plant upgrades (Unit Pinwheel) + evolution
func petals_of(d: Dictionary) -> Array:
	return L["pinwheel"].get(String(d.get("kind", "")), [])


func petal_def(d: Dictionary, id: String) -> Dictionary:
	for pd: Dictionary in petals_of(d):
		if pd["id"] == id:
			return pd
	return {}


func _base_stat(d: Dictionary, stat: String) -> float:
	var kd: Dictionary = L["plants"][String(d["kind"])]
	match stat:
		"radius":
			return float(kd["radius"])
		"grow":
			return float(d.get("grow0", 8.0))
	return float(kd.get(stat, 0.0))


func stat_with(d: Dictionary, stat: String, ranks: Dictionary) -> float:
	var v := _base_stat(d, stat)
	var mul := 1.0
	for pd: Dictionary in petals_of(d):
		if pd["stat"] != stat:
			continue
		var r := int(ranks.get(pd["id"], 0))
		if pd["op"] == "add":
			v += float(pd["per"]) * r
		else:
			mul += float(pd["per"]) * r
	return v * maxf(0.2, mul)


func pstat(d: Dictionary, stat: String) -> float:
	return stat_with(d, stat, d.get("ranks", {}))


func petal_cost(pd: Dictionary, rank: int) -> int:
	return int(ceil(float(pd["cost_base"]) * pow(float(L["pinwheel"]["growth"]), rank)))


func petal_fmt(d: Dictionary, pd: Dictionary, ranks: Dictionary) -> String:
	var v := stat_with(d, String(pd["stat"]), ranks)
	if pd.get("pct", false):
		v *= 100.0
	return String(pd["fmt"]) % v


## {kind: ok|unaffordable|locked|max, rank, max, cost, now, next, why}
func petal_state(d: Dictionary, id: String) -> Dictionary:
	var pd := petal_def(d, id)
	var ranks: Dictionary = d.get("ranks", {})
	var r := int(ranks.get(id, 0))
	var out := {"rank": r, "max": int(pd["max"]), "cost": 0, "now": petal_fmt(d, pd, ranks), "next": "", "why": "", "kind": "ok"}
	if r >= int(pd["max"]):
		out["kind"] = "max"
		return out
	for rq: Dictionary in pd.get("requires", []):
		if int(ranks.get(rq["id"], 0)) < int(rq["rank"]):
			out["kind"] = "locked"
			out["why"] = "Needs %s rank %d" % [String(petal_def(d, rq["id"])["label"]), int(rq["rank"])]
			return out
	var nr := ranks.duplicate()
	nr[id] = r + 1
	out["next"] = petal_fmt(d, pd, nr)
	out["cost"] = petal_cost(pd, r)
	if food < int(out["cost"]):
		out["kind"] = "unaffordable"
		out["why"] = "Need %d more food" % (int(out["cost"]) - food)
	return out


## 77.105 Albi's original upgrades (the test game's Field Notebook tracks). The test game's own sim is the ledger
## (labels, ranks, prices, locks, effect text); its values are applied to the live map here.
var ledger: RtSimForms
var J: Dictionary = {}          # live values from the journal: dmg, cool, hp, regen, block, thorns, first, crit, crit_x,
								# aggro, vines, vine_reach, drag, quick_chew, digest, lure, spawn, spore, yield


func book() -> RtSimForms:
	if ledger == null:
		ledger = RtSimForms.new({}, 1, {})
	ledger.food = float(food)
	return ledger


func book_ids(lst: String) -> Array:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rt_upgrade_groups_v8.json"))
	return g["lists"][lst]


func book_state(id: String) -> Dictionary:
	var lg := book()
	var st: Dictionary = lg.buy_state(id)
	var nl: Dictionary = L["journal"]["not_live"]
	if nl.has(id) and String(nl[id]) != "" and st["kind"] != "pending":
		st = {"kind": "pending", "why": String(nl[id])}
	return st


func book_buy(id: String) -> String:
	var st := book_state(id)
	if st["kind"] != "ok":
		return String(st["why"])
	var lg := book()
	var why: String = lg.buy_upgrade(id)
	if why == "":
		food = int(floor(lg.food))
		_apply_albi()
	return why


func _sv(id: String) -> float:
	var lg := book()
	return float(lg.sheet(id, lg.rank(id)))


func _ratio(id: String) -> float:
	var v0 := float(book().sheet(id, 0))
	return _sv(id) / v0 if absf(v0) > 0.0001 else 1.0


func _apply_albi() -> void:
	var JB: Dictionary = L["journal"]
	var hs := float(JB["hp_scale"])
	var lg := book()
	var old := float(P["albi"]["hp"])
	J = {"dmg": float(L["plants"]["albi"]["damage"]) * _ratio("sharpen_bite"),
		"cool": float(JB["base"]["bite_cooldown"]) * _ratio("quick_jaws"),
		"hp": float(L["plants"]["albi"]["hp"]) * _ratio("deep_core"),
		"regen": float(L["plants"]["albi"]["regen"]) + _sv("seal_wounds") * hs,
		"block": _sv("thicken_rind") * hs, "thorns": _sv("bristle_rind") * hs, "first": _sv("tough_petals") * hs,
		"crit": _sv("serrated_teeth") / (100.0 if _sv("serrated_teeth") > 1.0 else 1.0), "crit_x": _sv("crushing_bite"),
		"aggro": _sv("heart_scent"), "vines": clampi(int(_sv("vine_capacity")), 1, 3),
		"vine_reach": float(L["feeders"]["vine_reach"]) * _ratio("long_vine"),
		"drag": float(L["feeders"]["drag_speed"]) * _ratio("quick_pull"),
		"quick_chew": lg.rank("quick_chew") > 0, "digest": _sv("digestion_speed"),
		"lure": _ratio("attractor"), "spawn": _ratio("spawn_rate"),
		"spore": _sv("spore_attractor") / (100.0 if _sv("spore_attractor") > 3.0 else 1.0),
		"yield": _sv("feeder_roots") / (100.0 if _sv("feeder_roots") > 3.0 else 1.0)}
	P["albi"]["hp"] = J["hp"]
	P["albi"]["creep_regen"] = J["regen"]
	P["albi"]["bite_cooldown"] = J["cool"]
	P["albi"]["kill_food_share"] = float(L["plants"]["albi"]["share"])
	L["albi"]["bite_damage"] = J["dmg"]
	if hp > 0.0:
		hp += float(P["albi"]["hp"]) - old
	albi_unit["max_hp"] = P["albi"]["hp"]
	albi_unit["hp"] = hp


func heart_r() -> float:
	return pstat(albi_unit, "radius") if not albi_unit.is_empty() else 92.0


func buy_petal(d: Dictionary, id: String) -> String:
	var st := petal_state(d, id)
	if st["kind"] != "ok":
		return String(st["why"]) if st["why"] != "" else "Maxed"
	food -= int(st["cost"])
	d["spent"] = int(d.get("spent", 0)) + int(st["cost"])
	var old_hp := pstat(d, "hp")
	d["ranks"][id] = int(st["rank"]) + 1
	if d["kind"] == "albi":
		_apply_albi()
		return ""
	var nh := pstat(d, "hp")
	d["max_hp"] = nh
	d["hp"] = float(d["hp"]) + (nh - old_hp)
	if d["kind"] == "sprout":
		d["max_r"] = pstat(d, "radius")
		d["grow"] = pstat(d, "grow")
	return ""


func unit_level(d: Dictionary) -> int:
	var n := 1
	for k: String in d.get("ranks", {}):
		n += int(d["ranks"][k])
	return n


## Evolution boards for a plant: [{id, label, role, cost, why, current}]
func evo_boards(d: Dictionary) -> Array:
	var out: Array = []
	var E: Dictionary = L["evolution"]
	var kind := String(d["kind"])
	var ids: Array = ["needle", "thorn", "seed", "nursery"]
	for id: String in ids:
		var b := {"id": id, "label": L["plants"][id]["label"], "role": E["roles"][id], "current": id == kind, "why": "", "cost": ""}
		var diff := int(L["plants"][id]["cost"]) - int(L["plants"][kind]["cost"])
		b["cost"] = "%d food" % maxi(0, diff)
		if id == kind:
			b["why"] = "Current form"
		elif not (E.get(kind, []) as Array).has(id):
			b["why"] = "Final form" if not E.has(kind) else "Not on this branch"
		elif food < diff:
			b["why"] = "Need %d more food" % (diff - food)
		out.append(b)
	return out


func can_evolve(d: Dictionary) -> bool:
	return L["evolution"].has(String(d.get("kind", "")))


func evolve(d: Dictionary, into: String) -> String:
	var b: Dictionary = {}
	for b0: Dictionary in evo_boards(d):
		if b0["id"] == into:
			b = b0
	if b.is_empty():
		return "Can't evolve"
	if b["why"] != "":
		return String(b["why"])
	var diff := int(L["plants"][into]["cost"]) - int(L["plants"][d["kind"]]["cost"])
	food -= diff
	var spent := int(d.get("spent", 0)) + diff
	var p: Vector2 = (d["holder"] as Node2D).position if d.has("holder") else d["pos"]
	_kill_fx(p + Vector2(0, -6))
	stats["evolved"] = int(stats.get("evolved", 0)) + 1
	if d["kind"] == "sprout":   # the Sprout becomes the new plant; its creep stays with it
		var cr := float(d["max_r"])
		sprouts.erase(d)
		(d["holder"] as Node2D).queue_free()
		var nd: Dictionary
		if into == "nursery":
			_nursery(p)
			nd = nurseries[-1]
		else:
			_defender(into, p)
			nd = defenders[-1]
		nd["creep_r"] = cr
		nd["spent"] = spent
		return ""
	var frac := float(d["hp"]) / maxf(1.0, float(d["max_hp"]))
	d["kind"] = into
	d["spent"] = spent
	d["ranks"] = {}
	var spr: Sprite2D = d["sprite"]
	var fj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_forms_v1/forms.json"))
	spr.region_enabled = false
	spr.texture = load("res://art/sprout_forms_v1/%s.png" % into)
	spr.offset = -Vector2(fj[into]["pivot"][0], fj[into]["pivot"][1])
	d["max_hp"] = pstat(d, "hp")
	d["hp"] = d["max_hp"] * frac
	return ""


func why_not_graft(d: Dictionary, p: Vector2) -> String:
	var cost := int(L["evolution"]["graft_cost"])
	if food < cost:
		return "Grafting costs %d food" % cost
	if not walkable_at(p) or not _on_creep(p, d):
		return "Graft onto creep only"
	if not in_sun(p):
		return "No sunlight at night" if is_night and bool(L["evolution"]["graft_sun"]["day_only"]) else "Graft into sunlight only (a lit grate pool)"
	var me: Vector2 = (d["holder"] as Node2D).position if d.has("holder") else d["pos"]
	for q: Vector2 in _plant_positions():
		if q != me and q.distance_to(p) < 16.0:
			return "Too crowded"
	if p.distance_to(heart) < 26.0:
		return "Too close to Albi"
	return ""


## Sunlight: the daylight pool under a street grate (data: evolution.graft_sun).
func in_sun(p: Vector2) -> bool:
	var gs: Dictionary = L["evolution"]["graft_sun"]
	if is_night and bool(gs["day_only"]):
		return false
	var rx := float(gs["radius"][0])
	var ry := float(gs["radius"][1])
	for sk: Dictionary in M.get("skylights", []):
		var dv := p - Vector2(sk["pos"][0], sk["pos"][1])
		if pow(dv.x / rx, 2.0) + pow(dv.y / ry, 2.0) <= 1.0:
			return true
	return false


func graft(d: Dictionary, p: Vector2) -> String:
	var why := why_not_graft(d, p)
	if why != "":
		return why
	food -= int(L["evolution"]["graft_cost"])
	d["spent"] = int(d.get("spent", 0)) + int(L["evolution"]["graft_cost"])
	if d.has("holder"):
		(d["holder"] as Node2D).position = p
	else:
		d["pos"] = p
		var sp: Sprite2D = d["sprite"]
		var hn: Node2D = sp.get_parent()
		hn.position += p - Vector2(hn.position.x, hn.position.y)
	_kill_fx(p)
	stats["grafts"] = int(stats.get("grafts", 0)) + 1
	return ""


func compost(d: Dictionary) -> int:
	var back := int(float(d.get("spent", 0)) * float(L["evolution"]["refund"]))
	food += back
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
	return back


## Creep: the heart, conquered rooms, Sprouts, and every evolved plant that kept its Sprout's creep.
## `skip` leaves one plant's own creep out (a graft must land on creep that stays when the plant moves).
func _on_creep(p: Vector2, skip: Dictionary = {}) -> bool:
	if p.distance_to(heart) < heart_r():
		return true
	for cv: Vector4 in conquered.values():
		if p.distance_to(Vector2(cv.x, cv.y)) < cv.z * 0.9:
			return true
	for s: Dictionary in sprouts:
		if s != skip and p.distance_to((s["holder"] as Node2D).position) < float(s["max_r"]) * 0.9:
			return true
	for d: Dictionary in defenders:
		if d != skip and d.has("creep_r") and p.distance_to((d["holder"] as Node2D).position) < float(d["creep_r"]) * 0.9:
			return true
	for n: Dictionary in nurseries:
		if n != skip and n.has("creep_r") and p.distance_to(n["pos"]) < float(n["creep_r"]) * 0.9:
			return true
	return false


# ------------------------------------------------------------------ targets
func _tpos(tg: Dictionary) -> Vector2:
	match String(tg["type"]):
		"albi":
			return heart
		"nursery":
			return tg["ref"]["pos"]
	return (tg["ref"]["holder"] as Node2D).position


func _alive(tg: Dictionary) -> bool:
	match String(tg["type"]):
		"albi":
			return hp > 0.0
		"sprout":
			return sprouts.has(tg["ref"])
		"def":
			return defenders.has(tg["ref"])
		"nursery":
			return nurseries.has(tg["ref"])
	return not tg["ref"]["dead"]


func _plant_targets_near(p: Vector2, r: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := r
	var pull := float(J.get("aggro", 1.0)) * float(L["journal"]["aggro_px_per_rating"]) if not J.is_empty() else 25.0
	if hp > 0.0 and heart.distance_to(p) < bd + pull:
		bd = heart.distance_to(p) - pull
		best = {"type": "albi", "ref": {}}
	for s: Dictionary in sprouts:
		var d := (s["holder"] as Node2D).position.distance_to(p)
		if d < bd:
			bd = d
			best = {"type": "sprout", "ref": s}
	for s: Dictionary in defenders:
		var d := (s["holder"] as Node2D).position.distance_to(p)
		if d < bd:
			bd = d
			best = {"type": "def", "ref": s}
	for s: Dictionary in nurseries:
		var d := (s["pos"] as Vector2).distance_to(p)
		if d < bd:
			bd = d
			best = {"type": "nursery", "ref": s}
	return best


func _damage(tg: Dictionary, dmg: float) -> void:
	var ty := String(tg["type"])
	if ty == "albi":
		_hurt_albi(dmg)
		return
	var d: Dictionary = tg["ref"]
	d["hp"] = float(d["hp"]) - dmg
	d["flash"] = 0.12
	if ty == "mob":
		_blood_hit((d["holder"] as Node2D).position + Vector2(0, -8))
		if d["hp"] <= 0.0 and not d["dead"]:
			stats["war_kills"] += 1
			_kill_mob(d)
		return
	if d["hp"] > 0.0:
		return
	stats["plants_lost"] += 1
	match ty:
		"sprout":
			sprouts.erase(d)
			(d["holder"] as Node2D).queue_free()
		"def":
			defenders.erase(d)
			eng.remove_caster(d["holder"])
			(d["holder"] as Node2D).queue_free()
		"nursery":
			nurseries.erase(d)
			(d["sprite"] as Sprite2D).get_parent().queue_free()
	_kill_fx(_tpos(tg) if ty == "nursery" else (d["holder"] as Node2D).position if is_instance_valid(d.get("holder")) else heart)
	_say("A plant was chewed down!")


func _hurt_albi(dmg: float) -> void:
	if over:
		return
	hp -= dmg
	hurt_flash = 0.15
	if hp <= 0.0:
		hp = 0.0
		_game_over()


# ------------------------------------------------------------------ flow field + movement
func _walk_cell(c: int, r: int) -> bool:
	var k := cls(c, r)
	return k == "f" or k == "g" or k == "b"


func _build_flow() -> void:
	flow = _flow_from(heart)


func _flow_from(at: Vector2) -> PackedInt32Array:
	var ff := PackedInt32Array()
	ff.resize(cols * rows)
	ff.fill(-1)
	var hc := _cell_of(at)
	if not _walk_cell(hc.x, hc.y):
		for dlt: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, -1)]:
			if _walk_cell(hc.x + dlt.x, hc.y + dlt.y):
				hc += dlt
				break
	var q: Array[Vector2i] = [hc]
	ff[hc.y * cols + hc.x] = 0
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		var v := ff[c.y * cols + c.x]
		for dlt: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + dlt
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows:
				continue
			if ff[n.y * cols + n.x] != -1 or not _walk_cell(n.x, n.y):
				continue
			ff[n.y * cols + n.x] = v + 1
			q.append(n)
	return ff


func _flow_v(c: Vector2i, f: PackedInt32Array = flow) -> int:
	if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows:
		return -1
	return f[c.y * cols + c.x]


## Direction one cell closer to the field's goal (8-way, no corner cutting).
func _flow_dir(p: Vector2, f: PackedInt32Array = flow, goal: Vector2 = heart) -> Vector2:
	var c := _cell_of(p)
	var here := _flow_v(c, f)
	var best := c
	var bv := here if here >= 0 else 1 << 30
	for dlt: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var n := c + dlt
		var v := _flow_v(n, f)
		if v < 0:
			continue
		if dlt.x != 0 and dlt.y != 0 and (_flow_v(Vector2i(c.x + dlt.x, c.y), f) < 0 or _flow_v(Vector2i(c.x, c.y + dlt.y), f) < 0):
			continue
		if v < bv:
			bv = v
			best = n
	if best == c:
		return (goal - p).normalized()
	return (Vector2((best.x + 0.5) * CW, (best.y + 0.5) * CD) - p).normalized()


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 12.0) + 1
	for i in n + 1:
		if not walkable_at(a.lerp(b, float(i) / float(n))):
			return false
	return true


func _move(m: Dictionary, goal: Vector2, spd: float, dt: float, fk: String = "heart") -> Vector2:
	var f: PackedInt32Array = flows.get(fk, flow)
	var h: Node2D = m["holder"]
	var p := h.position
	m["path_t"] = float(m.get("path_t", 0.0)) - dt
	if m["path_t"] <= 0.0:
		m["path_t"] = 0.25
		m["dir"] = (goal - p).normalized() if (p.distance_to(goal) < 150.0 and _clear(p, goal)) else _flow_dir(p, f, goal)
	var dir: Vector2 = m.get("dir", Vector2.ZERO)
	var stepv := dir * spd * dt
	if walkable_at(p + stepv):
		h.position = p + stepv
	elif walkable_at(p + Vector2(stepv.x, 0)):
		h.position = p + Vector2(stepv.x, 0)
	elif walkable_at(p + Vector2(0, stepv.y)):
		h.position = p + Vector2(0, stepv.y)
	else:
		m["path_t"] = 0.0
		m["dir"] = _flow_dir(p, f, goal)
	return dir * spd


func _anim_mob(m: Dictionary, moving: Vector2, dt: float) -> void:
	if moving == Vector2.ZERO:
		return
	var ang := fposmod(atan2(moving.y, moving.x) * 180.0 / PI, 360.0)
	var row := posmod(int(round((ang - 90.0) / 45.0)), 8)
	m["ft"] += dt
	var fr := int(m["ft"] / 0.065) % int(m["frames"])
	var cc: int = m["cell"]
	(m["sprite"] as Sprite2D).region_rect = Rect2(fr * cc, row * cc, cc, cc)


# ------------------------------------------------------------------ mobs
func _tick_mobs(dt: float) -> void:
	var LA: Dictionary = L["lairs"]
	for m: Dictionary in mobs:
		if m["dead"]:
			continue
		var h: Node2D = m["holder"]
		var spr: Sprite2D = m["sprite"]
		m["cd"] = maxf(0.0, m["cd"] - dt)
		m["flash"] = maxf(0.0, m["flash"] - dt)
		spr.modulate = (m["base_mod"] as Color).lerp(Color(2.5, 2.5, 2.5), m["flash"] / 0.12) if m["flash"] > 0.0 else m["base_mod"]
		if _fz(m, "frenzy_speed") > 1.0:
			spr.modulate *= Color(1.5, 0.75, 0.75)
		m["think"] -= dt
		var p := h.position
		var moving := Vector2.ZERO
		var st := String(m["state"])
		if m["think"] <= 0.0:
			m["think"] = 0.3
			if st == "guard":
				var tg := _plant_targets_near(p, float(m["aggro"]) * float(J.get("lure", 1.0)))
				if not tg.is_empty():
					m["tg"] = tg
					m["state"] = "hunt"
			elif st == "march":
				var tg2 := _plant_targets_near(p, float(LA["brood_aggro"]))
				if not tg2.is_empty():
					m["tg"] = tg2
					m["state"] = "hunt"
				else:
					var foe := _foe_near(m)
					if not foe.is_empty():
						m["tg"] = {"type": "mob", "ref": foe}
						m["state"] = "hunt"
			elif st == "hunt":
				var tg3: Dictionary = m["tg"]
				var lost: bool = not _alive(tg3) or (m["faction"] == "" and _tpos(tg3).distance_to(p) > float(m["aggro"]) * 2.5)
				if lost:
					m["state"] = "guard" if m["faction"] == "" else "march"
				elif tg3["type"] == "mob":   # a closer plant beats a faction feud
					var pt := _plant_targets_near(p, float(LA["brood_aggro"]))
					if not pt.is_empty():
						m["tg"] = pt
		st = String(m["state"])
		if st == "guard":
			if m["wait"] > 0.0:
				m["wait"] -= dt
			else:
				var to: Vector2 = (m["target"] as Vector2) - p
				if to.length() < 3.0:
					var bb: Array = m["bb"]
					var tgt := Vector2(rnd.randf_range(bb[0] * CW, (bb[2] + 1) * CW), rnd.randf_range(bb[1] * CD, (bb[3] + 1) * CD))
					m["target"] = tgt if walkable_at(tgt) else p
					m["wait"] = rnd.randf_range(0.5, 2.5)
				else:
					moving = to.normalized() * float(m["speed"])
					if walkable_at(p + moving * dt):
						h.position += moving * dt
					else:
						m["target"] = p
		elif st == "march":
			var en := _enemy_lair(m)
			if en.is_empty():
				moving = _move(m, heart, float(m["chase"]) * _fz(m, "frenzy_speed"), dt)
			else:
				moving = _move(m, (en["holder"] as Node2D).position, float(m["chase"]) * _fz(m, "frenzy_speed"), dt, en["key"])
		elif st == "hunt" and not _alive(m["tg"]):
			m["state"] = "guard" if m["faction"] == "" else "march"
			m["think"] = 0.0
		elif st == "hunt":
			var tg4: Dictionary = m["tg"]
			var tp := _tpos(tg4)
			var reach := float(m["reach"]) + (22.0 if tg4["type"] == "albi" else 8.0)
			if tg4["type"] == "mob" and tg4["ref"].get("is_lair", false):
				reach += 26.0
			if p.distance_to(tp) > reach:
				var fk := "heart"
				if tg4["type"] == "mob" and tg4["ref"].get("is_lair", false):
					fk = tg4["ref"]["key"]
				moving = _move(m, tp, float(m["chase"]) * _fz(m, "frenzy_speed"), dt, fk)
			elif m["cd"] <= 0.0:
				m["cd"] = m["cool"]
				var dmg := float(m["dmg"]) * _fz(m, "frenzy_damage") * (float(LA["war_damage_mult"]) if tg4["type"] == "mob" else 1.0)
				if tg4["type"] == "albi":
					if not m.get("hit_albi", false):
						m["hit_albi"] = true
						dmg -= float(J.get("first", 0.0))
					dmg = maxf(0.5, dmg - float(J.get("block", 0.0)))
					if float(J.get("thorns", 0.0)) > 0.0:
						_damage({"type": "mob", "ref": m}, float(J["thorns"]))
				_damage(tg4, dmg)
				if tg4["type"] == "sprout" or tg4["type"] == "def":
					var th := pstat(tg4["ref"], "thorns")
					if th > 0.0 and not m["dead"]:
						_damage({"type": "mob", "ref": m}, th)
				moving = (tp - p).normalized() * 0.01
		_anim_mob(m, moving, dt)


## Opposite-faction brood within war range, both away from Albi's territory (near it they team up against him).
func _foe_near(m: Dictionary) -> Dictionary:
	var LA: Dictionary = L["lairs"]
	var p: Vector2 = (m["holder"] as Node2D).position
	if p.distance_to(heart) < float(LA["truce_radius"]) or _on_creep(p):
		return {}
	var best: Dictionary = {}
	var bd := float(LA["war_radius"])
	var en := _enemy_lair(m)
	if not en.is_empty() and (en["holder"] as Node2D).position.distance_to(p) < 70.0:
		return en
	for o: Dictionary in mobs:
		if o["dead"] or o["faction"] == "" or o["faction"] == m["faction"]:
			continue
		var d := (o["holder"] as Node2D).position.distance_to(p)
		if d < bd:
			bd = d
			best = o
	return best


func _enemy_lair(m: Dictionary) -> Dictionary:
	if m["faction"] == "":
		return {}
	for lr: Dictionary in lairs:
		if lr["faction"] != m["faction"] and not lr["dead"]:
			return lr
	return {}


func _fz(m: Dictionary, k: String) -> float:
	if m.has("lair") and float(m["lair"].get("frenzy_until", 0.0)) > t:
		return float(L["bosses"][k])
	return 1.0


func _make_mob(kind: String, pos: Vector2, tier: int, room_id: int, bb: Array) -> Dictionary:
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	var d: Dictionary = anim["vermin"][kind]
	var tc: Dictionary = T[str(tier)]
	var c: int = int(d["cell"][0])
	var h := Node2D.new()
	h.position = pos
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load(String(d["actions"]["walk"]["atlas"]))
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, c, c)
	s.offset = -Vector2(d["pivot"][0], d["pivot"][1])
	s.scale = Vector2.ONE * float(tc["scale"])
	var tint: Array = tc["elite_tint"]
	s.modulate = Color(tint[0], tint[1], tint[2])
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	eng.add_caster(h, s, 14 * float(tc["scale"]))
	var vs: Dictionary = P["vermin"][kind]
	var m := {"holder": h, "sprite": s, "cell": c, "frames": int(d["actions"]["walk"]["frames"]), "bb": bb,
		"room": room_id, "home": room_id, "tier": tier, "kind": kind,
		"hp": float(vs["hp"]) * float(tc["hp_mult"]), "max_hp": float(vs["hp"]) * float(tc["hp_mult"]),
		"dmg": float(vs["damage"]) * float(tc["dmg_mult"]), "chase": float(vs["speed"]) * (1.0 + 0.08 * float(tier)),
		"aggro": float(vs["aggro"]), "reach": float(vs["reach"]), "cool": float(vs["cooldown"]), "cd": 0.0,
		"food": int(vs["food"]) + tier - 1, "flash": 0.0, "dead": false, "base_mod": s.modulate,
		"target": pos, "speed": 20.0, "ft": rnd.randf() * 2.0, "wait": 0.0, "state": "march", "faction": "", "think": 0.0}
	mobs.append(m)
	return m


func _kill_mob(m: Dictionary) -> void:
	if m["dead"]:
		return
	if m.get("is_lair", false):
		_lair_dies(m)
		return
	stats["kills"] += 1
	if m.has("lair"):
		m["lair"]["alive"] = int(m["lair"]["alive"]) - 1
	var n0 := meals.size()
	_kill(m)   # meal for the ants + room bookkeeping (garrisons) + win check
	if meals.size() > n0:
		meals[-1]["kind"] = "roach" if String(m["kind"]).contains("roach") else "rat"


# ------------------------------------------------------------------ lairs (Rat King east, Roach Queen west)
func _make_lairs() -> void:
	var rooms: Array = M["rooms"].filter(func(r): return not r.get("hub", false))
	for key: String in ["rat_king", "roach_queen"]:
		var d: Dictionary = L["lairs"][key]
		var room: Dictionary = rooms[0]
		for r: Dictionary in rooms:
			var x := float(r["center"][0])
			if (d["side"] == "east" and x > float(room["center"][0])) or (d["side"] == "west" and x < float(room["center"][0])):
				room = r
		var pos := Vector2(room["center"][0], room["center"][1])
		if not walkable_at(pos):
			for sp: Dictionary in room.get("spawns", []):
				pos = Vector2(sp["pos"][0], sp["pos"][1])
				break
		var h := Node2D.new()
		h.position = pos
		ys.add_child(h)
		var s := Sprite2D.new()
		s.centered = false
		s.region_enabled = true
		if key == "rat_king":
			s.texture = load("res://art/lairs_v1/rat_king_native.png")
			s.region_rect = Rect2(0, 0, 64, 55)
			s.offset = -Vector2(32, 50)
			s.scale = Vector2.ONE * 1.6
		else:   # stand-in until the Roach Queen sheet exists: the roach at 2.2x, royal tint
			s.texture = load("res://art/roach_8d_v1/norm/roach_8d_walk.png")
			s.region_rect = Rect2(0, 6 * 64, 64, 64)
			s.offset = -Vector2(32, 39)
			s.scale = Vector2.ONE * 2.2
			s.modulate = Color(1.15, 0.8, 1.3)
		s.light_mask = LightEngine.RAISED_MASK
		h.add_child(s)
		eng.add_caster(h, s, 30)
		var lr := {"holder": h, "sprite": s, "key": key, "label": d["label"], "faction": d["faction"], "is_lair": true,
			"hp": float(d["hp"]), "max_hp": float(d["hp"]), "dead": false, "flash": 0.0, "room": int(room["id"]),
			"tier": int(room["tier"]), "alive": 0, "base_mod": s.modulate}
		lairs.append(lr)
		room_alive[int(room["id"])] = int(room_alive.get(int(room["id"]), 0)) + 1


func _brood_tier() -> int:
	var LA: Dictionary = L["lairs"]
	return clampi(int(LA["brood_tier_start"]) + int(t / 60.0 / float(LA["brood_tier_every_min"])), 1, 5)


func _tick_lairs(dt: float) -> void:
	for lr: Dictionary in lairs:
		if lr["dead"]:
			continue
		lr["flash"] = maxf(0.0, float(lr["flash"]) - dt)
		var s: Sprite2D = lr["sprite"]
		s.modulate = (lr["base_mod"] as Color).lerp(Color(2.5, 2.5, 2.5), lr["flash"] / 0.12) if lr["flash"] > 0.0 else lr["base_mod"]
		if lr["key"] == "rat_king":
			s.region_rect = Rect2((int(t * 5.0) % 8) * 64, 0, 64, 55)
		else:
			s.region_rect = Rect2((int(t * 8.0) % 8) * 64, 6 * 64, 64, 64)
		var B: Dictionary = L["bosses"]
		lr["mana"] = minf(float(B["mana_max"]), float(lr.get("mana", 0.0)) + float(B["mana_regen"]) * dt)
		lr["hp"] = minf(float(lr["max_hp"]), float(lr["hp"]) + float(B["hp_regen"]) * dt)
		lr["queue"] = lr.get("queue", [])
		lr["gap"] = float(lr.get("gap", 0.0)) - dt
		if not (lr["queue"] as Array).is_empty() and lr["gap"] <= 0.0 and int(lr["alive"]) < int(L["waves"]["max_alive_per_side"]):
			lr["gap"] = float(L["waves"]["spawn_gap"])
			_brood(lr, String((lr["queue"] as Array).pop_front()))
	var W: Dictionary = L["waves"]
	if t >= lane_next:
		lane_next = t + float(W["lane_every"])
		var n := mini(int(W["lane_size_max"]), int(W["lane_size"]) + int(float(W["lane_growth_per_min"]) * t / 60.0))
		for lr: Dictionary in lairs:
			_queue(lr, n)
	if t >= push_next:
		push_next = t + float(W["push_every"])
		for lr: Dictionary in lairs:
			_queue(lr, int(W["push_size"]))
		_say("Both lairs push! A big wave is clashing through the middle")
	_boss_ai(dt)
	_neutral(dt)


func _queue(lr: Dictionary, n: int) -> void:
	if lr["dead"]:
		return
	var kinds: Array = L["lairs"][lr["key"]]["kinds"]
	lr["queue"] = lr.get("queue", [])
	for i in n:
		(lr["queue"] as Array).append(kinds[rnd.randi() % kinds.size()])


func _brood(lr: Dictionary, kind: String) -> void:
	var p: Vector2 = (lr["holder"] as Node2D).position
	var off := Vector2(rnd.randf_range(-20, 20), rnd.randf_range(6, 20))
	var m := _make_mob(kind, p + off if walkable_at(p + off) else p, _brood_tier(), -1, [])
	m["faction"] = lr["faction"]
	m["lair"] = lr
	lr["alive"] = int(lr["alive"]) + 1
	stats["broods"] += 1


func side_score(lr: Dictionary) -> float:
	if lr["dead"]:
		return -999.0
	return float(lr["alive"]) + float(L["bosses"]["lair_hp_score"]) * float(lr["hp"]) / float(lr["max_hp"])


## Each boss looks at the war: behind -> spend mana on reinforcements; ahead -> spend mana on Frenzy for its broods.
func _boss_ai(dt: float) -> void:
	var B: Dictionary = L["bosses"]
	for lr: Dictionary in lairs:
		if lr["dead"]:
			continue
		lr["think"] = float(lr.get("think", 0.0)) - dt
		if lr["think"] > 0.0:
			continue
		lr["think"] = float(B["check_every"])
		var other: Dictionary = {}
		for o: Dictionary in lairs:
			if o != lr:
				other = o
		if other.is_empty():
			continue
		var lead := side_score(lr) - side_score(other)
		if other["dead"]:
			lead = 0.0
		if lead <= -float(B["lead_threshold"]) and float(lr["mana"]) >= float(B["summon_cost"]):
			lr["mana"] = float(lr["mana"]) - float(B["summon_cost"])
			_queue(lr, int(B["summon_size"]))
			stats["summons"] = int(stats.get("summons", 0)) + 1
			_say("The %s is losing the war and summons reinforcements!" % lr["label"])
			_kill_fx((lr["holder"] as Node2D).position)
		elif lead >= float(B["lead_threshold"]) and float(lr["mana"]) >= float(B["frenzy_cost"]):
			lr["mana"] = float(lr["mana"]) - float(B["frenzy_cost"])
			lr["frenzy_until"] = t + float(B["frenzy_seconds"])
			stats["frenzies"] = int(stats.get("frenzies", 0)) + 1
			_say("The %s is winning and casts Frenzy on its brood!" % lr["label"])


## Neutral mobs: unconquered rooms slowly refill their garrison (one mob per tick, up to the starting size).
func _neutral(dt: float) -> void:
	neutral_t += dt
	if neutral_t < float(L["neutral"]["respawn_every"]) * float(J.get("spawn", 1.0)):
		return
	neutral_t = 0.0
	var cands: Array = []
	for room: Dictionary in M["rooms"]:
		var rid := int(room["id"])
		if room.get("hub", false) or conquered.has(rid) or int(room_alive.get(rid, 0)) <= 0:
			continue
		var cap := int(start_garrison.get(rid, 0))
		for lr: Dictionary in lairs:
			if int(lr["room"]) == rid:
				cap -= 1
		var live := int(room_alive.get(rid, 0))
		if live < int(start_garrison.get(rid, 0)) and cap > 0 and room.get("spawns", []).size() > 0:
			cands.append(room)
	if cands.is_empty():
		return
	var extra: int = 1 if rnd.randf() < float(J.get("spore", 1.0)) - 1.0 else 0
	for k in 1 + extra:
		_neutral_one(cands[rnd.randi() % cands.size()])


func _neutral_one(room: Dictionary) -> void:
	var sp: Dictionary = room["spawns"][rnd.randi() % room["spawns"].size()]
	var m := _make_mob(String(sp["kind"]), Vector2(sp["pos"][0], sp["pos"][1]), int(room["tier"]), int(room["id"]), room["bbox"])
	m["state"] = "guard"
	m["speed"] = rnd.randf_range(12, 26)
	room_alive[int(room["id"])] = int(room_alive.get(int(room["id"]), 0)) + 1
	stats["respawns"] = int(stats.get("respawns", 0)) + 1


func _lair_dies(lr: Dictionary) -> void:
	lr["dead"] = true
	stats["lairs_down"] += 1
	var p: Vector2 = (lr["holder"] as Node2D).position
	for k in 4:
		_kill_fx(p + Vector2(rnd.randf_range(-20, 20), rnd.randf_range(-10, 10)))
	eng.remove_caster(lr["holder"])
	(lr["holder"] as Node2D).queue_free()
	food += int(L["lairs"]["lair_food"])
	_say("The %s is dead! +%d food" % [lr["label"], int(L["lairs"]["lair_food"])])
	var rid: int = lr["room"]
	room_alive[rid] = int(room_alive.get(rid, 1)) - 1
	if room_alive[rid] <= 0 and not conquered.has(rid):
		for room: Dictionary in M["rooms"]:
			if int(room["id"]) == rid:
				var c: Dictionary = P["conquest"]
				var rr := minf(float(c["creep_radius_max"]), sqrt(float(room["cells"])) * float(c["creep_radius_per_cell"]) * 6.0)
				conquered[rid] = Vector4(room["center"][0], room["center"][1], rr, 0.0)
				_say("Room conquered! (tier %d)  %d / %d" % [int(room["tier"]), conquered.size(), M["rooms"].size() - 1])
	if not won and conquered.size() >= M["rooms"].size() - 1:
		_win()


# ------------------------------------------------------------------ defenders + shots
func _tick_defenders(dt: float) -> void:
	for d: Dictionary in defenders:
		var pd: Dictionary = L["plants"][d["kind"]]
		var p: Vector2 = (d["holder"] as Node2D).position
		d["cd"] = float(d["cd"]) - dt
		d["pose_t"] = maxf(0.0, float(d["pose_t"]) - dt)
		d["flash"] = maxf(0.0, float(d["flash"]) - dt)
		var spr: Sprite2D = d["sprite"]
		spr.modulate = Color(2.2, 1.2, 1.2) if d["flash"] > 0.0 else Color.WHITE
		if d["cd"] <= 0.0:
			var best: Dictionary = {}
			var bd := pstat(d, "range")
			for m: Dictionary in mobs:
				if m["dead"]:
					continue
				var dd := (m["holder"] as Node2D).position.distance_to(p)
				if dd < bd:
					bd = dd
					best = m
			for lr: Dictionary in lairs:
				if not lr["dead"] and (lr["holder"] as Node2D).position.distance_to(p) < bd:
					bd = (lr["holder"] as Node2D).position.distance_to(p)
					best = lr
			if not best.is_empty():
				d["cd"] = pstat(d, "cooldown")
				d["pose_t"] = 0.24
				var tp: Vector2 = (best["holder"] as Node2D).position + Vector2(0, -8)
				var ang := atan2(tp.y - p.y, tp.x - p.x) * 180.0 / PI
				d["row"] = posmod(int(round(-ang / 45.0)), 8)
				var dmg := pstat(d, "damage") * (2.0 if rnd.randf() < pstat(d, "crit") else 1.0)
				shots.append({"pos": p + Vector2(0, -12), "tgt": best, "speed": float(pd["shot_speed"]), "dmg": dmg, "kind": d["kind"]})
			else:
				d["cd"] = 0.2
		if d["kind"] == "needle":
			var col := 0
			if d["pose_t"] > 0.12:
				col = 2
			elif d["pose_t"] > 0.0:
				col = 3
			spr.region_rect = Rect2(col * 40, int(d["row"]) * 36, 40, 36)
		else:
			spr.flip_h = int(d["row"]) >= 3 and int(d["row"]) <= 5


func _tick_shots(dt: float) -> void:
	var keep: Array = []
	for s: Dictionary in shots:
		var tg: Dictionary = s["tgt"]
		if tg["dead"]:
			continue
		var tp: Vector2 = (tg["holder"] as Node2D).position + Vector2(0, -8)
		var to: Vector2 = tp - (s["pos"] as Vector2)
		var stepl := float(s["speed"]) * dt
		if to.length() <= stepl + 2.0:
			tg["hp"] = float(tg["hp"]) - float(s["dmg"])
			tg["flash"] = 0.12
			_blood_hit(tp)
			if tg["hp"] <= 0.0:
				_kill_mob(tg)
			continue
		s["pos"] = (s["pos"] as Vector2) + to.normalized() * stepl
		s["dir"] = to.normalized()
		keep.append(s)
	shots = keep


func _tick_plants(dt: float) -> void:
	for d: Dictionary in defenders:
		d["hp"] = minf(float(d["max_hp"]), float(d["hp"]) + pstat(d, "regen") * dt)
	for s: Dictionary in sprouts:
		s["hp"] = minf(float(s["max_hp"]), float(s["hp"]) + pstat(s, "regen") * dt)
		var sap := pstat(s, "sap")
		if sap > 0.0:
			s["sap_t"] = float(s["sap_t"]) + dt
			if s["sap_t"] >= float(L["pinwheel"]["sap_every"]):
				s["sap_t"] = 0.0
				food += int(sap)
		s["flash"] = maxf(0.0, float(s.get("flash", 0.0)) - dt)
		(s["sprite"] as Sprite2D).modulate = Color(2.2, 1.2, 1.2) if s["flash"] > 0.0 else Color.WHITE
	for n: Dictionary in nurseries:
		n["flash"] = maxf(0.0, float(n.get("flash", 0.0)) - dt)
		if n.has("sprite"):
			(n["sprite"] as Sprite2D).modulate = Color(2.2, 1.2, 1.2) if n["flash"] > 0.0 else Color.WHITE


# ------------------------------------------------------------------ frame
func _process(dt: float) -> void:
	t += dt
	frames += 1
	_camera(dt)
	_tick_feeders(dt)
	var creep: Array = [Vector4(heart.x, heart.y, heart_r(), 0.0)]
	albi_unit["hp"] = hp
	for s: Dictionary in sprouts:
		s["t"] += dt
		var k: float = clampf(s["t"] / s["grow"], 0.0, 1.0)
		var fi: int = int(s["t"] * 10.0) % 16
		(s["sprite"] as Sprite2D).region_rect = Rect2((fi % 8) * 80, (fi / 8) * 56, 80, 56)
		var sp: Vector2 = (s["holder"] as Node2D).position
		creep.append(Vector4(sp.x, sp.y, s["max_r"] * (1.0 - pow(1.0 - k, 2.0)), 0.0))
	for d: Dictionary in defenders:
		if d.has("creep_r"):
			var dp: Vector2 = (d["holder"] as Node2D).position
			creep.append(Vector4(dp.x, dp.y, d["creep_r"], 0.0))
	for n: Dictionary in nurseries:
		if n.has("creep_r"):
			creep.append(Vector4(n["pos"].x, n["pos"].y, n["creep_r"], 0.0))
	for cv: Vector4 in conquered.values():
		creep.append(cv)
	creep = creep.slice(0, 128)
	ground_mat.set_shader_parameter("creep_count", creep.size())
	ground_mat.set_shader_parameter("creep", creep)
	ground_mat.set_shader_parameter("show_tiers", tiers_on)
	if not over:
		if OS.get_environment("LIVE_BOT") == "1":
			_bot(dt)
		_tick_mobs(dt)
		_tick_lairs(dt)
		_tick_defenders(dt)
		_tick_shots(dt)
		_tick_ants(dt)
		_albi_bite(dt)
	_tick_plants(dt)
	_tick_life(dt)
	_tick_fx(dt)
	_albi_life(dt)
	_update_hud()
	var fi2 := int(t * 10.0) % 6
	for f: Sprite2D in flames:
		f.texture = (f.get_meta("frames") as Array)[fi2]
	_water_lights()
	ov.queue_redraw()
	if OS.get_environment("LIVE_LOG") == "1" and frames % 600 == 0:
		print("LIVE t=%.0f hp=%.0f food=%d rooms=%d/%d sprouts=%d defs=%d mobs=%d stats=%s" % [t, hp, food, conquered.size(),
			M["rooms"].size() - 1, sprouts.size(), defenders.size(), mobs.filter(func(m): return not m["dead"]).size(), str(stats)])
	_capture()


func _albi_bite(dt: float) -> void:
	bite_cd = maxf(0.0, bite_cd - dt)
	if bite_cd > 0.0 or hp <= 0.0:
		return
	var best: Dictionary = {}
	var bd := float(P["albi"]["bite_reach"]) + 14.0
	for m: Dictionary in mobs:
		if m["dead"]:
			continue
		var d := ((m["holder"] as Node2D).position - heart).length()
		if d < bd:
			bd = d
			best = m
	if best.is_empty():
		return
	bite_cd = float(P["albi"]["bite_cooldown"])
	var crit: bool = rnd.randf() < float(J.get("crit", 0.0))
	best["hp"] -= float(L["albi"]["bite_damage"]) * (float(J.get("crit_x", 1.5)) if crit else 1.0)
	best["flash"] = 0.12
	_blood_hit((best["holder"] as Node2D).position + Vector2(0, -8))
	albi.flip_h = false   # Albi never turns or shifts: his art is anchored off-centre, a flip would jump him sideways
	bite_f = 0.0   # the defensive bite body clip (24 frames at 60 fps)
	if best["hp"] <= 0.0:
		_kill_mob(best)


var _cam_ms := 0


func _camera(_dt: float) -> void:
	var now := Time.get_ticks_msec()   # real time: panning works while paused or sped up
	var dt := clampf((now - _cam_ms) / 1000.0, 0.0, 0.1) if _cam_ms > 0 else 0.016
	_cam_ms = now
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	cam_target += v.limit_length(1.0) * float(L["camera"]["pan_speed"]) / cam.zoom.x * dt
	cam_target = cam_target.clamp(Vector2.ZERO, world_size())
	cam.position = cam.position.lerp(cam_target, minf(1.0, dt * 14.0))


func _world_at(screen: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if over or won:
			if e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER:
				get_tree().reload_current_scene()
			return
		match e.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				var nt: String = TOOLS[e.keycode - KEY_1]
				tool = "" if tool == nt else nt
				if tool != "":
					var d: Dictionary = L["plants"][tool]
					_say("%s (%d food): click on creep" % [d["label"], int(d["cost"])])
			KEY_ESCAPE:
				tool = ""
			KEY_SPACE:
				cam_target = heart + Vector2(0, -12)
			KEY_T:
				tiers_on = 1.0 - tiers_on
			KEY_N:
				set_time(not is_night)
			KEY_G:
				gates_open = not gates_open
				for gs: Array in gate_sprites:
					var orient: String = gs[1]
					(gs[0] as Sprite2D).texture = load(K3 + ("gate_%s_%s.png" % [orient, "half" if gates_open else "closed"]))
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam.zoom = Vector2.ONE * clampf(cam.zoom.x * 1.12, float(L["camera"]["zoom_min"]), float(L["camera"]["zoom_max"]))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam.zoom = Vector2.ONE * clampf(cam.zoom.x / 1.12, float(L["camera"]["zoom_min"]), float(L["camera"]["zoom_max"]))
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			tool = ""
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				press_down = true
				dragging = false
				press_at = mb.position
			else:
				press_down = false
				if not dragging and not over and not won:
					_click(_world_at(mb.position))
				dragging = false
	elif e is InputEventMouseMotion and press_down:
		var mm := e as InputEventMouseMotion
		if dragging or mm.position.distance_to(press_at) > 8.0:
			dragging = true
			cam_target -= mm.relative / cam.zoom.x
			cam.position = cam_target


func _click(p: Vector2) -> void:
	if tool == "":
		_say("Pick a plant first: 1 Sprout  2 Needle  3 Thorn  4 Seed  5 Ant Nursery")
		return
	var why := place(tool, p)
	if why != "":
		_say(why)


func _game_over() -> void:
	over = true
	albi.modulate = Color(0.5, 0.5, 0.5, 0.6)
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.15, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color(1.0, 0.7, 0.6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 10)
	l.text = "ALBI WAS EATEN\nThe sewer takes it all back.\n\nRooms %d   Kills %d   Time %d:%02d\n\nEnter: new run" % [conquered.size(), int(stats["kills"]), int(t) / 60, int(t) % 60]
	layer.add_child(l)


func _update_hud() -> void:
	var tl := "none"
	if tool != "":
		tl = "%s (%d)" % [L["plants"][tool]["label"], int(L["plants"][tool]["cost"])]
	var lair_txt := ""
	for lr: Dictionary in lairs:
		lair_txt += "   %s %s" % [lr["label"], "dead" if lr["dead"] else "%d%% hp %d mana %d brood" % [int(100.0 * float(lr["hp"]) / float(lr["max_hp"])), int(lr.get("mana", 0.0)), int(lr["alive"])]]
	hud.text = "Albi %d   Food %d   Rooms %d/%d   Plants %d   Ants %d%s   Planting: %s\n1 Sprout 4  2 Needle 8  3 Thorn 14  4 Seed 18  5 Nursery 10  -  click creep  -  drag / WASD pan  -  wheel zoom  -  Space: Albi" % [
		int(hp), food, conquered.size(), M["rooms"].size() - 1, sprouts.size() + defenders.size() + nurseries.size(), ants.size(), lair_txt, tl]


# ------------------------------------------------------------------ overlay (world space, above lighting)
func _draw_ov() -> void:
	var sc := 1.0 / cam.zoom.x
	for s: Dictionary in shots:
		var p: Vector2 = s["pos"]
		var dv: Vector2 = s.get("dir", Vector2.RIGHT)
		var col := Color(0.85, 1.0, 0.55) if s["kind"] != "seed" else Color(1.0, 0.85, 0.4)
		ov.draw_line(p - dv * 5.0, p + dv * 2.0, col, 1.5)
	for m: Dictionary in mobs:
		if not m["dead"] and float(m["hp"]) < float(m["max_hp"]):
			_bar((m["holder"] as Node2D).position + Vector2(0, -30), float(m["hp"]) / float(m["max_hp"]), Color(0.9, 0.25, 0.2))
	for lr: Dictionary in lairs:
		if not lr["dead"]:
			_bar((lr["holder"] as Node2D).position + Vector2(0, -92), float(lr["hp"]) / float(lr["max_hp"]), Color(0.75, 0.2, 0.9), 40.0)
	for d: Dictionary in defenders:
		if float(d["hp"]) < float(d["max_hp"]):
			_bar((d["holder"] as Node2D).position + Vector2(0, -34), float(d["hp"]) / float(d["max_hp"]), Color(0.4, 0.95, 0.4))
	for s2: Dictionary in sprouts:
		if float(s2.get("hp", 1.0)) < float(s2.get("max_hp", 1.0)):
			_bar((s2["holder"] as Node2D).position + Vector2(0, -26), float(s2["hp"]) / float(s2["max_hp"]), Color(0.4, 0.95, 0.4))
	if hp < float(P["albi"]["hp"]):
		_bar(heart + Vector2(0, -70), hp / float(P["albi"]["hp"]), Color(1.0, 0.8, 0.3), 30.0)
	if tool != "" and not over:
		var mp := get_global_mouse_position()
		var ok := why_not(tool, mp) == ""
		var c := Color(0.5, 1.0, 0.5, 0.8) if ok else Color(1.0, 0.4, 0.4, 0.8)
		ov.draw_arc(mp, 9.0, 0, TAU, 24, c, 1.2 * sc * 2.0)
		var pd: Dictionary = L["plants"][tool]
		if pd.has("range"):
			ov.draw_arc(mp, float(pd["range"]), 0, TAU, 64, Color(c, 0.35), sc * 2.0)
		elif tool == "sprout":
			ov.draw_arc(mp, float(pd["radius"]), 0, TAU, 64, Color(1.0, 0.85, 0.4, 0.35), sc * 2.0)


func _bar(p: Vector2, k: float, col: Color, w: float = 18.0) -> void:
	ov.draw_rect(Rect2(p.x - w / 2.0 - 0.5, p.y - 0.5, w + 1.0, 3.0), Color(0, 0, 0, 0.7))
	ov.draw_rect(Rect2(p.x - w / 2.0, p.y, w * clampf(k, 0.0, 1.0), 2.0), col)


# ------------------------------------------------------------------ LIVE_BOT=1: scripted player for headless checks
## Every 2.5 s: grow the creep toward the nearest room that still has vermin, and guard the frontier with shooters.
func _bot(dt: float) -> void:
	bot_t -= dt
	if bot_t > 0.0:
		return
	bot_t = 2.5
	var goal := Vector2.INF
	var gd := INF
	for room: Dictionary in M["rooms"]:
		var rid := int(room["id"])
		if room.get("hub", false) or conquered.has(rid) or int(room_alive.get(rid, 0)) <= 0:
			continue
		var c := Vector2(room["center"][0], room["center"][1])
		if c.distance_to(heart) < gd:
			gd = c.distance_to(heart)
			goal = c
	if goal == Vector2.INF:
		return
	var srcs: Array = [heart]
	for s: Dictionary in sprouts:
		srcs.append((s["holder"] as Node2D).position)
	for cv: Vector4 in conquered.values():
		srcs.append(Vector2(cv.x, cv.y))
	var best := Vector2.INF
	var bd := INF
	for src: Vector2 in srcs:
		for k in 16:
			var q: Vector2 = src + Vector2.from_angle(TAU * k / 16.0) * 66.0
			if not walkable_at(q) or not _on_creep(q) or q.distance_to(heart) < 30.0:
				continue
			var crowded := false
			for pp: Vector2 in _plant_positions():
				if pp.distance_to(q) < 24.0:
					crowded = true
			if crowded:
				continue
			var fv := _flow_v(_cell_of(q))
			var d := q.distance_to(goal) + 0.0 * fv
			if d < bd:
				bd = d
				best = q
	if best == Vector2.INF:
		return
	_bot_n += 1
	var kind := "sprout"
	if _bot_n % 3 == 0:
		kind = ["needle", "thorn", "seed"][(_bot_n / 3) % 3]
	if _bot_n == 2:
		kind = "nursery"
	var why := ""
	if kind == "sprout":
		why = place("sprout", best)
	else:   # evolve the grown Sprout nearest the frontier goal
		var pick: Dictionary = {}
		var pd2 := INF
		for sp: Dictionary in sprouts:
			var dd: float = (sp["holder"] as Node2D).position.distance_to(goal)
			if float(sp["t"]) > float(sp["grow"]) and dd < pd2:
				pd2 = dd
				pick = sp
		why = evolve(pick, kind) if not pick.is_empty() else "no grown sprout"
		if why != "":
			why = place("sprout", best)
	if why != "" and OS.get_environment("LIVE_LOG") == "1":
		print("bot: ", kind, " ", why, " at ", best)


# ------------------------------------------------------------------ 77.103 Albi's bite + the three rootvine feeders
const RV := "res://art/rootvine_v1/"
const SOCKETS := ["left", "right", "front"]
var RVM: Dictionary = {}
var feed_tex: Dictionary = {}
var feeders: Dictionary = {}      # side -> {meal, state: idle|reach|drag|staged, len, stem: Line2D}
var eat: Dictionary = {}          # {side, kind, f (frame, 60 fps), phase: feed|chew|gulp|settle, paid}
var bite_f := -1.0
var digest_left := 0.0
var lay: Dictionary = {}          # rear / prey / front / mouth sprites under Albi


func _feed_setup() -> void:
	RVM = JSON.parse_string(FileAccess.get_file_as_string(RV + "manifest.json"))
	for sp in ["rat", "roach"]:
		for sd: String in SOCKETS:
			for layer in ["rear", "prey", "front"]:
				feed_tex["%s_%s_%s" % [sp, sd, layer]] = load(RV + "%s/%s/%s.png" % [sp, sd, layer])
		feed_tex[sp + "_body"] = load(RV + "shared/%s_body.png" % sp)
		feed_tex[sp + "_mouth"] = load(RV + "shared/%s_mouth.png" % sp)
	for k in ["normal_chew", "quick_chew", "gulp", "settle"]:
		feed_tex[k] = load(RV + "shared/%s.png" % k)
	feed_tex["bite"] = load("res://art/albi_defensive_bite_v1/body_bite_atlas.png")
	feed_tex["idle"] = albi.texture
	for n in ["rear", "prey", "front", "mouth"]:
		var s2 := Sprite2D.new()
		s2.centered = false
		s2.region_enabled = true
		s2.light_mask = LightEngine.RAISED_MASK
		s2.visible = false
		albi_holder.add_child(s2)
		lay[n] = s2
	for sd2: String in SOCKETS:
		var ln := Line2D.new()
		ln.width = 3.0
		ln.default_color = Color("5f7d2c")
		ln.joint_mode = Line2D.LINE_JOINT_ROUND
		ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ln.end_cap_mode = Line2D.LINE_CAP_ROUND
		ln.light_mask = LightEngine.RAISED_MASK
		ln.z_index = 1
		ys.add_child(ln)
		feeders[sd2] = {"meal": {}, "state": "idle", "len": 0.0, "stem": ln, "queue": []}


## Native close-up point (junction coords) -> world, through Albi's sprite (the body cell's origin = shared_origin).
func _nat(v: Array) -> Vector2:
	var so: Array = RVM["shared_origin_native"]
	return albi_holder.position + albi.offset + Vector2(float(v[0]) - float(so[0]), float(v[1]) - float(so[1]))


func _cell(f: int, cell: Vector2) -> Rect2:
	return Rect2((f % 8) * cell.x, (f / 8) * cell.y, cell.x, cell.y)


func _tick_feeders(dt: float) -> void:
	if feeders.is_empty():
		_feed_setup()
	var FD: Dictionary = L["feeders"]
	# 1. free vines reach for the nearest unclaimed body in range
	digest_left = maxf(0.0, digest_left - dt)
	var active := int(J.get("vines", 1))
	for si in SOCKETS.size():
		var sd: String = SOCKETS[si]
		var fv: Dictionary = feeders[sd]
		var sock := _nat(RVM["socket_native"][sd])
		if si >= active and fv["state"] == "idle":
			(fv["stem"] as Line2D).visible = false
			continue
		var stem: Line2D = fv["stem"]
		match String(fv["state"]):
			"idle":
				stem.visible = false
				var best: Dictionary = {}
				var bd := float(J.get("vine_reach", FD["vine_reach"]))
				for m: Dictionary in meals:
					if m["claimed"] or not (m["holder"] as Node2D).visible:
						continue
					var dd := (m["holder"] as Node2D).position.distance_to(sock)
					if dd < bd:
						bd = dd
						best = m
				if not best.is_empty():
					best["claimed"] = true
					fv["meal"] = best
					fv["state"] = "reach"
					fv["len"] = 0.0
			"reach":
				var mp: Vector2 = (fv["meal"]["holder"] as Node2D).position
				var full := sock.distance_to(mp)
				fv["len"] = minf(full, float(fv["len"]) + float(FD["reach_speed"]) * dt)
				_stem(stem, sock, sock.lerp(mp, float(fv["len"]) / maxf(1.0, full)))
				if float(fv["len"]) >= full - 0.5:
					fv["state"] = "drag"
			"drag":
				var mh: Node2D = fv["meal"]["holder"]
				var grip := _nat(RVM["staged_grip_native"][sd])
				var to := grip - mh.position
				var stepl := float(J.get("drag", FD["drag_speed"])) * dt
				if to.length() <= stepl:
					mh.position = grip
					mh.visible = false
					fv["state"] = "staged"
					stem.visible = false
				else:
					mh.position += to.normalized() * stepl
					_stem(stem, sock, mh.position)
			"staged":
				stem.visible = false
				if eat.is_empty() and digest_left <= 0.0:
					eat = {"side": sd, "kind": String(fv["meal"].get("kind", "rat")), "f": 0.0, "phase": "feed", "paid": false}
	# 2. Albi eats one staged body at a time; waiting ones hold the staged pose (route frames 0-28 are identical)
	for sd2: String in SOCKETS:
		var fv2: Dictionary = feeders[sd2]
		if fv2["state"] == "staged" and (eat.is_empty() or eat["side"] != sd2):
			pass
	_draw_albi_layers(dt)


func _stem(ln: Line2D, a: Vector2, b: Vector2) -> void:
	ln.visible = true
	var mid := a.lerp(b, 0.5) + Vector2(0, 6 + a.distance_to(b) * 0.08)   # a slack curve
	var pts := PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		pts.append(a.lerp(mid, u).lerp(mid.lerp(b, u), u))
	ln.points = pts


func _draw_albi_layers(dt: float) -> void:
	var fps := 60.0
	var ph: Dictionary = RVM["phase_frames"]
	var cellb := Vector2(RVM["shared_cell"][0], RVM["shared_cell"][1])
	var cellr := Vector2(RVM["route_cell"][0], RVM["route_cell"][1])
	var ro: Array = RVM["route_origin_native"]
	var so: Array = RVM["shared_origin_native"]
	var route_off: Vector2 = albi.offset + Vector2(float(ro[0]) - float(so[0]), float(ro[1]) - float(so[1]))
	# route layers: the side being eaten plays its clip; other staged sides hold frame 0
	var shown_side := ""
	var rf := 0
	if not eat.is_empty() and eat["phase"] == "feed":
		shown_side = eat["side"]
		rf = mini(int(eat["f"]), int(ph["feed"]) - 1)
	else:
		for sd: String in SOCKETS:
			if feeders[sd]["state"] == "staged":
				shown_side = sd
				rf = 0
				break
	var kind := "rat"
	if shown_side != "":
		kind = String(feeders[shown_side]["meal"].get("kind", "rat"))
	if OS.get_environment("FEED_LOG") == "1" and frames % 10 == 0:
		print("feed t=%.2f side=%s eat=%s states=%s" % [t, shown_side, str(eat.get("phase", "")) + str(int(eat.get("f", 0))), str(SOCKETS.map(func(x): return feeders[x]["state"]))])
	for n in ["rear", "prey", "front"]:
		var s: Sprite2D = lay[n]
		s.visible = shown_side != ""
		if s.visible:
			s.texture = feed_tex["%s_%s_%s" % [kind, shown_side, n]]
			s.region_rect = _cell(rf, cellr)
			s.offset = route_off
			if n == "prey" and not eat.is_empty() and eat["phase"] == "feed" and int(eat["f"]) >= int(ph["prey_clear"]):
				s.visible = true   # the clip itself clears the prey after frame 55
	# body track: bite > eating > idle
	var mouth: Sprite2D = lay["mouth"]
	mouth.visible = false
	if bite_f >= 0.0:
		bite_f += dt * fps
		if bite_f >= 24.0:
			bite_f = -1.0
	if not eat.is_empty():
		eat["f"] = float(eat["f"]) + dt * fps
		var f := int(eat["f"])
		match String(eat["phase"]):
			"feed":
				albi.flip_h = false
				albi.texture = feed_tex[String(eat["kind"]) + "_body"]
				albi.region_rect = _cell(mini(f, 95), cellb)
				mouth.visible = true
				mouth.texture = feed_tex[String(eat["kind"]) + "_mouth"]
				mouth.region_rect = _cell(mini(f, 95), cellb)
				mouth.offset = albi.offset
				if f >= int(ph["prey_clear"]) and not eat["paid"]:
					eat["paid"] = true
					var fv: Dictionary = feeders[eat["side"]]
					var meal: Dictionary = fv["meal"]
					if meals.has(meal):
						food += int(round(float(meal["food"]) * float(J.get("yield", 1.0))))
						meals.erase(meal)
					stats["vine_meals"] = int(stats.get("vine_meals", 0)) + 1
					_blood_hit(_nat(RVM["mouth_native"]))
				if f >= int(ph["feed"]):
					var fv3: Dictionary = feeders[eat["side"]]
					fv3["state"] = "idle"
					fv3["meal"] = {}
					eat["phase"] = "chew"
					eat["f"] = 0.0
			"chew":
				var ck: String = "quick_chew" if J.get("quick_chew", false) else String(L["feeders"]["chew"])
				var n_ch: int = int(ph[ck])
				albi.texture = feed_tex[ck]
				albi.region_rect = _cell(mini(f, n_ch - 1), cellb)
				if f >= n_ch:
					eat["phase"] = "gulp"
					eat["f"] = 0.0
			"gulp", "settle":
				var poses: int = int(ph["gulp_poses" if eat["phase"] == "gulp" else "settle_poses"])
				var tk: int = int(ph["ticks_per_gulp_or_settle_pose"])
				albi.texture = feed_tex[String(eat["phase"])]
				albi.region_rect = _cell(mini(f / tk, poses - 1), cellb)
				if f >= poses * tk:
					if eat["phase"] == "gulp":
						eat["phase"] = "settle"
						eat["f"] = 0.0
					else:
						eat = {}
						digest_left = float(J.get("digest", 0.0))
		return
	if bite_f >= 0.0:
		albi.texture = feed_tex["bite"]
		albi.region_rect = _cell(int(bite_f), cellb)
		return
	albi.texture = feed_tex["idle"]
	var af: int = int(t / albi_anim["dur"] * albi_anim["frames"]) % int(albi_anim["frames"])
	var ac: int = int(albi_anim["first"]) + af
	albi.region_rect = Rect2(Vector2(ac % int(albi_anim["cols"]), ac / int(albi_anim["cols"])) * albi_anim["cell"], albi_anim["cell"])
