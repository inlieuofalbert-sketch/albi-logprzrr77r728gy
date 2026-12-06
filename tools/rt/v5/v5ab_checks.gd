extends SceneTree
## Feed A/B checks (77.41): the same scenarios under A (v5 feed) and B (Polite Little Diner), through the
## real game scene's fixed 60 Hz step.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v5/v5ab_checks.gd

const H := Vector2(960, 650)
const MOUTH := Rect2(226, 150, 28, 16)  # native: Albi's open mouth area (mouth anchor 240,158)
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v5ab2_test/hive.json"))
	g = load("res://scenes/rt/v5/RedesignGame_v5ab.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	g.paused = true
	t_score_and_art()
	for v: String in ["v5", "pld"]:
		t_local_pickup(v, "rat")
		t_local_pickup(v, "roach")
		t_mapwide_around_wall(v)
		t_interrupted(v)
		t_save_mid_grab(v)
	t_quick_chew_pld()
	t_variant_switch()
	for v: String in ["v5", "pld"]:
		t_continuous(v)
	print("\n%d ok, %d failed" % [ok, bad])
	var fa := FileAccess.open("res://docs/rt/v5ab2/v5ab_checks_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	return true


func fresh(v: String, rank_lv: int = 3) -> RtSim5:
	g.new_run({})
	g.paused = true
	var s: RtSim5 = g.sim
	s.feed_variant = v
	s.fl()["next_arrival"] = 999.0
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
	var b: Dictionary = s._kill(s.fl(), e, "test")
	b["pos"] = at
	return b


## Runs a meal to the end; returns {pays, pay_tick (local), modes: {mode: count}, food}
func run_meal(s: RtSim5, bid: int, limit: int = 60 * 40) -> Dictionary:
	var out: Dictionary = {"pay_local": -1, "modes": {}, "food0": s.food, "drag_pos": [], "mouth_entry": false, "prey_after_clear": false}
	var prey_img: Image = null
	for i in limit:
		g.sim_tick()
		var st: Dictionary = g.rv_state()
		out["modes"][st["mode"]] = int(out["modes"].get(st["mode"], 0)) + 1
		if not s.meal.is_empty() and String(s.meal["phase"]) == "drag":
			var b: Dictionary = s._body_by_id(s.fl(), bid)
			if not b.is_empty():
				out["drag_pos"].append(s.native_of(b["pos"]))
		# visible mouth entry: the prey layer frame shown overlaps the open mouth while the mouth layer is on
		if String(st["mode"]) in ["local", "pld_local"]:
			var vf: int = int(st.get("vine", st["frame"]))
			var mf: int = int(st.get("mouth", st["frame"]))
			if prey_img == null:
				prey_img = (load("res://art/rootvine_v1/%s/%s/prey.png" % [st["sp"], st["sock"]]) as Texture2D).get_image()
			var cell: Image = prey_img.get_region(Rect2i((vf % 8) * 128, (vf / 8) * 96, 128, 96))
			var used: Rect2i = cell.get_used_rect()
			var prey_r := Rect2(Vector2(176, 122) + Vector2(used.position), Vector2(used.size))
			if used.size != Vector2i.ZERO and mf >= 46 and prey_r.intersects(MOUTH):
				out["mouth_entry"] = true
			if used.size != Vector2i.ZERO and (s.stats["paid_ids"] as Array).has(bid):
				out["prey_after_clear"] = true
		if out["pay_local"] < 0 and (s.stats["paid_ids"] as Array).has(bid):
			out["pay_local"] = int(s.meal["tick"]) if not s.meal.is_empty() else -2
			out["pay_food"] = s.food - float(out["food0"])
		s.events.clear()
		if out["pay_local"] != -1 and s.meal.is_empty() and g.settle_t < 0:
			break
	out["pays"] = (s.stats["paid_ids"] as Array).count(bid)
	return out


# ---------------------------------------------------------------------------

func t_score_and_art() -> void:
	var sc0: Dictionary = PldScore.local(0)
	var sc17: Dictionary = PldScore.local(17)
	var sc81: Dictionary = PldScore.local(81)
	var bites: int = 0
	for t in 90:
		if int(PldScore.local(t)["mouth"]) >= 0:
			bites += 1
	check(sc0["vine"] == 0 and sc17["vine"] == 28 and sc81["vine"] == 55 and bites == 18, "PLD score matches the pack: wrap 0-28 by tick 17, prey-clear route frame 55 at tick 81, 18-tick mouth action")
	var tj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/rt/v5ab/pld_timing.json"))
	var same: bool = true
	for t in 90:
		var a: Dictionary = PldScore.local(t)
		var b: Dictionary = tj["frames"][t]
		same = same and int(a["vine"]) == int(b["vine"]) and int(a["body"]) == int(b["body"]) and int(a["mouth"]) == int(b["mouth"])
	check(same, "PldScore reproduces timing.json frame-for-frame for ticks 0-89")


func t_local_pickup(v: String, sp: String) -> void:
	var s: RtSim5 = fresh(v, 0)
	s.force_socket = "left"
	var b: Dictionary = corpse(s, s.stage_native("left"), sp)
	var r: Dictionary = run_meal(s, int(b["id"]))
	s.force_socket = ""
	var pr: Dictionary = s.prof(v)
	var m: Dictionary = r["modes"]
	var beats: String
	var once: bool
	if v == "pld":
		once = int(m.get("pld_chew", 0)) == 7 and int(m.get("pld_gulp", 0)) == 6 and not m.has("chew") and not m.has("gulp") and not m.has("settle") and not m.has("quick_chew")
		beats = "cheek bump %d + gulp %d ticks, no v5 chew/gulp/settle" % [int(m.get("pld_chew", 0)), int(m.get("pld_gulp", 0))]
	else:
		once = int(m.get("chew", 0)) == 64 and int(m.get("gulp", 0)) == 27 and int(m.get("settle", 0)) >= 50
		beats = "chew %d + gulp %d + settle %d ticks" % [int(m.get("chew", 0)), int(m.get("gulp", 0)), int(m.get("settle", 0))]
	check(r["pays"] == 1 and r["pay_local"] == int(pr["clear"]) and is_equal_approx(float(r["pay_food"]), float(b["swallow"]) * float(s.cfg["albi"]["swallow_mult"])),
			"[%s] %s left, local pickup: one payout (+%.0f) at the art prey-clear tick %d" % [v, sp, float(r.get("pay_food", 0)), int(pr["clear"])])
	check(r["mouth_entry"] and not r["prey_after_clear"], "[%s] %s left: the prey is drawn into the open mouth, and never after the payout" % [v, sp])
	check(once, "[%s] %s left: beats play once (%s)" % [v, sp, beats])


func t_mapwide_around_wall(v: String) -> void:
	var s: RtSim5 = fresh(v, 3)
	s.force_socket = "left"
	var target := Vector2(203, 248)  # below the front rubble wall: the left route must go round it
	var b: Dictionary = corpse(s, target)
	ticks(30)
	var claimed: bool = not s.meal.is_empty() and s.meal["sock"] == "left"
	var wall: Array = s.walls(s.fl())[1]
	var wr := Rect2(Vector2(wall[0], wall[1]), Vector2(float(wall[2]) - float(wall[0]), float(wall[3]) - float(wall[1])))
	var crosses: bool = false
	if claimed:
		var p: Array = s.meal["path"]
		for i in range(1, p.size()):
			for k in 41:
				if wr.has_point(Vector2(p[i - 1][0], p[i - 1][1]).lerp(Vector2(p[i][0], p[i][1]), k / 40.0)):
					crosses = true
	var r: Dictionary = run_meal(s, int(b["id"]))
	s.force_socket = ""
	var inside: bool = (r["drag_pos"] as Array).any(func(q: Vector2) -> bool: return wr.has_point(q))
	check(claimed and not crosses and not inside and (r["drag_pos"] as Array).size() > 60 and r["pays"] == 1, "[%s] map-wide rat-left pull around the front rubble wall: route clear of it, corpse dragged %d ticks, paid once" % [v, (r["drag_pos"] as Array).size()])
	check(r["mouth_entry"], "[%s] after the long pull the corpse still enters the mouth visibly" % v)


func t_interrupted(v: String) -> void:
	var s: RtSim5 = fresh(v, 3)
	s.force_socket = "left"
	var b: Dictionary = corpse(s, Vector2(100, 120))
	var bid: int = int(b["id"])
	for i in 900:
		ticks(1)
		if not s.meal.is_empty() and s.meal["phase"] == "drag" and float(s.meal["drag"]) > 30.0:
			break
	var e: Dictionary = s.spawn_at("rat", H + Vector2(60, 10))
	e["hp"] = 999.0
	e["path_to"] = H + Vector2(60, 10)
	var d0: float = float(s.meal["drag"])
	ticks(45)
	var held: bool = float(s.meal["drag"]) == d0
	s.fl()["enemies"].erase(e)
	ticks(20)
	var resumed: bool = float(s.meal["drag"]) > d0
	var food0: float = s.food
	var p1: Vector2 = b["pos"]
	s.release_meal("test")
	var zero: bool = s.food == food0 and not (s.stats["paid_ids"] as Array).has(bid) and b["pos"] == p1 and not b["claimed"] and s.meal.is_empty()
	check(held and resumed, "[%s] a bite holds the grab mid-drag, then it resumes" % v)
	check(zero, "[%s] release mid-drag pays zero and leaves the corpse where the vine dropped it" % v)
	var r: Dictionary = run_meal(s, bid)
	s.force_socket = ""
	check(r["pays"] == 1, "[%s] re-grabbed from there: exactly one payout" % v)


func t_save_mid_grab(v: String) -> void:
	var s: RtSim5 = fresh(v, 3)
	s.force_socket = "left"
	var b: Dictionary = corpse(s, Vector2(100, 120))
	var bid: int = int(b["id"])
	for i in 900:
		ticks(1)
		if not s.meal.is_empty() and s.meal["phase"] == "drag" and float(s.meal["drag"]) > 20.0:
			break
	var pos: Vector2 = b["pos"]
	var path := "user://rt_v5ab2_test/check_midgrab_%s.txt" % v
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rt_v5ab2_test"))
	s.save_to(path)
	s.force_socket = ""
	var s2: RtSim5 = fresh("v5" if v == "pld" else "pld", 0)  # the other profile is active before the load
	s2.load_from(path)
	g._after_load()
	var b2: Dictionary = s2._body_by_id(s2.fl(), bid)
	check(not s2.meal.is_empty() and s2.meal["phase"] == "drag" and String(s2.meal["variant"]) == v and s2.feed_variant == v and b2["pos"].distance_to(pos) < 0.01,
			"[%s] save / reload mid-grab restores the drag, the corpse position and the feed profile" % v)
	var r: Dictionary = run_meal(s2, bid)
	check(r["pays"] == 1 and r["pay_local"] == int(s2.prof(v)["clear"]), "[%s] after the reload it finishes and pays once at tick %d" % [v, int(r["pay_local"])])


func t_quick_chew_pld() -> void:
	var s: RtSim5 = fresh("pld", 0)
	s.ranks["quick_chew"] = 1
	s._apply_upgrades(false)
	var b: Dictionary = corpse(s, s.stage_native("left"))
	var r: Dictionary = run_meal(s, int(b["id"]))
	var s5: RtSim5 = fresh("v5", 0)
	s5.ranks["quick_chew"] = 1
	s5._apply_upgrades(false)
	var b5: Dictionary = corpse(s5, s5.stage_native("left"))
	var r5: Dictionary = run_meal(s5, int(b5["id"]))
	check(int(r["modes"].get("pld_chew", 0)) == 4 and int(r5["modes"].get("quick_chew", 0)) == 32, "Quick Chew: v5 quick chew 32 ticks; PLD cheek bump 7 -> 4 poses (still once)")
	check(float(s.cfg["feed"]["digest_time"]) == 2.5 and float(s5.cfg["feed"]["digest_time"]) == 2.5, "digestion unchanged (2.5 s from the payout) in both profiles")


func t_variant_switch() -> void:
	var s: RtSim5 = fresh("v5", 3)
	s.force_socket = "left"
	var b: Dictionary = corpse(s, Vector2(150, 140))
	ticks(30)
	var ev := InputEventKey.new()
	ev.keycode = KEY_F7
	ev.pressed = true
	g._unhandled_input(ev)
	var after1: String = s.feed_variant
	g._unhandled_input(ev)
	var after2: String = s.feed_variant
	g._unhandled_input(ev)
	check(after1 == "pld" and after2 == "auto" and s.feed_variant == "v5" and String(s.meal["variant"]) == "v5", "F7 cycles v5 -> pld -> auto -> v5 for the next claim; the meal in progress keeps v5")
	s.force_socket = ""


func t_continuous(v: String) -> void:
	OS.set_environment("RT_SEED", "11")
	var s: RtSim5 = fresh(v, 2)
	s.fl()["next_arrival"] = 1.0
	s.food = 30.0
	for off: Vector2 in [Vector2(-200, 60), Vector2(200, 60), Vector2(0, 230)]:
		s.plant("sprout", H + off)
	var plant_bites: int = 0
	var meals: int = 0
	var modes: Dictionary = {}
	for i in 60 * 150:
		g.sim_tick()
		for e: Dictionary in s.events:
			if e["fx"] == "plant_bite":
				plant_bites += 1
			if e["fx"] == "meal_done":
				meals += 1
		modes[g.rv_state()["mode"]] = true
		s.events.clear()
		if s.phase != "play":
			break
	var dup: bool = int(s.stats["bodies_paid"]) != (s.stats["paid_ids"] as Array).size()
	check(s.phase == "play" and plant_bites > 0 and meals >= 3 and not dup,
			"[%s] 2.5 min continuous B1F at normal speed: plants bit %d times, %d Albi meals, %d bodies paid, no double payment (modes %s)" % [v, plant_bites, meals, int(s.stats["bodies_paid"]), str(modes.keys())])
	OS.set_environment("RT_SEED", "7")
