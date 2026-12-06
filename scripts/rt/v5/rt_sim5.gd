class_name RtSim5
extends RtSim4
## Rootvine corpse retrieval (rootvine pack + range demo) on top of RtSim4 (dock, Bulb, upgrade grid).
## The simulation owns every gameplay fact:
##  - routing: an A* grid (native px, rt_balance_v5.rootvine.nav) per floor. A route is
##    socket -> that socket's staging grip -> grid waypoints -> corpse. Reach is the routed length (the same
##    polyline the vine extends along and drags back on). Long Vine rank picks the reach; the top rank is
##    map-wide (any corpse with a valid route).
##  - claim: the nearest-by-route unclaimed corpse within reach, over the three sockets (left / right /
##    front). Unreachable / too-far corpses are flagged (b.rv = "noroute" | "far") for the view.
##  - meal phases: extend (grow speed) -> grip -> drag (drag speed, independent of range; the corpse's real
##    position moves with the grip) -> local (the authored close-up clip, from tick 29 after a drag or tick 0
##    for a corpse already at the staging grip) -> at local tick 55 (prey clear) the confirmed swallow pays once
##    and digestion starts -> rest of the clip -> chew (Quick Chew halves it) -> gulp (visual beat) -> done.
##  - an enemy in bite reach holds the meal at any phase (as before). If the corpse disappears the meal is
##    cancelled; release_meal() drops the claim and leaves the corpse where the vine left it.

const DATA_V5: String = "res://data/rt_balance_v5.json"
const SOCKETS: Array = ["left", "right", "front"]

var navs: Dictionary = {}  # floor id -> AStarGrid2D
## Feeding presentation profile (77.41 A/B): "v5" (the 96-frame close-up clip + chew + gulp, default) or "pld"
## (Polite Little Diner: 106-tick retimed score with its own cheek bump and gulp). The profile only sets clip
## lengths and the art's prey-clear tick; claim, holds, release, the single payout and digestion are shared.
var feed_variant: String = "v5"  # "v5" | "pld" | "auto" (PLD on the authored routes in rootvine.pld_routes, v5 elsewhere)
var force_socket: String = ""  # tests: restrict the claim to one socket
var _retarget: float = 0.0
var rv_log: Array = []


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(balance if not balance.is_empty() else _load(DATA_V5), seed, inherited)
	feed_variant = String(cfg["rootvine"].get("default_feed", "v5"))


## The profile a new claim gets: "auto" picks PLD only on its authored routes (rat-left), v5 elsewhere.
func resolve_variant(kind: String, sock: String) -> String:
	if feed_variant != "auto":
		return feed_variant
	var key: String = "%s_%s" % ["roach" if kind.contains("roach") else "rat", sock]
	return "pld" if (rv().get("pld_routes", []) as Array).has(key) else "v5"


## Albi's body frame in the close-up right now (-1 outside it). Body frames >= mouth_commit_frame have the mouth
## opening on the prey: past that point a defensive bite can't be drawn, so it is not given the readable hold.
func close_up_body_frame() -> int:
	if meal.is_empty() or String(meal["phase"]) != "local":
		return -1
	var k: int = int(meal["tick"])
	return int(PldScore.local(k)["body"]) if String(meal.get("variant", "v5")) == "pld" else k


func close_up_pre_commit() -> bool:
	var b: int = close_up_body_frame()
	return b >= 0 and b < int(rv().get("mouth_commit_frame", 40))


func rv() -> Dictionary:
	return cfg["rootvine"]


## Timing for the meal's own profile (a meal keeps the profile it was claimed with).
func prof(v: String = "") -> Dictionary:
	var id: String = v if v != "" else (String(meal.get("variant", feed_variant)) if not meal.is_empty() else feed_variant)
	var c: Dictionary = rv()
	if id == "pld":
		var p: Dictionary = c["variants"]["pld"]
		return {"id": "pld", "local": int(p["local_ticks"]), "handoff": int(p["handoff_tick"]), "clear": int(p["prey_clear"]),
				"chew": (p["quick_cheek_poses"] as Array).size() if rank("quick_chew") > 0 else (p["cheek_poses"] as Array).size(),
				"gulp": (p["gulp_poses"] as Array).size()}
	return {"id": "v5", "local": int(c["feed_ticks"]), "handoff": int(c["handoff_frame"]), "clear": int(c["prey_clear"]),
			"chew": phase_ticks("chew"), "gulp": int(c["gulp_ticks"])}


# ---------- coordinates ----------

func native_to_ground(n: Vector2) -> Vector2:
	var h: Vector2 = Vector2(cfg["world"]["heart"][0], cfg["world"]["heart"][1])
	return Vector2(h.x + (n.x - 240.0) * 4.0, h.y + (n.y - 166.0) * 4.0 / 0.766)


func socket_native(s: String) -> Vector2:
	var a: Array = rv()["socket_native"][s]
	return Vector2(a[0], a[1])


func stage_native(s: String) -> Vector2:
	var a: Array = rv()["stage_native"][s]
	return Vector2(a[0], a[1])


# ---------- navigation ----------

func nav_for(f: Dictionary) -> AStarGrid2D:
	var id: String = f["id"]
	if navs.has(id):
		return navs[id]
	var gs: int = int(rv()["grid"])
	var nd: Dictionary = rv()["nav"].get(id, rv()["nav"]["b1f"])
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, 480 / gs + 1, 270 / gs + 1)
	a.cell_size = Vector2(gs, gs)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	a.update()
	var fr: Array = nd["floor"]
	for x in range(a.region.size.x):
		for y in range(a.region.size.y):
			var c := Vector2(x * gs, y * gs)
			var solid: bool = c.x < float(fr[0]) or c.y < float(fr[1]) or c.x > float(fr[2]) or c.y > float(fr[3])
			for w: Array in nd["walls"]:
				if c.x >= float(w[0]) - gs and c.x <= float(w[2]) + gs and c.y >= float(w[1]) - gs and c.y <= float(w[3]) + gs:
					solid = true
			if solid:
				a.set_point_solid(Vector2i(x, y))
	navs[id] = a
	return a


func is_walkable(f: Dictionary, n: Vector2) -> bool:
	var a: AStarGrid2D = nav_for(f)
	var c := Vector2i((n / float(rv()["grid"])).round())
	return a.is_in_boundsv(c) and not a.is_point_solid(c)


## Native polyline socket -> staging grip -> waypoints -> corpse (empty when there is no legal route).
func route_to(f: Dictionary, corpse_n: Vector2, sock: String) -> PackedVector2Array:
	var stage: Vector2 = stage_native(sock)
	var path := PackedVector2Array([socket_native(sock), stage])
	if corpse_n.distance_to(stage) <= float(rv()["local_snap"]):
		return path
	var a: AStarGrid2D = nav_for(f)
	var gs: float = float(rv()["grid"])
	var tgt := Vector2i((corpse_n / gs).round())
	var st := Vector2i((stage / gs).round())
	if not a.is_in_boundsv(tgt) or a.is_point_solid(tgt):
		return PackedVector2Array()
	var cells: Array[Vector2i] = a.get_id_path(st, tgt)
	if cells.is_empty():
		return PackedVector2Array()
	for i in cells.size():
		var corner: bool = i == 0 or i == cells.size() - 1
		if not corner:
			corner = cells[i] - cells[i - 1] != cells[i + 1] - cells[i]
		if corner:
			var c := Vector2(cells[i]) * gs
			if c != path[-1]:
				path.append(c)
	if path[-1] != corpse_n:
		path.append(corpse_n)
	return path


func route_length(path: PackedVector2Array) -> float:
	var d: float = 0.0
	for i in range(1, path.size()):
		d += path[i - 1].distance_to(path[i])
	return d


func vine_range() -> float:
	var r: Array = rv()["range_by_rank"]
	var v: float = float(r[clampi(rank("long_vine"), 0, r.size() - 1)])
	return INF if v < 0.0 else v


func drag_speed() -> float:
	return float(rv()["drag_speed"]) * sheet("quick_pull", rank("quick_pull")) / sheet("quick_pull", 0)


## Best route for a corpse over the allowed sockets: {sock, path, reach} or {} with b.rv flagged.
func best_route(f: Dictionary, b: Dictionary) -> Dictionary:
	var n: Vector2 = native_of(b["pos"])
	var best: Dictionary = {}
	var any: bool = false
	for sock: String in SOCKETS:
		if force_socket != "" and sock != force_socket:
			continue
		var p: PackedVector2Array = route_to(f, n, sock)
		if p.is_empty():
			continue
		any = true
		var L: float = route_length(p)
		if best.is_empty() or L < float(best["reach"]):
			b["rv_sock"] = sock
		if best.is_empty() or L < float(best["reach"]):
			best = {"sock": sock, "path": p, "reach": L}
	if not any:
		b["rv"] = "noroute"
		return {}
	if float(best["reach"]) > vine_range():
		b["rv"] = "far"
		b["rv_reach"] = float(best["reach"])
		return {}
	b["rv"] = "ok"
	b["rv_reach"] = float(best["reach"])
	return best


## Route flags (ok / far / noroute + predicted socket) for every unclaimed corpse; the view draws a corpse with
## its predicted socket's ground sprite, so the claim does not swap its art.
func _flag_bodies(f: Dictionary) -> void:
	for b: Dictionary in f["bodies"]:
		if not b["claimed"]:
			best_route(f, b)


func _kill(f: Dictionary, e: Dictionary, by: String) -> Dictionary:
	var b: Dictionary = super._kill(f, e, by)
	if is_same(f, fl()):
		best_route(f, b)
	return b


# ---------- feeding (replaces RtSim3's pull/entry/chew/gulp) ----------

func _albi_act(f: Dictionary, dt: float) -> void:
	albi["timer"] = maxf(0.0, float(albi["timer"]) - dt)
	digest_left = maxf(0.0, digest_left - dt)
	_retarget -= dt
	var look: bool = _retarget <= 0.0
	if look:
		_retarget = float(rv()["retarget_every"])
		_flag_bodies(f)
	var heart: Vector2 = f["heart"]
	if not meal.is_empty() and int(meal.get("bite_hold", 0)) > 0:
		meal["bite_hold"] = int(meal["bite_hold"]) - 1  # the readable defensive bite runs on the sim clock
	var e: Dictionary = _nearest_enemy(f, heart, float(albi["reach"]))
	if not e.is_empty():
		albi["target"] = e["id"]
		if albi["timer"] <= 0.0:
			albi["timer"] = float(albi["cooldown"])
			stats["albi_bites"] += 1
			events.append({"fx": "albi_bite", "pos": e["pos"]})
			if close_up_pre_commit():
				# close-up held before the mouth opens: the bite plays in full (24 ticks) and the meal
				# resumes from this same frame after it, even if the enemy dies first
				meal["bite_hold"] = int(rv().get("bite_recover_ticks", 24))
				stats["defensive_bites"] = int(stats.get("defensive_bites", 0)) + 1
				events.append({"fx": "defensive_bite", "id": meal["id"], "tick": meal["tick"]})
			_engage(f)
			if hit_check(f, e, "albi"):  # pilot: one roll per bite; crit only after a landed hit
				var dmg: float = float(albi["damage"]) * attack_mult("albi", e)
				var cc: float = float(_effect_value("serrated_teeth", rank("serrated_teeth"))) / 100.0
				if cc > 0.0 and rng.randf() < cc:
					dmg *= float(_effect_value("crushing_bite", rank("crushing_bite")))
					stats["crits"] = int(stats.get("crits", 0)) + 1
					events.append({"fx": "crit", "pos": e["pos"]})
				var was: bool = f["enemies"].has(e)
				_hurt(f, e, dmg, "albi")
				if was and not f["enemies"].has(e):
					stats["albi_kills"] += 1
		if not meal.is_empty():
			stats["meal_hold_ticks"] = int(stats.get("meal_hold_ticks", 0)) + 1
			meal["held"] = true
		return  # a bite holds the meal (any phase)
	albi["target"] = -1
	if meal.is_empty():
		if digest_left > 0.0 or not look:
			return
		_try_claim(f)
		return
	_advance_meal(f, dt)


func _try_claim(f: Dictionary) -> void:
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
	if pick.is_empty():
		return
	pick_b["claimed"] = true
	var path: PackedVector2Array = pick["path"]
	var arr: Array = []
	for p: Vector2 in path:
		arr.append([p.x, p.y])
	meal = {"id": int(pick_b["id"]), "kind": pick_b["kind"], "sock": pick["sock"], "path": arr, "reach": float(pick["reach"]),
			"phase": "extend", "tick": 0, "ext": 0.0, "drag": 0.0, "grip_t": 0.0, "variant": resolve_variant(String(pick_b["kind"]), String(pick["sock"])),
			"bite_hold": 0, "held": false, "look": int(pick_b.get("look", 0))}
	albi["swallowing"] = int(pick_b["id"])
	albi["swallow_left"] = 1.0
	var travel := meal_travel()
	if travel.drag_distance() <= 0.0001:
		meal["phase"] = "local"
		meal["tick"] = 0
	rv_log.append({"t": t, "what": "claim", "id": meal["id"], "sock": meal["sock"], "reach": meal["reach"], "phase": meal["phase"]})
	events.append({"fx": "swallow_start", "pos": pick_b["pos"], "who": "albi"})


func meal_travel() -> RootvineTravel:
	var pts := PackedVector2Array()
	for a: Array in meal["path"]:
		pts.append(Vector2(a[0], a[1]))
	return RootvineTravel.new(pts)


func _advance_meal(f: Dictionary, dt: float) -> void:
	if int(meal.get("bite_hold", 0)) > 0:
		meal["held"] = true
		return  # finishing the defensive bite; the close-up stays on its held frame
	meal["held"] = false
	var body: Dictionary = _body_by_id(f, int(meal["id"]))
	var paid: bool = stats["paid_ids"].has(int(meal["id"]))
	if body.is_empty() and not paid:
		rv_log.append({"t": t, "what": "cancel", "id": meal["id"]})
		meal = {}
		albi["swallowing"] = -1
		return
	var tr: RootvineTravel = meal_travel()
	var c: Dictionary = rv()
	var pr: Dictionary = prof()
	match String(meal["phase"]):
		"extend":
			meal["ext"] = minf(float(meal["ext"]) + float(c["grow_speed"]) * dt, tr.reach_distance())
			if float(meal["ext"]) >= tr.reach_distance() - 0.0001:
				_meal_to("grip")
		"grip":
			meal["grip_t"] = float(meal["grip_t"]) + dt
			if float(meal["grip_t"]) >= float(c["grip_time"]):
				_meal_to("drag")
		"drag":
			meal["drag"] = minf(float(meal["drag"]) + drag_speed() * dt, tr.drag_distance())
			var pts: PackedVector2Array = tr.during_drag(float(meal["drag"]))
			body["pos"] = native_to_ground(pts[-1])
			if float(meal["drag"]) >= tr.drag_distance() - 0.0001:
				body["pos"] = native_to_ground(stage_native(String(meal["sock"])))
				_meal_to("local", int(pr["handoff"]))
		"local":
			meal["tick"] = int(meal["tick"]) + 1
			if int(meal["tick"]) == int(pr["clear"]) and not paid:
				# confirmed swallow = the art's prey-clear frame 55: the single payout point
				_pay_swallow(f, body, float(cfg["albi"]["swallow_mult"]), 0.0, "albi")
				albi["swallowing"] = -1
				digest_left = float(cfg["feed"]["digest_time"])
				seen["meals"] = int(seen["meals"]) + 1
				rv_log.append({"t": t, "what": "swallow", "id": meal["id"]})
				events.append({"fx": "digest_start", "time": digest_left})
			if int(meal["tick"]) >= int(pr["local"]):
				_meal_to("chew")
		"chew":
			meal["tick"] = int(meal["tick"]) + 1
			if int(meal["tick"]) >= int(pr["chew"]):
				_meal_to("gulp")
		"gulp":
			meal["tick"] = int(meal["tick"]) + 1
			if int(meal["tick"]) >= int(pr["gulp"]):
				rv_log.append({"t": t, "what": "done", "id": meal["id"]})
				events.append({"fx": "meal_done", "id": meal["id"]})
				meal = {}


func _meal_to(ph: String, tick: int = 0) -> void:
	meal["phase"] = ph
	meal["tick"] = tick
	rv_log.append({"t": t, "what": ph, "id": meal["id"], "tick": tick})
	events.append({"fx": "meal_phase", "phase": ph, "id": meal["id"]})


## Drop the claim before the swallow: the corpse stays where the vine left it and can be claimed again.
func release_meal(why: String) -> void:
	if meal.is_empty() or String(meal["phase"]) in ["chew", "gulp"] or (String(meal["phase"]) == "local" and int(meal["tick"]) >= int(prof()["clear"])):
		return
	var b: Dictionary = _body_by_id(fl(), int(meal["id"]))
	if not b.is_empty():
		b["claimed"] = false
	rv_log.append({"t": t, "what": "release", "id": meal["id"], "why": why})
	events.append({"fx": "meal_release", "id": meal["id"], "why": why})
	meal = {}
	albi["swallowing"] = -1


## Visible vine (native polyline) for the view: growing tip during extend, the grip during drag.
func vine_points() -> PackedVector2Array:
	if meal.is_empty():
		return PackedVector2Array()
	var tr: RootvineTravel = meal_travel()
	match String(meal["phase"]):
		"extend":
			return tr.visible_root(float(meal["ext"]))
		"grip":
			return tr.visible_root(tr.reach_distance())
		"drag":
			return tr.during_drag(float(meal["drag"]))
	return PackedVector2Array()


func grab_reach() -> float:
	return 0.0  # v5 measures reach along the route (vine_range); no radial grab circle


func walls(f: Dictionary) -> Array:
	return (rv()["nav"].get(String(f["id"]), {}) as Dictionary).get("walls", [])


func feed_frame() -> int:
	return -999  # the old feed runtime no longer plays meals in v5


func effect_text(id: String, at_rank: int = -1) -> String:
	if id == "long_vine":
		var r: int = rank(id) if at_rank < 0 else at_rank
		var arr: Array = rv()["range_by_rank"]
		var v: float = float(arr[clampi(r, 0, arr.size() - 1)])
		return "Map-wide vine" if v < 0.0 else "Vine reach %d px" % int(v)
	if id == "quick_pull":
		var r2: int = rank(id) if at_rank < 0 else at_rank
		return "Drag %d px/s" % int(round(float(rv()["drag_speed"]) * sheet(id, r2) / sheet(id, 0)))
	return super.effect_text(id, at_rank)


func descend() -> String:
	if not meal.is_empty():
		release_meal("descend")
	return super.descend()


func save_state() -> Dictionary:
	var st: Dictionary = super.save_state()
	st["feed_variant"] = feed_variant
	return st


func load_state(st: Dictionary) -> void:
	super.load_state(st)
	feed_variant = String(st.get("feed_variant", feed_variant))
