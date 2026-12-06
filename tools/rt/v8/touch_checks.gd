extends "res://tools/rt/v8/paper_ui_checks.gd"
## 77.64 touch / phone checks: real InputEventScreenTouch / ScreenDrag through Input (the engine turns them into
## mouse events, as on a phone browser) -> EcoGame7._input -> FieldHud. Covers the upgrade list (finger drag, ▲▼,
## wheel past the pick), tap hints, and leaving Plant / Move without Esc or right-click.
##   RT_TOUCH=1 SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/touch_checks.gd
## Writes user://touch_checks.txt.

var f: FieldHud


func _px(p: Vector2) -> Vector2:
	return p / Vector2(480, 270) * Vector2(DisplayServer.window_get_size())


func touch(p: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = down
	ev.position = _px(p)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func tap(p: Vector2) -> void:
	touch(p, true)
	touch(p, false)


func tap_btn(c: Control) -> void:
	tap(c.get_global_rect().get_center())


## A finger drag from a to b (native coords) in steps, lifting at b.
func swipe(a: Vector2, b: Vector2, steps: int = 8) -> void:
	touch(a, true)
	var last: Vector2 = _px(a)
	for i in range(1, steps + 1):
		var p: Vector2 = _px(a.lerp(b, float(i) / steps))
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = p
		d.relative = p - last
		last = p
		Input.parse_input_event(d)
		Input.flush_buffered_events()
	touch(b, false)


func wheel(p: Vector2, down: bool) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		ev.pressed = pressed
		ev.position = _px(p)
		ev.global_position = ev.position
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func row_pos(slot: int) -> Vector2:
	return Vector2(140, 121 + slot * 26 + 12)


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n < 3:
		return false
	if wait > 0:
		wait -= 1
		return false
	var s: RtSim7 = s7()
	f = g.hud as FieldHud
	h = f
	match step:
		0:
			check(f != null and f.touch_ui, "touch mode is on (RT_TOUCH / a touchscreen)")
			check(bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true)), "fingers arrive as mouse events (emulate_mouse_from_touch)")
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			if g.idles != null:
				g.idles.wait = 1e9
			m["a"] = grow(Vector2(-180, 60))
			s.food = 3  # can't afford anything: a stray buy would show
			tap_btn(f.hb["upgrades"])
			wait = 3
			step = 1
		1:
			check(f.book_open() and f.panel == "upgrades", "tapping the dock's Upgrades opens the notebook")
			tap_btn(f.upg_cats[0]["btn"])
			wait = 2
			step = 2
		2:
			var nodes: Array = f._upg_nodes()
			m["n"] = nodes.size()
			m["pick0"] = f.upg_pick
			m["ranks0"] = str(s.ranks)
			m["food0"] = s.food
			check(nodes.size() > f.UPG_ROWS and f.upg_scroll == 0, "Albie's Hunt page has more rows than fit (%d > %d)" % [nodes.size(), f.UPG_ROWS])
			check(f.bw["upg_more"].text.ends_with("drag to scroll") and (f.bw["upg_down"]["btn"] as Button).visible and not (f.bw["upg_down"]["btn"] as Button).disabled and (f.bw["upg_up"]["btn"] as Button).disabled,
					"the list says 'drag to scroll' and shows ▲▼ (▲ off at the top): '%s'" % f.bw["upg_more"].text)
			check(f.bw["hint"].text.begins_with("Tap"), "notebook hint is written for fingers: '%s'" % f.bw["hint"].text)
			# finger drag up from the bottom row to the top row: scrolls 3 rows, picks / buys nothing
			swipe(row_pos(3), row_pos(0))
			wait = 2
			step = 3
		3:
			var want: int = mini(3, int(m["n"]) - f.UPG_ROWS)
			check(f.upg_scroll == want, "a finger drag up scrolls the list (%d rows, want %d)" % [f.upg_scroll, want])
			check(f.upg_pick == String(m["pick0"]) and str(s.ranks) == String(m["ranks0"]) and s.food == float(m["food0"]), "the drag didn't pick or buy the row it started on (pick %s->%s, food %.1f->%.1f)" % [m["pick0"], f.upg_pick, float(m["food0"]), s.food])
			shot("t1_upgrades_dragged")
			swipe(row_pos(0), row_pos(3))
			wait = 2
			step = 4
		4:
			check(f.upg_scroll == 0, "dragging back down returns to the top (%d)" % f.upg_scroll)
			tap_btn(f.bw["upg_down"]["btn"])
			wait = 2
			step = 5
		5:
			check(f.upg_scroll == 1, "tapping ▼ pages one row (%d)" % f.upg_scroll)
			tap_btn(f.bw["upg_up"]["btn"])
			wait = 2
			step = 6
		6:
			check(f.upg_scroll == 0, "tapping ▲ pages back (%d)" % f.upg_scroll)
			# the old snap-back bug: the wheel couldn't move past the picked row
			wheel(row_pos(1), true)
			wheel(row_pos(1), true)
			wait = 2
			step = 7
		7:
			check(f.upg_scroll == 2 and f.upg_pick == String(m["pick0"]), "the mouse wheel scrolls past the picked row and stays (%d, pick %s)" % [f.upg_scroll, f.upg_pick])
			# tap a row after scrolling picks that row
			m["want"] = String(f._upg_nodes()[f.upg_scroll + 1]["id"])
			tap(row_pos(1))
			wait = 2
			step = 8
		8:
			check(f.upg_pick == String(m["want"]) and f.upg_scroll == 2, "a plain tap on a scrolled row picks it (%s)" % f.upg_pick)
			key(KEY_DOWN)
			key(KEY_DOWN)
			key(KEY_DOWN)
			wait = 2
			step = 9
		9:
			var ids: Array = f._upg_nodes().map(func(x: Dictionary) -> String: return String(x["id"]))
			var pi: int = ids.find(f.upg_pick)
			check(pi >= f.upg_scroll and pi < f.upg_scroll + f.UPG_ROWS, "the keyboard still keeps its pick in view (pick %d, rows %d-%d)" % [pi, f.upg_scroll, f.upg_scroll + 3])
			s.food = 30  # PLANT is disabled while unaffordable; let the HUD see the money before the tap
			tap_btn(f.bw["esc"])
			wait = 2
			step = 10
		10:
			check(not f.book_open(), "the notebook's Esc tab closes it with a tap")
			tap_btn(f.hb["plant"])
			wait = 2
			step = 11
		11:
			check(g.mode == "plant" and (f.hb["cancel"] as Button).visible and f.w["toast"].text.contains("TAP HERE TO CANCEL"), "aiming a plant shows a tappable cancel strip: '%s' (note '%s', mode '%s')" % [f.w["toast"].text, f.note, g.mode])
			tap_btn(f.hb["cancel"])
			wait = 2
			step = 12
		12:
			check(g.mode == "" and not (f.hb["cancel"] as Button).visible, "tapping the strip cancels planting")
			tap_btn(f.hb["plant"])
			wait = 2
			step = 13
		13:
			m["np"] = s.fl()["plants"].size()
			tap((g.get_canvas_transform() * g.P(Vector2(s.fl()["heart"]) + Vector2(170, 70))) / 4.0)
			wait = 3
			step = 14
		14:
			check(s.fl()["plants"].size() == int(m["np"]) + 1 and g.mode == "", "tap-to-plant places a sprout where the finger landed")
			var a: Dictionary = m["a"]
			tap((g.get_canvas_transform() * g.P(Vector2(a["pos"]) + Vector2(0, -10))) / 4.0)
			wait = 3
			step = 15
		15:
			check(g.selected == int(m["a"]["id"]) and f.care_root.visible, "tapping a sprout selects it (Sprout Care opens)")
			tap_btn(f.hb["move"])
			wait = 2
			step = 16
		16:
			check(g.mode == "graft" and f.w["toast"].text.contains("TAP HERE TO CANCEL"), "MOVE aims, with the cancel strip (mode '%s')" % g.mode)
			shot("t2_move_cancel_strip")
			tap_btn(f.hb["move"])
			wait = 2
			step = 17
		17:
			check(g.mode == "", "tapping MOVE again cancels the move")
			tap_btn(f.hb["evolve"])
			wait = 3
			step = 18
		18:
			check(f.panel == "evolve" and f.bw["hint"].text.begins_with("Tap"), "Evolve hint is written for fingers: '%s'" % f.bw["hint"].text)
			shot("t3_evolve")
			_finish()
			return true
	return false


func _finish() -> void:
	var fa := FileAccess.open("user://touch_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
