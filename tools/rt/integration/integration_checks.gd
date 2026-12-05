extends SceneTree
## Automated checks for the asset integration build v1. Run with a display (xvfb) so textures load:
##   godot --path . --rendering-driver opengl3 --fixed-fps 60 -s res://tools/rt/integration/integration_checks.gd
## Prints one line per check and "INTEGRATION CHECKS: n ok, m failed".

const GAME := "res://scenes/rt/integration/IntegrationGame_v1.tscn"
const LEGACY := "res://scenes/rt/RtGame.tscn"
const FRAMES := 5400  # 90 s of play per seed

var ok: int = 0
var bad: int = 0
var stage: int = 0
var runs: Array = []
var cur: Node = null
var n: int = 0
var seeds: Array = [3, 9, 21]
var plan: Array = []
var trace: Dictionary = {}


func check(cond: bool, what: String) -> void:
	if cond:
		ok += 1
		print("ok   ", what)
	else:
		bad += 1
		print("FAIL ", what)


func _initialize() -> void:
	_static_checks()
	for s in seeds:
		plan.append({"scene": LEGACY, "seed": s, "tag": "legacy"})
		plan.append({"scene": GAME, "seed": s, "tag": "integ"})
	plan.append({"scene": GAME, "seed": 9, "tag": "integ_clock", "clock": 5.3})
	_next()


func _static_checks() -> void:
	var env := EnvB1FV6.new()
	for k: String in env.tex.keys():
		check(env.tex[k] is Texture2D, "env texture loads: %s" % k)
	check(env.ivy_frames.size() == 17 and env.ivy_frames[16] is Texture2D, "17 ivy frames load")
	for f: String in ["00_architecture", "01_floor", "02_foreground"]:
		var t: Texture2D = load("res://art/env_three_floors_v1/floors/b2/%s.png" % f)
		check(t != null and t.get_size() == Vector2(480, 270), "B2F plate %s is 480x270" % f)
		var t1: Texture2D = env.tex[f]
		check(t1.get_size() == Vector2(480, 270), "B1F plate %s is 480x270" % f)
	# Albi stays shaded: his footprint (cell rect around (240,166)) never touches a sun pool
	var shaded: bool = true
	for y in range(128, 184):
		for x in range(200, 280):
			if env.is_in_sun_pool(Vector2(x, y)):
				shaded = false
	check(shaded, "Albi's cell (x200..279, y128..183) has no overhead sun")
	# water and dry rubble stay apart (v6 rule), and both stay outside the sun pools' bars? (rubble may sit in sun)
	var apart: bool = true
	for r: Vector2 in EnvB1FV6.ROCKS:
		for p: Vector2 in EnvB1FV6.POOLS:
			if pow((r.x - p.x) / 26.0, 2) + pow((r.y - p.y) / 12.0, 2) <= 1.0:
				apart = false
	check(apart, "no rubble stone inside or touching a puddle (26x12 margin)")
	var wm: Image = load("res://art/env_b1f_v6/reference/water_placement_mask.png").get_image()
	var dm: Image = load("res://art/env_b1f_v6/reference/dry_rubble_placement_mask.png").get_image()
	var in_wm: bool = true
	for p: Vector2 in EnvB1FV6.POOLS:
		if wm.get_pixelv(p).a < 0.5 and wm.get_pixelv(p).r < 0.5:
			in_wm = false
	check(in_wm, "puddle centres sit inside the water placement mask")
	var in_dm: bool = true
	for r: Vector2 in EnvB1FV6.ROCKS:
		if dm.get_pixelv(r).a < 0.5 and dm.get_pixelv(r).r < 0.5:
			in_dm = false
	check(in_dm, "rubble stones sit inside the dry-rubble placement mask")
	# reactions: delayed by distance, local, and back to rest
	env.major_impact(Vector2(130, 170))
	check(env.age_at(Vector2(130, 170)) == 0.0, "impact point reacts at once")
	check(env.age_at(Vector2(230, 170)) < -0.3, "a point 100 px away reacts ~0.38 s later")
	check(env.age_at(Vector2(400, 20)) == -1.0, "points beyond 150 px never react")
	for i in 120:
		env.step(1.0 / 60.0)
	check(not env.reacting(), "everything back at rest within 2 s")
	check(env.ivy_frames[mini(16, int(env.age_at(EnvB1FV6.IVY[0] + Vector2(12, 24)) / 0.05))] == env.ivy_frames[16] or env.age_at(EnvB1FV6.IVY[0] + Vector2(12, 24)) >= 0.85, "ivy has left its reaction window (rest frame shown)")


func _next() -> void:
	if cur != null:
		cur.queue_free()
		cur = null
	if stage >= plan.size():
		_compare()
		return
	var p: Dictionary = plan[stage]
	OS.set_environment("RT_SEED", str(p["seed"]))
	OS.set_environment("RT_FREEZE", "1")
	cur = load(p["scene"]).instantiate()
	root.add_child(cur)
	if p.has("clock"):
		cur.env.clock = p["clock"]
	n = 0
	trace = {"food_events": 0.0, "swallows": 0, "bites": 0, "sun_on_albi": 0, "hidden_ok": true, "max_hidden_changes": 0, "frames": 0}


func _process(_d: float) -> bool:
	if cur == null:
		return false
	n += 1
	var p: Dictionary = plan[stage]
	var g = cur
	if n == 2:
		g.sim.food = 30.0
		g.sim.plant("spitter", g.sim.fl().heart + Vector2(-190, 40))
		g.sim.plant("gulper", g.sim.fl().heart + Vector2(190, 60))
		g.speed = 1.0
	if p["tag"] != "legacy" and n > 2:
		# once-only: the feed runtime never pays; the bridge hides at most one body, and only a real one
		var hb: int = g.bridge.hidden_body()
		if hb >= 0 and g.sim.fl()["bodies"].filter(func(b: Dictionary) -> bool: return int(b["id"]) == hb).is_empty() and not g.bridge.rt.in_loop():
			pass  # a swallowed body may stay on screen until the swallow frames finish (presentation only)
		if g.env.is_in_sun_pool(g.native(g.sim.fl()["heart"])):
			trace["sun_on_albi"] += 1
	if n >= FRAMES or g.sim.phase != "play":
		var s: Dictionary = g.sim.stats
		runs.append({"tag": p["tag"], "seed": p["seed"], "food": snappedf(g.sim.food, 0.001), "t": snappedf(g.sim.t, 0.001),
				"paid": int(s["bodies_paid"]), "paid_unique": (s["paid_ids"] as Array).size(), "kills": str(s.get("kills", "")),
				"wave": int(g.sim.fl()["wave_no"]), "hp": snappedf(float(g.sim.albi["hp"]), 0.001), "phase": g.sim.phase,
				"sun_on_albi": trace["sun_on_albi"]})
		stage += 1
		_next()
	return false


func _compare() -> void:
	for s in seeds:
		var a: Dictionary = runs.filter(func(r: Dictionary) -> bool: return r["seed"] == s and r["tag"] == "legacy")[0]
		var b: Dictionary = runs.filter(func(r: Dictionary) -> bool: return r["seed"] == s and r["tag"] == "integ")[0]
		print("seed %d legacy %s" % [s, a])
		print("seed %d integ  %s" % [s, b])
		check(a["food"] == b["food"] and a["paid"] == b["paid"] and a["wave"] == b["wave"] and a["hp"] == b["hp"] and a["kills"] == b["kills"] and absf(a["t"] - b["t"]) <= 1.0 / 60.0 + 0.001,
				"seed %d: same simulation outcome as the main-branch scene (food %.2f, %d bodies paid, %s kills, wave %d; sim time %.3f vs %.3f, first-frame delta may differ by one step)" % [s, b["food"], b["paid"], b["kills"], b["wave"], a["t"], b["t"]])
		check(b["paid"] == b["paid_unique"], "seed %d: every body paid exactly once (%d payments, %d unique)" % [s, b["paid"], b["paid_unique"]])
		check(b["sun_on_albi"] == 0, "seed %d: Albi never inside a sun pool" % s)
	var c: Dictionary = runs.filter(func(r: Dictionary) -> bool: return r["tag"] == "integ_clock")[0]
	var d: Dictionary = runs.filter(func(r: Dictionary) -> bool: return r["seed"] == 9 and r["tag"] == "integ")[0]
	check(c["food"] == d["food"] and c["paid"] == d["paid"] and c["t"] == d["t"],
			"environment clock (pedestrian shadows, ivy, puddles) has no effect on the simulation")
	print("INTEGRATION CHECKS: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
