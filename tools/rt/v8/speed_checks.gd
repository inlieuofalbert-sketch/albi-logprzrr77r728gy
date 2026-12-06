extends SceneTree
## 77.61 game speed x1 / x2 / x4: S key and the HUD speed button cycle it, the label shows it, the sim really runs
## that fast, and the Field Notebook restores it on close. Pass = all ok, no SCRIPT ERROR.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/speed_checks.gd

var g: Node
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "3")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func key(k: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func click_native(p: Vector2) -> void:
	var w: Vector2 = p / Vector2(480, 270) * Vector2(DisplayServer.window_get_size())
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = w
		ev.global_position = w
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func label() -> String:
	if g.hud is FieldHud:
		return (g.hud as FieldHud).w["speed"].text
	return (g.hud as PaperHud).speed_b.text


func button_center() -> Vector2:
	if g.hud is FieldHud:
		return Rect2(317, 16, 17, 17).get_center()
	return (g.hud as PaperHud).speed_b.get_global_rect().get_center()


## sim seconds per wall second over ~1.5 s of real frames
func rate() -> float:
	var t0: float = g.sim.t
	var w0: int = Time.get_ticks_usec()
	await frames(90)
	return (g.sim.t - t0) / (float(Time.get_ticks_usec() - w0) / 1e6)


func _run() -> void:
	await frames(5)
	g.sim.fl()["first_done"] = true
	g.paused = false
	print("HUD: ", "FieldHud" if g.hud is FieldHud else "PaperHud")
	check(g.speed == 1.0 and label() == "x1", "starts at x1 (%s)" % label())
	var seen: Array = []
	for i in 4:
		key(KEY_S)
		await frames(3)
		seen.append("%d/%s" % [int(g.speed), label()])
	check(seen == ["2/x2", "4/x4", "1/x1", "2/x2"], "S cycles x2 -> x4 -> x1 -> x2 (%s)" % ", ".join(seen))
	seen.clear()
	for i in 3:
		click_native(button_center())
		await frames(3)
		seen.append("%d/%s" % [int(g.speed), label()])
	check(seen == ["4/x4", "1/x1", "2/x2"], "the speed button cycles the same way (%s)" % ", ".join(seen))
	g.speed = 1.0
	var r1: float = await rate()
	g.speed = 4.0
	var r4: float = await rate()
	print("   sim rate x1 %.2f  x4 %.2f (sim s per wall s)" % [r1, r4])
	check(r4 > r1 * 3.3, "x4 runs about four times as fast as x1 (%.2f vs %.2f)" % [r4, r1])
	if g.hud is FieldHud:
		key(KEY_U)
		await frames(3)
		var held: bool = not g.paused and g.speed == 4.0  # 77.62: the game keeps running under the book
		key(KEY_ESCAPE)
		await frames(3)
		check(held and not g.paused and g.speed == 4.0 and label() == "x4", "the game keeps running at x4 under the notebook and after it closes")
	await frames(2)
	print("%d ok, %d failed" % [ok, bad])
	print("DONE")
	quit(1 if bad > 0 else 0)
