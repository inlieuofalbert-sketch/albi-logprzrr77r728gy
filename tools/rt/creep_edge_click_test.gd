extends SceneTree
## Clicks a fixed ground point near the rear creep boundary with a real (whole-pixel) window position
## and reports whether a sprout was placed there. The point is given relative to Albi's foot.
## Run: RT_SEED=3 W=1920|1280 GDX=0 GDY=-294 godot --path . --resolution WxH -s res://tools/rt/creep_edge_click_test.gd
var s: Node
var n := 0
func _initialize() -> void:
	s = load("res://scenes/rt/RtGame.tscn").instantiate(); root.add_child(s)
func _process(_d: float) -> bool:
	n += 1
	var W := float(OS.get_environment("W"))
	var g = s.sim
	var target: Vector2 = g.fl().heart + Vector2(float(OS.get_environment("GDX")), float(OS.get_environment("GDY")))
	var win: Vector2 = (s.P(target) * (W / 1920.0)).round()
	match n:
		2:
			s.paused = true
			s.buttons["spitter"].pressed.emit()
		3:
			var m := InputEventMouseMotion.new(); m.position = win; m.global_position = win; Input.parse_input_event(m)
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = win; e.global_position = win
			Input.parse_input_event(e)
		6:
			var placed: bool = not g.fl().plants.is_empty()
			var gp: Vector2 = g.fl().plants[0].pos if placed else s.mouse
			print("EDGE cam=%d window=%dx%d target_ground=%s dist_from_albi=%.1f creep_radius=%d click_window=%s clicked_ground=%s placed=%s mode='%s' reason='%s'" % [
				s.camera_deg, int(W), int(W * 9 / 16), str(target), target.distance_to(g.fl().heart), int(g.cfg["creep"]["heart_radius"]), str(win),
				str(gp.snapped(Vector2(0.1, 0.1))), str(placed), s.mode, "" if placed else g.why_not_spot(g.fl(), s.mouse)])
			quit()
	return false
