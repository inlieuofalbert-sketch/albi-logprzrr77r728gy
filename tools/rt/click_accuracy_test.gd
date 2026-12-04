extends SceneTree
## Clicks one stone patch (given in 960x540 kit pixels) at the current window size and checks where the sprout lands.
## Run: RT_FREEZE=1 RT_SEED=3 RT_CAMERA=50|35 W=1920|1280 godot --path . --resolution WxH -s res://tools/rt/click_accuracy_test.gd
var s: Node
var n := 0
var ref := Vector2(420, 380)
func _initialize() -> void:
	s = load("res://scenes/rt/RtGame.tscn").instantiate(); root.add_child(s)
func _process(_d: float) -> bool:
	n += 1
	var W := float(OS.get_environment("W"))
	var win := ref * (W / 960.0)
	match n:
		2:
			s.paused = true
			s.buttons["spitter"].pressed.emit()
		3:
			var m := InputEventMouseMotion.new(); m.position = win; m.global_position = win; Input.parse_input_event(m)
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = win; e.global_position = win
			Input.parse_input_event(e)
		6:
			var g = s.sim
			if g.fl().plants.is_empty():
				print("RESULT cam=%d win=%d FAIL no plant" % [s.camera_deg, int(W)]); quit(); return false
			var gp: Vector2 = g.fl().plants[0].pos
			var back: Vector2 = s.P(gp) / 2.0
			print("RESULT cam=%d window=%dx%d click_window=%s ground=%s sprout_base_in_kit_px=%s error_px=%.2f" % [s.camera_deg, int(W), int(W * 9 / 16), str(win), str(gp.snapped(Vector2(0.01, 0.01))), str(back.snapped(Vector2(0.01, 0.01))), back.distance_to(ref)])
			var img := root.get_texture().get_image()
			var c := Vector2i(win)
			var r := int(110 * W / 1920.0)
			img.crop(img.get_width(), img.get_height())
			var sub := img.get_region(Rect2i(c - Vector2i(r, int(r * 1.4)), Vector2i(2 * r, int(2 * r * 1.2))))
			sub.resize(220, 264, Image.INTERPOLATE_NEAREST)
			sub.save_png("/tmp/rt/click_%d_%d.png" % [s.camera_deg, int(W)])
			quit()
	return false
