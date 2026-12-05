extends SceneTree
## Stress harness for the sprout combat set: one grown Gulper away from Albi, with live rats and roaches
## spawned next to it (RtSim.spawn_at, existing kinds and stats) until it is killed. Rules unchanged.
## Runs with the set on (attack v1) and off; the simulation must match, and the presentation must handle
## repeated hits, attack interruption, death priority and held remains.
##   godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 -s res://tools/rt/integration/sprout_stress_checks.gd

var plan: Array = [true, false]
var stage := 0
var g: Node = null
var n := 0
var ok := 0
var bad := 0
var runs: Array = []
var gid := -1
var death_seen_t := -1.0
var remains_frames: Array = []
var remains_until_calm := true
var shown_after_death := 0


func check(c: bool, w: String) -> void:
	if c:
		ok += 1; print("ok   ", w)
	else:
		bad += 1; print("FAIL ", w)


func _initialize() -> void:
	_next()


func _next() -> void:
	if g != null:
		g.queue_free()
		g = null
	if stage >= plan.size():
		_report()
		return
	OS.set_environment("RT_SEED", "5")
	OS.set_environment("RT_FREEZE", "1")
	if plan[stage]:
		OS.unset_environment("INTEG_NO_SPROUT_SET")
	else:
		OS.set_environment("INTEG_NO_SPROUT_SET", "1")
	OS.set_environment("INTEG_ATTACK", "v1")
	g = load("res://scenes/rt/integration/IntegrationGame_v1.tscn").instantiate()
	root.add_child(g)
	n = 0
	gid = -1
	death_seen_t = -1.0
	remains_frames = []
	shown_after_death = 0


func _process(_d: float) -> bool:
	if g == null:
		return false
	n += 1
	var sim: RtSim = g.sim
	var h: Vector2 = sim.fl()["heart"]
	var spot: Vector2 = h + Vector2(360, 150)
	if n == 2:
		sim.food = 20.0
		print("plant: ", sim.plant("gulper", h + Vector2(200, 60)))
		gid = int(sim.fl()["plants"][-1]["id"])
	# after it is grown (5 s), every 0.75 s drop a rat or roach right beside it, up to 14
	if n > 360 and n % 45 == 0 and n < 360 + 45 * 14 and not sim.plant_by_id(sim.fl(), gid).is_empty():
		var c: Dictionary = sim.plant_by_id(sim.fl(), gid)
		sim.spawn_at("rat" if (n / 45) % 2 == 0 else "roach", c["pos"] + Vector2(46, 8).rotated(n * 0.7))
	if plan[stage] and gid >= 0:
		var alive: bool = not sim.plant_by_id(sim.fl(), gid).is_empty()
		for d: Dictionary in g.sprout_deaths:
			if int(d["id"]) == gid:
				if death_seen_t < 0:
					death_seen_t = sim.t
				remains_frames.append(g._clip_frame("death", sim.t - float(d["t0"])))
				if alive:
					shown_after_death += 1
		if death_seen_t >= 0 and g.sprout_deaths.filter(func(d: Dictionary) -> bool: return int(d["id"]) == gid).is_empty():
			# remains removed: only allowed once a calm has begun
			if sim.fl()["wave_state"] == "wave":
				remains_until_calm = false
	if sim.t >= 40.0 or sim.phase != "play":
		runs.append({"set": plan[stage], "food": snappedf(sim.food, 0.001), "kills": sim.stats["kills"], "lost": sim.stats["plants_lost"],
				"hp": snappedf(float(sim.albi["hp"]), 0.001), "t": snappedf(sim.t, 0.001), "log": g.sprout_log.duplicate(true),
				"death_t": death_seen_t, "remains": remains_frames.duplicate(), "shown_after": shown_after_death, "until_calm": remains_until_calm})
		stage += 1
		_next()
	return false


func _report() -> void:
	var a: Dictionary = runs[0]
	var b: Dictionary = runs[1]
	print("on : food %s kills %s lost %s hp %s t %s" % [a["food"], a["kills"], a["lost"], a["hp"], a["t"]])
	print("off: food %s kills %s lost %s hp %s t %s" % [b["food"], b["kills"], b["lost"], b["hp"], b["t"]])
	check(a["food"] == b["food"] and a["kills"] == b["kills"] and a["lost"] == b["lost"] and a["hp"] == b["hp"], "stress: simulation identical with the sprout set on and off")
	check(int(a["lost"]) >= 1, "stress: the Gulper was killed by enemies (%d plants lost)" % int(a["lost"]))
	var count: Dictionary = {}
	for e: Dictionary in a["log"]:
		count[e["what"]] = int(count.get(e["what"], 0)) + 1
	print("stress clip log counts: ", count)
	check(int(count.get("hurt_suppressed", 0)) >= 1, "stress: repeated hits during a running hurt did not restart it (%d suppressed, %d hurt clips)" % [int(count.get("hurt_suppressed", 0)), int(count.get("hurt", 0))])
	check(int(count.get("death", 0)) == 1 and float(a["death_t"]) >= 0, "stress: exactly one death clip, at t=%.2f" % float(a["death_t"]))
	var mono: bool = true
	var rf: Array = a["remains"]
	for i in range(1, rf.size()):
		if int(rf[i]) < int(rf[i - 1]):
			mono = false
	check(mono and not rf.is_empty() and int(rf[-1]) == 16, "stress: death never loops or returns to idle; it holds frame 16 (%d ticks drawn)" % rf.size())
	check(int(a["shown_after"]) == 0, "stress: the dead plant is never drawn alive alongside its death clip")
	check(bool(a["until_calm"]), "stress: remains stay down until the wave ends")
	print("SPROUT STRESS CHECKS: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
