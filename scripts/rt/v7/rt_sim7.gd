class_name RtSim7
extends RtSim5
## B1F eco v1 (catalog 77.46, branch b1f-eco-v1): RtSim5 (rootvine + Feed A/B v2 profiles) plus
##  - one authoritative walkable floor per floor (boundary.<floor>, native px). Every ground-mob position change
##    on a bounded floor goes through _legal_move (swept, sub-stepped, slides along edges); spawns use listed
##    spawn spots where the whole footprint fits and nobody stands, and wait when all are busy.
##  - B1F vermin spawn wandering; they commit to the normal targeting once inside Albi's attraction radius
##    (Attractor), when hurt, or near a plant. Spawn Rate scales the arrival interval.
##  - feeding vines 1 -> 3 (hard cap, one per socket). Extra vines fetch corpses and park them at their socket
##    while the mouth is busy; the mouth eats one at a time and pays only at the profile's prey-clear tick.
##  - Snatch Range (Long Vine, 6 ranks to map-wide), Drag Speed (Quick Pull, 6 ranks), Digestion Speed.
##  - sprout upkeep (dormancy until paid), Graft / Move cost track + refund, Compost (Sell needs a market).
## The two stand-in rubble walls of the rootvine prototype are gone (rootvine.nav.b1f uses the boundary).

const DATA_V7: String = "res://data/rt_balance_v7.json"
const UPG_V7: String = "res://data/rt_upgrades_v7.json"
const MICRO_V9: String = "res://data/rt_micro_upgrades_v9.json"
const GROUPS_V8: String = "res://data/rt_upgrade_groups_v8.json"

var fetches: Array = []  # extra vines: {id, kind, sock, path, reach, phase extend|grip|drag|wait, ext, drag, grip_t}
var upkeep_left: float = 0.0
var upg7: Dictionary = {}
var _busy_socks: Array = []
var _fetch_look: float = 0.0
var move_log: Array = []  # tests: {t, id, why} whenever a move was clipped by the boundary
var bounds: Dictionary = {}  # floor id -> PackedVector2Array (native)
## 77.65 vermin variants: the run's appearance seed (cfg vermin_variants.seed mixed with the run seed). Each spawn's
## look comes from hash(seed, floor, that floor's spawn count), so the gameplay RNG streams are untouched and the
## same run seed rebuilds the same wave of looks.
var variant_seed: int = 0
## 77.66 unit (micro) upgrades: catalog from MICRO_V9; each plant keeps its own ranks in c["micro"] {id: rank}.
var micro: Dictionary = {}
var legacy_form: Array = []  # the 77.57 form-wide tracks (no longer sold from the book)
var dodge_rng := RandomNumberGenerator.new()  # 77.69: one roll per eligible attack (own stream: spawns stay identical)
var miss_streaks: Dictionary = {}  # attacker key -> misses in a row (stats)


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(balance if not balance.is_empty() else _load(DATA_V7), seed, inherited)
	variant_seed = hash([int(cfg.get("vermin_variants", {}).get("seed", 0)), seed])
	micro = _load(MICRO_V9) if FileAccess.file_exists(MICRO_V9) else {"forms": {}, "upgrades": {}}
	if FileAccess.file_exists(GROUPS_V8):
		legacy_form = (JSON.parse_string(FileAccess.get_file_as_string(GROUPS_V8)) as Dictionary).get("legacy_form_wide", [])
	_merge_tracks()
	if inherited.has("ranks"):
		for id: String in inherited["ranks"]:
			if ranks.has(id):
				ranks[id] = int(inherited["ranks"][id])
	_apply_upgrades(false)
	upkeep_left = float(cfg["upkeep"]["first_due"])
	dodge_rng.seed = hash([seed, "dodge_v1"])
	for k: String in ["rolls", "dodges", "max_miss_streak"]:
		if not stats.has(k):
			stats[k] = 0
	for k: String in ["deferred_spawns", "boundary_clips", "upkeep_paid", "upkeep_missed", "composted", "compost_return", "graft_refunds", "fetches", "promoted"]:
		stats[k] = 0
	for f: Dictionary in floors:
		_snap_floor(f)


func _merge_tracks() -> void:
	upg7 = _load(UPG_V7)
	for id: String in upg7["extend"]:
		var x: Dictionary = upg7["extend"][id]
		for k: String in ["max", "costs", "values"]:
			upg[id][k] = x[k]
		var t0: Dictionary = tile(id)
		t0["label"] = x["label"]
		t0["description"] = x["description"]
	for id: String in upg7["tracks"]:
		upg[id] = (upg7["tracks"][id] as Dictionary).duplicate(true)
	for req: String in upg7.get("unlocks", {}):
		upg["_unlocks"][req] = upg7["unlocks"][req]
	for tab: String in upg7["tabs"]:
		grid[tab] = (upg7["tabs"][tab] as Array).duplicate(true)
		for n: Dictionary in grid[tab]:
			if not ranks.has(n["id"]):
				ranks[n["id"]] = 0


func tile_ids() -> Array:
	var out: Array = []
	for tab: String in grid.keys():
		for n: Dictionary in grid[tab]:
			out.append(n["id"])
	return out


func tile(id: String) -> Dictionary:
	for tab: String in grid.keys():
		for n: Dictionary in grid[tab]:
			if n["id"] == id:
				return n
	return {}


func tabs() -> Array:
	return grid.keys()


func icon_id(id: String) -> String:
	return String(upg.get(id, {}).get("icon", id))


# ======================= values from ranks =======================

func _v(id: String) -> float:
	return sheet(id, rank(id)) if upg.has(id) else 0.0


func vine_capacity() -> int:
	return mini(int(cfg["vines"]["hard_cap"]), int(_v("vine_capacity")) if upg.has("vine_capacity") else 1)


func attraction_radius(r: int = -1) -> float:
	var a: Array = cfg["vermin"]["attraction_by_rank"]
	return float(a[clampi(rank("attractor") if r < 0 else r, 0, a.size() - 1)])


func spawn_mult(r: int = -1) -> float:
	var a: Array = cfg["spawn_rate"]["interval_mult_by_rank"]
	return float(a[clampi(rank("spawn_rate") if r < 0 else r, 0, a.size() - 1)])


func digest_time(r: int = -1) -> float:
	var a: Array = cfg["digestion"]["time_by_rank"]
	return float(a[clampi(rank("digestion_speed") if r < 0 else r, 0, a.size() - 1)])


func upkeep_mult(r: int = -1) -> float:
	var a: Array = cfg["upkeep"]["efficiency_by_rank"]
	return float(a[clampi(rank("upkeep_efficiency") if r < 0 else r, 0, a.size() - 1)])


func graft_mult(r: int = -1) -> float:
	var a: Array = cfg["graft"]["cost_mult_by_rank"]
	return float(a[clampi(rank("graft_cost") if r < 0 else r, 0, a.size() - 1)])


func compost_yield(r: int = -1) -> float:
	var a: Array = cfg["compost"]["yield_by_rank"]
	return float(a[clampi(rank("compost_yield") if r < 0 else r, 0, a.size() - 1)])


func _apply_upgrades(on_buy: bool, bought: String = "") -> void:
	super._apply_upgrades(on_buy, bought)
	if cfg0.is_empty() or not cfg.has("digestion"):
		return
	cfg["feed"]["digest_time"] = digest_time()
	_apply_plant_tracks(on_buy)
	var gm: float = float(cfg.get("growth_stages", {}).get("grow_mult", 1.0))
	if gm != 1.0:
		cfg["plants"]["sprout"]["grow_time"] = float(cfg["plants"]["sprout"]["grow_time"]) * gm  # 77.70 A/B knob


## 77.57 Upgrades by plant: every track with "applies" sets cfg.plants[species][stat] from the untouched base (cfg0),
## adding or multiplying its rank value. New plants and evolutions read cfg, so they get it at once. A purchase that
## raises HP also raises max HP and HP of the living plants of that species (not on load: saves keep their own HP).
func _apply_plant_tracks(on_buy: bool) -> void:
	var vals: Dictionary = {}
	for id: String in upg.keys():
		if not (upg[id] is Dictionary) or not (upg[id] as Dictionary).has("applies"):
			continue
		var v: float = sheet(id, rank(id))
		for ap: Dictionary in upg[id]["applies"]:
			var stat: String = ap["stat"]
			for sp: String in ap["species"]:
				var key: String = sp + "|" + stat
				if not vals.has(key):
					vals[key] = float(cfg0["plants"][sp].get(stat, 0.0))
				vals[key] = float(vals[key]) * v if String(ap["op"]) == "mul" else float(vals[key]) + v
	for key: String in vals:
		var sp2: String = key.get_slice("|", 0)
		var stat2: String = key.get_slice("|", 1)
		var old: float = float(cfg["plants"][sp2].get(stat2, 0.0))
		var nv: float = float(vals[key])
		cfg["plants"][sp2][stat2] = nv
		if on_buy and stat2 == "hp" and not is_equal_approx(nv, old):
			for f: Dictionary in floors:
				for c: Dictionary in f["plants"]:
					if String(c["species"]) == sp2:
						c["max_hp"] = float(c["max_hp"]) + (nv - old)
						c["hp"] = minf(float(c["max_hp"]), float(c["hp"]) + maxf(0.0, nv - old))


## The value a plant track gives at a rank, as the catalog shows it ("base": the stat itself, "bonus": the added
## amount, "pct": the multiplier as %).
func plant_track_value(id: String, r: int) -> float:
	var u: Dictionary = upg[id]
	var v: float = sheet(id, r)
	var ap: Dictionary = u["applies"][0]
	match String(u.get("show", "base")):
		"bonus":
			return v
		"pct":
			return v * 100.0
	var base: float = float(cfg0["plants"][ap["species"][0]].get(ap["stat"], 0.0))
	return base * v if String(ap["op"]) == "mul" else base + v


func effect_text(id: String, at_rank: int = -1) -> String:
	if id == "keen_eye" or id == "steady_aim":
		var ar: int = rank(id) if at_rank < 0 else at_rank
		var v: int = int(sheet(id, ar))
		var d: float = base_dodge("roach")
		var hit: float = maxf(float(dodge_cfg().get("hit_floor", 0.5)), 1.0 - d * (1.0 - v / 100.0))
		return "%d%% · roach hit %d%%" % [v, roundi(hit * 100.0)]
	var r: int = rank(id) if at_rank < 0 else at_rank
	if upg.has(id) and (upg[id] as Dictionary).has("applies"):
		var fmt: String = upg[id]["fmt"]
		var val: float = plant_track_value(id, r)
		return fmt % (roundi(val) if fmt.contains("%d") else val)
	match id:
		"vine_capacity":
			var n: int = mini(int(cfg["vines"]["hard_cap"]), int(sheet(id, r)))
			return "%d feeding vine%s" % [n, "" if n == 1 else "s"]
		"digestion_speed":
			return "Digest %.1f s" % digest_time(r)
		"attractor":
			return "Lure radius %d px" % roundi(attraction_radius(r) / 4.0)
		"spawn_rate":
			var a: Dictionary = cfg["arrivals"][fl()["id"]] if cfg["arrivals"].has(fl()["id"]) else cfg["arrivals"]["b1f"]
			return "Arrivals every %.1f s (min %.1f)" % [float(a["interval_start"]) * spawn_mult(r), float(a["interval_min"]) * spawn_mult(r)]
		"upkeep_efficiency":
			return "Upkeep x%d%%" % roundi(upkeep_mult(r) * 100.0)
		"graft_cost":
			return "Graft/Move %d Morsels" % graft_price(r)
		"compost_yield":
			return "Compost returns %d%%" % roundi(compost_yield(r) * 100.0)
		"quick_nursery":
			# the live Sprout -> Bulb evolution time (RtSim4.bulb_time), not the legacy v3 direct-planted Bulb
			return "Bulb %.1f s" % (float(cfg["bulb_evolve"]["time"]) * sheet(id, r) / 100.0)
	return super.effect_text(id, at_rank)


func buy_state(id: String) -> Dictionary:
	if id in legacy_form:
		return {"kind": "locked", "why": "Now a unit upgrade: click the plant to buy it for that plant."}
	var st: Dictionary = super.buy_state(id)
	if id == "vine_capacity" and st["kind"] == "ok" and int(sheet(id, rank(id) + 1)) > int(cfg["vines"]["hard_cap"]):
		return {"kind": "owned", "why": "Three feeding vines is the hard cap."}
	return st


func unlocked(req: String) -> bool:
	if upg.has(req) and upg7.get("tracks", {}).has(req):
		return rank(req) > 0
	if req.begins_with("has_"):
		return has_grown(req.trim_prefix("has_"))
	return super.unlocked(req)


## 77.57: has this kind of plant ever been grown here? (remembered in `seen`, so a lost Tank keeps its upgrades open)
func has_grown(kind: String) -> bool:
	var key: String = "grown_" + kind
	if bool(seen.get(key, false)):
		return true
	var match_sp: Array = {"tank": ["tank", "tank_pads", "tank_hook", "tank_jaws"], "grower": ["suncabbage", "dewcup", "manawick"]}.get(kind, [kind])
	if kind == "tank" and bool(seen.get("tank", false)):
		seen[key] = true
		return true
	for f: Dictionary in floors:
		for c: Dictionary in f["plants"]:
			if String(c["species"]) in match_sp and float(c["grow"]) >= 1.0:
				seen[key] = true
				return true
	return false


# ======================= walkable boundary =======================

func boundary(f: Dictionary) -> PackedVector2Array:
	var id: String = f["id"]
	if bounds.has(id):
		return bounds[id]
	var pts := PackedVector2Array()
	if cfg["boundary"].has(id):
		for q: Array in cfg["boundary"][id]:
			pts.append(Vector2(q[0], q[1]))
	bounds[id] = pts
	return pts


func bounded(f: Dictionary) -> bool:
	return boundary(f).size() >= 3


## Footprint radii in native px for a ground radius.
func footprint(radius: float) -> Vector2:
	var rx: float = radius * float(cfg["boundary"]["footprint_scale"]) / 4.0
	return Vector2(rx, rx * 0.766)


func fits(f: Dictionary, g: Vector2, radius: float) -> bool:
	var poly: PackedVector2Array = boundary(f)
	if poly.size() < 3:
		return true
	var c: Vector2 = native_of(g)
	if not Geometry2D.is_point_in_polygon(c, poly):
		return false
	var fp: Vector2 = footprint(radius)
	for k in 12:
		var a: float = k * TAU / 12.0
		if not Geometry2D.is_point_in_polygon(c + Vector2(cos(a) * fp.x, sin(a) * fp.y), poly):
			return false
	return true


## Swept move: sub-steps of at most substep_px native px; each sub-step must keep the whole footprint legal,
## else it slides along one axis, else it stops. Returns the distance actually moved (ground units).
func _legal_move(f: Dictionary, e: Dictionary, delta: Vector2) -> float:
	if delta == Vector2.ZERO:
		return 0.0
	var start: Vector2 = e["pos"]
	if not bounded(f):
		e["pos"] = start + delta
		return delta.length()
	var r: float = float(e["radius"])
	var nd: Vector2 = Vector2(delta.x / 4.0, delta.y * 0.766 / 4.0)
	var n: int = maxi(1, ceili(nd.length() / float(cfg["boundary"]["substep_px"])))
	var stepv: Vector2 = delta / float(n)
	var p: Vector2 = start
	var clipped: bool = false
	for i in n:
		if fits(f, p + stepv, r):
			p += stepv
		elif fits(f, p + Vector2(stepv.x, 0), r):
			p += Vector2(stepv.x, 0)
			clipped = true
		elif fits(f, p + Vector2(0, stepv.y), r):
			p += Vector2(0, stepv.y)
			clipped = true
		else:
			clipped = true
			break
	e["pos"] = p
	if clipped:
		stats["boundary_clips"] = int(stats["boundary_clips"]) + 1
	return p.distance_to(start)


## Nearest legal point for a footprint (old saves, test drops): spiral search in native px.
func nearest_legal(f: Dictionary, g: Vector2, radius: float) -> Vector2:
	if fits(f, g, radius):
		return g
	var c: Vector2 = native_of(g)
	for ring in range(1, 160):
		for k in 24:
			var a: float = k * TAU / 24.0
			var q: Vector2 = native_to_ground(c + Vector2(cos(a), sin(a)) * ring)
			if fits(f, q, radius):
				return q
	return f["heart"]


func _snap_floor(f: Dictionary) -> void:
	if not bounded(f):
		return
	for e: Dictionary in f["enemies"]:
		if not fits(f, e["pos"], float(e["radius"])):
			e["pos"] = nearest_legal(f, e["pos"], float(e["radius"]))
	for b: Dictionary in f["bodies"]:
		if not b["claimed"] and not Geometry2D.is_point_in_polygon(native_of(b["pos"]), boundary(f)):
			b["pos"] = nearest_legal(f, b["pos"], float(cfg["prey"][b["kind"]]["radius"]))


func spawn_spots(f: Dictionary) -> Array:
	var out: Array = []
	for q: Array in cfg["boundary"].get("spawn_spots_" + String(f["id"]), []):
		out.append(native_to_ground(Vector2(q[0], q[1])))
	return out


## A free legal spot for this kind ({} -> Vector2.INF when every spot is taken).
func free_spot(f: Dictionary, kind: String, side: int) -> Vector2:
	var r: float = float(cfg["prey"][kind]["radius"])
	var clear: float = float(cfg["boundary"]["spawn_clearance"])
	var cands: Array = []
	for g: Vector2 in spawn_spots(f):
		if side == 0 and g.x > float(f["heart"].x):
			continue
		if side == 1 and g.x < float(f["heart"].x):
			continue
		if not fits(f, g, r):
			continue
		var busy: bool = false
		for e: Dictionary in f["enemies"]:
			if g.distance_to(e["pos"]) < (r + float(e["radius"])) * clear:
				busy = true
				break
		if not busy:
			for c: Dictionary in f["plants"]:
				if g.distance_to(c["pos"]) < r + float(cfg["creep"]["footprint"]):
					busy = true
					break
		if not busy:
			cands.append(g)
	if cands.is_empty():
		return Vector2.INF
	return cands[spawn_rng.randi() % cands.size()]


func _spawn2(f: Dictionary, kind: String, side: int) -> Dictionary:
	if not bounded(f):
		var e0: Dictionary = super._spawn2(f, kind, side)
		give_look(f, e0)
		return e0
	var at: Vector2 = free_spot(f, kind, side if side in [0, 1] else -1)
	if at == Vector2.INF:
		at = free_spot(f, kind, -1)
	if at == Vector2.INF:
		stats["deferred_spawns"] = int(stats["deferred_spawns"]) + 1
		return {}
	var e: Dictionary = super._spawn2(f, kind, side)
	give_look(f, e)
	e["pos"] = at
	e["wander"] = _wanders(f)
	e["aware"] = not e["wander"]
	events[-1]["pos"] = at
	_start_entry(f, e)
	return e


## 77.50 entrance: the arrival peeks in at its legal spot, then takes one first step straight inward
## (cfg vermin.entry). Movement goes through _legal_move like every other move.
func entry_kind(kind: String) -> String:
	if kind.contains("roach") or kind.contains("beetle"):
		return "roach"
	return "rat" if kind.contains("rat") else ""


func _start_entry(f: Dictionary, e: Dictionary) -> void:
	var ek: String = entry_kind(String(e["kind"]))
	var ec: Dictionary = cfg["vermin"].get("entry", {})
	if ek == "" or not ec.has(ek):
		return
	var inward: float = 1.0 if (e["pos"] as Vector2).x < float(Vector2(f["heart"]).x) else -1.0
	e["entry"] = {"t": 0.0, "kind": ek, "peek": float(ec[ek]["peek"]), "step": float(ec[ek]["step"]), "mult": float(ec[ek]["mult"]), "dir": inward}
	e["facing"] = inward
	events.append({"fx": "entry", "id": e["id"], "kind": ek, "pos": e["pos"], "dir": inward})


func _entry_step(f: Dictionary, e: Dictionary, dt: float) -> void:
	var en: Dictionary = e["entry"]
	en["t"] = float(en["t"]) + dt
	var t: float = float(en["t"])
	if t > float(en["peek"]):
		_legal_move(f, e, Vector2(float(en["dir"]), 0.0) * float(e["speed"]) * float(en["mult"]) * dt)
	if t >= float(en["peek"]) + float(en["step"]):
		e.erase("entry")
		events.append({"fx": "entry_done", "id": e["id"], "pos": e["pos"]})


## 77.50 attraction cue: pause + sniff + pivot (cfg vermin.detect) before a wandering rat starts hunting.
func _start_cue(e: Dictionary) -> void:
	var dc: Dictionary = cfg["vermin"].get("detect", {})
	if dc.is_empty() or not String(e["kind"]) in dc["kinds"]:
		return
	e["cue"] = {"t": 0.0, "pause": float(dc["pause"]), "sniff": float(dc["sniff"]), "pivot": float(dc["pivot"])}


func cue_len(c: Dictionary) -> float:
	return float(c["pause"]) + float(c["sniff"]) + float(c["pivot"])


func _wanders(f: Dictionary) -> bool:
	return String(f["id"]) in cfg["vermin"]["floors"]


## Tests / capture harness: one prey at an exact spot, pushed onto legal floor if needed. Harness prey are the
## standard look (look 0) unless a look index is asked for, so older checks keep their numbers.
func spawn_at(kind: String, pos: Vector2, look: int = 0) -> Dictionary:
	var f: Dictionary = fl()
	var e: Dictionary = super._spawn2(f, kind, 0)
	give_look(f, e, look)
	e["pos"] = nearest_legal(f, pos, float(e["radius"])) if bounded(f) else pos
	e["wander"] = _wanders(f)
	e["aware"] = not e["wander"]
	return e


# ---------- 77.65 vermin variants ----------

## The variant rows for a prey kind ([] when it has none: drain rat, drain beetle, ...).
func look_rows(kind: String) -> Array:
	var vc: Dictionary = cfg.get("vermin_variants", {})
	if not bool(vc.get("enabled", false)):
		return []
	return vc.get("species", {}).get(kind, [])


## Which row the n-th spawn of a floor gets: weighted by vermin_variants.weights, from a hash (no RNG draw).
func look_index(kind: String, fid: String, n: int) -> int:
	var rows: Array = look_rows(kind)
	if rows.is_empty():
		return 0
	var ws: Array = cfg["vermin_variants"].get("weights", [])
	var total: float = 0.0
	for i in rows.size():
		total += maxf(0.0, float(ws[i]) if i < ws.size() else 0.0)
	if total <= 0.0:
		return 0
	var u: float = float(posmod(hash([variant_seed, fid, kind, n]), 1000003)) / 1000003.0 * total
	for i in rows.size():
		u -= maxf(0.0, float(ws[i]) if i < ws.size() else 0.0)
		if u < 0.0:
			return i
	return 0


## Give a fresh enemy its look and apply that row's multipliers once (HP, move speed, bite damage only).
## force >= 0 picks a row (tests); otherwise the floor's next look. Kinds without rows are left alone.
func give_look(f: Dictionary, e: Dictionary, force: int = -1) -> void:
	if e.is_empty() or e.has("look"):
		return
	var kind: String = String(e["kind"])
	var rows: Array = look_rows(kind)
	if rows.is_empty():
		return
	var i: int = force
	if i < 0:
		var n: int = int(f.get("look_n", 0))
		f["look_n"] = n + 1
		i = look_index(kind, String(f["id"]), n)
	i = clampi(i, 0, rows.size() - 1)
	var r: Dictionary = rows[i]
	e["look"] = i
	e["base_max_hp"] = float(e["max_hp"])
	e["max_hp"] = float(e["max_hp"]) * float(r.get("hp_mult", 1.0))
	e["hp"] = float(e["max_hp"])
	e["speed"] = float(e["speed"]) * float(r.get("speed_mult", 1.0))
	e["damage"] = float(e["damage"]) * float(r.get("damage_mult", 1.0))


## {name, trait, ...} of an enemy / body / meal's look ({} when it has none).
func look_row(d: Dictionary) -> Dictionary:
	var rows: Array = look_rows(String(d.get("kind", "")))
	if rows.is_empty():
		return {}
	return rows[clampi(int(d.get("look", 0)), 0, rows.size() - 1)]


func arrival_params(f: Dictionary) -> Dictionary:
	var p: Dictionary = super.arrival_params(f)
	p["interval"] = float(p["interval"]) * spawn_mult()
	return p


## RtSim2 arrivals with deferral: an arrival that finds no free legal spot waits retry_deferred and tries again
## (the interval is not consumed). Same pacing otherwise.
func _arrivals(f: Dictionary, dt: float, active: bool) -> void:
	if bool(f.get("quiet", false)) and not active:
		return  # 77.69: an older held floor (see _quiet_old_gardens)
	if not bounded(f):
		super._arrivals(f, dt, active)
		return
	var a: Dictionary = cfg["arrivals"][f["id"]]
	var p: Dictionary = arrival_params(f)
	var retry: float = float(cfg["boundary"]["retry_deferred"])
	if float(f["pair_pending"]) >= 0.0:
		f["pair_pending"] = float(f["pair_pending"]) - dt
		if f["pair_pending"] < 0.0:
			if f["enemies"].size() < int(p["cap"]) and _spawn2(f, _pick_kind(f), int(f.get("pair_side", -1))).is_empty():
				f["pair_pending"] = retry
				return
			f["pair_pending"] = -1.0
	if not f["first_done"]:
		f["next_arrival"] = float(f["next_arrival"]) - dt
		if f["next_arrival"] <= 0.0:
			if _spawn2(f, String(a["first_kind"]), -1).is_empty():
				f["next_arrival"] = retry
				return
			f["first_done"] = true
			f["next_arrival"] = float(a["hold_until_first_meal"]) if float(a["hold_until_first_meal"]) > 0.0 else float(p["interval"])
			f["hold_first"] = float(a["hold_until_first_meal"]) > 0.0
		return
	if f.get("hold_first", false):
		f["next_arrival"] = float(f["next_arrival"]) - dt
		if int(seen["meals"]) >= 1 or f["next_arrival"] <= 0.0:
			f["hold_first"] = false
			f["next_arrival"] = float(p["interval"]) * 0.6
		return
	f["next_arrival"] = float(f["next_arrival"]) - dt
	if f["next_arrival"] > 0.0:
		return
	if f["enemies"].size() >= int(p["cap"]):
		f["next_arrival"] = 0.25
		return
	var side: int = spawn_rng.randi() % 2
	if _spawn2(f, _pick_kind(f), side).is_empty():
		f["next_arrival"] = retry
		return
	f["next_arrival"] = float(p["interval"]) * spawn_rng.randf_range(0.8, 1.2)
	if spawn_rng.randf() < float(a["pair_chance"]):
		f["pair_pending"] = float(a.get("pair_gap", 0.6))
		f["pair_side"] = 1 - side


# ======================= vermin: wander, notice, move =======================

func _hurt(f: Dictionary, e: Dictionary, dmg: float, by: String) -> void:
	if dmg > 0.0:
		e.erase("entry")  # a hurt mob drops its entrance / attraction cue and reacts at once
		e.erase("cue")
	if dmg > 0.0 and f["enemies"].has(e) and not bool(e.get("aware", true)):
		e["aware"] = true
		e["noticed"] = "hurt"
		events.append({"fx": "notice", "id": e["id"], "why": "hurt", "pos": e["pos"]})
	super._hurt(f, e, dmg, by)


func _notice(f: Dictionary, e: Dictionary) -> String:
	var h: Dictionary = local_heart(f)
	if not h.is_empty() and (e["pos"] as Vector2).distance_to(h["pos"]) <= attraction_radius():
		return "lure"
	var pn: float = float(cfg["vermin"]["plant_notice"])
	for c: Dictionary in f["plants"]:
		for end: Dictionary in plant_ends(c):
			if (e["pos"] as Vector2).distance_to(end["pos"]) <= pn:
				return "plant"
	return ""


func _wander_target(f: Dictionary, e: Dictionary) -> Vector2:
	var ws: Array = cfg["vermin"]["wander_step"]
	for k in 10:
		var a: float = spawn_rng.randf() * TAU
		var d: float = spawn_rng.randf_range(float(ws[0]), float(ws[1]))
		var g: Vector2 = (e["pos"] as Vector2) + Vector2(cos(a), sin(a)) * d
		g += (Vector2(f["heart"]) - g) * float(vm_drift())  # sewer drift: wandering slowly trends toward the middle
		if fits(f, g, float(e["radius"])):
			return g
	return e["pos"]


func vm_drift() -> float:
	return float(cfg["vermin"].get("drift_to_heart", 0.0))


func _move_enemies2(f: Dictionary, dt: float, active: bool) -> void:
	if not bounded(f):
		super._move_enemies2(f, dt, active)
		return
	var vm: Dictionary = cfg["vermin"]
	for e: Dictionary in f["enemies"].duplicate():
		if not f["enemies"].has(e):
			continue
		if not fits(f, e["pos"], float(e["radius"])):
			e["pos"] = nearest_legal(f, e["pos"], float(e["radius"]))
		if e.has("entry"):
			_entry_step(f, e, dt)
			continue
		if e.has("cue"):
			e["cue"]["t"] = float(e["cue"]["t"]) + dt
			if float(e["cue"]["t"]) >= cue_len(e["cue"]):
				e.erase("cue")
			continue
		if e.has("path_to"):
			var d: Vector2 = Vector2(e["path_to"]) - e["pos"]
			var full: bool = d.length() <= float(e["speed"]) * dt
			_legal_move(f, e, d if full else d.normalized() * float(e["speed"]) * dt)
			if full or (e["pos"] as Vector2).distance_to(e["path_to"]) < 0.5:
				e.erase("path_to")
			continue
		if not bool(e.get("aware", true)):
			var why: String = _notice(f, e)
			if why != "":
				e["aware"] = true
				e["noticed"] = why
				if why == "lure":
					_start_cue(e)
				events.append({"fx": "notice", "id": e["id"], "why": why, "pos": e["pos"], "cue": e.has("cue")})
				if e.has("cue"):
					continue
			else:
				_wander_step(f, e, dt, vm)
				continue
		_engaged_step(f, e, dt)


func _wander_step(f: Dictionary, e: Dictionary, dt: float, vm: Dictionary) -> void:
	if float(e.get("pause", 0.0)) > 0.0:
		e["pause"] = float(e["pause"]) - dt
		return
	if not e.has("wto"):
		e["wto"] = _wander_target(f, e)
		e["stuck"] = 0.0
	var to: Vector2 = Vector2(e["wto"]) - e["pos"]
	var spd: float = float(e["speed"]) * float(vm["wander_speed_mult"])
	if to.length() <= spd * dt:
		_legal_move(f, e, to)
		e.erase("wto")
		var pz: Array = vm["wander_pause"]
		e["pause"] = spawn_rng.randf_range(float(pz[0]), float(pz[1]))
		return
	var want: float = spd * dt
	var moved: float = _legal_move(f, e, to.normalized() * want)
	if absf(to.x) > 1.0:
		e["facing"] = signf(to.x)
	e["stuck"] = float(e.get("stuck", 0.0)) + (dt if moved < want * 0.3 else -dt)
	e["stuck"] = maxf(0.0, float(e["stuck"]))
	if float(e["stuck"]) >= float(vm["stuck_repick"]):
		e.erase("wto")


## RtSim2's engaged movement and attack, with every position change through _legal_move. Contact uses the same
## tolerance as the attack check, so a mob that arrives at its stop distance bites (fixes the v6a stall).
func _engaged_step(f: Dictionary, e: Dictionary, dt: float) -> void:
	var tg: Dictionary = _resolve_target(f, e["tgt"])
	e["retarget"] = float(e["retarget"]) - dt
	var stop: float = float(tg.get("radius", 0.0)) + float(e["radius"]) * 0.6
	var in_contact: bool = not tg.is_empty() and e["pos"].distance_to(tg["pos"]) <= stop + 0.5
	if tg.is_empty() or (not in_contact and float(e["retarget"]) <= 0.0) or e.get("bit", false):
		e["bit"] = false
		var nt: Dictionary = _choose_target(f, e)
		e["retarget"] = float(cfg["aggro"]["retarget_every"])
		if not nt.is_empty() and (tg.is_empty() or nt["kind"] != tg["kind"] or nt.get("id", -1) != tg.get("id", -1)):
			if nt["kind"] == "plant":
				events.append({"fx": "threat", "floor": f["id"], "id": nt["id"], "pos": nt["pos"], "enemy": e["id"]})
			elif tg.get("kind", "") == "plant":
				events.append({"fx": "threat_back", "floor": f["id"], "enemy": e["id"], "pos": nt["pos"]})
		tg = nt
		e["tgt"] = nt
	if tg.is_empty():
		return
	var to: Vector2 = tg["pos"] - e["pos"]
	stop = float(tg["radius"]) + float(e["radius"]) * 0.6
	var spd: float = float(e["speed"]) * (float(cfg["plants"]["tank_hook"]["pin_slow"]) if float(e["pinned"]) > 0.0 else 1.0)
	e["pinned"] = maxf(0.0, float(e["pinned"]) - dt)
	var reach: bool = to.length() <= stop + 0.5
	if not reach:
		var stepv: Vector2 = to.normalized() * spd * dt
		if stepv.length() > to.length() - stop:
			stepv = to.normalized() * maxf(0.0, to.length() - stop)
		var moved: float = _legal_move(f, e, stepv)
		if absf(to.x) > 1.0:
			e["facing"] = signf(to.x)
		e["timer"] = minf(float(e["timer"]), 0.3)
		# blocked by the boundary short of contact (target pressed against an edge): treat as contact once close
		if not (moved < stepv.length() * 0.2 and (e["pos"] as Vector2).distance_to(tg["pos"]) <= stop + 24.0):
			return
	if not e["reached"] and tg["kind"] == "heart":
		e["reached"] = true
		stats["reached_albi"] += 1
	e["timer"] = float(e["timer"]) - dt
	if e["timer"] > 0.0:
		return
	e["timer"] = float(e["cooldown"])
	e["bit"] = true
	_engage(f)
	match String(tg["kind"]):
		"heart":
			albi["hp"] = float(albi["hp"]) - _albi_damage_from(f, e)
			stats["albi_hits_taken"] += 1
			events.append({"fx": "hit_albi", "pos": e["pos"], "kind": e["kind"]})
		"heartbud":
			var hb: Dictionary = f["heartbud"]
			hb["hp"] = maxf(0.0, float(hb["hp"]) - _heartbud_damage_from(f, e))
			events.append({"fx": "hit_heartbud", "floor": f["id"], "pos": f["heart"], "hp": hb["hp"]})
			if float(hb["hp"]) <= 0.0:
				_heartbud_lost(f)
		"plant":
			var c: Dictionary = plant_by_id(f, int(tg["id"]))
			if not c.is_empty():
				c["hp"] = float(c["hp"]) - float(e["damage"])
				events.append({"fx": "hit_plant", "pos": tg["pos"], "id": c["id"], "floor": f["id"], "kind": e["kind"]})
				if c["hp"] <= 0.0:
					_plant_dies(f, c)


# ======================= rootvine navigation over the boundary =======================

func nav_for(f: Dictionary) -> AStarGrid2D:
	var id: String = f["id"]
	if navs.has(id):
		return navs[id]
	var nd: Dictionary = rv()["nav"].get(id, rv()["nav"]["b1f"])
	if not bool(nd.get("use_boundary", false)) or not bounded(f):
		return super.nav_for(f)
	var gs: int = int(rv()["grid"])
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, 480 / gs + 1, 270 / gs + 1)
	a.cell_size = Vector2(gs, gs)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	a.update()
	var poly: PackedVector2Array = boundary(f)
	for x in range(a.region.size.x):
		for y in range(a.region.size.y):
			if not Geometry2D.is_point_in_polygon(Vector2(x * gs, y * gs), poly):
				a.set_point_solid(Vector2i(x, y))
	navs[id] = a
	return a


## Route target for a corpse: its own grid point, or the nearest open one when it lies on a solid cell
## (a corpse at the very edge of the legal floor).
func route_to(f: Dictionary, corpse_n: Vector2, sock: String) -> PackedVector2Array:
	var p: PackedVector2Array = super.route_to(f, corpse_n, sock)
	if not p.is_empty() or not bounded(f):
		return p
	var a: AStarGrid2D = nav_for(f)
	var gs: float = float(rv()["grid"])
	var c := Vector2i((corpse_n / gs).round())
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var q: Vector2i = c + d
		if a.is_in_boundsv(q) and not a.is_point_solid(q):
			var p2: PackedVector2Array = super.route_to(f, Vector2(q) * gs, sock)
			if not p2.is_empty():
				p2.append(corpse_n)
				return p2
	return p


func walls(f: Dictionary) -> Array:
	return []


# ======================= feeding vines =======================

func vines_busy() -> int:
	return (0 if meal.is_empty() else 1) + fetches.size()


func best_route(f: Dictionary, b: Dictionary) -> Dictionary:
	if _busy_socks.is_empty() or force_socket != "":
		return super.best_route(f, b)
	var keep: String = force_socket
	var best: Dictionary = {}
	for sock: String in SOCKETS:
		if sock in _busy_socks:
			continue
		force_socket = sock
		var r: Dictionary = super.best_route(f, b)
		if not r.is_empty() and (best.is_empty() or float(r["reach"]) < float(best["reach"])):
			best = r
	force_socket = keep
	if not best.is_empty():
		b["rv"] = "ok"
		b["rv_sock"] = best["sock"]
		b["rv_reach"] = best["reach"]
	return best


func _socks_in_use() -> Array:
	var out: Array = []
	if not meal.is_empty():
		out.append(String(meal["sock"]))
	for fe: Dictionary in fetches:
		out.append(String(fe["sock"]))
	return out


func _albi_act(f: Dictionary, dt: float) -> void:
	_busy_socks = _socks_in_use()
	super._albi_act(f, dt)
	_busy_socks = []
	if int(albi["target"]) >= 0:
		return  # a bite holds every vine
	_advance_fetches(f, dt)
	_fetch_look -= dt
	if _fetch_look > 0.0:
		return
	_fetch_look = float(rv()["retarget_every"])
	# the first vine belongs to the mouth (RtSim5's claim); extra vines fetch while the mouth is busy
	var mouth_busy: bool = not meal.is_empty() or digest_left > 0.0
	if mouth_busy and fetches.size() < vine_capacity() - 1:
		_claim_fetch(f)


func _try_claim(f: Dictionary) -> void:
	for fe: Dictionary in fetches:
		if String(fe["phase"]) == "wait":
			_promote(f, fe)
			return
	_busy_socks = _socks_in_use()
	super._try_claim(f)
	_busy_socks = []


func _promote(f: Dictionary, fe: Dictionary) -> void:
	fetches.erase(fe)
	var sock: String = fe["sock"]
	var s: Vector2 = socket_native(sock)
	var g: Vector2 = stage_native(sock)
	meal = {"id": int(fe["id"]), "kind": fe["kind"], "sock": sock, "path": [[s.x, s.y], [g.x, g.y]], "reach": float(fe["reach"]),
			"phase": "local", "tick": 0, "ext": 0.0, "drag": 0.0, "grip_t": 0.0, "variant": resolve_variant(String(fe["kind"]), sock),
			"bite_hold": 0, "held": false, "fetched": true, "look": int(fe.get("look", 0))}
	# a parked corpse was dragged to its staging grip, so it hands off exactly like a dragged one (same frame, no hold)
	meal["tick"] = int(prof(String(meal["variant"]))["handoff"])
	albi["swallowing"] = int(fe["id"])
	albi["swallow_left"] = 1.0
	stats["promoted"] = int(stats["promoted"]) + 1
	rv_log.append({"t": t, "what": "promote", "id": meal["id"], "sock": sock})
	events.append({"fx": "swallow_start", "pos": _body_by_id(f, int(fe["id"])).get("pos", Vector2.ZERO), "who": "albi"})


func _claim_fetch(f: Dictionary) -> void:
	_busy_socks = _socks_in_use()
	if _busy_socks.size() >= SOCKETS.size():
		_busy_socks = []
		return
	var pick: Dictionary = {}
	var pick_b: Dictionary = {}
	for b: Dictionary in f["bodies"]:
		if b["claimed"]:
			continue
		var r: Dictionary = best_route(f, b)
		if r.is_empty():
			continue
		if pick.is_empty() or float(r["reach"]) < float(pick["reach"]):
			pick = r
			pick_b = b
	_busy_socks = []
	if pick.is_empty():
		return
	pick_b["claimed"] = true
	pick_b["rv_sock"] = pick["sock"]
	var arr: Array = []
	for p: Vector2 in pick["path"]:
		arr.append([p.x, p.y])
	var fe: Dictionary = {"id": int(pick_b["id"]), "kind": pick_b["kind"], "sock": pick["sock"], "path": arr, "reach": float(pick["reach"]),
			"phase": "extend", "ext": 0.0, "drag": 0.0, "grip_t": 0.0, "look": int(pick_b.get("look", 0))}
	if _travel(fe).drag_distance() <= 0.0001:
		fe["phase"] = "wait"
	fetches.append(fe)
	stats["fetches"] = int(stats["fetches"]) + 1
	rv_log.append({"t": t, "what": "fetch", "id": fe["id"], "sock": fe["sock"], "reach": fe["reach"]})
	events.append({"fx": "fetch_start", "id": fe["id"], "sock": fe["sock"], "pos": pick_b["pos"]})


func _travel(fe: Dictionary) -> RootvineTravel:
	var pts := PackedVector2Array()
	for a: Array in fe["path"]:
		pts.append(Vector2(a[0], a[1]))
	return RootvineTravel.new(pts)


func _advance_fetches(f: Dictionary, dt: float) -> void:
	var c: Dictionary = rv()
	for fe: Dictionary in fetches.duplicate():
		var body: Dictionary = _body_by_id(f, int(fe["id"]))
		if body.is_empty():
			fetches.erase(fe)
			rv_log.append({"t": t, "what": "fetch_cancel", "id": fe["id"]})
			continue
		var tr: RootvineTravel = _travel(fe)
		match String(fe["phase"]):
			"extend":
				fe["ext"] = minf(float(fe["ext"]) + float(c["grow_speed"]) * dt, tr.reach_distance())
				if float(fe["ext"]) >= tr.reach_distance() - 0.0001:
					fe["phase"] = "grip"
			"grip":
				fe["grip_t"] = float(fe["grip_t"]) + dt
				if float(fe["grip_t"]) >= float(c["grip_time"]):
					fe["phase"] = "drag"
			"drag":
				fe["drag"] = minf(float(fe["drag"]) + drag_speed() * dt, tr.drag_distance())
				var pts: PackedVector2Array = tr.during_drag(float(fe["drag"]))
				body["pos"] = native_to_ground(pts[-1])
				if float(fe["drag"]) >= tr.drag_distance() - 0.0001:
					body["pos"] = native_to_ground(stage_native(String(fe["sock"])))
					fe["phase"] = "wait"
					rv_log.append({"t": t, "what": "parked", "id": fe["id"], "sock": fe["sock"]})


func fetch_vine(fe: Dictionary) -> PackedVector2Array:
	var tr: RootvineTravel = _travel(fe)
	match String(fe["phase"]):
		"extend":
			return tr.visible_root(float(fe["ext"]))
		"grip":
			return tr.visible_root(tr.reach_distance())
		"drag":
			return tr.during_drag(float(fe["drag"]))
		"wait":
			return tr.during_drag(tr.drag_distance())
	return PackedVector2Array()


# ---------- 77.66 unit (micro) upgrades ----------

## The upgrade ids a plant's current form offers (placeholders included).
func micro_ids(c: Dictionary) -> Array:
	return micro.get("forms", {}).get(String(c.get("species", "")), [])


func micro_rank(c: Dictionary, id: String) -> int:
	return int((c.get("micro", {}) as Dictionary).get(id, 0))


func micro_def(id: String) -> Dictionary:
	return micro.get("upgrades", {}).get(id, {})


## The stats this unit uses: its species row with its own ranks applied (only the rows its current form lists).
## A plant with no ranks reads the shared row unchanged.
func unit_pc(c: Dictionary) -> Dictionary:
	if c.get("_young", false) and float(cfg.get("growth_stages", {}).get("young_at", 0.0)) > 0.0:
		var y: Dictionary = _unit_pc_base(c).duplicate()
		y["damage"] = float(y.get("damage", 0.0)) * float(cfg.get("growth_stages", {}).get("young_damage_mult", 0.5))
		return y
	return _unit_pc_base(c)


func _unit_pc_base(c: Dictionary) -> Dictionary:
	var base: Dictionary = cfg["plants"][c["species"]]
	var mine: Dictionary = c.get("micro", {})
	if mine.is_empty():
		return base
	var pc: Dictionary = base.duplicate()
	for id: String in micro_ids(c):
		var r: int = int(mine.get(id, 0))
		if r <= 0:
			continue
		var d: Dictionary = micro_def(id)
		if not d.has("values"):
			continue  # not a ranked stat row (the 77.67 pilot's paths apply themselves)
		var stat: String = String(d["stat"])
		if stat == "hp":
			continue  # HP lives on the unit (max_hp), raised once at purchase
		var v: float = float(d["values"][r])
		pc[stat] = float(pc.get(stat, 0.0)) * v if String(d["op"]) == "mul" else float(pc.get(stat, 0.0)) + v
	return pc


func plant_stat(c: Dictionary, key: String) -> float:
	var base: float = float(unit_pc(c).get(key, 0.0))
	var tr: Dictionary = cfg["traits"].get(c["trait"], {})
	match key:
		"range":
			return base * float(tr.get("range_mult", 1.0))
		"reach":
			return base * float(tr.get("reach_mult", 1.0))
		"cooldown":
			return base * float(tr.get("cooldown_mult", 1.0))
	return base


## Extra max HP a unit's own ranks give it in its current form.
func micro_hp_bonus(c: Dictionary) -> float:
	var out: float = 0.0
	for id: String in micro_ids(c):
		var d: Dictionary = micro_def(id)
		if String(d.get("stat", "")) == "hp":
			out += float(d["values"][micro_rank(c, id)])
	return out


## The value a stat would have for this unit at rank r of one of its upgrades (for "now -> next" text).
func micro_stat_at(c: Dictionary, id: String, r: int) -> float:
	var d: Dictionary = micro_def(id)
	var stat: String = String(d["stat"])
	if stat == "hp":
		return float(c["max_hp"]) - float(d["values"][micro_rank(c, id)]) + float(d["values"][r])
	var cur: float = float(unit_pc(c).get(stat, 0.0))
	var have: float = float(d["values"][micro_rank(c, id)])
	var want: float = float(d["values"][r])
	if String(d["op"]) == "mul":
		return cur / maxf(have, 0.0001) * want
	return cur - have + want


func micro_text(c: Dictionary, id: String, r: int) -> String:
	var d: Dictionary = micro_def(id)
	var v: float = micro_stat_at(c, id, r)
	var fmt: String = String(d["fmt"])
	return fmt % (roundi(v) if fmt.contains("%d") else v)


## {kind: ok | unaffordable | max | locked | placeholder, why, cost, rank, max, now, next}. The single source of
## truth for both the pop-up and buy_micro (which asks again at confirm time).
func micro_state(c: Dictionary, id: String) -> Dictionary:
	var d: Dictionary = micro_def(id)
	var out: Dictionary = {"kind": "locked", "why": "", "cost": 0, "rank": micro_rank(c, id), "max": int(d.get("max", 0)), "now": "", "next": ""}
	if d.is_empty() or c.is_empty() or not (id in micro_ids(c)):
		out["why"] = "Not an upgrade for this form."
		return out
	var r: int = int(out["rank"])
	out["now"] = micro_text(c, id, r)
	if r >= int(d["max"]):
		out["kind"] = "max"
		out["why"] = "Max rank"
		return out
	out["cost"] = int(d["costs"][r])
	out["next"] = micro_text(c, id, r + 1)
	if String(d.get("status", "")) == "placeholder" and not bool(micro.get("placeholders_buyable", false)):
		out["kind"] = "placeholder"
		out["why"] = "Placeholder: not approved yet"
		return out
	var why: String = ""
	if float(c["grow"]) < 1.0:
		why = "Still growing"
	elif float(c.get("evolve_left", 0.0)) > 0.0:
		why = "Evolving"
	elif not (c.get("graft", {}) as Dictionary).is_empty():
		why = "Moving"
	elif is_dormant(c):
		why = "Asleep: pay its upkeep first"
	if why != "":
		out["why"] = why
		return out
	if food < float(out["cost"]):
		out["kind"] = "unaffordable"
		out["why"] = "Need %d Morsels" % int(out["cost"])
		return out
	out["kind"] = "ok"
	return out


## Find a living plant by its stable id on any floor ({} if it's gone).
func plant_anywhere(id: int) -> Dictionary:
	for f: Dictionary in floors:
		for c: Dictionary in f["plants"]:
			if int(c["id"]) == id:
				return c
	return {}


## Buy the next rank of a unit upgrade for one plant. Revalidates the unit (still alive, same form offers it, not
## growing / evolving / moving / asleep) and the price at this moment; charges once. "" on success, else why.
func buy_micro(plant_id: int, id: String) -> String:
	var c: Dictionary = plant_anywhere(plant_id)
	if c.is_empty():
		return "That plant is gone."
	var st: Dictionary = micro_state(c, id)
	if String(st["kind"]) != "ok":
		return String(st["why"])
	var cost: int = int(st["cost"])
	_command(fl())
	_spend(cost)
	if not c.has("micro"):
		c["micro"] = {}
	var r0: int = micro_rank(c, id)
	c["micro"][id] = r0 + 1
	var d: Dictionary = micro_def(id)
	if String(d["stat"]) == "hp":
		var gain: float = float(d["values"][r0 + 1]) - float(d["values"][r0])
		c["max_hp"] = float(c["max_hp"]) + gain
		c["hp"] = minf(float(c["max_hp"]), float(c["hp"]) + gain)
	c["invested"] = int(c.get("invested", 0)) + cost
	stats["micro_bought"] = int(stats.get("micro_bought", 0)) + 1
	events.append({"fx": "micro_upgrade", "id": int(c["id"]), "upgrade": id, "rank": r0 + 1, "cost": cost, "pos": c["pos"]})
	say("%s: %s rank %d (%d Morsels)." % [String(c["name"]), String(d["label"]), r0 + 1, cost])
	return ""


func _kill(f: Dictionary, e: Dictionary, by: String) -> Dictionary:
	var b: Dictionary = super._kill(f, e, by)
	if e.has("look"):
		b["look"] = int(e["look"])  # the corpse, the vine's drag and the meal keep the look
	return b


func fetch_of(body_id: int) -> Dictionary:
	for fe: Dictionary in fetches:
		if int(fe["id"]) == body_id:
			return fe
	return {}


func release_fetches(why: String) -> int:
	var n: int = 0
	for fe: Dictionary in fetches:
		var b: Dictionary = _body_by_id(fl(), int(fe["id"]))
		if not b.is_empty():
			b["claimed"] = false
		rv_log.append({"t": t, "what": "fetch_release", "id": fe["id"], "why": why})
		events.append({"fx": "meal_release", "id": fe["id"], "why": why})
		n += 1
	fetches.clear()
	return n


func descend() -> String:
	if can_descend() == "":
		release_fetches("descend")
	var left: Dictionary = fl()
	var why: String = super.descend()
	if why == "":
		left["held_t"] = t
		left["earned_at_hold"] = float(left.get("earned", 0.0))
		_quiet_old_gardens()
	return why


func next_floor_id() -> String:
	if cfg.has("floor_progression"):
		return next_floor_rule(String(fl()["id"]))
	return super.next_floor_id()


## 77.69: only the newest gardens.max_live held floors keep getting arrivals; older ones go quiet (no arrivals;
## their plants keep working and keep costing upkeep).
func _quiet_old_gardens() -> void:
	var live: int = int(cfg.get("gardens", {}).get("max_live", 99))
	var held: Array = []
	for f: Dictionary in floors:
		if bool(f["garden"]):
			held.append(f)
	for i in held.size():
		(held[i] as Dictionary)["quiet"] = i < held.size() - live


# ======================= sprouts: upkeep, dormancy =======================

func charged(c: Dictionary) -> bool:
	return String(c["species"]) != "bulb" and float(c["grow"]) >= 1.0


func is_dormant(c: Dictionary) -> bool:
	return bool(c.get("dormant", false))


## Awake charged sprouts on every floor, oldest first, with this period's charge.
## 77.70 upkeep.per_floor: each floor prices its own plants (the n-th on that floor costs n); an older quiet garden
## pays quiet_mult (half) of its own total, rounded up once per garden.
func upkeep_list() -> Array:
	if bool(cfg["upkeep"].get("per_floor", false)):
		return _upkeep_list_per_floor()
	var all: Array = []
	for f: Dictionary in floors:
		for c: Dictionary in f["plants"]:
			if charged(c) and not is_dormant(c):
				all.append(c)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	var u: Dictionary = cfg["upkeep"]
	var out: Array = []
	for i in all.size():
		out.append({"plant": all[i], "cost": ceili((float(u["base"]) + float(u["step"]) * i) * upkeep_mult() - 0.0001)})
	return out


func upkeep_of(c: Dictionary) -> int:
	if is_dormant(c):
		return int(c.get("owed", 0))
	for row: Dictionary in upkeep_list():
		if row["plant"] == c:
			return int(row["cost"])
	return 0


func _upkeep_list_per_floor() -> Array:
	var u: Dictionary = cfg["upkeep"]
	var out: Array = []
	for f: Dictionary in floors:
		var mine: Array = []
		for c: Dictionary in f["plants"]:
			if charged(c) and not is_dormant(c):
				mine.append(c)
		mine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
		var costs: Array = []
		var total: int = 0
		for i in mine.size():
			var k: int = ceili((float(u["base"]) + float(u["step"]) * i) * upkeep_mult() - 0.0001)
			costs.append(k)
			total += k
		if floor_is_quiet(f) and total > 0:
			var want: int = ceili(float(total) * float(u.get("quiet_mult", 0.5)) - 0.0001)
			var got: int = 0
			for i2 in costs.size():
				costs[i2] = floori(float(costs[i2]) * float(u.get("quiet_mult", 0.5)))
				got += int(costs[i2])
			var j: int = 0
			while got < want and costs.size() > 0:
				costs[j % costs.size()] = int(costs[j % costs.size()]) + 1  # the rounding goes to the oldest plants
				got += 1
				j += 1
		for i3 in mine.size():
			out.append({"plant": mine[i3], "cost": int(costs[i3]), "floor": String(f["id"])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["plant"]["id"]) < int(b["plant"]["id"]))
	return out


func floor_is_quiet(f: Dictionary) -> bool:
	return f != fl() and bool(f.get("garden", false)) and bool(f.get("quiet", false))


## This floor's upkeep bill per period (what upkeep_list charges for its plants).
func floor_upkeep(f: Dictionary) -> int:
	var n: int = 0
	for row: Dictionary in upkeep_list():
		for c: Dictionary in f["plants"]:
			if row["plant"] == c:
				n += int(row["cost"])
	return n


## 77.70 notebook: one row per held floor {id, label, status live|quiet|cut, earned, per_min, upkeep, heartbud, max}.
func garden_summary() -> Array:
	var out: Array = []
	for f: Dictionary in floors:
		if not bool(f.get("garden", false)) or f == fl():
			continue
		var hb: Dictionary = f.get("heartbud", {})
		var held: float = maxf(1.0, t - float(f.get("held_t", t)))
		var earned: float = float(f.get("earned", 0.0)) - float(f.get("earned_at_hold", 0.0))
		var status: String = "cut" if not bool(f.get("support", true)) or hb.is_empty() or float(hb.get("hp", 0.0)) <= 0.0 else ("quiet" if bool(f.get("quiet", false)) else "live")
		out.append({"id": String(f["id"]), "label": String(f["label"]), "status": status, "earned": earned,
				"per_min": earned / (held / 60.0), "upkeep": floor_upkeep(f), "period": float(cfg["upkeep"]["period"]),
				"plants": f["plants"].size(), "heartbud": float(hb.get("hp", 0.0)), "heartbud_max": float(hb.get("max_hp", 0.0))})
	return out


func upkeep_total() -> int:
	var n: int = 0
	for row: Dictionary in upkeep_list():
		n += int(row["cost"])
	return n


func owed_total() -> int:
	var n: int = 0
	for f: Dictionary in floors:
		for c: Dictionary in f["plants"]:
			if is_dormant(c):
				n += int(c.get("owed", 0))
	return n


func _upkeep(dt: float) -> void:
	_wake_paid()
	upkeep_left -= dt
	if upkeep_left > 0.0:
		return
	upkeep_left += float(cfg["upkeep"]["period"])
	var paid: int = 0
	var missed: int = 0
	for row: Dictionary in upkeep_list():
		var c: Dictionary = row["plant"]
		var cost: int = int(row["cost"])
		if food >= cost:
			food -= cost
			stats["food_spent"] = float(stats["food_spent"]) + cost
			c["upkeep_paid"] = int(c.get("upkeep_paid", 0)) + cost
			c["invested"] = int(c.get("invested", 0)) + cost
			paid += cost
		else:
			c["dormant"] = true
			c["owed"] = cost
			missed += 1
			events.append({"fx": "dormant", "id": c["id"], "pos": c["pos"], "owed": cost})
	stats["upkeep_paid"] = int(stats["upkeep_paid"]) + paid
	stats["upkeep_missed"] = int(stats["upkeep_missed"]) + missed
	events.append({"fx": "upkeep", "paid": paid, "missed": missed})
	if missed > 0:
		say("Upkeep due: %d Morsels paid, %d sprout%s went dormant. Feed Albi, compost or wait to wake them." % [paid, missed, "" if missed == 1 else "s"])


func _wake_paid() -> void:
	var sleepers: Array = []
	for f: Dictionary in floors:
		for c: Dictionary in f["plants"]:
			if is_dormant(c):
				sleepers.append(c)
	sleepers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	for c: Dictionary in sleepers:
		var owed: int = int(c.get("owed", 0))
		if food < owed:
			return
		food -= owed
		stats["food_spent"] = float(stats["food_spent"]) + owed
		c["upkeep_paid"] = int(c.get("upkeep_paid", 0)) + owed
		c["invested"] = int(c.get("invested", 0)) + owed
		stats["upkeep_paid"] = int(stats["upkeep_paid"]) + owed
		c["dormant"] = false
		c["owed"] = 0
		events.append({"fx": "awake", "id": c["id"], "pos": c["pos"]})
		say("%s wakes: its upkeep is paid." % c["name"])


func step(dt: float) -> void:
	if phase == "play":
		_upkeep(dt)
	super.step(dt)


## 77.70 A/B knob (growth_stages.young_at > 0): a Sproutling past young_at of its growth fights at
## young_damage_mult while it finishes growing. Off (0) in the live data. No upkeep or production until mature.
func _plants_act2(f: Dictionary, dt: float) -> void:
	var ya: float = float(cfg.get("growth_stages", {}).get("young_at", 0.0))
	if ya <= 0.0:
		_plants_act2_live(f, dt)
		return
	var young: Array = []
	for c: Dictionary in f["plants"]:
		var g: float = float(c["grow"])
		if g < 1.0 and g >= ya and String(c["species"]) == "sprout" and (c["graft"] as Dictionary).is_empty() and not is_dormant(c):
			young.append([c, g])
			c["grow"] = 1.0
			c["_young"] = true
	_plants_act2_live(f, dt)
	for pair: Array in young:
		var c2: Dictionary = pair[0]
		c2.erase("_young")
		var g2: float = minf(1.0, float(pair[1]) + dt / float(c2["grow_time"]))
		c2["grow"] = g2
		if g2 >= 1.0:
			seen["grown"] = int(seen["grown"]) + 1
			events.append({"fx": "grown", "pos": c2["pos"], "id": c2["id"], "floor": f["id"]})


func _self_charge(f: Dictionary, c: Dictionary, dt: float, tree: Dictionary) -> void:
	if c.get("_young", false):
		return
	super._self_charge(f, c, dt, tree)


## Dormant plants sit out: no attacks, swallows, production or transfers. (Enemies can still hurt them.)
func _plants_act2_live(f: Dictionary, dt: float) -> void:
	_plants_act3(f, dt)
	_advance_strikes(f, dt)


func _plants_act3(f: Dictionary, dt: float) -> void:
	var all: Array = f["plants"]
	var awake: Array = all.filter(func(c: Dictionary) -> bool: return not is_dormant(c))
	if awake.size() == all.size():
		super._plants_act2(f, dt)
		return
	f["plants"] = awake
	super._plants_act2(f, dt)
	var after: Array = f["plants"]
	var merged: Array = []
	for c: Dictionary in all:
		if is_dormant(c) or after.has(c):
			merged.append(c)
	for c2: Dictionary in after:
		if not merged.has(c2):
			merged.append(c2)
	f["plants"] = merged


func _resources(f: Dictionary, dt: float) -> void:
	var all: Array = f["plants"]
	var awake: Array = all.filter(func(c: Dictionary) -> bool: return not is_dormant(c))
	if awake.size() == all.size():
		super._resources(f, dt)
		return
	f["plants"] = awake
	super._resources(f, dt)
	f["plants"] = all


# ======================= what each sprout cost (for compost) =======================

func plant(species: String, p: Vector2, source: String = "buy") -> String:
	var f: Dictionary = fl()
	if bounded(f) and not fits(f, p, float(cfg["creep"]["footprint"])):
		return "Off the sewer floor."
	var before: float = food
	var n0: int = f["plants"].size()
	var free: bool = species == "sprout" and has_free_seed()
	var why: String = super.plant(species, p, source)
	if why == "" and f["plants"].size() > n0:
		var c: Dictionary = f["plants"][-1]
		c["invested"] = int(round(before - food))
		c["upkeep_paid"] = 0
		if free:
			f["free_seed"] = 0
			c["starter_seed"] = true  # zero planting-cost basis for compost
			stats["starter_seeds"] = int(stats.get("starter_seeds", 0)) + 1
			events.append({"fx": "starter_seed", "id": c["id"], "floor": f["id"], "pos": c["pos"]})
	return why


var _spend_depth: int = 0


func _track_spend(id: int, before: float) -> void:
	if _spend_depth > 0:
		return
	var c: Dictionary = plant_by_id(fl(), id)
	if not c.is_empty() and food < before:
		c["invested"] = int(c.get("invested", 0)) + int(round(before - food))


func evolve_bulb(id: int) -> String:
	var b: float = food
	_spend_depth += 1
	var r: String = super.evolve_bulb(id)
	_spend_depth -= 1
	_track_spend(id, b)
	return r


func evolve_option(id: int, opt: Dictionary) -> String:
	var b: float = food
	_spend_depth += 1
	var r: String = super.evolve_option(id, opt)
	_spend_depth -= 1
	_track_spend(id, b)
	return r


# ======================= Graft / Move =======================

func graft_price(r: int = -1) -> int:
	return maxi(1, int(round(float(cfg0["graft"]["cost"] if not cfg0.is_empty() else cfg["graft"]["cost"]) * graft_mult(r))))


func price(what: String) -> int:
	if what == "graft":
		return graft_price()
	if what == "sprout" and has_free_seed():
		return 0
	return super.price(what)


func has_free_seed() -> bool:
	return not floors.is_empty() and int(fl().get("free_seed", 0)) > 0


func why_not_move(c: Dictionary, to: Vector2) -> String:
	if c.is_empty():
		return "No such plant."
	if String(c["species"]) == "bulb":
		return "Bulbs don't graft."
	if not c["graft"].is_empty():
		return "Already moving."
	if float(c["grow"]) < 1.0:
		return "Let it finish growing first."
	var f: Dictionary = fl()
	if bounded(f) and not fits(f, to, float(cfg["creep"]["footprint"])):
		return "Off the sewer floor."
	var why: String = why_not_spot(f, to, int(c["id"]))
	if why != "":
		return why
	if food < price("graft"):
		return "Needs %d Morsels." % price("graft")
	return ""


func graft(id: int, to: Vector2) -> String:
	var c: Dictionary = plant_by_id(fl(), id)
	var why: String = why_not_move(c, to)
	if why != "":
		return why
	var before: float = food
	why = super.graft(id, to)
	if why == "":
		c["graft_paid"] = int(round(before - food))
		# 77.63: the origin stays during the transfer, so a strike already under way finishes from there
		if not (c.get("strike", {}) as Dictionary).is_empty():
			c["strike_src"] = c["strike"]
			c["strike_src"]["end"] = "source"
			c["strike"] = {}
	return why


func _grafts(f: Dictionary, dt: float) -> void:
	var moving: Array = f["plants"].filter(func(c: Dictionary) -> bool: return not c["graft"].is_empty())
	super._grafts(f, dt)
	for c: Dictionary in moving:
		if c["graft"].is_empty():
			_drop_strike(c, "origin withered", "strike_src")
			if not (c.get("strike", {}) as Dictionary).is_empty():
				c["strike"]["end"] = "only"
			c["graft_paid"] = 0
			c["moves"] = int(c.get("moves", 0)) + 1


func _plant_dies(f: Dictionary, c: Dictionary) -> void:
	if not c["graft"].is_empty() and int(c.get("graft_paid", 0)) > 0:
		food += int(c["graft_paid"])
		stats["graft_refunds"] = int(stats["graft_refunds"]) + 1
		events.append({"fx": "graft_refund", "id": c["id"], "food": int(c["graft_paid"])})
		c["graft_paid"] = 0
	super._plant_dies(f, c)


## Legal Graft / Move destinations on a coarse grid (ground units), for the preview.
func move_spots(c: Dictionary, step_g: float = 48.0) -> Array:
	var out: Array = []
	if c.is_empty():
		return out
	var f: Dictionary = fl()
	var w: Dictionary = cfg["world"]
	var y: float = float(w["wall_y"])
	while y < float(w["h"]):
		var x: float = 0.0
		while x < float(w["w"]):
			var g := Vector2(x, y)
			if (not bounded(f) or fits(f, g, float(cfg["creep"]["footprint"]))) and why_not_spot(f, g, int(c["id"])) == "":
				out.append(g)
			x += step_g
		y += step_g * 0.75
	return out


# ======================= Compost / Sell =======================

func compost_return(c: Dictionary) -> int:
	var basis: float = float(c.get("invested", 0))
	if bool(c.get("starter_seed", false)) and basis <= 0.0:
		return 0  # 77.70: a free starter seed composts for nothing until upkeep has been paid into it
	return maxi(int(cfg["compost"]["min_return"]), floori(compost_yield() * basis + 0.0001))


func why_not_compost(c: Dictionary) -> String:
	if phase != "play":
		return "Albi is gone."
	if c.is_empty():
		return "No such plant."
	if String(c["species"]) == "bulb":
		return "Bulbs can't be composted."
	if not c["graft"].is_empty():
		return "Wait for the move to finish."
	if int(c.get("swallowing", -1)) >= 0:
		return "It's swallowing."
	return ""


func compost(id: int) -> String:
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	var why: String = why_not_compost(c)
	if why != "":
		return why
	var got: int = compost_return(c)
	_command(f)
	f["plants"].erase(c)
	food += got
	stats["composted"] = int(stats["composted"]) + 1
	stats["compost_return"] = int(stats["compost_return"]) + got
	events.append({"fx": "composted", "id": id, "pos": c["pos"], "food": got, "floor": f["id"]})
	say("%s goes back into the soil: +%d Morsels. Its slot and upkeep are freed." % [c["name"], got])
	return ""


## 77.52: Nature Heal mends the colony too: Albi and every hurt plant on this floor get heal_hp (each clamped to its
## missing HP). Same cost and cooldown. Refused only when nothing on the floor is hurt.
func hurt_plants(f: Dictionary = {}) -> Array:
	var ff: Dictionary = fl() if f.is_empty() else f
	return ff["plants"].filter(func(c: Dictionary) -> bool: return float(c["hp"]) < float(c["max_hp"]) - 0.001)


func why_not_heal() -> String:
	var m: Dictionary = cfg["mage"]
	if phase != "play":
		return "Albi is gone."
	if mage_mana < float(m["heal_cost"]):
		return "Not enough Mage Mana (%d needed)." % int(m["heal_cost"])
	if heal_cd > 0.0:
		return "Nature Heal recharging (%.1f s)." % heal_cd
	if float(albi["hp"]) >= float(albi["max_hp"]) and hurt_plants().is_empty():
		return "Nothing is hurt."
	return ""


func nature_heal() -> String:
	var why: String = why_not_heal()
	if why != "":
		return why
	var m: Dictionary = cfg["mage"]
	var f: Dictionary = fl()
	_command(f)
	mage_mana -= float(m["heal_cost"])
	heal_cd = float(m["heal_cooldown"])
	var amt: float = float(m["heal_hp"])
	var albi_gain: float = minf(float(albi["max_hp"]) - float(albi["hp"]), amt)
	albi["hp"] = float(albi["hp"]) + albi_gain
	var healed: Array = []
	for c: Dictionary in hurt_plants(f):
		var g: float = minf(float(c["max_hp"]) - float(c["hp"]), amt)
		c["hp"] = float(c["hp"]) + g
		healed.append({"id": c["id"], "pos": c["pos"], "hp": g})
		events.append({"fx": "plant_healed", "id": c["id"], "pos": c["pos"], "hp": g, "floor": f["id"]})
	events.append({"fx": "nature_heal", "albi": albi_gain, "plants": healed.size()})
	stats["plants_healed"] = int(stats.get("plants_healed", 0)) + healed.size()
	say("The Mage channels Nature Heal (%d Mage Mana): %s." % [int(m["heal_cost"]), ("Albi and %d plant%s mend" % [healed.size(), "" if healed.size() == 1 else "s"]) if healed.size() > 0 and albi_gain > 0.0 else ("%d plant%s mend" % [healed.size(), "" if healed.size() == 1 else "s"] if healed.size() > 0 else "Albi mends")])
	return ""


## 77.51: Needle Cactus is always listed in a grown sprout's Evolve tray; until a Cactus Tank has been grown it shows
## locked with the reason instead of being hidden.
func _relevant_branch(c: Dictionary, br: String) -> bool:
	return true if br in ["needle", "wide_maw"] else super._relevant_branch(c, br)


func why_not_branch(c: Dictionary, br: String) -> String:
	var why: String = super.why_not_branch(c, br)
	if br == "needle" and why == "Not discovered yet.":
		return "Grow a Tank first (a Cactus Tank unlocks the Needle)."
	return why


## 77.50: Compost and Sell are one action (one confirmation, one return). Sell routes to compost.
func why_not_sell(c: Dictionary) -> String:
	return why_not_compost(c)


func sell(id: int) -> String:
	return compost(id)


## 77.69: below B1F the objective follows the stability check and the descent rule.
func objective() -> String:
	var f: Dictionary = fl()
	if phase != "play" or String(f["id"]) == "b1f":
		return super.objective()
	if not f["stability"].is_empty() and f["stability"].get("result", "") == "":
		if float(f["stability"].get("measure_from", -1.0)) < 0.0:
			return "Hands off: waiting for contact"
		return "Hands off: holding %d%%" % roundi(stability_progress(f) * 100.0)
	if f["cleared"]:
		return "Descend when ready" if next_floor_id() != "" else "The deepest floor holds"
	if can_start_stability() == "":
		return "Run the hands-off stability check"
	var base: String = super.objective()
	if base != "" and String(f["id"]) == "b2f":
		return base
	return {"b3f": "Cover both approaches", "b4f": "Stop the heavies, catch the runners"}.get(String(f["id"]), "Grow the colony")


# ======================= dodge and accuracy (77.69, live) =======================
## rt_balance_v7.json dodge. Every eligible attack rolls exactly once at release (the base classes call
## hit_check from Albi's bite, plant melee, Needle shots and committed strikes). A miss deals no damage and
## skips crits / on-hit effects. Corpse drags and Heartbud are never rolled.

func dodge_cfg() -> Dictionary:
	return cfg.get("dodge", {})


func dodge_on() -> bool:
	return bool(dodge_cfg().get("enabled", false))


func base_dodge(kind: String) -> float:
	return float(dodge_cfg().get("kinds", {}).get(kind, {}).get("dodge", 0.0))


func is_evasive_kind(kind: String) -> bool:
	return bool(dodge_cfg().get("kinds", {}).get(kind, {}).get("evasive", false))


func floor_dodge_rule(fid: String) -> Dictionary:
	return dodge_cfg().get("floors", {}).get(fid, {})


## The dodge this mob has right now: its kind's base, plus the floor's add, halved (lit_mult) in B1F grate light.
func live_dodge(f: Dictionary, e: Dictionary) -> float:
	if e.has("dodge_override"):
		return float(e["dodge_override"])
	var d: float = base_dodge(String(e["kind"]))
	if d <= 0.0:
		return 0.0
	var rule: Dictionary = floor_dodge_rule(String(f["id"]))
	d += float(rule.get("add", 0.0))
	if float(rule.get("lit_mult", 1.0)) != 1.0 and is_lit(f, e["pos"]):
		d *= float(rule["lit_mult"])
	return clampf(d, 0.0, float(dodge_cfg().get("max_dodge", 0.6)))


## Share of dodge removed (0..1): Keen Eye for Albi, Steady Aim for every plant.
func live_accuracy(who: Variant) -> float:
	var id: String = "keen_eye" if who is String else "steady_aim"
	if not upg.has(id):
		return 0.0
	return float(sheet(id, rank(id))) / 100.0


func live_hit_chance(f: Dictionary, e: Dictionary, who: Variant) -> float:
	var d: float = live_dodge(f, e)
	if d <= 0.0:
		return 1.0
	return maxf(float(dodge_cfg().get("hit_floor", 0.5)), 1.0 - d * (1.0 - live_accuracy(who)))


func hit_check(f: Dictionary, e: Dictionary, who: Variant) -> bool:
	if not dodge_on():
		return true
	var p: float = live_hit_chance(f, e, who)
	if p >= 1.0:
		return true
	var key: String = "albi" if who is String else "p%d" % int((who as Dictionary).get("id", -1))
	var hit: bool = dodge_rng.randf() < p
	stats["rolls"] = int(stats.get("rolls", 0)) + 1
	if hit:
		miss_streaks[key] = 0
	else:
		stats["dodges"] = int(stats.get("dodges", 0)) + 1
		miss_streaks[key] = int(miss_streaks.get(key, 0)) + 1
		stats["max_miss_streak"] = maxi(int(stats.get("max_miss_streak", 0)), int(miss_streaks[key]))
		events.append({"fx": "dodged", "pos": e["pos"], "floor": f["id"], "who": key})
	return hit


# ======================= floors (77.47) =======================

func _new_floor(id: String, label: String) -> Dictionary:
	var f: Dictionary = super._new_floor(id, String(cfg.get("floor_labels", {}).get(id, label)))
	var ss: Dictionary = cfg.get("starter_seed", {})
	if bool(ss.get("enabled", false)) and id in (ss.get("floors", []) as Array):
		f["free_seed"] = 1  # 77.70: one free Common Sprout on first entry (floors are created once)
	if bounds != null:
		_snap_floor(f)
	return f


## The defined progression: B1F -> B2F (stability check + descend). "" when there is no rule from this floor.
func next_floor_rule(id: String) -> String:
	var v: Variant = cfg.get("floor_progression", {}).get(id, null)
	return "" if v == null else String(v)


## Review / debug floor selector (Shift+1/2/3). Not progression: it marks the run as debug, keeps Albi, drops any
## vine claims, and opens the floor fresh if it doesn't exist yet. Garden floors keep simulating as before.
func debug_goto_floor(id: String) -> String:
	if phase != "play":
		return "Albi is gone."
	if not cfg["arrivals"].has(id):
		return "No such floor."
	if String(fl()["id"]) == id:
		return ""
	if not meal.is_empty():
		release_meal("floor change")
	release_fetches("floor change")
	if not meal.is_empty():
		meal = {}  # past the swallow: the meal was already paid
		albi["swallowing"] = -1
	var idx: int = -1
	for i in floors.size():
		if String(floors[i]["id"]) == id:
			idx = i
	if idx < 0:
		floors.append(_new_floor(id, id.to_upper()))
		idx = floors.size() - 1
	cur = idx
	seen["debug_floor"] = true
	stats["debug_floor_jumps"] = int(stats.get("debug_floor_jumps", 0)) + 1
	events.append({"fx": "debug_floor", "id": id})
	say("Review: %s (debug floor selector, not progression)." % String(fl()["label"]))
	return ""


# ======================= save / load =======================

# ---------------- 77.60 committed strikes: Needle Cactus and Wide Maw (8-direction art) ----------------
## These two plants attack on their art's release frame instead of the instant the cooldown is ready: the
## cooldown commits one strike (facing locks toward the target), the effect resolves exactly once at
## strike8d.<sp>.release s with the existing rules (Needle: a projectile from the facing's muzzle, flown and
## landed by the existing shot logic; Wide Maw: the existing melee target / reach / damage rules), and the strike
## clears at .length s. A plant that dies, starts a Move, evolves or is composted drops its strike unresolved.
## Hits don't interrupt a strike (current rules: plant attacks aren't interrupted). After evolving into one of
## them, the plant waits out its evolution clip (.evolve s) before its first attack. Deterministic: sim clock.

func strike_cfg(sp: String) -> Dictionary:
	return (cfg.get("strike8d", {}) as Dictionary).get(sp, {})


func default_facing() -> int:
	return int(cfg.get("strike8d", {}).get("default_facing", 0))


## 0 east, 1 north_east, 2 north ... 7 south_east: plant -> target as seen on the 50 deg camera.
func facing_to(from: Vector2, to: Vector2) -> int:
	var v := Vector2(to.x - from.x, (to.y - from.y) * float(cfg.get("strike8d", {}).get("cam_s", 0.766)))
	if v.length() < 0.001:
		return default_facing()
	return posmod(int(round(atan2(-v.y, v.x) / (PI / 4.0))), 8)


func facing_of(c: Dictionary) -> int:
	return int(c.get("facing", default_facing()))


func _melee(f: Dictionary, c: Dictionary, i: int, end: Dictionary, power: float) -> void:
	if strike_cfg(String(c["species"])).is_empty():
		super._melee(f, c, i, end, power)
		return
	_strike_ready(f, c, i, end, power)


func _ranged(f: Dictionary, c: Dictionary, i: int, end: Dictionary, power: float) -> void:
	if strike_cfg(String(c["species"])).is_empty():
		super._ranged(f, c, i, end, power)
		return
	_strike_ready(f, c, i, end, power)


## Valid targets now under the existing rules: melee = within reach (nearest first); ranged = nearest in range.
func _strike_targets(f: Dictionary, c: Dictionary, at: Vector2) -> Array:
	var pc: Dictionary = unit_pc(c)
	if String(pc.get("kind", "")) == "ranged":
		var e: Dictionary = _nearest_enemy(f, at, float(pc["range"]))
		return [] if e.is_empty() else [e]
	var cand: Array = []
	for e: Dictionary in f["enemies"]:
		if at.distance_to(e["pos"]) - float(e["radius"]) * 0.5 <= float(pc["reach"]):
			cand.append(e)
	cand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_to(a["pos"]) < at.distance_to(b["pos"]))
	return cand


func _strike_ready(f: Dictionary, c: Dictionary, i: int, end: Dictionary, power: float) -> void:
	if float(c.get("evolve_left", 0.0)) > 0.0:
		return  # evolution clip still playing: no attacks
	# 77.63: during a Move both ends strike under the existing graft rules (each end's own strength, gated by
	# min_strength_to_fire in the caller); the origin's strike lives in strike_src, the destination's in strike
	var key: String = "strike_src" if String(end["end"]) == "source" else "strike"
	if not (c.get(key, {}) as Dictionary).is_empty():
		c["targets"][i] = int(c[key]["target"])
		return  # one committed strike per end at a time
	var cand: Array = _strike_targets(f, c, end["pos"])
	if cand.is_empty():
		return
	var e: Dictionary = cand[0]
	c["targets"][i] = e["id"]
	if key == "strike":
		c["facing"] = facing_to(end["pos"], e["pos"])  # idle turns toward its target between strikes (the destination's, mid-Move)
	if c["timers"][i] > 0.0:
		return
	c["timers"][i] = float(unit_pc(c)["cooldown"])
	stats["strikes"] = int(stats.get("strikes", 0)) + 1
	c["strike_no"] = int(c.get("strike_no", 0)) + 1
	var fc: int = facing_to(end["pos"], e["pos"])
	c[key] = {"t": 0.0, "target": int(e["id"]), "facing": fc, "power": power, "done": false, "no": int(c["strike_no"]), "fresh": true, "end": String(end["end"])}
	events.append({"fx": "strike_start", "id": c["id"], "floor": f["id"], "species": c["species"], "facing": fc, "target": int(e["id"]), "no": int(c["strike_no"]), "end": String(end["end"]), "power": power})
	_engage(f)


func _advance_strikes(f: Dictionary, dt: float) -> void:
	for c: Dictionary in f["plants"].duplicate():
		if float(c.get("evolve_left", 0.0)) > 0.0:
			c["evolve_left"] = maxf(0.0, float(c["evolve_left"]) - dt)
		for key: String in ["strike", "strike_src"]:
			if not f["plants"].has(c):
				break
			var st: Dictionary = c.get(key, {})
			if st.is_empty() or is_dormant(c):
				continue
			var sc: Dictionary = strike_cfg(String(c["species"]))
			if sc.is_empty():
				c[key] = {}
				continue
			if bool(st.get("fresh", false)):
				st["fresh"] = false  # committed this tick: its clock starts with the next tick, like the clip on screen
				continue
			st["t"] = float(st["t"]) + dt
			if not bool(st["done"]) and float(st["t"]) >= float(sc["release"]) - 0.0001:
				st["done"] = true  # latched before resolving: the effect can only happen once per strike
				_resolve_strike(f, c, st)
				if not f["plants"].has(c):
					break
			if float(st["t"]) >= float(sc["length"]) - 0.0001:
				c[key] = {}


## Where a strike's end stands now: the origin (c.pos) for the source end, the destination while moving, else c.pos.
func strike_pos(c: Dictionary, st: Dictionary) -> Vector2:
	if String(st.get("end", "only")) == "dest" and not c["graft"].is_empty():
		return c["graft"]["to"]
	return c["pos"]


func _resolve_strike(f: Dictionary, c: Dictionary, st: Dictionary) -> void:
	var pc: Dictionary = unit_pc(c)
	var at: Vector2 = strike_pos(c, st)
	var cand: Array = _strike_targets(f, c, at)
	var e: Dictionary = {}
	for e2: Dictionary in cand:
		if int(e2["id"]) == int(st["target"]):
			e = e2  # the committed target, if it is still valid
	if e.is_empty() and not cand.is_empty():
		e = cand[0]  # it left or died: the nearest valid target instead (existing targeting)
	stats["strike_effects"] = int(stats.get("strike_effects", 0)) + 1
	if e.is_empty():
		stats["strike_misses"] = int(stats.get("strike_misses", 0)) + 1
		events.append({"fx": "strike_miss", "id": c["id"], "floor": f["id"], "species": c["species"], "facing": int(st["facing"]), "no": int(st["no"])})
		return
	var power: float = float(st["power"])
	if String(pc.get("kind", "")) == "ranged":
		var mz: Array = strike_cfg(String(c["species"]))["muzzles_ground"][int(st["facing"])]
		var from: Vector2 = at + Vector2(float(mz[0]), float(mz[1]))
		var d: float = from.distance_to(e["pos"])
		f["shots"].append({"from": from, "target": e["id"], "dmg": float(pc["damage"]) * power * attack_mult(c, e), "eta": d / float(pc["shot_speed"]),
				"plant": c["id"], "end": String(st.get("end", "only")), "to": e["pos"], "no": int(st["no"]), "hit": hit_check(f, e, c)})
		events.append({"fx": "spit", "pos": from, "to": e["pos"], "end": String(st.get("end", "only")), "power": power, "id": c["id"], "floor": f["id"], "muzzle": true, "facing": int(st["facing"]), "no": int(st["no"]), "root": at})
		return
	events.append({"fx": "plant_bite", "id": c["id"], "pos": e["pos"], "floor": f["id"], "end": String(st.get("end", "only")), "species": c["species"], "facing": int(st["facing"]), "no": int(st["no"]), "contact": true, "power": power, "root": at})
	if not hit_check(f, e, c):
		return  # dodged at release (pilot only)
	events.append({"fx": "strike_hit", "id": c["id"], "floor": f["id"], "no": int(st["no"]), "species": c["species"]})
	var was: bool = f["enemies"].has(e)
	_hurt(f, e, float(pc["damage"]) * power * attack_mult(c, e), "plant")
	if was and not f["enemies"].has(e):
		c["kills"] = int(c["kills"]) + 1


func _drop_strike(c: Dictionary, why: String, key: String = "strike") -> void:
	if not (c.get(key, {}) as Dictionary).is_empty():
		stats["strikes_dropped"] = int(stats.get("strikes_dropped", 0)) + 1
		events.append({"fx": "strike_drop", "id": c["id"], "why": why, "no": int(c[key]["no"]), "end": String(c[key].get("end", "only"))})
	c[key] = {}


## A committed Needle projectile that lands reports strike_hit (the existing shot logic does the flight and damage).
func _shots(f: Dictionary, dt: float) -> void:
	var due: Array = []
	for sh: Dictionary in f["shots"]:
		if sh.has("no") and float(sh["eta"]) - dt <= 0.0 and bool(sh.get("hit", true)):
			for e: Dictionary in f["enemies"]:
				if int(e["id"]) == int(sh["target"]):
					due.append(sh)
	super._shots(f, dt)
	for sh2: Dictionary in due:
		events.append({"fx": "strike_hit", "id": sh2["plant"], "floor": f["id"], "no": int(sh2["no"]), "ranged": true})


func _become(f: Dictionary, c: Dictionary, species: String) -> void:
	_drop_strike(c, "evolved")
	_drop_strike(c, "evolved", "strike_src")
	var sc: Dictionary = strike_cfg(species)
	if not sc.is_empty():
		# evolution facing: toward the current target when there is one, else the default
		var t: Dictionary = {}
		for tid in c.get("targets", []):
			for e: Dictionary in f["enemies"]:
				if int(e["id"]) == int(tid):
					t = e
		c["facing"] = facing_to(c["pos"], t["pos"]) if not t.is_empty() else default_facing()
		c["evolve_left"] = float(sc["evolve"])
	super._become(f, c, species)
	var hb: float = micro_hp_bonus(c)  # 77.66: the unit's own HP ranks that its new form still lists
	if hb > 0.0:
		var fr: float = float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
		c["max_hp"] = float(c["max_hp"]) + hb
		c["hp"] = maxf(1.0, float(c["max_hp"]) * fr)
	if not sc.is_empty():
		for k in range(events.size() - 1, -1, -1):
			if String(events[k]["fx"]) == "evolved" and int(events[k].get("id", -1)) == int(c["id"]):
				events[k]["facing"] = int(c["facing"])
				break


## Wide Maw is a first branch of a grown Common Sprout (77.60), offered right after the Cactus Tank.
func evolve_options(c: Dictionary) -> Array:
	var out: Array = super.evolve_options(c)
	if c.is_empty() or float(c["grow"]) < 1.0 or String(c["species"]) != "sprout" or not cfg["branches"].has("wide_maw"):
		return out
	var at: int = out.size()
	for k in out.size():
		if String(out[k]["id"]) == "tank":
			at = k + 1
	out.insert(at, {"id": "wide_maw", "label": String(cfg["plants"]["wide_maw"]["label"]), "cost": "%d ENERGY" % int(cfg["branches"]["wide_maw"]["cost"]),
			"sub": "BITER", "why": why_not_branch(c, "wide_maw"), "kind": "branch"})
	return out


func save_state() -> Dictionary:
	var st: Dictionary = super.save_state()
	st["v"] = 7
	st["fetches"] = fetches.duplicate(true)
	st["upkeep_left"] = upkeep_left
	st["variant_seed"] = variant_seed
	st["dodge_rng"] = dodge_rng.state
	return st


func load_state(st: Dictionary) -> void:
	super.load_state(st)
	for id: String in tile_ids():
		if not ranks.has(id):
			ranks[id] = 0
	fetches = (st.get("fetches", []) as Array).duplicate(true)
	upkeep_left = float(st.get("upkeep_left", cfg["upkeep"]["first_due"]))
	variant_seed = int(st.get("variant_seed", hash([int(cfg.get("vermin_variants", {}).get("seed", 0)), 1])))
	dodge_rng.state = int(st.get("dodge_rng", dodge_rng.state))
	for k: String in ["rolls", "dodges", "max_miss_streak", "deferred_spawns", "boundary_clips", "upkeep_paid", "upkeep_missed", "composted", "compost_return", "graft_refunds", "fetches", "promoted"]:
		if not stats.has(k):
			stats[k] = 0
	navs.clear()
	for f: Dictionary in floors:
		_snap_floor(f)
		for e: Dictionary in f["enemies"]:
			if not e.has("aware"):
				e["aware"] = true  # mobs from older saves were already hunting
			if String(e["kind"]) == "big_rat":  # 77.49: the big rat is gone; old saves get a plain rat
				e["kind"] = "rat"
				e["hp"] = minf(float(e["hp"]), float(cfg["prey"]["rat"]["hp"]))
				if e.has("radius"):
					e["radius"] = float(cfg["prey"]["rat"]["radius"])
		for b: Dictionary in f["bodies"]:
			if String(b.get("kind", "")) == "big_rat":
				b["kind"] = "rat"
		for c: Dictionary in f["plants"]:
			if not c.has("invested"):
				c["invested"] = int(cfg["plants"].get(String(c["species"]), {}).get("cost", 0))
	_apply_upgrades(false)
