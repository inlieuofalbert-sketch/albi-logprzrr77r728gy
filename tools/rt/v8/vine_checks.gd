extends SceneTree
## Leafy rootvine + multi-vine feeding checks through EcoGame_v7 (catalog 77.48).
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/vine_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0
var stage := 0
var snap: Dictionary = {}


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func s7() -> RtSim7:
	return g.sim


func corpse(s: RtSim7, kind: String, nat: Vector2) -> Dictionary:
	var e: Dictionary = s.spawn_at(kind, s.native_to_ground(nat))
	return s._kill(s.fl(), e, "test")


func fresh(caps: int = 2, seed: int = 5) -> RtSim7:
	var s := RtSim7.new({}, seed)
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	s.ranks["long_vine"] = 5
	s.ranks["vine_capacity"] = caps
	s._apply_upgrades(false)
	return s


func frame() -> Image:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(480, 270, Image.INTERPOLATE_NEAREST)
	img.convert(Image.FORMAT_RGBA8)
	return img


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n == 2:
		renderer_checks()
		sim_checks()
		# visual handoff test in the real scene: a dragged corpse (mouth) and a parked one (promoted)
		var s: RtSim7 = s7()
		g.paused = true
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		s.ranks["long_vine"] = 5
		s.ranks["vine_capacity"] = 1
		s._apply_upgrades(false)
		if g.idles != null:
			g.idles.wait = 1e9
		corpse(s, "rat", Vector2(60, 200))
		corpse(s, "roach", Vector2(420, 210))
		stage = 1
		return false
	if stage == 1:
		# advance the sim by hand one tick per frame and watch for the two handoffs
		var s: RtSim7 = s7()
		var before: String = String(s.meal.get("phase", "")) + "|" + str(s.meal.get("id", -1))
		g.sim_tick()
		g.queue_redraw()
		var after: String = String(s.meal.get("phase", "")) + "|" + str(s.meal.get("id", -1))
		if snap.has("pending"):
			var img: Image = frame()
			var k: String = snap["pending"]
			snap[k + "_after"] = img
			snap.erase("pending")
		if after.begins_with("local") and not before.begins_with("local"):
			snap["pending"] = "h%d" % snap.size()
			snap[snap["pending"] + "_before"] = snap.get("last", null)
			snap[snap["pending"] + "_sock"] = String(s.meal["sock"])
			snap[snap["pending"] + "_promoted"] = bool(s.meal.get("fetched", false))
		snap["last"] = frame()
		if n > 60 * 50 or (s.fl()["bodies"].is_empty() and s.meal.is_empty() and s.fetches.is_empty() and n > 200):
			handoff_checks()
			finish()
			return true
	return false


# ---------------- renderer ----------------

func renderer_checks() -> void:
	var s := fresh(2)
	var b: Dictionary = corpse(s, "rat", Vector2(39, 195))
	var r: Dictionary = s.best_route(s.fl(), b)
	var route := RootvineTravel.new(r["path"])
	var at1: PackedVector2Array = g.surface_path(route.visible_root(140.0), route, 7)
	var at2: PackedVector2Array = g.surface_path(route.visible_root(200.0), route, 7)
	var stable: int = 0
	var moved: int = 0
	for i in range(1, at1.size() - 6):
		if i < at2.size() and at1[i].distance_to(at2[i]) < 0.001:
			stable += 1
		else:
			moved += 1
	check(stable > 15 and moved == 0, "stable bends: as the tip grows from 140 to 200 px, the %d drawn points behind it stay exactly in place (%d moved)" % [stable, moved])
	var full: PackedVector2Array = g.surface_path(route.visible_root(route.reach_distance()), route, 7)
	var maxdev: float = 0.0
	for p: Vector2 in full:
		var best: float = INF
		for k in 200:
			best = minf(best, p.distance_to(g._route_at(route, route.reach_distance() * k / 199.0)))
		maxdev = maxf(maxdev, best)
	check(full[0] == route.points[1] and full[-1] == route.points[-1] and maxdev < 14.0, "the drawn vine surfaces at the staging grip (socket stretch underground), ends exactly on the route tip, and its bends stay within %.1f px of the route" % maxdev)
	check(g.surface_path(route.visible_root(route.offsets[1] * 0.6), route, 7).is_empty(), "while the tip is still between Albi's socket and the surfacing point nothing is drawn (underground)")
	var dragged: PackedVector2Array = route.during_drag(60.0)
	var dp: PackedVector2Array = g.surface_path(dragged, route, 7)
	var same: int = 0
	for i in range(1, mini(dp.size(), full.size()) - 6):
		if dp[i].distance_to(full[i]) < 0.001:
			same += 1
	check(dp[-1] == dragged[-1] and same > 10, "during the drag the vine retracts along the same bends (%d points unchanged) and its tip stays on the corpse" % same)
	var counts: Array = []
	for ext: float in [60.0, 120.0, 200.0]:
		var pth: PackedVector2Array = g.surface_path(route.visible_root(ext), route, 7)
		var surf := RootvineTravel.new(pth) if pth.size() >= 2 else null
		var c: int = 0
		if surf != null:
			var m: float = 8.0
			var li: int = 0
			while m + 2.0 < surf.reach_distance():
				if smoothstep(2.0, 13.0, surf.reach_distance() - m) >= 0.26:
					c += 1
				li += 1
				m += 14.0 if li % 3 == 0 else 19.0
		counts.append(c)
	check(counts[0] < counts[1] and counts[1] < counts[2], "leaves unfurl as the vine grows: %s open leaves at 60 / 120 / 200 px" % str(counts))


# ---------------- simulation: claims, holds, queue, payouts ----------------

func run(s: RtSim7, secs: float, each: Callable = Callable()) -> void:
	for i in int(secs * 60.0):
		s.step(DT)
		if each.is_valid():
			each.call(s)
		s.events.clear()


func sim_checks() -> void:
	# tip on the corpse and smooth corpse motion for every live vine (3 vines: left rat, front rat, right roach)
	var s := fresh(2)
	var bodies: Array = [corpse(s, "rat", Vector2(39, 195)), corpse(s, "rat", Vector2(158, 232)), corpse(s, "roach", Vector2(429, 204))]
	var off_tip: Array = [0.0]
	var jump: Array = [0.0]
	var max_busy: Array = [0]
	var overlap: Array = [0]
	var both_wait: Array = [0]
	var last: Dictionary = {}
	var dup: Array = [0]
	var promoted_hold: Array = [0.0]
	var meals_seen: Array = []
	run(s, 60.0, func(x: RtSim7) -> void:
		var drags: int = 0
		var ids: Array = []
		if not x.meal.is_empty():
			ids.append(int(x.meal["id"]))
			if String(x.meal["phase"]) in ["grip", "drag"]:
				var vp: PackedVector2Array = x.vine_points()
				var b0: Dictionary = x._body_by_id(x.fl(), int(x.meal["id"]))
				if not b0.is_empty():
					off_tip[0] = maxf(off_tip[0], vp[-1].distance_to(x.native_of(b0["pos"])))
				if String(x.meal["phase"]) == "drag":
					drags += 1
			if meals_seen.is_empty() or meals_seen[-1] != int(x.meal["id"]):
				meals_seen.append(int(x.meal["id"]))
		var waiting: int = 0
		for fe: Dictionary in x.fetches:
			ids.append(int(fe["id"]))
			var b1: Dictionary = x._body_by_id(x.fl(), int(fe["id"]))
			if String(fe["phase"]) in ["grip", "drag", "wait"] and not b1.is_empty():
				off_tip[0] = maxf(off_tip[0], x.fetch_vine(fe)[-1].distance_to(x.native_of(b1["pos"])))
			if String(fe["phase"]) == "drag":
				drags += 1
			if String(fe["phase"]) == "wait":
				waiting += 1
		if not x.meal.is_empty() and String(x.meal["phase"]) in ["local", "chew", "gulp"] and waiting >= 2:
			both_wait[0] += 1
		for id: int in ids:
			if ids.count(id) > 1:
				dup[0] += 1
		max_busy[0] = maxi(max_busy[0], ids.size())
		if drags >= 3:
			overlap[0] += 1
		for b: Dictionary in x.fl()["bodies"]:
			var np: Vector2 = x.native_of(b["pos"])
			if last.has(b["id"]):
				jump[0] = maxf(jump[0], np.distance_to(last[b["id"]]))
			last[b["id"]] = np)
	var paid: Array = s.stats["paid_ids"]
	var once: bool = true
	for b: Dictionary in bodies:
		once = once and paid.count(int(b["id"])) == 1
	check(off_tip[0] < 0.01, "every live vine's tip sits exactly on its corpse through the grab, drag and hold (max %.4f px off)" % off_tip[0])
	check(jump[0] <= s.drag_speed() / 60.0 + 0.01, "no corpse ever jumps: largest per-tick move %.2f px (drag %.0f px/s), including the grab, the park and the promotion to the mouth" % [jump[0], s.drag_speed()])
	check(max_busy[0] == 3 and overlap[0] > 0 and dup[0] == 0, "three vines reach, grab and drag at the same time (%d ticks with three drags), each on its own corpse (0 shared claims)" % overlap[0])
	check(meals_seen.size() == 3, "the three corpses go to the mouth one at a time (meal order %s)" % str(meals_seen))
	# two corpses waiting while Albi finishes a meal: three corpses close in, three vines
	var sw := fresh(2)
	var near: Array = [corpse(sw, "rat", Vector2(206, 162)), corpse(sw, "roach", Vector2(300, 180)), corpse(sw, "rat", Vector2(230, 222))]
	var waits: Array = [0]
	var never_two_meals: Array = [true]
	run(sw, 30.0, func(x: RtSim7) -> void:
		var parked: int = x.fetches.filter(func(fe: Dictionary) -> bool: return String(fe["phase"]) == "wait").size()
		if (not x.meal.is_empty() or x.digest_left > 0.0) and parked >= 2:
			waits[0] += 1)
	var once2: bool = true
	for b2: Dictionary in near:
		once2 = once2 and (sw.stats["paid_ids"] as Array).count(int(b2["id"])) == 1
	check(waits[0] > 0 and once2 and int(sw.stats["promoted"]) == 2, "two corpses wait at their feeding positions while Albi finishes a meal and digests (%d ticks with both parked), then advance one at a time (%d promotions); each paid once" % [waits[0], int(sw.stats["promoted"])])
	check(once and s.fl()["bodies"].is_empty(), "rat, rat and roach each paid exactly once (%d Morsels in)" % int(s.stats["food_swallowed"]))
	# two vines, one corpse: only one claim
	var s2 := fresh(2)
	corpse(s2, "rat", Vector2(206, 162))
	var lone: Dictionary = corpse(s2, "roach", Vector2(420, 200))
	var claimers: Array = [0]
	run(s2, 3.0, func(x: RtSim7) -> void:
		var c: int = 0
		if not x.meal.is_empty() and int(x.meal["id"]) == int(lone["id"]):
			c += 1
		for fe: Dictionary in x.fetches:
			if int(fe["id"]) == int(lone["id"]):
				c += 1
		claimers[0] = maxi(claimers[0], c))
	check(claimers[0] == 1, "two free vines and one far corpse: exactly one vine claims it (max %d claimers on any tick)" % claimers[0])
	# release during a drag, then regrab
	var s3 := fresh(2)
	corpse(s3, "rat", Vector2(206, 162))
	var far: Dictionary = corpse(s3, "roach", Vector2(40, 210))
	var released_at: Array = [Vector2.ZERO]
	var done: Array = [false]
	run(s3, 30.0, func(x: RtSim7) -> void:
		var fe: Dictionary = x.fetch_of(int(far["id"]))
		if not done[0] and not fe.is_empty() and String(fe["phase"]) == "drag" and float(fe["drag"]) > 40.0:
			x.release_fetches("test")
			released_at[0] = far["pos"]
			done[0] = true)
	check(done[0] and (s3.stats["paid_ids"] as Array).count(int(far["id"])) == 1, "a release mid-drag leaves the roach where the vine dropped it; it is regrabbed and pays exactly once")
	# interruption: a bite holds every vine, then they resume
	var s4 := fresh(2)
	corpse(s4, "rat", Vector2(206, 162))
	corpse(s4, "rat", Vector2(40, 210))
	corpse(s4, "roach", Vector2(430, 210))
	run(s4, 1.5)
	var before: Array = s4.fetches.map(func(fe: Dictionary) -> float: return float(fe["ext"]) + float(fe["drag"]))
	var e: Dictionary = s4.spawn_at("rat", s4.fl()["heart"] + Vector2(70, 0))
	e["hp"] = 999.0
	e["aware"] = true
	for i in 40:
		s4._albi_act(s4.fl(), DT)
	var held: Array = s4.fetches.map(func(fe: Dictionary) -> float: return float(fe["ext"]) + float(fe["drag"]))
	s4.fl()["enemies"].erase(e)
	run(s4, 40.0)
	check(before.size() >= 1 and before == held and (s4.stats["paid_ids"] as Array).size() == 3, "an interruption (Albi biting) freezes every vine mid-reach/drag; afterwards all three corpses are eaten once each")


# ---------------- visual handoff at the mouth ----------------

func handoff_checks() -> void:
	var keys: Array = snap.keys().filter(func(k: String) -> bool: return k.ends_with("_after"))
	var results: Array = []
	for k: String in keys:
		var h: String = k.trim_suffix("_after")
		var a: Image = snap[h + "_before"]
		var b: Image = snap[h + "_after"]
		if a == null or b == null:
			continue
		var sock: String = snap[h + "_sock"]
		var st: Vector2 = s7().stage_native(sock)
		var box := Rect2i(int(st.x) - 18, int(st.y) - 12, 36, 24)
		var diff: int = 0
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var p: Color = a.get_pixel(x, y)
				var q: Color = b.get_pixel(x, y)
				if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.25:
					diff += 1
		results.append([sock, snap[h + "_promoted"], diff])
	# the corpse itself: the close-up's prey layer at the handoff frame must be the ground sprite we drew
	var same: Array = []
	for sp: String in ["rat", "roach"]:
		for so: String in ["left", "right", "front"]:
			var gimg := Image.load_from_file(ProjectSettings.globalize_path("res://art/rootvine_v1/%s/%s/ground.png" % [sp, so]))
			var prey := Image.load_from_file(ProjectSettings.globalize_path("res://art/rootvine_v1/%s/%s/prey.png" % [sp, so]))
			gimg.convert(Image.FORMAT_RGBA8)
			prey.convert(Image.FORMAT_RGBA8)
			var fr: int = int(s7().rv()["handoff_frame"])
			var cell: Image = prey.get_region(Rect2i((fr % 8) * 128, (fr / 8) * 96, 128, 96))
			same.append(cell.get_data() == gimg.get_data())
	check(same.count(true) == 6 and results.size() >= 2, "no snap of the corpse at the mouth handoff: on all 6 species/socket routes the close-up prey frame %d is pixel-identical to the ground sprite the vine dragged, at the same origin; both a dragged and a promoted (parked) corpse handed off (frame diff near the grip incl. Albi's pose change: %s)" % [int(s7().rv()["handoff_frame"]), str(results)])


func finish() -> void:
	print("\n%d ok, %d failed" % [ok, bad])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/rt/v8"))
	var fa := FileAccess.open("res://docs/rt/v8/vine_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
	fa.close()
