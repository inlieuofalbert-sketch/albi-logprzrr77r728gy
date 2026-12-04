extends SceneTree
## 1x recording of the isolated junction feed test during ordinary waves (seed 3, unchanged rules).
##   RT_SEED=3 godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 60 -s res://tools/rt/junction/record_junction_wave.gd
## Before recording, the run is played to START seconds; during recording the only player action is
## planting one Needle Spitter when affordable (NOPLANT=1: no player action at all). Logs readability numbers to /tmp/jx/wave_log.json.
var s: Node
var n := 0
var start := 0.0
var rows := []
const CLIP_RECT := Rect2(358, 256, 160, 112)  # the 80x56 native feed cell at x2, viewport space

func _initialize() -> void:
	s = load("res://scenes/rt/junction/JunctionFeedTest_v1.tscn").instantiate(); root.add_child(s)

func _player(g) -> void:
	if OS.get_environment("NOPLANT") == "1": return
	if g.fl().plants.is_empty() and g.food >= g.price("spitter"):
		g.plant("spitter", g.fl().heart + Vector2(-190, 120))

func _process(_d: float) -> bool:
	n += 1
	var g = s.sim
	if n == 1:
		start = float(OS.get_environment("START"))
		while g.t < start:
			_player(g); g.step(1.0 / 60.0); s.bridge.update(g)
		g.events.clear()
	_player(g)
	var f: int = s.bridge.frame
	var on_screen := 0
	var over_clip := 0
	for e in g.fl().enemies:
		var v: Vector2 = s.V(e.pos)
		if v.x > 0 and v.x < 960 and v.y > 0 and v.y < 540: on_screen += 1
		if f >= 0 and CLIP_RECT.has_point(v + Vector2(0, -6)): over_clip += 1
	rows.append({"t": snappedf(g.t, 0.001), "frame": f, "enemies_on_screen": on_screen, "enemies_inside_clip_area": over_clip, "albi_hp": g.albi.hp, "food": g.food})
	if n == int(OS.get_environment("FRAMES")):
		var active: Array = rows.filter(func(r): return r.frame >= 0)
		var meals: int = s.bridge.log.filter(func(e): return e.what == "swallow_frame_at_payment").size()
		var busy: Array = active.filter(func(r): return r.enemies_on_screen > 0)
		var overl: Array = active.filter(func(r): return r.enemies_inside_clip_area > 0)
		print("recorded %.1f s from t=%.1f: meals shown %d, clip-active frames %d, of which with other prey on screen %d, with prey inside the feed area %d; max prey on screen during a feed %d; albi hp %s; food %s" % [
			rows.size() / 60.0, start, meals, active.size(), busy.size(), overl.size(), (active.map(func(r): return r.enemies_on_screen).max() if active.size() > 0 else 0), g.albi.hp, g.food])
		print("bridge log: ", s.bridge.log.map(func(e): return "%s@%.2f" % [e.what, e.t]))
		var fh := FileAccess.open("/tmp/jx/wave_log.json", FileAccess.WRITE); fh.store_string(JSON.stringify(rows)); fh.close()
		quit()
	return false
