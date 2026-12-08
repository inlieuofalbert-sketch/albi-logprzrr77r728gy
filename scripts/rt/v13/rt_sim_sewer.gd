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


func branch_unlocked(_br: String) -> bool:
	return true   # nothing needs discovering first: a grown Sprout can take any branch


func evolve_options(c: Dictionary) -> Array:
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


func evolve_option(id: int, opt: Dictionary) -> String:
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
	if not home and not in_sun(to_n):
		return "Albi can only move into sunlight or back to his first spot."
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


func effect_text(id: String, at_rank: int = -1) -> String:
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
func light_sources() -> Array:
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
