extends SceneTree
## Feed A/B v2 checks: Polite Little Diner as the provisional default on rat-left (v5 fallback elsewhere) and the
## readable defensive bite during a held close-up. Through the real game scene's fixed 60 Hz step.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v5/v5ab2_checks.gd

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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v5ab2_test/hive.json"))
	g = load("res://scenes/rt/v5/RedesignGame_v5ab.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	g.paused = true
	t_defaults()
	for v: String in ["auto", "v5"]:
		for quick: int in [0, 1]:
			t_defensive_hold(v, quick)
		t_tough_hold(v)
		t_release_regrab_in_hold(v)
		t_save_reload_in_hold(v)
	t_after_mouth_opens()
	t_roach_fallback_hold()
	print("\n%d ok, %d failed" % [ok, bad])
	var fa := FileAccess.open("res://docs/rt/v5ab2/v5ab2_checks_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	return true


func fresh(v: String = "auto", quick: int = 0) -> RtSim5:
	g.new_run({})
	g.paused = true
	var s: RtSim5 = g.sim
	if v != "":
		s.feed_variant = v
	s.fl()["next_arrival"] = 999.0
	s.fl()["first_done"] = true
	s.ranks["long_vine"] = 3
	s.ranks["quick_chew"] = quick
	s._apply_upgrades(false)
	return s


func tick() -> void:
	g.sim_tick()
	g.sim.events.clear()


func ticks(k: int) -> void:
	for i in k:
		tick()


func corpse(s: RtSim5, nat: Vector2, kind: String = "rat") -> Dictionary:
	var at: Vector2 = s.native_to_ground(nat)
	var e: Dictionary = s.spawn_at(kind, at)
	e["path_to"] = at
	var b: Dictionary = s._kill(s.fl(), e, "test")
	b["pos"] = at
	return b


## Bring a left-socket meal (dragged from a little way off) into the close-up pull, before the mouth opens.
func to_pull(s: RtSim5, kind: String = "rat") -> Dictionary:
	s.force_socket = "left"
	var b: Dictionary = corpse(s, s.stage_native("left") + Vector2(-30, -6), kind)
	var want: int = -1
	for i in 60 * 10:
		tick()
		if not s.meal.is_empty() and s.meal["phase"] == "local":
			want = 34 if String(s.meal["variant"]) == "pld" else 33
			if int(s.meal["tick"]) >= want:
				break
	s.force_socket = ""
	return b


func attacker(s: RtSim5, hp: float) -> Dictionary:
	var e: Dictionary = s.spawn_at("rat", H + Vector2(60, 10))
	e["hp"] = hp
	e["max_hp"] = hp
	e["path_to"] = H + Vector2(60, 10)
	return e


func finish(s: RtSim5, bid: int) -> Dictionary:
	var r: Dictionary = {"pay_local": -1}
	for i in 60 * 20:
		g.sim_tick()
		if r["pay_local"] == -1 and (s.stats["paid_ids"] as Array).has(bid):
			r["pay_local"] = int(s.meal["tick"]) if not s.meal.is_empty() else -2
		s.events.clear()
		if r["pay_local"] != -1 and s.meal.is_empty() and g.settle_t < 0:
			break
	r["pays"] = (s.stats["paid_ids"] as Array).count(bid)
	return r


# ---------------------------------------------------------------------------

func t_defaults() -> void:
	var s: RtSim5 = fresh("")
	check(s.feed_variant == "auto", "default feed is AUTO in the test build")
	var got: Array = []
	for k: Array in [["rat", "left"], ["roach", "left"], ["rat", "right"], ["rat", "front"], ["roach", "front"]]:
		got.append("%s-%s:%s" % [k[0], k[1], s.resolve_variant(k[0], k[1])])
	check(got == ["rat-left:pld", "roach-left:v5", "rat-right:v5", "rat-front:v5", "roach-front:v5"], "AUTO: Polite Little Diner on rat-left only, v5 fallback elsewhere %s" % str(got))
	var b: Dictionary = to_pull(s)
	check(not s.meal.is_empty() and String(s.meal["variant"]) == "pld", "a real rat-left claim under AUTO plays Polite Little Diner")


func t_defensive_hold(v: String, quick: int) -> void:
	var tag: String = "[%s%s]" % [v, " quick" if quick > 0 else ""]
	var s: RtSim5 = fresh(v, quick)
	var b: Dictionary = to_pull(s)
	var bid: int = int(b["id"])
	var held_tick: int = int(s.meal["tick"])
	var vt: String = String(s.meal["variant"])
	var pos: Vector2 = b["pos"]
	var body0: int = s.close_up_body_frame()
	var e: Dictionary = attacker(s, 0.5)  # dies to the first bite: the readable bite must still finish
	var frames: Array = []
	var ticks_frozen: int = 0
	var bites: int = 0
	for i in 40:
		var before: int = int(s.meal["tick"])
		g.sim_tick()
		for ev: Dictionary in s.events:
			if ev["fx"] == "defensive_bite":
				bites += 1
		s.events.clear()
		var df: int = g.defensive_frame()
		if df >= 0:
			frames.append(df)
			if int(s.meal["tick"]) == held_tick:
				ticks_frozen += 1
		if df < 0 and not frames.is_empty():
			break
	var seq_ok: bool = frames == range(24)
	check(bites == 1 and seq_ok and ticks_frozen == 24, "%s a defensive bite lands mid-pull (body frame %d, mouth closed): all 24 bite frames play on Albi while the close-up holds frame %d" % [tag, body0, held_tick])
	check(not s.fl()["enemies"].has(e), "%s the attacker died to the first bite, yet the bite still finished before the pull resumed" % tag)
	check(int(s.meal["tick"]) == held_tick + 1 and String(s.meal["variant"]) == vt and b["pos"] == pos, "%s the pull resumes from the held pose (tick %d -> %d), same feed style (%s), corpse position unchanged" % [tag, held_tick, int(s.meal["tick"]), vt])
	var r: Dictionary = finish(s, bid)
	var clear: int = int(s.prof(vt)["clear"])
	check(r["pays"] == 1 and r["pay_local"] == clear, "%s one payout, at prey clear (tick %d)" % [tag, clear])


func t_tough_hold(v: String) -> void:
	var s: RtSim5 = fresh(v)
	var b: Dictionary = to_pull(s)
	var held_tick: int = int(s.meal["tick"])
	var e: Dictionary = attacker(s, 999.0)
	var bites: int = 0
	var gaps_show_held: bool = true
	for i in 60 * 3:
		g.sim_tick()
		for ev: Dictionary in s.events:
			if ev["fx"] == "defensive_bite":
				bites += 1
		s.events.clear()
		if int(s.meal["tick"]) != held_tick:
			gaps_show_held = false
	s.fl()["enemies"].erase(e)
	for i in 30:
		tick()
		if g.defensive_frame() < 0:
			break
	check(bites >= 2 and gaps_show_held and int(s.meal["tick"]) == held_tick + 1, "[%s] a tough attacker: %d readable bites in 3 s, the close-up never moves off frame %d, then resumes from it" % [v, bites, held_tick])
	var r: Dictionary = finish(s, int(b["id"]))
	check(r["pays"] == 1, "[%s] still exactly one payout" % v)


func t_release_regrab_in_hold(v: String) -> void:
	var s: RtSim5 = fresh(v)
	var b: Dictionary = to_pull(s)
	var bid: int = int(b["id"])
	var vt: String = String(s.meal["variant"])
	var pos: Vector2 = b["pos"]
	var e: Dictionary = attacker(s, 999.0)
	ticks(10)
	var mid: bool = g.defensive_frame() >= 0
	var food0: float = s.food
	s.release_meal("test")
	check(mid and s.meal.is_empty() and not b["claimed"] and b["pos"] == pos and s.food == food0 and not (s.stats["paid_ids"] as Array).has(bid),
			"[%s] release during the hold: claim dropped, corpse stays on the staging grip, zero payout" % v)
	s.fl()["enemies"].erase(e)
	var regrab_variant: String = ""
	for i in 120:
		tick()
		if not s.meal.is_empty():
			regrab_variant = String(s.meal["variant"])
			break
	var r: Dictionary = finish(s, bid)
	check(regrab_variant == vt and r["pays"] == 1, "[%s] regrab: the same feed style (%s), one payout" % [v, regrab_variant])


func t_save_reload_in_hold(v: String) -> void:
	var s: RtSim5 = fresh(v)
	var b: Dictionary = to_pull(s)
	var bid: int = int(b["id"])
	var vt: String = String(s.meal["variant"])
	var e: Dictionary = attacker(s, 999.0)
	ticks(8)
	var bh: int = int(s.meal["bite_hold"])
	var held_tick: int = int(s.meal["tick"])
	var pos: Vector2 = b["pos"]
	var path := "user://rt_v5ab2_test/check_hold_%s.txt" % v
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://rt_v5ab2_test"))
	s.save_to(path)
	var s2: RtSim5 = fresh("pld" if v == "v5" else "v5")
	s2.load_from(path)
	g._after_load()
	var b2: Dictionary = s2._body_by_id(s2.fl(), bid)
	check(bh > 0 and int(s2.meal["bite_hold"]) == bh and int(s2.meal["tick"]) == held_tick and String(s2.meal["variant"]) == vt and s2.feed_variant == v and b2["pos"].distance_to(pos) < 0.01 and g.defensive_frame() == 24 - bh,
			"[%s] save / reload during the hold: bite frame %d, held tick %d, feed style %s and corpse position restored" % [v, 24 - bh, held_tick, vt])
	s2.fl()["enemies"].clear()
	var r: Dictionary = finish(s2, bid)
	check(r["pays"] == 1 and r["pay_local"] == int(s2.prof(vt)["clear"]), "[%s] after the reload it resumes and pays once at prey clear" % v)


func t_after_mouth_opens() -> void:
	var s: RtSim5 = fresh("auto")
	s.force_socket = "left"
	var b: Dictionary = corpse(s, s.stage_native("left") + Vector2(-30, -6))
	for i in 60 * 10:
		tick()
		if not s.meal.is_empty() and s.meal["phase"] == "local" and int(s.meal["tick"]) >= 74:
			break
	s.force_socket = ""
	var t0: int = int(s.meal["tick"])
	var e: Dictionary = attacker(s, 999.0)
	var def: int = 0
	for i in 60:
		g.sim_tick()
		for ev: Dictionary in s.events:
			if ev["fx"] == "defensive_bite":
				def += 1
		s.events.clear()
	check(def == 0 and g.defensive_frame() < 0 and int(s.meal["tick"]) == t0 and s.close_up_body_frame() >= 40,
			"after the mouth opens (PLD tick %d, body frame %d) a bite still holds the meal but is NOT drawn (no defensive art over an open mouth): open issue" % [t0, s.close_up_body_frame()])
	s.fl()["enemies"].erase(e)
	var r: Dictionary = finish(s, int(b["id"]))
	check(r["pays"] == 1, "...and it finishes with one payout")


func t_roach_fallback_hold() -> void:
	var s: RtSim5 = fresh("auto")
	var b: Dictionary = to_pull(s, "roach")
	var vt: String = String(s.meal["variant"])
	var held_tick: int = int(s.meal["tick"])
	attacker(s, 0.5)
	var frames: int = 0
	for i in 40:
		tick()
		if g.defensive_frame() >= 0:
			frames += 1
		elif frames > 0:
			break
	check(vt == "v5" and frames == 24 and int(s.meal["tick"]) == held_tick + 1, "roach-left under AUTO uses the v5 fallback; the readable defensive bite and resume work there too")
	var r: Dictionary = finish(s, int(b["id"]))
	check(r["pays"] == 1, "roach: one payout")
