extends SceneTree
## Short gameplay capture for the B1F environment update (single left grate, 0.24 s overhead shadow, open
## east/west edges) through the active Feed A/B scene line (Anim v6a = Feed A/B v2 + animations), at x1.
## Two overhead passes (env clock 2 s and 12 s) and a rat fight in between so Albi's kill sets off the impact
## dust, pebbles, puddle ripples and ivy.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 --write-movie out.avi
##       --fixed-fps 60 -s res://tools/rt/v6/record_env_b1f.gd
const H := Vector2(960, 650)
var g: Node
var n := 0
var shots_dir := ""
var log: Array = []
var rat: Dictionary = {}
var impacts := 0
var last_hit := -10.0


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v6a_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v6/AnimGame_v6a.tscn").instantiate()
	root.add_child(g)


func say(t: String) -> void:
	var line: String = "[%6.2f s | env %5.2f] %s" % [g.sim.t, g.env.clock, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if shots_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	img.save_png(shots_dir.path_join("%s.png" % name))


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim5 = g.sim
	if n == 1:
		g.speed = 1.0
		s.fl()["next_arrival"] = 99999.0
		s.fl()["first_done"] = true
		g.env.clock = 0.9  # first overhead pass about 1.1 s into the clip
		say("start: B1F in the Feed A/B v2 + v6a scene, one grate on the left")
		return false
	s.fl()["next_arrival"] = 99999.0
	var local: float = fposmod(g.env.clock, 10.0) - 2.0
	if local >= 0.0 and local < 1.0 / 60.0:
		say("overhead shadow pass starts (0.24 s)")
	if local >= 0.10 and local < 0.10 + 1.0 / 60.0:
		shot("pass_%d" % int(g.env.clock / 10.0))
	if g.env.hit_time != last_hit:
		last_hit = g.env.hit_time
		impacts += 1
		say("major impact at native %s: dust, pebbles, puddles and ivy in reach react" % str(g.env.impact))
	if g.env.hit_time > 0.0 and absf(g.env.clock - g.env.hit_time - 0.45) < 0.5 / 60.0:
		shot("impact_reaction")
	if n == 150:
		rat = s.spawn_at("rat", H + Vector2(-420, 30))
		say("a rat comes in from the open west edge")
	if n == 170:
		var rat2: Dictionary = s.spawn_at("rat", H + Vector2(440, -20))
		say("a second rat from the open east edge")
	# capture harness, as in record_v6a: nudge a rat stalled exactly at its stop distance (pre-existing sim stall)
	for e: Dictionary in s.fl()["enemies"]:
		var tg: Dictionary = e.get("tgt", {})
		if tg.has("pos") and int(e.get("_nudged", 0)) == 0 and (e["pos"] as Vector2).distance_to(tg["pos"]) <= float(tg["radius"]) + float(e["radius"]) * 0.6 + 0.01:
			e["pos"] = (e["pos"] as Vector2).move_toward(tg["pos"], 0.5)
			e["_nudged"] = 1
	if g.env.clock >= 12.45:
		say("end: %d impact(s); kills %d" % [impacts, int(s.stats.get("kills", 0))])
		if shots_dir != "":
			var f := FileAccess.open(shots_dir.path_join("record_log.txt"), FileAccess.WRITE)
			f.store_string("\n".join(PackedStringArray(log)))
			f.close()
		return true
	return false
