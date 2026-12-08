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
	cfg["vines"]["by_rank"] = [3.0, 3.0, 3.0]   # three feeding rootvines from the start (the B1F junction's sockets)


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
	fog_dirty = true


func fog_at(n: Vector2) -> int:
	if not fog_on:
		return 2
	var q := n - fog_origin
	var x: int = clampi(int(q.x / fog_px), 0, fog_size.x - 1)
	var y: int = clampi(int(q.y / fog_px), 0, fog_size.y - 1)
	return fog[y * fog_size.x + x]
