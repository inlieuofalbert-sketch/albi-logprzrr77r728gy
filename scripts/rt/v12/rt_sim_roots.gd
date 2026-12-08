class_name RtSimRoots
extends RtSimB1F
## 77.93 surface roots, moss attachments, the Ant Bloom and fog of war (Will's surface-roots package).
## Gameplay owns the graph; the package's RootNetwork (GameRootNetwork here) owns routes, growth and drawing.
##  - Root roads: only Albi, Mage Healer Plants (Mender Bloom) and Root Nodes. Each grown eligible unit links to the
##    nearest connected eligible unit within range (a tree from Albi). Stable seed per link from the two unit ids.
##    Roads have hp; gnawing enemies sever them; a severed road stays broken until reconnect_road().
##  - Moss: every other unit resolves the live Root Node serving it (nearest node with the unit inside its AoE and a
##    valid route); node loss drops its moss and units reassign to another node if one serves them.
##  - Ant Bloom: ants x(1 + bonus) on grown, exposed road stretches while the bloom is grown and alive.
##  - Fog: 0 undiscovered / 1 explored / 2 visible on a 120 x 68 sample grid, from the units' vision radii.
## Rules: data/rt_roots_v12.json.

const ROOTS_DATA: String = "res://data/rt_roots_v12.json"
var RD: Dictionary = {}
var rn: GameRootNetwork
var roads: Dictionary = {}        # link id -> {a, b, seed, hp, state live|severed, gnaw_t}
var moss: Dictionary = {}         # plant id -> {node, id}
var root_log: Array = []
var fog_on: bool = false
var fog_size := Vector2i(120, 68)
var fog: PackedByteArray = PackedByteArray()
var fog_dirty: bool = true
var floor_seed: int = 1


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	RD = JSON.parse_string(FileAccess.get_file_as_string(ROOTS_DATA))
	floor_seed = seed * 131 + 17
	var N: Dictionary = RD["root_node"]
	cfg["plants"]["root_node"] = {"label": N["label"], "hp": N["hp"], "grow_time": N["grow_time"], "kind": "support", "slot": false, "range": 0, "damage": 0, "cooldown": 99}
	var A: Dictionary = RD["ant_bloom"]
	GD["heartblooms"]["kinds"]["bloom_ant"] = {"label": A["label"], "specialty": "Ant", "matches": [], "cost": A["cost"], "hp": A["hp"], "grow_time": A["grow_time"],
			"mods": {"ant_road_bonus": A["road_bonus"]}, "text": "Ants move %d%% faster on grown, exposed root roads" % int(round(float(A["road_bonus"]) * 100.0))}
	cfg["plants"]["bloom_ant"] = {"label": A["label"], "hp": A["hp"], "grow_time": A["grow_time"], "kind": "support", "slot": false, "range": 0, "damage": 0, "cooldown": 99}
	fog.resize(fog_size.x * fog_size.y)
	_setup_network()


func _setup_network() -> void:
	rn = GameRootNetwork.new()
	var gs: int = int(RD["grid_px"])
	var region := Rect2i(0, 0, 480 / gs, 270 / gs)
	var poly: PackedVector2Array = boundary(fl())
	var solids: Array[Vector2i] = []
	for y in region.size.y:
		for x in region.size.x:
			var cpos := Vector2((x + 0.5) * gs, (y + 0.5) * gs)
			if poly.size() >= 3 and not Geometry2D.is_point_in_polygon(cpos, poly):
				solids.append(Vector2i(x, y))
	rn.configure(region, Vector2i(gs, gs), solids, floor_seed, true)


# ---------------- roles ----------------

static func role_of_species(sp: String) -> StringName:
	match sp:
		"mender":
			return &"mage_healer"
		"root_node":
			return &"root_node"
	return &"plant"


func anchor_n(c: Dictionary) -> Vector2:
	return native_of(c["pos"]).round()


func plant_special(sp: String, p: Vector2) -> String:
	if sp == "root_node":
		var f: Dictionary = fl()
		var cost: int = int(RD["root_node"]["cost"])
		if food < cost:
			return "Needs %d Morsels." % cost
		var why0: String = why_not_spot(f, p)
		if why0 != "":
			return why0
		var before: float = food
		f["bulb_slots"] = int(f["bulb_slots"]) + 1
		var why: String = plant("sprout", p, "garden")
		f["bulb_slots"] = int(f["bulb_slots"]) - 1
		if why != "":
			food = before
			return why
		var c: Dictionary = f["plants"][-1]
		_become(f, c, "root_node")
		stats["evolutions"] = int(stats["evolutions"]) - 1
		c["grow"] = 0.0
		c["grow_time"] = float(RD["root_node"]["grow_time"])
		food = before - cost
		root_log.append({"t": t, "what": "node_planted", "id": int(c["id"])})
		return ""
	return super.plant_special(sp, p)


func special_cost(sp: String) -> int:
	if sp == "root_node":
		return int(RD["root_node"]["cost"])
	return super.special_cost(sp)


func why_not_special(sp: String, p: Vector2) -> String:
	if sp == "root_node":
		if food < int(RD["root_node"]["cost"]):
			return "Needs %d Morsels." % int(RD["root_node"]["cost"])
		return why_not_spot(fl(), p)
	return super.why_not_special(sp, p)


func charged(c: Dictionary) -> bool:
	if String(c["species"]) == "root_node":
		return false
	return super.charged(c)


## Root Nodes spread territory (creep).
func creep_discs(f: Dictionary) -> Array:
	var out: Array = super.creep_discs(f)
	for c: Dictionary in f["plants"]:
		if String(c["species"]) == "root_node" and float(c["grow"]) > 0.05:
			out.append([c["pos"], float(RD["root_node"]["creep_radius"]) * float(c["grow"])])
	return out


# ---------------- the gameplay graph -> roads and moss ----------------

static func link_id(a: int, b: int) -> StringName:
	return StringName("road_%d_%d" % [mini(a, b), maxi(a, b)])


static func link_seed(a: int, b: int) -> int:
	return absi(hash([mini(a, b), maxi(a, b), "road"]))


func _eligible_units(f: Dictionary) -> Array:
	var out: Array = [{"id": 0, "pos": Vector2(240, 166), "role": &"albi"}]
	for c: Dictionary in f["plants"]:
		var r: StringName = role_of_species(String(c["species"]))
		if r != &"plant" and float(c["grow"]) >= 1.0:
			out.append({"id": int(c["id"]), "pos": anchor_n(c), "role": r})
	return out


## Wanted roads: Prim's tree from Albi over eligible units within range.
func wanted_roads(f: Dictionary) -> Array:
	var units: Array = _eligible_units(f)
	var connected: Array = [units[0]]
	var left: Array = units.slice(1)
	var edges: Array = []
	var rng: float = float(RD["roads"]["range_native"])
	while not left.is_empty():
		var best: Array = []
		var bd: float = INF
		for u: Dictionary in left:
			for v: Dictionary in connected:
				var d: float = (u["pos"] as Vector2).distance_to(v["pos"])
				if d <= rng and d < bd:
					bd = d
					best = [u, v]
		if best.is_empty():
			break
		edges.append(best)
		connected.append(best[0])
		left.erase(best[0])
	return edges


func _sync_roads(f: Dictionary) -> void:
	var want: Dictionary = {}
	for e: Array in wanted_roads(f):
		var a: Dictionary = e[0]
		var b: Dictionary = e[1]
		var id: StringName = link_id(int(a["id"]), int(b["id"]))
		want[id] = true
		if not roads.has(id):
			var sd: int = link_seed(int(a["id"]), int(b["id"]))
			if rn.add_link(id, b["pos"], a["pos"], sd, true, b["role"], a["role"]):
				roads[id] = {"a": int(b["id"]), "b": int(a["id"]), "seed": sd, "hp": float(RD["roads"]["hp"]), "state": "live", "gnaw_t": 0.0}
				root_log.append({"t": t, "what": "road", "id": String(id), "roles": [String(b["role"]), String(a["role"])]})
				events.append({"fx": "road_start", "id": String(id)})
	for id2: StringName in roads.keys():
		if not want.has(id2):
			rn.remove_link(id2)
			roads.erase(id2)
			root_log.append({"t": t, "what": "road_removed", "id": String(id2)})


## Try to give a primary road to any two units (the role rule): "" or why not.
func try_road(a: Dictionary, b: Dictionary) -> String:
	var ra: StringName = role_of_species(String(a.get("species", ""))) if a.has("species") else &"albi"
	var rb: StringName = role_of_species(String(b.get("species", ""))) if b.has("species") else &"albi"
	if not rn.is_link_role(ra) or not rn.is_link_role(rb):
		return "Only Albi, Mage Healer Plants and Root Nodes join root roads."
	return ""


func serving_node(f: Dictionary, c: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	var p: Vector2 = anchor_n(c)
	for n: Dictionary in f["plants"]:
		if String(n["species"]) != "root_node" or float(n["grow"]) < 1.0:
			continue
		var d: float = anchor_n(n).distance_to(p)
		if d <= float(RD["root_node"]["aoe_native"]) and d < bd:
			bd = d
			best = n
	return best


func _sync_moss(f: Dictionary) -> void:
	var alive: Dictionary = {}
	for c: Dictionary in f["plants"]:
		alive[int(c["id"])] = c
	# drop moss whose unit or node is gone (node loss drops all its attachments)
	for pid: int in moss.keys():
		var m: Dictionary = moss[pid]
		if not alive.has(pid) or not alive.has(int(m["node"])):
			rn.remove_moss_connector(m["id"])
			if alive.has(pid) and not alive.has(int(m["node"])):
				root_log.append({"t": t, "what": "moss_lost", "plant": pid, "node": int(m["node"])})
			moss.erase(pid)
	for c2: Dictionary in f["plants"]:
		var sp: String = c2["species"]
		if role_of_species(sp) != &"plant" or moss.has(int(c2["id"])) or is_flower(sp) or sp == "albi_clone":
			continue
		var n2: Dictionary = serving_node(f, c2)
		if n2.is_empty():
			c2["attach"] = "none"
			continue
		var mid := StringName("moss_%d" % int(c2["id"]))
		if rn.add_moss_connector(mid, StringName("node_%d" % int(n2["id"])), anchor_n(n2), anchor_n(c2), float(RD["root_node"]["aoe_native"]), &"plant", absi(hash([int(c2["id"]), "moss"])), true):
			moss[int(c2["id"])] = {"node": int(n2["id"]), "id": mid}
			c2["attach"] = "node_%d" % int(n2["id"])
			root_log.append({"t": t, "what": "moss", "plant": int(c2["id"]), "node": int(n2["id"])})
		else:
			c2["attach"] = "blocked"


func _plant_dies(f: Dictionary, c: Dictionary) -> void:
	var was_node: bool = String(c["species"]) == "root_node"
	super._plant_dies(f, c)
	if was_node:
		rn.remove_node_connectors(StringName("node_%d" % int(c["id"])))
		events.append({"fx": "node_lost", "id": int(c["id"]), "pos": c["pos"]})
		root_log.append({"t": t, "what": "node_lost", "id": int(c["id"])})


## Roads take gnaw damage from enemies standing on an exposed stretch; at 0 hp they are severed.
func _roads_tick(f: Dictionary, dt: float) -> void:
	var R: Dictionary = RD["roads"]
	for id: StringName in roads:
		var r: Dictionary = roads[id]
		if String(r["state"]) != "live":
			continue
		r["gnaw_t"] = maxf(0.0, float(r["gnaw_t"]) - dt)
		var on: bool = false
		for e: Dictionary in f["enemies"]:
			if rn.on_exposed(id, native_of(e["pos"]), float(R["gnaw_radius_native"])):
				on = true
				break
		if on and float(r["gnaw_t"]) <= 0.0:
			r["gnaw_t"] = float(R["gnaw_cooldown"])
			damage_road(id, float(R["gnaw_damage"]), "gnaw")


func damage_road(id: StringName, dmg: float, why: String = "") -> void:
	if not roads.has(id):
		return
	var r: Dictionary = roads[id]
	if String(r["state"]) != "live":
		return
	r["hp"] = maxf(0.0, float(r["hp"]) - dmg)
	events.append({"fx": "road_hit", "id": String(id), "hp": r["hp"]})
	if float(r["hp"]) <= 0.0:
		r["state"] = "severed"
		rn.set_severed(id, true)
		root_log.append({"t": t, "what": "road_severed", "id": String(id), "why": why})
		events.append({"fx": "road_severed", "id": String(id)})


func repair_road(id: StringName, hp: float) -> float:
	## Restores hp to a live (not severed) road; returns the hp restored.
	if not roads.has(id) or String(roads[id]["state"]) != "live":
		return 0.0
	var r: Dictionary = roads[id]
	var got: float = minf(float(RD["roads"]["hp"]) - float(r["hp"]), hp)
	r["hp"] = float(r["hp"]) + got
	return got


func reconnect_road(id: StringName) -> String:
	if not roads.has(id):
		return "No such road."
	var r: Dictionary = roads[id]
	if String(r["state"]) != "severed":
		return "That road isn't severed."
	var cost: int = int(RD["roads"]["reconnect_cost"])
	if food < cost:
		return "Needs %d Morsels." % cost
	_spend(cost)
	r["state"] = "live"
	r["hp"] = float(RD["roads"]["hp"])
	rn.set_severed(id, false)
	root_log.append({"t": t, "what": "road_reconnected", "id": String(id)})
	events.append({"fx": "road_reconnected", "id": String(id)})
	return ""


func road_live(id: StringName) -> bool:
	return roads.has(id) and String(roads[id]["state"]) == "live"


# ---------------- Ant Bloom: road speed ----------------

func ant_bonus() -> float:
	var b: Dictionary = live_bloom(fl(), "bloom_ant")
	return float(RD["ant_bloom"]["road_bonus"]) if not b.is_empty() else 0.0


func ant_speed_mult(at_native: Vector2) -> float:
	return rn.ant_road_multiplier(at_native, ant_bonus())


func _ant_move(f: Dictionary, a: Dictionary, goal_native: Vector2, step_len: float, backward: bool = false) -> bool:
	var m: float = ant_speed_mult(native_of(a["pos"]))
	a["road_mult"] = m
	return super._ant_move(f, a, goal_native, step_len * m, backward)


# ---------------- fog of war ----------------

func _vision_sources(f: Dictionary) -> Array:
	var V: Dictionary = RD["fog"]
	var out: Array = [[Vector2(240, 166), float(V["albi"])]]
	for c: Dictionary in f["plants"]:
		var sp: String = c["species"]
		var r: float = float(V["plant"])
		if sp == "root_node":
			r = float(V["root_node"]) * maxf(0.3, float(c["grow"]))
		elif sp == "albi_clone":
			r = float(V["clone"])
		elif is_bloom(sp) or is_flower(sp):
			r = float(V["bloom"])
		out.append([anchor_n(c), r])
	for a: Dictionary in ants:
		out.append([native_of(a["pos"]), float(V["ant"])])
	return out


func _fog_tick(f: Dictionary) -> void:
	if not fog_on:
		return
	var sp: int = int(RD["fog"]["sample_px"])
	var src: Array = _vision_sources(f)
	var changed: bool = false
	for i in fog.size():
		if fog[i] == 2:
			fog[i] = 1
	for s: Array in src:
		var p: Vector2 = s[0]
		var r: float = s[1]
		var x0: int = maxi(0, int((p.x - r) / sp))
		var x1: int = mini(fog_size.x - 1, int((p.x + r) / sp))
		var y0: int = maxi(0, int((p.y - r * 0.766) / sp))
		var y1: int = mini(fog_size.y - 1, int((p.y + r * 0.766) / sp))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var q := Vector2((x + 0.5) * sp, (y + 0.5) * sp)
				var d := Vector2(q.x - p.x, (q.y - p.y) / 0.766)
				if d.length() <= r:
					var i2: int = y * fog_size.x + x
					if fog[i2] != 2:
						changed = changed or fog[i2] == 0
						fog[i2] = 2
	fog_dirty = true


func fog_at(n: Vector2) -> int:
	if not fog_on:
		return 2
	var sp: int = int(RD["fog"]["sample_px"])
	var x: int = clampi(int(n.x / sp), 0, fog_size.x - 1)
	var y: int = clampi(int(n.y / sp), 0, fog_size.y - 1)
	return fog[y * fog_size.x + x]


func fog_counts() -> Array:
	var c: Array = [0, 0, 0]
	for v in fog:
		c[v] += 1
	return c


# ---------------- step ----------------

func step(dt: float) -> void:
	super.step(dt)
	var f: Dictionary = fl()
	if phase == "play":
		_sync_roads(f)
		_sync_moss(f)
		_roads_tick(f, dt)
	rn.tick(dt)
	_fog_tick(f)


# ---------------- save / reload ----------------

func save_roots() -> Dictionary:
	var out: Dictionary = {"floor_seed": floor_seed, "roads": {}}
	for id: StringName in roads:
		out["roads"][String(id)] = (roads[id] as Dictionary).duplicate()
	return out


## Rebuild the visual routes from saved seeds (the same spines grow again).
func load_roots(st: Dictionary) -> void:
	floor_seed = int(st["floor_seed"])
	_setup_network()
	roads.clear()
	var f: Dictionary = fl()
	for id: String in st["roads"]:
		var r: Dictionary = st["roads"][id]
		var a: Dictionary = plant_by_id(f, int(r["a"]))
		var b: Dictionary = plant_by_id(f, int(r["b"]))
		var pa: Vector2 = Vector2(240, 166) if int(r["a"]) == 0 else anchor_n(a)
		var pb: Vector2 = Vector2(240, 166) if int(r["b"]) == 0 else anchor_n(b)
		var ra: StringName = &"albi" if int(r["a"]) == 0 else role_of_species(String(a.get("species", "")))
		var rb: StringName = &"albi" if int(r["b"]) == 0 else role_of_species(String(b.get("species", "")))
		if rn.add_link(StringName(id), pa, pb, int(r["seed"]), true, ra, rb):
			roads[StringName(id)] = r.duplicate()
			if String(r["state"]) == "severed":
				rn.set_severed(StringName(id), true)
	moss.clear()
