extends SceneTree
## Run: RT_FREEZE=1 RT_SEED=3 RT_CAMERA=50|35 godot --path . --resolution 1920x1080 -s res://tools/rt/capture_camera_compare.gd (writes /tmp/rt/cam_<deg>.png)
## Same seed, same scripted wave, same world positions; only RT_CAMERA differs.
var n := 0
var s: Node
func _initialize() -> void:
	s = load("res://scenes/rt/RtGame.tscn").instantiate(); root.add_child(s)
func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		var g = s.sim
		var h: Vector2 = g.fl().heart
		var k := 0.0
		while not (int(g.fl().waves_cleared) >= 2 and g.fl().wave_state == "wave" and g.fl().enemies.size() >= 2) and k < 200.0:
			if g.fl().plants.size() == 0 and g.food >= g.price("spitter"): g.plant("spitter", h + Vector2(-190, 40))
			elif g.fl().plants.size() == 1 and g.food >= g.price("gulper"): g.plant("gulper", h + Vector2(190, 60))
			g.step(1.0/30.0); k += 1.0/30.0
		for i in 45: g.step(1.0/30.0)
		var rat = g.spawn_at("rat", h + Vector2(-10, -78)); rat.facing = 1.0
		g.food = maxf(g.food, 6.0)
		s.selected = g.fl().plants[0].id
		s.mode = "graft"
		s.mouse = h + Vector2(-110, -268)
		s.paused = true
		s.fx.clear(); g.events.clear()
		print("cam=", s.camera_deg, " t=", g.t, " wave=", g.fl().wave_no + 1, " enemies=", g.fl().enemies.map(func(e): return Vector2i(e.pos)), " plants=", g.fl().plants.map(func(c): return Vector2i(c.pos)), " aim=", s.mouse, " legal='", g.why_not_spot(g.fl(), s.mouse, s.selected), "'")
	if n == 8:
		root.get_texture().get_image().save_png("/tmp/rt/cam_%s.png" % OS.get_environment("RT_CAMERA")); quit()
	return false
