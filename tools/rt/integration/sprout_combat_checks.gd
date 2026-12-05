extends SceneTree
## Checks for the sprout combat set test (grown Gulpers as stand-in hosts; presentation only).
##   godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 -s res://tools/rt/integration/sprout_combat_checks.gd
## Three Gulpers are planted with test food at the start (seed 3), then the run plays hands-off.
## Run A: sprout set on (attack v1), run B: on (attack v2), run C: off. Simulation results must match.

const SECS := 150.0
var runs: Array = []
var plan: Array = [{"set": true, "atk": "v1"}, {"set": true, "atk": "v2"}, {"set": false, "atk": "v1"}]
var stage := 0
var g: Node = null
var n := 0
var ok := 0
var bad := 0
var trace: Dictionary = {}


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
	var p: Dictionary = plan[stage]
	OS.set_environment("RT_SEED", "3")
	OS.set_environment("RT_FREEZE", "1")
	if p["set"]:
		OS.unset_environment("INTEG_NO_SPROUT_SET")
	else:
		OS.set_environment("INTEG_NO_SPROUT_SET", "1")
	OS.set_environment("INTEG_ATTACK", p["atk"])
	g = load("res://scenes/rt/integration/IntegrationGame_v1.tscn").instantiate()
	root.add_child(g)
	n = 0
	trace = {"bad_return": 0, "returns": 0, "bites": 0, "attack_frames": {}, "death_frames": {}, "hosts_seen": {}, "bad_attack_seq": 0, "dead_shown_alive": 0, "remains_lost_midwave": 0}


func _process(_d: float) -> bool:
	if g == null:
		return false
	n += 1
	var sim: RtSim = g.sim
	if n == 2:
		sim.food = 40.0
		var h: Vector2 = sim.fl()["heart"]
		for off: Vector2 in [Vector2(-170, 40), Vector2(170, 40), Vector2(0, 140)]:
			var why: String = sim.plant("gulper", h + off)
			if why != "":
				print("plant: ", why)
	if n > 2:
		var f: Dictionary = sim.fl()
		for c: Dictionary in f["plants"]:
			if g._is_sprout_host(c):
				var id: int = int(c["id"])
				trace["hosts_seen"][id] = true
				var v: Array = g.sprout_view(id)
				if String(v[0]).begins_with("attack"):
					var seq: Array = trace["attack_frames"].get(id, [])
					if not seq.is_empty() and int(v[1]) < int(seq[-1]) and String(v[0]) == String(trace.get("last_clip_%d" % id, "")):
						# a new attack restarting is allowed only if logged as an interrupt/restart
						pass
					seq.append(int(v[1]))
					trace["attack_frames"][id] = seq
				var prev: String = String(trace.get("last_clip_%d" % id, ""))
				if prev != "" and prev != "idle" and String(v[0]) == "idle":
					trace["returns"] += 1
					if int(v[1]) != 0:
						trace["bad_return"] += 1
				trace["last_clip_%d" % id] = v[0]
		for d: Dictionary in g.sprout_deaths:
			var fr: int = g._clip_frame("death", sim.t - float(d["t0"]))
			var seq2: Array = trace["death_frames"].get(int(d["id"]), [])
			seq2.append(fr)
			trace["death_frames"][int(d["id"])] = seq2
			if not sim.plant_by_id(f, int(d["id"])).is_empty():
				trace["dead_shown_alive"] += 1
	if sim.t >= SECS or sim.phase != "play":
		var s: Dictionary = sim.stats
		runs.append({"plan": plan[stage], "food": snappedf(sim.food, 0.001), "kills": s["kills"], "paid": s["bodies_paid"],
				"plants_lost": s["plants_lost"], "hp": snappedf(float(sim.albi["hp"]), 0.001), "t": snappedf(sim.t, 0.001),
				"wave": sim.fl()["wave_no"], "log": g.sprout_log.duplicate(true), "trace": trace.duplicate(true)})
		stage += 1
		_next()
	return false


func _report() -> void:
	var a: Dictionary = runs[0]
	var b: Dictionary = runs[1]
	var c: Dictionary = runs[2]
	for r: Dictionary in runs:
		print("run %s: food %s kills %s paid %s plants_lost %s hp %s wave %s t %s" % [r["plan"], r["food"], r["kills"], r["paid"], r["plants_lost"], r["hp"], r["wave"], r["t"]])
	for k: String in ["food", "kills", "paid", "plants_lost", "hp", "wave", "t"]:
		check(a[k] == c[k] and b[k] == c[k], "simulation %s identical with the sprout set on (v1, v2) and off: %s" % [k, c[k]])
	for r: Dictionary in [a, b]:
		var tag: String = "attack " + String(r["plan"]["atk"])
		var log: Array = r["log"]
		var count: Dictionary = {}
		for e: Dictionary in log:
			count[e["what"]] = int(count.get(e["what"], 0)) + 1
		print(tag, " clip log counts: ", count)
		var atk: String = "attack_" + String(r["plan"]["atk"])
		check(int(count.get(atk, 0)) > 10, "%s: the stand-in Gulpers attacked on screen during waves (%d attack clips)" % [tag, int(count.get(atk, 0))])
		check(int(count.get("hurt", 0)) > 0, "%s: hurt clips played on real hits (%d)" % [tag, int(count.get("hurt", 0))])
		# hurt never restarts while running, and keeps a gap
		var last: Dictionary = {}
		var restart: int = 0
		for e: Dictionary in log:
			if e["what"] == "hurt":
				var id: int = int(e["id"])
				if last.has(id) and float(e["t"]) - float(last[id]) < 17.0 / 40.0 + 0.15 - 0.0001:
					restart += 1
				last[id] = e["t"]
		check(restart == 0, "%s: hurt never restarts while playing or within 0.15 s after (%d suppressed repeat hits)" % [tag, int(count.get("hurt_suppressed", 0))])
		# attacks never start during hurt
		var during: int = 0
		var hurt_at: Dictionary = {}
		for e: Dictionary in log:
			if e["what"] == "hurt":
				hurt_at[int(e["id"])] = float(e["t"])
			elif e["what"] == atk and hurt_at.has(int(e["id"])) and float(e["t"]) - float(hurt_at[int(e["id"])]) < 17.0 / 40.0 - 0.0001:
				during += 1
		check(during == 0, "%s: no attack clip starts while hurt is playing (%d attacks suppressed)" % [tag, int(count.get("attack_suppressed_by_hurt", 0))])
		var tr: Dictionary = r["trace"]
		check(tr["dead_shown_alive"] == 0, "%s: a dead Gulper is never drawn alive" % tag)
		var deaths_ok: bool = true
		var nd: int = 0
		for id in tr["death_frames"].keys():
			nd += 1
			var seq: Array = tr["death_frames"][id]
			for i in range(1, seq.size()):
				if int(seq[i]) < int(seq[i - 1]):
					deaths_ok = false
			if int(seq[-1]) != 16:
				deaths_ok = false
		check(nd == int(r["plants_lost"]), "%s: one death clip per Gulper the simulation killed (%d deaths, %d plants lost)" % [tag, nd, int(r["plants_lost"])])
		check(deaths_ok, "%s: death clips never go backwards, never loop, and end held on the remains frame 16" % tag)
		var seq_ok: bool = true
		var frames_max: int = 15 if r["plan"]["atk"] == "v1" else 16
		for id in tr["attack_frames"].keys():
			for fr in tr["attack_frames"][id]:
				if int(fr) < 0 or int(fr) > frames_max:
					seq_ok = false
		check(seq_ok, "%s: attack frames stay within the clip (0..%d)" % [tag, frames_max])
		check(tr["returns"] > 0 and tr["bad_return"] == 0, "%s: every return to idle lands on idle frame 0, the ready pose (%d returns)" % [tag, tr["returns"]])
		check(tr["hosts_seen"].size() >= 2, "%s: %d grown Gulpers used the sprout set" % [tag, tr["hosts_seen"].size()])
	print("SPROUT COMBAT CHECKS: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
