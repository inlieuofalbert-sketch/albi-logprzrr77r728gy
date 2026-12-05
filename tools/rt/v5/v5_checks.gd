extends SceneTree
## Acceptance checks for the rootvine retrieval prototype (RtSim5 + RedesignGame_v5).
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v5/v5_checks.gd
## Scenarios drive the real game scene's fixed 60 Hz step (g.sim_tick), so the view bookkeeping runs too.

const H := Vector2(960, 650)
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "7")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v5_test/hive.json"))
	g = load("res://scenes/rt/v5/RedesignGame_v5.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	g.paused = true
	t_routes_and_art()
	t_local_pickup()
	t_short_rejects_far_mapwide_retrieves()
	t_drag_speed_independent()
	t_unreachable()
	t_interrupted_drag()
	t_species_sockets()
	t_chew_variants()
	t_save_mid_drag()
	t_natural_kills()
	t_test_keys()
	print("\n%d ok, %d failed" % [ok, bad])
	var fa := FileAccess.open("res://docs/rt/v5/v5_checks_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	return true


func fresh(rank_lv: int = 0) -> RtSim5:
	g.new_run({})
	g.paused = true
	var s: RtSim5 = g.sim as RtSim5
	s.fl()["next_arrival"] = 999.0  # precondition: a quiet floor
	s.fl()["first_done"] = true
	s.ranks["long_vine"] = rank_lv
	s._apply_upgrades(false)
	return s


func ticks(k: int) -> void:
	for i in k:
		g.sim_tick()
		g.sim.events.clear()


func corpse(s: RtSim5, nat: Vector2, kind: String = "rat") -> Dictionary:
	var at: Vector2 = s.native_to_ground(nat)
	var e: Dictionary = s.spawn_at(kind, at)
	e["path_to"] = at
	s._kill(s.fl(), e, "test")
	var b: Dictionary = s.fl()["bodies"][-1]
	b["pos"] = at
	return b


## Run until the meal on body id ends (or limit); returns a timeline of phase entry ticks and the pay tick.
func run_meal(s: RtSim5, bid: int, limit: int = 60 * 40) -> Dictionary:
	var tl: Dictionary = {"pay_tick": -1, "pay_local": -1, "phases": {}, "food0": s.food, "drag_pos": []}
	var paid0: int = (s.stats["paid_ids"] as Array).count(bid)
	for i in limit:
		var ph: String = "" if s.meal.is_empty() else String(s.meal["phase"])
		g.sim_tick()
		var ph2: String = "" if s.meal.is_empty() else String(s.meal["phase"])
		if ph2 != ph and ph2 != "":
			tl["phases"][ph2] = i
		if ph2 == "drag":
			var b: Dictionary = s._body_by_id(s.fl(), bid)
			if not b.is_empty():
				tl["drag_pos"].append(s.native_of(b["pos"]))
		if tl["pay_tick"] < 0 and (s.stats["paid_ids"] as Array).count(bid) > paid0:
			tl["pay_tick"] = i
			tl["pay_local"] = int(s.meal["tick"]) if not s.meal.is_empty() else -1
			tl["pay_food"] = s.food - float(tl["food0"])
		s.events.clear()
		if tl["pay_tick"] >= 0 and s.meal.is_empty():
			tl["end"] = i
			break
	tl["pays"] = (s.stats["paid_ids"] as Array).count(bid)
	return tl


func seg_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	for k in 41:
		if r.has_point(a.lerp(b, k / 40.0)):
			return true
	return false


# ---------------------------------------------------------------------------

func t_routes_and_art() -> void:
	var s: RtSim5 = fresh()
	var okr: bool = true
	for sock: String in RtSim5.SOCKETS:
		var p: PackedVector2Array = s.route_to(s.fl(), s.stage_native(sock), sock)
		okr = okr and p.size() == 2 and p[0] == s.socket_native(sock) and p[1] == s.stage_native(sock)
	check(okr, "a corpse on a socket's staging grip routes as [socket, staging grip] (zero drag)")
	var art_ok: bool = true
	for sp: String in ["rat", "roach"]:
		for sock: String in RtSim5.SOCKETS:
			for layer: String in ["ground", "rear", "prey", "front"]:
				var t: Texture2D = load("res://art/rootvine_v1/%s/%s/%s.png" % [sp, sock, layer])
				art_ok = art_ok and t != null and (layer == "ground" or (t.get_width() == 1024 and t.get_height() == 1152))
	for nm: String in ["rat_body", "roach_body", "rat_mouth", "roach_mouth", "normal_chew", "quick_chew", "gulp", "settle"]:
		art_ok = art_ok and load("res://art/rootvine_v1/shared/%s.png" % nm) != null
	check(art_ok, "all six close-up routes (rear/prey/front 96-frame atlases + ground) and the shared body/mouth/chew/gulp/settle atlases load")
	# handoff continuity: ground.png == prey layer frames 0..28 for every route (the moving corpse = the local prey at the grip)
	var same: bool = true
	for sp: String in ["rat", "roach"]:
		for sock: String in RtSim5.SOCKETS:
			var gi: Image = (load("res://art/rootvine_v1/%s/%s/ground.png" % [sp, sock]) as Texture2D).get_image()
			var pi: Image = (load("res://art/rootvine_v1/%s/%s/prey.png" % [sp, sock]) as Texture2D).get_image()
			for fr: int in [0, 28]:
				var cell: Image = pi.get_region(Rect2i((fr % 8) * 128, (fr / 8) * 96, 128, 96))
				for y in 96:
					for x in 128:
						if gi.get_pixel(x, y) != cell.get_pixel(x, y):
							same = false
	check(same, "handoff art: every route's ground sprite is pixel-identical to its local prey at frames 0 and 28")


func t_local_pickup() -> void:
	var s: RtSim5 = fresh(0)
	var b: Dictionary = corpse(s, s.stage_native("left"))
	var bid: int = int(b["id"])
	ticks(20)
	check(not s.meal.is_empty() and s.meal["sock"] == "left" and s.meal["phase"] == "local" and int(s.meal["tick"]) <= 20, "local pickup: a corpse on the left staging grip is claimed at base range and goes straight to the close-up clip (from frame 0)")
	var s2: RtSim5 = fresh(0)
	var b2: Dictionary = corpse(s2, s2.stage_native("left"))
	var food0: float = s2.food
	var tl: Dictionary = run_meal(s2, int(b2["id"]))
	check(not tl["phases"].has("drag") and tl["pay_local"] == 55 and tl["pays"] == 1, "local pickup pays once at local frame 55 (prey clear), no drag")
	check(is_equal_approx(s2.food - food0, float(b2["swallow"]) * float(s2.cfg["albi"]["swallow_mult"])), "food awarded once (+%.1f)" % (s2.food - food0))
	var tchew: int = int(tl["phases"].get("chew", -1)) - int(tl["phases"].get("local", 0))
	check(tchew == 96 - 0 - 1 or tchew == 96 or tchew == 95, "the full 96-frame clip plays before the chew (%d ticks)" % tchew)
	check(tl.has("end") and int(tl["end"]) - int(tl["phases"]["gulp"]) in [26, 27], "gulp is a 27-tick visual beat after the chew")


func t_short_rejects_far_mapwide_retrieves() -> void:
	var far_n := Vector2(424, 194)  # the range demo's far target, beyond the stand-in rubble wall
	var s: RtSim5 = fresh(0)
	var b: Dictionary = corpse(s, far_n)
	ticks(60)
	check(s.meal.is_empty() and not b["claimed"] and b.get("rv", "") == "far", "short range (rank 0, %d px): the far corpse is rejected (route %d px)" % [int(s.vine_range()), int(b.get("rv_reach", 0))])
	s.ranks["long_vine"] = 2
	ticks(60)
	check(s.meal.is_empty() and b.get("rv", "") == "far", "long range (rank 2, %d px): still out of reach" % int(s.vine_range()))
	s.ranks["long_vine"] = 3
	ticks(30)
	check(not s.meal.is_empty() and int(s.meal["id"]) == int(b["id"]), "map-wide (rank 3): the same corpse is claimed (socket %s)" % s.meal.get("sock", "?"))
	var path: Array = s.meal["path"]
	var wall: Array = s.walls(s.fl())[0]
	var wr := Rect2(Vector2(wall[0], wall[1]), Vector2(float(wall[2]) - float(wall[0]), float(wall[3]) - float(wall[1])))
	var clear: bool = true
	for i in range(1, path.size()):
		if seg_hits_rect(Vector2(path[i - 1][0], path[i - 1][1]), Vector2(path[i][0], path[i][1]), wr):
			clear = false
	var straight: float = s.stage_native(String(s.meal["sock"])).distance_to(far_n)
	check(clear and path.size() > 3, "the route goes around the wall (%d points, no segment crosses it)" % path.size())
	check(float(s.meal["reach"]) > straight + 10.0, "reach is measured along the route (%d px) not straight-line (%d px)" % [int(s.meal["reach"]), int(straight)])
	var tl: Dictionary = run_meal(s, int(b["id"]))
	var dp: Array = tl["drag_pos"]
	var inside: bool = false
	for p: Vector2 in dp:
		if wr.has_point(p):
			inside = true
	check(dp.size() > 0 and not inside, "the dragged corpse follows the route back around the wall")
	var tr: RootvineTravel = RootvineTravel.new(PackedVector2Array(path.map(func(a: Array) -> Vector2: return Vector2(a[0], a[1]))))
	var want: float = tr.drag_distance() / s.drag_speed() * 60.0
	var got: int = int(tl["phases"]["local"]) - int(tl["phases"]["drag"])
	check(absf(got - want) <= 2.0, "drag takes route drag-distance / drag speed (%d ticks vs %.1f expected)" % [got, want])
	check(tl["pays"] == 1 and tl["pay_local"] == 55, "it pays once, at local frame 55")
	var e0: int = int(tl["phases"]["grip"]) - 0
	check(e0 > 0, "the vine extends before the grip (%d ticks at %d px/s)" % [e0, int(s.rv()["grow_speed"])])


func t_drag_speed_independent() -> void:
	var at := Vector2(160, 150)
	var times: Array = []
	for r: int in [2, 3]:
		var s: RtSim5 = fresh(r)
		s.force_socket = "left"
		var b: Dictionary = corpse(s, at)
		var tl: Dictionary = run_meal(s, int(b["id"]))
		times.append(int(tl["phases"]["local"]) - int(tl["phases"]["drag"]))
		s.force_socket = ""
	check(times[0] == times[1] and times[0] > 0, "drag speed does not depend on range: same corpse, rank 2 vs map-wide, %d vs %d ticks" % [times[0], times[1]])
	var s2: RtSim5 = fresh(3)
	s2.force_socket = "left"
	var b2: Dictionary = corpse(s2, Vector2(100, 120))
	var tl2: Dictionary = run_meal(s2, int(b2["id"]))
	var t2: int = int(tl2["phases"]["local"]) - int(tl2["phases"]["drag"])
	s2.force_socket = ""
	check(t2 > times[0], "a farther corpse takes longer to return (%d vs %d ticks)" % [t2, times[0]])
	var s3: RtSim5 = fresh(3)
	s3.ranks["quick_pull"] = 1
	check(is_equal_approx(s3.drag_speed(), 32.0 * 90.0 / 72.0), "Quick Pull rank 1 scales drag speed by the 77.35 reel ratio (%.1f px/s)" % s3.drag_speed())
	s3.ranks["quick_pull"] = 0


func t_unreachable() -> void:
	var s: RtSim5 = fresh(3)
	var wall: Array = s.walls(s.fl())[0]
	var inside: Dictionary = corpse(s, Vector2((float(wall[0]) + float(wall[2])) / 2.0, (float(wall[1]) + float(wall[3])) / 2.0))
	var off_floor: Dictionary = corpse(s, Vector2(240, 70))  # against the back wall, outside the walkable floor
	ticks(90)
	check(s.meal.is_empty() and not inside["claimed"] and not off_floor["claimed"], "unreachable corpses are never claimed, even map-wide")
	check(inside.get("rv", "") == "noroute" and off_floor.get("rv", "") == "noroute", "both are flagged 'no route' for the view")


func t_interrupted_drag() -> void:
	var s: RtSim5 = fresh(3)
	s.force_socket = "left"
	var b: Dictionary = corpse(s, Vector2(100, 120))
	var bid: int = int(b["id"])
	for i in 600:
		ticks(1)
		if not s.meal.is_empty() and s.meal["phase"] == "drag" and float(s.meal["drag"]) > 30.0:
			break
	check(not s.meal.is_empty() and s.meal["phase"] == "drag", "mid-drag (%.0f px dragged)" % float(s.meal.get("drag", 0)))
	# a rat walks into bite reach: the drag holds while Albi bites
	var e: Dictionary = s.spawn_at("rat", H + Vector2(60, 10))
	e["hp"] = 999.0
	e["max_hp"] = 999.0
	e["path_to"] = H + Vector2(60, 10)
	var d0: float = float(s.meal["drag"])
	var p0: Vector2 = b["pos"]
	ticks(60)
	check(float(s.meal["drag"]) == d0 and b["pos"] == p0 and int(s.stats["albi_bites"]) > 0, "an enemy in bite reach holds the drag (Albi bites, the corpse stays put)")
	s.fl()["enemies"].erase(e)
	ticks(30)
	check(float(s.meal["drag"]) > d0, "with the enemy gone, the drag resumes")
	# release (claim dropped before the swallow): the corpse stays where the vine left it
	var p1: Vector2 = b["pos"]
	s.release_meal("test")
	check(s.meal.is_empty() and not b["claimed"] and b["pos"] == p1 and s.native_of(p1).distance_to(Vector2(100, 120)) > 20.0, "release drops the claim and leaves the corpse mid-floor")
	var tl: Dictionary = run_meal(s, bid)
	check(tl["pays"] == 1 and int(s.stats["bodies_paid"]) == (s.stats["paid_ids"] as Array).size(), "it is re-claimed from there and still pays exactly once")
	# the body vanishes mid-drag: cancelled, nothing paid
	var s2: RtSim5 = fresh(3)
	s2.force_socket = "left"
	var b2: Dictionary = corpse(s2, Vector2(100, 120))
	for i in 600:
		ticks(1)
		if not s2.meal.is_empty() and s2.meal["phase"] == "drag":
			break
	s2.fl()["bodies"].erase(b2)
	ticks(2)
	check(s2.meal.is_empty() and not (s2.stats["paid_ids"] as Array).has(int(b2["id"])), "a corpse that vanishes mid-drag cancels the meal and pays nothing")
	s.force_socket = ""
	s2.force_socket = ""


func t_species_sockets() -> void:
	var offs: Dictionary = {"left": Vector2(-40, -10), "right": Vector2(40, -10), "front": Vector2(0, 30)}
	for sp: String in ["rat", "roach"]:
		for sock: String in RtSim5.SOCKETS:
			var s: RtSim5 = fresh(3)
			var at: Vector2 = s.stage_native(sock) + offs[sock]
			var b: Dictionary = corpse(s, at, sp)
			ticks(20)
			var chosen: String = String(s.meal.get("sock", ""))
			var bid: int = int(b["id"])
			# watch the handoff: the drag's last corpse position and the first local frame
			var last_n := Vector2.INF
			var first_local: int = -1
			var dup: bool = false
			var modes: Dictionary = {}
			g.log_draw = false
			for i in 60 * 12:
				g.sim_tick()
				s.events.clear()
				if s.meal.is_empty():
					if (s.stats["paid_ids"] as Array).has(bid):
						break
					continue
				var ph: String = String(s.meal["phase"])
				if ph == "drag":
					last_n = s.native_of(b["pos"])
				if ph == "local" and first_local < 0:
					first_local = int(s.meal["tick"])
					last_n = s.native_of(b["pos"])  # where the drag left the corpse on the handoff tick
				var st: Dictionary = g.rv_state()
				modes[st["mode"]] = true
				if ph == "local" and not s._body_by_id(s.fl(), bid).is_empty():
					# the body still exists until frame 55: the view must not draw it (route atlas has it)
					dup = dup or st["mode"] != "local"
			var tl: Dictionary = run_meal(s, bid)
			var pays: int = (s.stats["paid_ids"] as Array).count(bid)
			if not (chosen == sock and last_n.distance_to(s.stage_native(sock)) < 0.01 and first_local == 28 and not dup and pays == 1):
				print("   ", sp, " ", sock, " chosen=", chosen, " last=", last_n, " first_local=", first_local, " dup=", dup, " pays=", pays, " modes=", modes)
			check(chosen == sock and last_n.distance_to(s.stage_native(sock)) < 0.01 and first_local == 28 and not dup and pays == 1 and modes.has("local"),
					"%s %s: claimed on the %s socket, drag ends on the staging grip, local clip takes over at frame 28 with no duplicate, pays once%s" % [sp, sock, chosen, "  [approved]" if sp == "rat" and sock == "left" else "  [review candidate]"])


func t_chew_variants() -> void:
	var s: RtSim5 = fresh(0)
	var b: Dictionary = corpse(s, s.stage_native("front"))
	var seen: Dictionary = {}
	for i in 60 * 6:
		g.sim_tick()
		s.events.clear()
		var st: Dictionary = g.rv_state()
		seen[st["mode"]] = int(seen.get(st["mode"], 0)) + 1
		if s.meal.is_empty() and g.settle_t < 0 and seen.has("settle"):
			break
	check(int(seen.get("chew", 0)) == 64 and int(seen.get("gulp", 0)) == 27 and int(seen.get("settle", 0)) >= 50, "normal meal shows the 64-tick closed-mouth chew, 27-tick gulp, then settle (%s)" % str(seen))
	var s2: RtSim5 = fresh(0)
	s2.ranks["quick_chew"] = 1
	s2._apply_upgrades(false)
	var b2: Dictionary = corpse(s2, s2.stage_native("front"), "roach")
	var seen2: Dictionary = {}
	for i in 60 * 6:
		g.sim_tick()
		s2.events.clear()
		var st: Dictionary = g.rv_state()
		seen2[st["mode"]] = int(seen2.get(st["mode"], 0)) + 1
		if s2.meal.is_empty() and seen2.has("gulp"):
			break
	check(int(seen2.get("quick_chew", 0)) == 32 and not seen2.has("chew"), "Quick Chew shows the 32-tick quick chew instead")
	# a bite during the chew holds it (the sim stops the meal clock)
	var s3: RtSim5 = fresh(0)
	var b3: Dictionary = corpse(s3, s3.stage_native("left"))
	for i in 600:
		ticks(1)
		if not s3.meal.is_empty() and s3.meal["phase"] == "chew":
			break
	var k0: int = int(s3.meal["tick"])
	var e: Dictionary = s3.spawn_at("rat", H + Vector2(-60, 10))
	e["hp"] = 999.0
	e["path_to"] = H + Vector2(-60, 10)
	ticks(30)
	check(int(s3.meal["tick"]) == k0 and s3.food >= float(b3["swallow"]) * 0.99, "a bite during the chew holds it (food was already paid at frame 55)")


func t_save_mid_drag() -> void:
	var s: RtSim5 = fresh(3)
	s.force_socket = "left"
	var b: Dictionary = corpse(s, Vector2(100, 120))
	var bid: int = int(b["id"])
	for i in 600:
		ticks(1)
		if not s.meal.is_empty() and s.meal["phase"] == "drag" and float(s.meal["drag"]) > 20.0:
			break
	var pos: Vector2 = b["pos"]
	var path := "user://rt_v5_test/check_middrag.txt"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rt_v5_test"))
	s.save_to(path)
	s.force_socket = ""
	var s2: RtSim5 = fresh(0)
	s2.load_from(path)
	g._after_load()
	var b2: Dictionary = s2._body_by_id(s2.fl(), bid)
	check(not s2.meal.is_empty() and s2.meal["phase"] == "drag" and b2["pos"].distance_to(pos) < 0.01 and s2.rank("long_vine") == 3, "save / load mid-drag restores the drag, the corpse position and the range rank")
	var tl: Dictionary = run_meal(s2, bid)
	check(tl["pays"] == 1, "after loading, the drag finishes and pays once")


func t_natural_kills() -> void:
	var s: RtSim5 = fresh(1)
	s.fl()["next_arrival"] = 0.5
	var bodies0: int = int(s.stats["bodies"])
	for i in 60 * 120:
		g.sim_tick()
		s.events.clear()
		if s.phase != "play":
			break
	var dup_pay: bool = int(s.stats["bodies_paid"]) != (s.stats["paid_ids"] as Array).size()
	check(s.phase == "play" and int(s.stats["bodies"]) > bodies0 and int(s.seen["meals"]) >= 1 and not dup_pay,
			"2 min of normal play at rank 1: %d corpses, %d Albi meals, %d paid, no double payment" % [int(s.stats["bodies"]) - bodies0, int(s.seen["meals"]), int(s.stats["bodies_paid"])])


func key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	g._unhandled_input(ev)


func t_test_keys() -> void:
	var s: RtSim5 = fresh(0)
	key(KEY_V)
	key(KEY_V)
	check(s.rank("long_vine") == 2, "test key V cycles the Long Vine rank (now %d)" % s.rank("long_vine"))
	key(KEY_V)
	key(KEY_V)
	var nb: int = s.fl()["bodies"].size()
	key(KEY_C)
	check(s.fl()["bodies"].size() == nb + 1 and s.rank("long_vine") == 0, "test key C drops a corpse at the mouse; V wraps to rank 0")
	var b: Dictionary = corpse(s, Vector2(150, 140))
	s.ranks["long_vine"] = 3
	s.fl()["bodies"].erase(s.fl()["bodies"][-2])
	for i in 600:
		ticks(1)
		if not s.meal.is_empty() and s.meal["phase"] == "drag":
			break
	key(KEY_X)
	check(s.meal.is_empty() and not b["claimed"], "test key X releases the claim mid-drag")
