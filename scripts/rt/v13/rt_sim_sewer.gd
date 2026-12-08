class_name RtSimSewer
extends RtSimLantern
## 77.106 The B1F test game's full simulation on the big B1 sewer map. Sim coordinates stay the B1F arena's (Albi at
## native 240,166); the sewer map sits under them at a fixed offset (scenes/rt/v12/sewer_b1f.gd). This class only
## changes the geometry: no arena edges, plants only on walkable sewer floor.

var walk_n: Callable            # native Vector2 -> bool (walkable sewer floor), set by the host scene


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	var w: Dictionary = cfg["world"]
	w["margin"] = -1.0e9
	w["w"] = 1.0e9
	w["h"] = 1.0e9
	w["wall_y"] = -1.0e9
	_post_init()


func why_not_spot(f: Dictionary, p: Vector2, ignore_id: int = -1) -> String:
	if walk_n.is_valid() and not bool(walk_n.call(native_of(p))):
		return "That's wall or water."
	return super.why_not_spot(f, p, ignore_id)


# ======================= 77.107 (Will): a Sprout can evolve into anything; Albi starts with three rootvines =======================
const TOWERS := ["root_node", "bloom_needle", "bloom_thorn", "bloom_seed", "bloom_bark", "bloom_ant"]


func _post_init() -> void:
	_sight_setup()
	_pierce_setup()
	_threat_setup()


func branch_unlocked(_br: String) -> bool:
	return true   # nothing needs discovering first: a grown Sprout can take any branch


func _evolve_options_115(c: Dictionary) -> Array:
	var out: Array = super.evolve_options(c)
	if c.is_empty() or String(c.get("species", "")) != "sprout" or float(c["grow"]) < 1.0:
		return out
	# every second form straight from the Sprout (pays its branch + the form)
	for base: String in ["tank", "needle"]:
		for form: String in form_options_for(base):
			var total: float = float(cfg["branches"][base]["cost"]) + float(cfg["forms"]["cost"])
			var why: String = why_not_branch(c, base)
			if why == "" and sun + mana < total - 0.0001:
				why = "Needs %.0f energy (%.1f banked)." % [total, sun + mana]
			out.append({"id": form, "label": String(pc_of(form).get("label", form)), "cost": "%d ENERGY" % int(total),
					"sub": String(cfg["forms"]["sub"].get(form, "")), "why": why, "kind": "sprout_form", "base": base})
	# towers and Heartblooms grown on the Sprout's own spot
	for sp: String in TOWERS:
		if not cfg["plants"].has(sp):
			continue
		out.append({"id": sp, "label": String(pc_of(sp).get("label", sp)), "cost": "%d MORSELS" % special_cost(sp),
				"sub": "ROOT TOWER" if sp == "root_node" else "HEARTBLOOM", "why": _why_tower(c, sp), "kind": "tower"})
	return out


func _why_tower(c: Dictionary, sp: String) -> String:
	if not (c.get("graft", {}) as Dictionary).is_empty():
		return "Finish the graft first."
	if food < special_cost(sp):
		return "Needs %d Morsels." % special_cost(sp)
	if sp.begins_with("bloom_") and GD["heartblooms"]["kinds"].has(sp):
		var n: int = fl()["plants"].filter(func(p: Dictionary) -> bool: return String(p["species"]) == sp).size()
		if n >= int(GD["heartblooms"]["max_active"]):
			return "Only %d %s at a time." % [int(GD["heartblooms"]["max_active"]), String(GD["heartblooms"]["kinds"][sp]["label"])]
	return ""


func _evolve_option_115(id: int, opt: Dictionary) -> String:
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	match String(opt.get("kind", "")):
		"sprout_form":
			if c.is_empty():
				return "No such plant."
			var why0: String = String(opt.get("why", ""))
			for o: Dictionary in evolve_options(c):
				if String(o["id"]) == String(opt["id"]):
					why0 = String(o["why"])
			if why0 != "":
				return why0
			var r: String = evolve_branch(id, String(opt["base"]))
			if r != "":
				return r
			c["grow"] = 1.0
			return evolve_form(id, String(opt["id"]))
		"tower":
			if c.is_empty():
				return "No such plant."
			var sp: String = String(opt["id"])
			var why: String = _why_tower(c, sp)
			if why != "":
				return why
			_command(f)
			food -= special_cost(sp)
			_become(f, c, sp)
			c["grow"] = 0.0
			c["grow_time"] = float(cfg["plants"][sp]["grow_time"])
			if sp == "root_node":
				root_log.append({"t": t, "what": "node_planted", "id": int(c["id"])})
			return ""
	return super.evolve_option(id, opt)


# ======================= fog of war over the whole map (77.108) =======================
## Same three states as the B1F package (0 undiscovered, 1 explored, 2 visible), but the grid covers the sewer map
## (native origin = the map's top-left) and only the cells that were visible last tick are dimmed back to explored,
## so a big map costs no more per tick than the arena did.
var fog_origin := Vector2.ZERO
var fog_px := 8
var _vis := PackedInt32Array()


func set_fog_map(origin_native: Vector2, size_native: Vector2, sample_px: int = 8) -> void:
	fog_origin = origin_native
	fog_px = sample_px
	fog_size = Vector2i(int(ceil(size_native.x / sample_px)), int(ceil(size_native.y / sample_px)))
	fog = PackedByteArray()
	fog.resize(fog_size.x * fog_size.y)
	fog.fill(0)
	_vis = PackedInt32Array()
	fog_dirty = true


func _fog_tick(f: Dictionary) -> void:
	if not fog_on:
		return
	var sp: int = fog_px
	for i in _vis:
		fog[i] = 1
	var nv := PackedInt32Array()
	for s: Array in _vision_sources(f):
		var p: Vector2 = (s[0] as Vector2) - fog_origin
		var r: float = s[1]
		var x0: int = maxi(0, int((p.x - r) / sp))
		var x1: int = mini(fog_size.x - 1, int((p.x + r) / sp))
		var y0: int = maxi(0, int((p.y - r * 0.766) / sp))
		var y1: int = mini(fog_size.y - 1, int((p.y + r * 0.766) / sp))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var dx: float = (x + 0.5) * sp - p.x
				var dy: float = ((y + 0.5) * sp - p.y) / 0.766
				if dx * dx + dy * dy <= r * r:
					var i2: int = y * fog_size.x + x
					if fog[i2] != 2:
						fog[i2] = 2
						nv.append(i2)
	_vis = nv
	_fog_light(f)
	fog_dirty = true


func fog_at(n: Vector2) -> int:
	if not fog_on:
		return 2
	var q := n - fog_origin
	var x: int = clampi(int(q.x / fog_px), 0, fog_size.x - 1)
	var y: int = clampi(int(q.y / fog_px), 0, fog_size.y - 1)
	return fog[y * fog_size.x + x]


# ======================= 77.110 big-map root network + Albi's own graft =======================
var map_origin := Vector2.ZERO   # native of the map's top-left
var map_size := Vector2.ZERO
var home_n := Vector2(240, 166)  # Albi's original spot, in the current native frame
var sun_spots: Array = []        # native centres of the daylight grate pools (current frame)
var sun_radius := Vector2(38, 30)
var albi_moves: int = 0


## Called by the host once the sewer map is known: the root network routes over the whole map's floor.
func configure_map(origin_n: Vector2, size_n: Vector2, solid_cell: Callable, suns: Array) -> void:
	map_origin = origin_n
	map_size = size_n
	sun_spots = suns
	var gs: int = int(RD["grid_px"])
	var reg := Rect2i(Vector2i(int(floor(origin_n.x / gs)), int(floor(origin_n.y / gs))), Vector2i(int(ceil(size_n.x / gs)), int(ceil(size_n.y / gs))))
	rn.configure(reg, Vector2i(gs, gs), [] as Array[Vector2i], floor_seed, true)
	rn.solid_fn = solid_cell
	roads.clear()
	moss.clear()


func in_sun(n: Vector2) -> bool:
	for c: Vector2 in sun_spots:
		var d := n - c
		if pow(d.x / sun_radius.x, 2.0) + pow(d.y / sun_radius.y, 2.0) <= 1.0:
			return true
	return false


## Albi grafts himself only into sunlight (a daylight grate pool) or back to his original spot. "" = ok.
func why_not_move_albi(to_n: Vector2) -> String:
	if phase != "play":
		return "Albi is gone."
	var home := to_n.distance_to(home_n) < 14.0
	if not home and not on_surface_root(to_n):
		return "Albi can only graft onto an above-ground root joined to his network (or back to his first spot)."
	if walk_n.is_valid() and not bool(walk_n.call(to_n)):
		return "That's wall or water."
	if not home and to_n.distance_to(Vector2(240, 166)) < 8.0:
		return "Albi is already there."
	var cost: int = albi_move_price()
	if food < cost:
		return "Moving Albi costs %d Morsels." % cost
	return ""


## Move Albi: the sim's frame follows him (he stays at native 240,166), so every position shifts by -d.
func move_albi(to_n: Vector2) -> Vector2:
	var why := why_not_move_albi(to_n)
	if why != "":
		say(why)
		return Vector2.ZERO
	var gs: float = float(RD["grid_px"])
	var d: Vector2 = ((to_n - Vector2(240, 166)) / gs).round() * gs
	if d == Vector2.ZERO:
		return Vector2.ZERO
	_command(fl())
	_spend(albi_move_price())
	var g := Vector2(d.x * 4.0, d.y * 4.0 / 0.766)   # native -> ground delta
	for f: Dictionary in floors:
		for c: Dictionary in f["plants"]:
			c["pos"] = (c["pos"] as Vector2) - g
			var gr: Dictionary = c.get("graft", {})
			if gr.has("to"):
				gr["to"] = (gr["to"] as Vector2) - g
		for e: Dictionary in f["enemies"]:
			e["pos"] = (e["pos"] as Vector2) - g
			for k in ["path_to", "wto"]:
				if e.has(k) and e[k] is Vector2:
					e[k] = (e[k] as Vector2) - g
		for b: Dictionary in f["bodies"]:
			b["pos"] = (b["pos"] as Vector2) - g
		for sh: Dictionary in f["shots"]:
			for k2 in ["from", "to"]:
				if sh.get(k2) is Vector2:
					sh[k2] = (sh[k2] as Vector2) - g
	for a: Dictionary in ants:
		a["pos"] = (a["pos"] as Vector2) - g
	for lr: Dictionary in lairs:
		lr["pos"] = (lr["pos"] as Vector2) - g
	rn.shift_frame(d)
	map_origin -= d
	fog_origin -= d
	home_n -= d
	for i in sun_spots.size():
		sun_spots[i] = (sun_spots[i] as Vector2) - d
	albi_moves += 1
	events.append({"fx": "albi_moved", "d": d})
	say("Albi grafts himself to a new spot.")
	return d


# ======================= 77.111 (Will): ants feed the rootvines; Albi digests fast =======================
## Albi's rootvines do the early feeding. Later, ants only bring prey INTO rootvine range: a porter carrying a body
## sets it down as soon as a vine can reach it, and the vine drags it to Albi. Digesting no longer blocks the next
## meal for long: the wait after a swallow is DIGEST_SCALE x the digestion track's value (Quick Chew still only
## shortens chewing).
const DIGEST_SCALE := 0.15


func step(dt: float) -> void:
	super.step(dt)
	if phase != "play":
		return
	_light_regen(dt)
	_big_form_tick(dt)
	_sun_tick(fl(), dt)
	_lightbugs_hunt(fl())
	if lairs_on:
		_vents_tick(fl(), dt)
	_separate(fl())
	_pierce_tick(fl(), dt)
	var cap: float = float(cfg["feed"]["digest_time"]) * DIGEST_SCALE
	if digest_left > cap:
		digest_left = cap
	var f: Dictionary = fl()
	for a: Dictionary in ants:
		if String(a.get("state", "")) != "carry" or int(a.get("body", -1)) < 0:
			continue
		var b: Dictionary = _body_by_id(f, int(a["body"]))
		if b.is_empty() or not _vine_reaches(f, b):
			continue
		b["claimed"] = false
		a["body"] = -1
		a["sock"] = ""
		a["gripped"] = false
		_ant_state(a, "home")
		ant_log.append({"t": t, "what": "handoff_to_vine", "ant": a["id"], "body": int(b["id"]), "native": native_of(b["pos"])})
		events.append({"fx": "ant_drop", "pos": b["pos"], "floor": f["id"], "id": int(b["id"])})


# ======================= 77.112 Albi's Sight (much bigger, rankable) =======================
var SW: Dictionary = {}


func _sight_setup() -> void:
	SW = JSON.parse_string(FileAccess.get_file_as_string("res://data/rt_sewer_v13.json"))

	var A: Dictionary = SW["albi_sight"]
	var vals: Array = []
	var costs: Array = []
	for i in int(A["max"]) + 1:
		vals.append(float(A["base"]) + float(A["per_rank"]) * i)
		if i < int(A["max"]):
			costs.append(int(ceil(float(A["cost_base"]) * pow(float(A["cost_growth"]), i))))
	upg["albi_sight"] = {"values": vals, "costs": costs, "max": int(A["max"]), "live": true, "fmt": "Sight %d px"}
	var has := false
	for n: Dictionary in grid["Hunt"]:
		has = has or n["id"] == "albi_sight"
	if not has:
		grid["Hunt"].append({"id": "albi_sight", "label": "Albi's Sight",
			"description": "How far Albi sees into the sewer: clears the fog around him so his plants can target what he sees. Max rank covers most of the central hub.",
			"requires": [], "preview_cost": float(costs[0])})


func sight_radius() -> float:
	return float(sheet("albi_sight", rank("albi_sight"))) if upg.has("albi_sight") else 96.0


func _vision_sources(f: Dictionary) -> Array:
	var out: Array = super._vision_sources(f)
	if not out.is_empty():
		out[0] = [Vector2(240, 166), sight_radius()]
	return out


func _effect_text_115(id: String, at_rank: int = -1) -> String:
	if id == "albi_sight":
		var r: int = rank(id) if at_rank < 0 else at_rank
		return "Sight %d px" % int(sheet(id, r))
	return super.effect_text(id, at_rank)



# ======================= 77.114 (Will): one vine from under Albi, no backup mouth, light =======================
func albi_move_price() -> int:
	var A: Dictionary = SW["albi_move"]
	return int(ceil(float(A["cost_base"]) * pow(float(A["cost_growth"]), albi_moves)))


## Albi starts with one rootvine and it grows from under him (the front socket); more vines pick the best socket.
func best_route(f: Dictionary, b: Dictionary) -> Dictionary:
	if vine_capacity() <= 1 and force_socket == "":
		force_socket = "front"
		var r: Dictionary = super.best_route(f, b)
		force_socket = ""
		return r
	return super.best_route(f, b)


## The arena's root link and backup mouth are not part of the big map.
func cut_link(_why: String = "test") -> bool:
	return false


func _backup_tick(_f: Dictionary, _dt: float) -> void:
	pass


var map_lights: Array = []      # [native Vector2, radius] from the sewer map (lanterns, torches, fungi, grate pools)


## Every light source right now: map lights, Root Nodes / Lantern Trees, glowing (lantern) enemies.
func _light_sources_115() -> Array:
	var out: Array = map_lights.duplicate()
	var f: Dictionary = fl()
	for c: Dictionary in f["plants"]:
		if String(c["species"]) == "root_node":
			var Lc: Dictionary = light_of(c)
			if float(Lc["range"]) > 1.0:
				out.append([anchor_n(c), maxf(float(Lc["range"]), float(Lc["reveal"]))])
	var lr: float = float(SW["light"]["lantern_roach_light_native"])
	for e: Dictionary in f["enemies"]:
		if bool(e.get("lantern", false)):
			out.append([native_of(e["pos"]), lr])
	return out


func lit(n: Vector2) -> bool:
	for s: Array in light_sources():
		var d: Vector2 = n - (s[0] as Vector2)
		if Vector2(d.x, d.y / 0.766).length() <= float(s[1]):
			return true
	return false


## Explored ground that is lit counts as seen (Albi's sight reaches wherever there is light).
func _fog_light(_f: Dictionary) -> void:
	var sp: int = fog_px
	for s: Array in light_sources():
		var p: Vector2 = (s[0] as Vector2) - fog_origin
		var r: float = float(s[1])
		var x0: int = maxi(0, int((p.x - r) / sp))
		var x1: int = mini(fog_size.x - 1, int((p.x + r) / sp))
		var y0: int = maxi(0, int((p.y - r * 0.766) / sp))
		var y1: int = mini(fog_size.y - 1, int((p.y + r * 0.766) / sp))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var i2: int = y * fog_size.x + x
				if fog[i2] != 1:
					continue
				var dx: float = (x + 0.5) * sp - p.x
				var dy: float = ((y + 0.5) * sp - p.y) / 0.766
				if dx * dx + dy * dy <= r * r:
					fog[i2] = 2
					_vis.append(i2)


## Line of sight over the sewer map (walls and water block).
func map_los(a: Vector2, b: Vector2) -> bool:
	if not walk_n.is_valid():
		return true
	var steps: int = maxi(1, int(a.distance_to(b) / 6.0))
	for i in range(1, steps):
		if not bool(walk_n.call(a.lerp(b, float(i) / steps))):
			return false
	return true


## Long-range units only shoot what is seen, lit and in line of sight.
func _nearest_enemy(f: Dictionary, at: Vector2, reach: float, exclude: int = -1) -> Dictionary:
	if reach < float(SW["light"]["long_range_native"]) * 4.0:
		return super._nearest_enemy(f, at, reach, exclude)
	var keep: Array = f["enemies"]
	var a: Vector2 = native_of(at)
	f["enemies"] = keep.filter(func(e: Dictionary) -> bool:
		var n: Vector2 = native_of(e["pos"])
		return fog_at(n) == 2 and lit(n) and map_los(a, n))
	var e2: Dictionary = super._nearest_enemy(f, at, reach, exclude)
	f["enemies"] = keep
	return e2


## Light makes attacks land more often.
func live_hit_chance(f: Dictionary, e: Dictionary, who: Variant) -> float:
	var h: float = super.live_hit_chance(f, e, who)
	if lit(native_of(e["pos"])):
		h = minf(1.0, h + float(SW["light"]["accuracy_bonus"]))
	return h


## Plants in light: their own upgrades cost less.
func micro_state(c: Dictionary, id: String) -> Dictionary:
	var st: Dictionary = super.micro_state(c, id)
	if st.has("cost") and lit(anchor_n(c)):
		st["cost"] = int(ceil(float(st["cost"]) * (1.0 - float(SW["light"]["upgrade_discount"]))))
		if st.get("kind", "") == "unaffordable" and food >= float(st["cost"]):
			st["kind"] = "ok"
			st["why"] = ""
	return st


var _light_regen_t := 0.0


## Plants in light slowly regrow.
func _light_regen(dt: float) -> void:
	_light_regen_t += dt
	if _light_regen_t < 0.5:
		return
	var step_t := _light_regen_t
	_light_regen_t = 0.0
	var rg: float = float(SW["light"]["plant_regen"]) * step_t
	for c: Dictionary in fl()["plants"]:
		if c.has("hp") and c.has("max_hp") and float(c["hp"]) < float(c["max_hp"]) and lit(anchor_n(c)):
			c["hp"] = minf(float(c["max_hp"]), float(c["hp"]) + rg)



# ======================= 77.115 (Will): Albi's bigger form is a toggle with upkeep =======================
var big_form := false
var _big_debt := 0.0


func mukbang_on() -> bool:
	return big_form


func big_form_why() -> String:
	if big_form:
		return ""
	var B: Dictionary = SW["big_form"]
	if food < float(B["start_cost"]):
		return "Transforming costs %d Morsels." % int(B["start_cost"])
	return ""


## Transform into the Split Maw, or revert to plain Albi.
func start_mukbang() -> String:
	if big_form:
		big_form = false
		muk_log.append({"t": t, "what": "revert"})
		events.append({"fx": "mukbang_end"})
		say("Albi shrinks back to himself.")
		return ""
	var why := big_form_why()
	if why != "":
		return why
	_spend(int(SW["big_form"]["start_cost"]))
	big_form = true
	muk_log.append({"t": t, "what": "start"})
	events.append({"fx": "mukbang_start", "time": 0.0})
	say("Albi opens wide: Split Maw! (upkeep %.1f Morsels/s)" % float(SW["big_form"]["upkeep_per_s"]))
	return ""


func _big_form_tick(dt: float) -> void:
	if not big_form:
		return
	_big_debt += float(SW["big_form"]["upkeep_per_s"]) * dt
	if _big_debt >= 1.0:
		var n: int = int(_big_debt)
		_big_debt -= n
		if food < n:
			big_form = false
			events.append({"fx": "mukbang_end"})
			say("Out of Morsels: Albi shrinks back to himself.")
			return
		food -= n



# ======================= 77.116 (Will): the infant Sprout is the Root Node =======================
const ALBI_ANTS := -7     # home id of Albi's own ants


func is_node(c: Dictionary) -> bool:
	return bool(c.get("node", false)) or String(c.get("species", "")) == "root_node"


func plant(species: String, p: Vector2, source: String = "buy") -> String:
	var why: String = super.plant(species, p, source)
	if why == "" and species == "sprout":
		fl()["plants"][-1]["node"] = true
	return why


func node_creep(c: Dictionary) -> float:
	return float(SW["node"]["creep_radius_ground"]) * clampf(float(c["grow"]), 0.0, 1.0)


func creep_discs(f: Dictionary) -> Array:
	var out: Array = super.creep_discs(f)
	for c: Dictionary in f["plants"]:
		if is_node(c) and String(c["species"]) != "root_node" and float(c["grow"]) > 0.05:
			out.append([c["pos"], node_creep(c)])
	return out


func _eligible_units(f: Dictionary) -> Array:
	var out: Array = super._eligible_units(f)
	for c: Dictionary in f["plants"]:
		if is_node(c) and role_of_species(String(c["species"])) == &"plant" and float(c["grow"]) >= 1.0:
			out.append({"id": int(c["id"]), "pos": anchor_n(c), "role": &"root_node"})
	return out


func serving_node(f: Dictionary, c: Dictionary) -> Dictionary:
	if is_node(c):
		return {}
	var best: Dictionary = super.serving_node(f, c)
	var bd: float = INF if best.is_empty() else anchor_n(best).distance_to(anchor_n(c))
	for n: Dictionary in f["plants"]:
		if n == c or not is_node(n) or float(n["grow"]) < 1.0 or String(n["species"]) == "root_node":
			continue
		var d: float = anchor_n(n).distance_to(anchor_n(c))
		if d <= float(RD["root_node"]["aoe_native"]) and d < bd:
			bd = d
			best = n
	return best


## Sun energy powers the Lantern towers.
func is_lit(f: Dictionary, g: Vector2) -> bool:
	return in_sun(native_of(g))


func albi_in_sun() -> bool:
	return in_sun(Vector2(240, 166))


var sun_log: Array = []


func _sun_tick(f: Dictionary, dt: float) -> void:
	var S: Dictionary = SW["sun"]
	if albi_in_sun():
		sun += float(S["albi_rate"]) * dt
	for c: Dictionary in f["plants"]:
		if String(c["species"]) == "suncabbage" and float(c["grow"]) >= 1.0 and in_sun(anchor_n(c)):
			sun += float(S["cabbage_rate"]) * dt
	for c2: Dictionary in f["plants"]:
		if String(c2["species"]) != "root_node":
			continue
		var need: float = float(S["tower_drain"][clampi(int(c2.get("tier", 0)), 0, 2)]) * dt
		var was: bool = bool(c2.get("powered", true))
		if sun >= need:
			sun -= need
			c2["powered"] = true
		else:
			c2["powered"] = false
		if was != bool(c2["powered"]):
			sun_log.append({"t": t, "id": int(c2["id"]), "powered": c2["powered"]})
			say("A Lantern tower %s." % ("lights up again" if c2["powered"] else "goes dark: it needs sun energy"))


func light_of(c: Dictionary) -> Dictionary:
	var L: Dictionary = super.light_of(c)
	if String(c.get("species", "")) == "root_node" and not bool(c.get("powered", true)):
		return {"range": 0.0, "energy": 0.0, "reveal": 0.0}
	return L


func light_sources() -> Array:
	var out: Array = _light_sources_115()
	for c: Dictionary in fl()["plants"]:
		if is_node(c) and String(c["species"]) != "root_node" and float(c["grow"]) > 0.05:
			out.append([anchor_n(c), float(SW["node"]["light_native"]) * clampf(float(c["grow"]), 0.0, 1.0)])
	return out


## The Sprout (Root Node) evolves into anything: forms, the Lantern tower, Heartblooms, and the Suncabbage.
func evolve_options(c: Dictionary) -> Array:
	var out: Array = _evolve_options_115(c)
	if c.is_empty() or String(c.get("species", "")) != "sprout" or float(c["grow"]) < 1.0:
		return out
	for o: Dictionary in out:
		if String(o["id"]) == "root_node" and String(o.get("kind", "")) == "tower":
			o["label"] = "Lantern Tower"
			o["sub"] = "LIGHT · NEEDS SUN"
			o["cost"] = "%d MORSELS" % lantern_cost()
			o["why"] = "" if food >= lantern_cost() else "Needs %d Morsels." % lantern_cost()
	for o2: Dictionary in out:
		if String(o2["id"]) == "suncabbage" and String(o2["why"]).begins_with("Requires sunlight"):
			o2["why"] = "Must stand in a sunbeam (grow the Sprout in one)."
	return out


func lantern_cost() -> int:
	return special_cost("root_node") + int(LT["tiers"][1]["cost"])


func evolve_option(id: int, opt: Dictionary) -> String:
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if String(opt.get("kind", "")) == "tower" and String(opt["id"]) == "root_node":
		if c.is_empty():
			return "No such plant."
		if food < lantern_cost():
			return "Needs %d Morsels." % lantern_cost()
		_spend(lantern_cost())
		_become(f, c, "root_node")
		c["tier"] = 1
		c["node"] = true
		c["grow"] = 0.0
		c["grow_time"] = float(RD["root_node"]["grow_time"])
		var hb: float = float(LT["tiers"][1].get("hp_bonus", 0))
		c["max_hp"] = float(c["max_hp"]) + hb
		c["hp"] = float(c["hp"]) + hb
		root_log.append({"t": t, "what": "lantern_tower", "id": id})
		return ""
	if String(opt.get("kind", "")) == "sun_plant":
		if c.is_empty():
			return "No such plant."
		var cc: int = int(SW["sun"]["cabbage_cost"])
		if food < cc:
			return "Needs %d Morsels." % cc
		_spend(cc)
		_become(f, c, "suncabbage")
		c["grow"] = 0.0
		c["grow_time"] = 6.0
		return ""
	return _evolve_option_115(id, opt)


## Albi's own three ants: porters that drag prey into his vines' reach and harvest leaves off his roots.
func _start_ants() -> void:
	for k2 in int(SW["start_ants"]["workers"]):
		add_medic(plant_by_id(fl(), ALBI_ANTS), Vector2(226 - k2 * 10, 182))
	for k in int(SW["start_ants"]["porters"]):
		ants.append({"id": _id(), "home": ALBI_ANTS, "pos": native_to_ground(Vector2(240 + (k - 1) * 14, 180)), "state": "idle",
				"body": -1, "think": 0.3 * k, "face": 0, "t": 0.0, "sock": ""})


func plant_by_id(f: Dictionary, id: int) -> Dictionary:
	if id == ALBI_ANTS:
		return {"id": ALBI_ANTS, "species": "albi_nest", "pos": native_to_ground(Vector2(240, 176)), "grow": 1.0, "graft": {}, "hp": 1.0, "max_hp": 1.0}
	return super.plant_by_id(f, id)


## Idle rootvines stab (pierce) the nearest seen enemy in reach.
var pierce_t := 0.0
var pierce_log: Array = []


func pierce_damage() -> float:
	return float(sheet("vine_pierce", rank("vine_pierce"))) if upg.has("vine_pierce") else float(SW["vine_pierce"]["base"])


func _pierce_setup() -> void:
	var A: Dictionary = SW["vine_pierce"]
	var vals: Array = []
	var costs: Array = []
	for i in int(A["max"]) + 1:
		vals.append(float(A["base"]) + float(A["per_rank"]) * i)
		if i < int(A["max"]):
			costs.append(int(ceil(float(A["cost_base"]) * pow(float(A["cost_growth"]), i))))
	upg["vine_pierce"] = {"values": vals, "costs": costs, "max": int(A["max"]), "live": true, "fmt": "Pierce %.1f"}
	var has := false
	for n: Dictionary in grid["Hunt"]:
		has = has or n["id"] == "vine_pierce"
	if not has:
		grid["Hunt"].append({"id": "vine_pierce", "label": "Rootvine Pierce",
			"description": "Rootvines that are not feeding stab the nearest enemy in reach. Each rank hits harder.",
			"requires": [], "preview_cost": float(costs[0])})


func _pierce_tick(f: Dictionary, dt: float) -> void:
	pierce_t -= dt
	if pierce_t > 0.0:
		return
	var free: int = vine_capacity() - vines_busy()
	if free <= 0:
		return
	var reach: float = vine_range()   # 77.119 (Will): the same reach as his feeding roots
	var taken: Array = []
	for k in free:
		var best: Dictionary = {}
		var bd: float = reach
		for e: Dictionary in f["enemies"]:
			if taken.has(e):
				continue
			var n: Vector2 = native_of(e["pos"])
			if fog_on and fog_at(n) < 2:
				continue
			var d: float = n.distance_to(Vector2(240, 166))
			if d <= bd:
				bd = d
				best = e
		if best.is_empty():
			break
		taken.append(best)
		var dmg: float = pierce_damage()
		events.append({"fx": "vine_stab", "pos": best["pos"], "dmg": dmg})
		pierce_log.append({"t": t, "dmg": dmg, "target": best.get("id", -1)})
		_hurt(f, best, dmg, "albi")
	if not taken.is_empty():
		pierce_t = float(SW["vine_pierce"]["cooldown"])


func effect_text(id: String, at_rank: int = -1) -> String:
	if id == "albi_threat":
		return "Always-target ring %d px" % int(sheet(id, rank(id) if at_rank < 0 else at_rank))
	if id == "vine_pierce":
		var r: int = rank(id) if at_rank < 0 else at_rank
		return "Pierce %.1f / %.1fs" % [sheet(id, r), float(SW["vine_pierce"]["cooldown"])]
	return _effect_text_115(id, at_rank)



# ======================= 77.116 (Will): Albi's Threat =======================
func _threat_setup() -> void:
	var A: Dictionary = SW["albi_threat"]
	var vals: Array = []
	var costs: Array = []
	for i in int(A["max"]) + 1:
		vals.append(float(A["base"]) + float(A["per_rank"]) * i)
		if i < int(A["max"]):
			costs.append(int(ceil(float(A["cost_base"]) * pow(float(A["cost_growth"]), i))))
	upg["albi_threat"] = {"values": vals, "costs": costs, "max": int(A["max"]), "live": true, "fmt": "Threat %d px"}
	var has := false
	for n: Dictionary in grid["Hunt"]:
		has = has or n["id"] == "albi_threat"
	if not has:
		grid["Hunt"].insert(0, {"id": "albi_threat", "label": "Albi's Threat",
			"description": "Mobs inside this ring always go for Albi. Beyond it they are less and less sure. Each rank widens the ring and raises Albi's pull (aggro level).",
			"requires": [], "preview_cost": float(costs[0])})


func threat_radius() -> float:
	return float(sheet("albi_threat", rank("albi_threat"))) if upg.has("albi_threat") else 70.0


func _choose_target(f: Dictionary, e: Dictionary) -> Dictionary:
	if upg.has("albi_threat"):
		aggro_level = rank("albi_threat")
	var lb: Dictionary = _choose_target_lb(f, e)
	if not lb.is_empty():
		return lb
	var h: Dictionary = local_heart(f)
	if not h.is_empty() and native_of(e["pos"]).distance_to(Vector2(240, 166)) <= threat_radius():
		return h
	return super._choose_target(f, e)



func socket_native(sk: String) -> Vector2:
	var a: Array = SW["vine_sockets"].get(sk, [240, 172])
	return Vector2(a[0], a[1])



## 77.116 (Will): Albi grafts only onto a connected surface root (an exposed stretch of a live root road).
func on_surface_root(n: Vector2) -> bool:
	for id: StringName in roads:
		if String(roads[id]["state"]) == "live" and rn.links.has(id) and rn.on_exposed(id, n, 6.0):
			return true
	return false



# ======================= 77.117 (Will): Albi's own pinwheel; lightbugs hunt Albi =======================
const ALBI_UNIT := {"id": -100, "species": "albi", "pos": Vector2.ZERO}


func albi_unit() -> Dictionary:
	var u: Dictionary = ALBI_UNIT.duplicate()
	u["pos"] = native_to_ground(Vector2(240, 166))
	return u


func _albi_petal_icon(id: String) -> String:
	for pr: Array in SW["albi_pinwheel"]["petals"]:
		if String(pr[0]) == id:
			return String(pr[1])
	return ""


func petal_ids(c: Dictionary) -> Array:
	if String(c.get("species", "")) == "albi":
		var out: Array = []
		for pr: Array in SW["albi_pinwheel"]["petals"]:
			if upg.has(String(pr[0])):
				out.append(String(pr[0]))
		return out
	return super.petal_ids(c)


func micro_def(id: String) -> Dictionary:
	if _albi_petal_icon(id) != "":
		return {"label": String(tile(id).get("label", id)), "icon": _albi_petal_icon(id), "max": int(upg[id]["max"])}
	return super.micro_def(id)


func petal_state(c: Dictionary, id: String) -> Dictionary:
	if String(c.get("species", "")) != "albi":
		return super.petal_state(c, id)
	var b: Dictionary = buy_state(id)
	var k: String = String(b["kind"])
	var kind: String = {"ok": "ok", "owned": "max", "locked": "locked", "pending": "locked"}.get(k, "poor")
	var r: int = rank(id)
	return {"kind": kind, "rank": r, "max": int(upg[id]["max"]), "now": effect_text(id, r),
			"next": effect_text(id, mini(r + 1, int(upg[id]["max"]))), "cost": upgrade_cost(id) if kind != "max" else 0, "why": String(b["why"])}


func unit_level(c: Dictionary) -> int:
	if String(c.get("species", "")) == "albi":
		var lv: int = 1
		for id: String in petal_ids(c):
			lv += rank(id)
		return lv
	return super.unit_level(c)


func buy_albi_petal(id: String) -> String:
	return buy_upgrade(id)


## Lightbugs (lantern roaches) never wander: they come straight for Albi.
func _lightbugs_hunt(f: Dictionary) -> void:
	if not bool(SW["lightbugs"]["hunt_albi"]):
		return
	var h: Dictionary = local_heart(f)
	for e: Dictionary in f["enemies"]:
		if bool(e.get("lantern", false)) and not bool(e.get("hunting", false)):
			e["aware"] = true
			e["wander"] = false
			e.erase("wto")
			e["hunting"] = true
			if not h.is_empty():
				e["tgt"] = h
				e["retarget"] = 99.0


func _choose_target_lb(f: Dictionary, e: Dictionary) -> Dictionary:
	if bool(e.get("lantern", false)) and bool(SW["lightbugs"]["hunt_albi"]):
		var h: Dictionary = local_heart(f)
		if not h.is_empty():
			return h
	return {}



# ======================= 77.119 (Will): Rat King + Roach Queen waves on the big map =======================
func _nearest_floor(n: Vector2) -> Vector2:
	if not walk_n.is_valid() or bool(walk_n.call(n)):
		return n
	for r in range(8, 240, 8):
		for k in 16:
			var q: Vector2 = n + Vector2(cos(k * TAU / 16.0), sin(k * TAU / 16.0) * 0.766) * r
			if bool(walk_n.call(q)):
				return q
	return n


func place_lairs() -> void:
	var L: Dictionary = SW["lairs"]
	for lr: Dictionary in lairs:
		var row: Dictionary = L.get(String(lr["id"]), {})
		if row.is_empty():
			continue
		var at: Vector2 = _nearest_floor(Vector2(240, 166) + Vector2(row["offset"][0], row["offset"][1]))
		lr["pos"] = native_to_ground(at)
		lr["every"] = float(row["every"])
		lr["max_alive"] = int(row["max_alive"])
	for k: String in ["raid_every", "raid_chance", "raid_size"]:
		BD["lairs"][k] = L[k]
	raid_left = float(L["first_raid"])
	lairs_on = true



# ======================= 77.119 (Will): vents (more mobs, many directions) + no stacking =======================
var vent_left := -1.0
var vent_every := 0.0
var vent_rng := RandomNumberGenerator.new()
var vent_log: Array = []


func _vents_tick(f: Dictionary, dt: float) -> void:
	var V: Dictionary = SW["vents"]
	if vent_left < 0.0:
		vent_left = float(V["first"])
		vent_every = float(V["every"])
		vent_rng.seed = 991
	vent_left -= dt
	if vent_left > 0.0:
		return
	vent_left = vent_every
	vent_every = maxf(float(V["every_min"]), vent_every * float(V["shrink"]))
	if f["enemies"].size() >= int(V["cap_alive"]):
		return
	var offs: Array = V["offsets"]
	var o: Array = offs[vent_rng.randi() % offs.size()]
	var at: Vector2 = _nearest_floor(Vector2(240, 166) + Vector2(o[0], o[1]))
	var g: Array = V["group"]
	var n: int = vent_rng.randi_range(int(g[0]), int(g[1]))
	var kinds: Array = V["kinds"]
	for k in n:
		var e: Dictionary = spawn_at(kinds[vent_rng.randi() % kinds.size()], native_to_ground(at + Vector2(k * 9 - n * 4, (k % 2) * 7)))
		e["aware"] = true
		e["wander"] = false
		e["noticed"] = "vent"
	vent_log.append({"t": t, "at": at, "n": n})
	events.append({"fx": "vent", "pos": native_to_ground(at), "n": n})


func _separate(f: Dictionary) -> void:
	var S: Dictionary = SW["separation"]
	var en: Array = f["enemies"]
	var keep: float = 1.0 - float(S["overlap_allowed"])
	for i in en.size():
		var a: Dictionary = en[i]
		for j in range(i + 1, en.size()):
			var b: Dictionary = en[j]
			var d: Vector2 = (b["pos"] as Vector2) - (a["pos"] as Vector2)
			var want: float = (float(a["radius"]) + float(b["radius"])) * keep
			var L: float = d.length()
			if L >= want or want <= 0.0:
				continue
			var dir: Vector2 = d / L if L > 0.01 else Vector2(1, 0).rotated(float(i * 7 + j))
			var push: Vector2 = dir * (want - L) * 0.5 * float(S["push"])
			var pa: Vector2 = (a["pos"] as Vector2) - push
			var pb: Vector2 = (b["pos"] as Vector2) + push
			if not walk_n.is_valid() or bool(walk_n.call(native_of(pa))):
				a["pos"] = pa
			if not walk_n.is_valid() or bool(walk_n.call(native_of(pb))):
				b["pos"] = pb
