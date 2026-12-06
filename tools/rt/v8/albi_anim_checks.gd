extends SceneTree
## 77.59 "Albie must never freeze". Plays the default scene with natural arrivals (rats / roaches come in, Albi
## bites, grabs with the vine, chews, gulps, digests), then pauses (Space) and opens the notebook (E), and on every
## rendered frame records what owns Albi's body: an idle clip frame, a feed clip frame (close-up / chew / gulp /
## settle / bite / defensive bite) or the bare still feed_body frame. Pass = the bare still frame never shows for
## more than one frame at a time, and no body signature holds longer than the longest authored hold (0.5 s) while
## the game is running or the notebook / pause is up with Albi's body free.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/albi_anim_checks.gd

var g: Node
var ok := 0
var bad := 0
var rec: Array = []  # [t_wall, sig, paused, free]
const MAX_HOLD := 0.5


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)
	_run.call_deferred()


func sig() -> String:
	if g.sim == null or g.sim.phase != "play":
		return "phase:" + String(g.sim.phase)
	var fr: Array = g.idle_frame()
	if not fr.is_empty():
		return "idle:%s#%d" % [fr[0].get_file(), fr[1]]
	var fb: Array = g.fight_body() if g.has_method("fight_body") else []
	if not fb.is_empty():
		return "fight:%s#%d" % [String(fb[0]).get_file(), fb[1]]
	var st: Dictionary = g.rv_state()
	if st["mode"] != "":
		return "feed:%s#%s" % [st["mode"], str(st.get("frame", st.get("body_frame", 0)))]
	var df: int = g.defensive_frame()
	if df >= 0:
		return "defensive#%d" % df
	var b: Array = g.vw.get("body", ["feed_body", 0])
	if b != ["feed_body", 0]:
		return "bite:%s#%d" % [b[0], b[1]]
	return "STILL"


func key(k: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func sample(n: int, label: String) -> void:
	var t: float = 0.0
	for i in n:
		if g.sim.phase == "play":
			g.sim.albi["hp"] = maxf(float(g.sim.albi["hp"]), float(g.sim.albi["max_hp"]) * 0.5)  # an animation check, not a survival run
		await process_frame
		t += 1.0 / 60.0
		rec.append([label, g.sim.t, sig(), g.paused, g.idle_free() if g.has_method("idle_free") else g.albi_neutral()])


func _run() -> void:
	await process_frame
	var s: RtSim7 = g.sim
	g.speed = 1.0
	g.paused = false
	s.food = 40
	s.fl()["next_arrival"] = 2.0
	print("HUD: ", g.hud.get_class())
	await sample(60 * 75, "play")  # ~75 s of natural play
	var meals: int = 0
	var bites: int = 0
	for e: Dictionary in s.events:
		if e["fx"] == "meal_done":
			meals += 1
		if e["fx"] == "albi_bite":
			bites += 1
	print("   sim t=%.1f  bites=%d meals=%d  idles started=%s" % [s.t, bites, meals, g.idles.played])
	key(KEY_SPACE)
	await sample(180, "paused")
	key(KEY_SPACE)
	await sample(30, "play")
	key(KEY_E)
	await sample(180, "notebook")
	key(KEY_ESCAPE)
	await sample(60, "play")
	await fight_case("local")
	await fight_case("chew")
	_report(meals, bites)


## Deterministic: wait (manual sim ticks) for a meal to reach `phase`, then park a tanky rat on Albi so the sim
## holds the meal. Albi must keep moving (fight pose), bites must play the defensive clip, and the sim's meal
## tick must not move while held (presentation only).
func fight_case(phase: String) -> void:
	if not g.has_method("fight_body"):
		return
	var s: RtSim7 = g.sim
	g.paused = true
	s.food = 40
	for e: Dictionary in s.fl()["enemies"].duplicate():
		s.fl()["enemies"].erase(e)
	var n: int = 0
	while n < 60 * 120 and not (not s.meal.is_empty() and String(s.meal["phase"]) == phase and int(s.meal.get("bite_hold", 0)) == 0 and (phase != "local" or not s.close_up_pre_commit())):
		if n % 120 == 0 and s.meal.is_empty() and s.fl()["bodies"].is_empty() and s.fl()["enemies"].is_empty():
			var r0: Dictionary = s.spawn_at("rat", Vector2(s.fl()["heart"]) + Vector2(260, 30))
			r0["hp"] = 0.1
		g.sim_tick()
		n += 1
	if s.meal.is_empty() or String(s.meal["phase"]) != phase:
		check(false, "fight during %s: couldn't reach that meal phase (%s)" % [phase, s.meal.get("phase", "no meal")])
		return
	var tick0: int = int(s.meal["tick"])
	var rat: Dictionary = s.spawn_at("rat", Vector2(s.fl()["heart"]) + Vector2(40, 10))
	rat["hp"] = 999.0
	rat["max_hp"] = 999.0
	var sigs: Dictionary = {}
	var still_max: int = 0
	var run: int = 0
	var prev: String = ""
	var def_seen: bool = false
	var held_ticks: int = 0
	var worst_sig: String = ""
	for i in 180:
		s.albi["hp"] = float(s.albi["max_hp"])
		g.sim_tick()
		if s.meal.is_empty() or not bool(s.meal.get("held", false)):
			continue
		held_ticks += 1
		var sg: String = sig()
		sigs[sg] = true
		def_seen = def_seen or (g.fight_bite >= 0)
		run = run + 1 if sg == prev else 1
		prev = sg
		if run > still_max:
			still_max = run
			worst_sig = sg
	print("   fight during %s: held %d ticks, %d distinct body frames, longest same frame %d ticks (%s), meal tick %d -> %d" % [phase, held_ticks, sigs.size(), still_max, worst_sig, tick0, int(s.meal.get("tick", -1))])
	check(held_ticks > 60 and sigs.size() >= 8 and still_max <= 30 and def_seen, "fight during %s: Albi keeps moving (bites play the defensive clip; longest hold %.2f s)" % [phase, still_max / 60.0])
	check(not s.meal.is_empty() and int(s.meal["tick"]) == tick0, "fight during %s: the sim still holds the meal on the same tick (presentation only)" % phase)
	s.fl()["enemies"].erase(rat)
	for i in 30:
		g.sim_tick()
	g.paused = false


func _report(meals: int, bites: int) -> void:
	var still_frames: int = 0
	var still_run: int = 0
	var worst_still: int = 0
	var counts: Dictionary = {}
	var longest: Dictionary = {}  # label -> [secs, sig]
	var run_sig: String = ""
	var run_t0: float = 0.0
	var run_label: String = ""
	for i in rec.size():
		var r: Array = rec[i]
		var kind: String = String(r[2]).get_slice(":", 0).get_slice("#", 0)
		counts[kind] = int(counts.get(kind, 0)) + 1
		if r[2] == "STILL":
			still_frames += 1
			still_run += 1
			worst_still = maxi(worst_still, still_run)
		else:
			still_run = 0
		if r[2] != run_sig or r[0] != run_label:
			run_sig = r[2]
			run_t0 = float(r[1]) if r[0] == "play" else float(i) / 60.0
			run_label = r[0]
		var held: float = (float(r[1]) - run_t0 + 1.0 / 60.0) if r[0] == "play" else (float(i) / 60.0 - run_t0 + 1.0 / 60.0)
		var lk: String = r[0] + ("" if r[4] or r[0] == "play" else " (body busy)")
		if held > float(longest.get(lk, [0.0])[0]):
			longest[lk] = [held, r[2], "at sim t %.2f" % float(r[1])]
	print("   frames by owner: ", counts)
	print("   longest unchanged body per phase: ", longest)
	check(int(counts.get("feed", 0)) > 0 and int(counts.get("bite", 0)) > 0, "the run saw Albi bite and eat (%d bite frames, %d feed frames)" % [counts.get("bite", 0), counts.get("feed", 0)])
	check(worst_still <= 1, "the bare still body never shows for more than a frame (total %d frames, worst run %d)" % [still_frames, worst_still])
	for lk: String in ["play", "paused", "notebook"]:
		if longest.has(lk):
			check(float(longest[lk][0]) <= MAX_HOLD + 0.05, "%s: no body frame holds longer than %.2f s (longest %.2f s on %s)" % [lk, MAX_HOLD, longest[lk][0], longest[lk][1]])
	print("%d ok, %d failed" % [ok, bad])
	print("DONE")
	quit(1 if bad > 0 else 0)
