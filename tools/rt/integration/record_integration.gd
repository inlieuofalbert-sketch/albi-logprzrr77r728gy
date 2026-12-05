extends SceneTree
## Engine-rendered recordings of the asset integration build v1 (no player input; same rules as main).
##   SCEN=wave RT_SEED=3 FRAMES=3600 godot --path . --resolution 960x540 --write-movie out.avi --fixed-fps 60 \
##       -s res://tools/rt/integration/record_integration.gd
## SCEN: wave   - B1F, a Needle Spitter and a Gulper planted at the start, ordinary waves
##       legacy - the same run drawn with the main-branch look (F2), for before/after
##       junction - the same run on the approved junction background + stone lip (F4)
##       react  - test harness: three scripted "major impacts" (presentation only) near the ivy, the
##                puddles and the rubble, to show the delayed reactions and the return to rest
##       b2f    - test harness: plays B1F headlessly to the first calm after 40 s, marks the floor cleared
##                (skips the trial; presentation capture only) and descends, then records B2F
## Prints every feed-runtime event with its recorded frame number, so stills can be pulled exactly.
var s: Node
var n := 0
var scen := ""
var t0 := 0
var t_start := 0.0
var last_body := -1
var interrupted: Dictionary = {}


func _initialize() -> void:
	scen = OS.get_environment("SCEN") if OS.has_environment("SCEN") else "wave"
	OS.set_environment("RT_FREEZE", "1")
	if scen == "junction":
		OS.set_environment("INTEG_JUNCTION", "1")
	s = load("res://scenes/rt/integration/IntegrationGame_v1.tscn").instantiate()
	root.add_child(s)


func _process(_d: float) -> bool:
	n += 1
	var g = s.sim
	if n == 1:
		s.legacy_view = scen == "legacy"
		g.food = 30.0
		if OS.has_environment("NOPLANTS"):
			pass
		elif OS.has_environment("GULPERS"):  # sprout combat test: three Gulpers as stand-in sprout hosts
			var h: Vector2 = g.fl().heart
			for off: Vector2 in [Vector2(-170, 40), Vector2(170, 40), Vector2(0, 140)]:
				g.plant("gulper", h + off)
		else:
			g.plant("spitter", g.fl().heart + Vector2(-190, 40))
			g.plant("gulper", g.fl().heart + Vector2(190, 60))
		if OS.has_environment("SKIP_TO"):  # play headlessly (same fixed steps, same rules) up to SKIP_TO s
			while g.t < float(OS.get_environment("SKIP_TO")) and g.phase == "play":
				var b0: int = g.events.size()
				g.step(1.0 / 60.0)
				s.vw = s.bridge.update(g, g.events.slice(b0))
				g.events.clear()
		if scen == "b2f":
			while not (g.t > 40.0 and g.fl()["wave_state"] == "calm"):
				var before: int = g.events.size()
				g.step(1.0 / 60.0)
				s.vw = s.bridge.update(g, g.events.slice(before))
				g.events.clear()
			g.fl()["cleared"] = true
			print("descend: ", g.descend(), " at t=%.2f" % g.t)
			g.events.clear()
		t0 = s.bridge.rt.ticks
		t_start = g.t
	if scen == "react":
		var hits: Dictionary = {30: Vector2(48, 92), 200: Vector2(330, 128), 380: Vector2(120, 160)}
		if hits.has(n):
			s.env.major_impact(hits[n])
			print("impact frame %d at %s" % [n, hits[n]])
	if n > 1 and s.bridge.body_id != last_body:
		last_body = s.bridge.body_id
		if last_body >= 0:
			var bs: Array = g.fl()["bodies"].filter(func(b: Dictionary) -> bool: return int(b["id"]) == last_body)
			print("meal frame %d body %d kind %s" % [n, last_body, bs[0]["kind"] if not bs.is_empty() else "?"])
	# INTERRUPT=k: test harness. During the first k meals, once the feed reaches frame 8, drop one live
	# roach (alternating with a rat) right beside Albi so he must stop and bite mid-meal (hold -> resume).
	if OS.has_environment("INTERRUPT") and last_body >= 0 and not interrupted.has(last_body) and interrupted.size() < int(OS.get_environment("INTERRUPT")):
		if s.bridge.rt.fi() >= 8:
			var kind: String = "roach" if interrupted.size() % 2 == 0 else "rat"
			g.spawn_at(kind, g.fl().heart + Vector2(85, 20))
			interrupted[last_body] = n
			print("interrupt frame %d spawn %s" % [n, kind])
	if n == int(OS.get_environment("FRAMES")):
		for x: Dictionary in s.bridge.rt.log:
			if x["tick"] >= t0:
				print("feed %s frame %d %s" % [x["what"], x["tick"] - t0 + 1, x.get("sp", "")])
		for x: Dictionary in s.bridge.log:
			print("bridge ", x)
		for x: Dictionary in s.sprout_log:
			print("sprout %s id %d t %.3f frame %d" % [x["what"], x["id"], x["t"], roundi((x["t"] - t_start) * 60.0) + 1])
		print("end t=%.2f food=%.1f floor=%s wave=%d" % [g.t, g.food, g.fl()["id"], g.fl()["wave_no"]])
		quit()
	return false
