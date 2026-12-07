extends SceneTree
## 77.60 Plant / Move (graft) / Compost keep working as you go between gardens and floors (real keys and clicks):
##   B1F -> descend (B1F becomes the Heartbud garden) -> B2F: plant (1 + click), Move (G + click), Compost (K, K)
##   view the B1F garden: the same three act on the garden's own plants / floor, and Albi's floor is untouched
##   back to B2F: still works;  Shift+3 / Shift+2 debug floor jumps: still works on each floor
## Pass = every check ok and no SCRIPT ERROR in the log.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/garden_cmd_checks.gd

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
	OS.set_environment("RT_SEED", "9")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)
	_run.call_deferred()


func s7() -> RtSim7:
	return g.sim


func frames(n: int) -> void:
	for i in n:
		await process_frame


func key(k: int, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		ev.shift_pressed = shift
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func click_ground(gp: Vector2) -> void:
	var w: Vector2 = (g.get_canvas_transform() * g.P(gp)) / Vector2(1920, 1080) * Vector2(DisplayServer.window_get_size())
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = w
		ev.global_position = w
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func hover_ground(gp: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = (g.get_canvas_transform() * g.P(gp)) / Vector2(1920, 1080) * Vector2(DisplayServer.window_get_size())
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func floor_on_screen() -> Dictionary:
	return g.shown_floor()


func on_screen_native(gp: Vector2) -> bool:
	var n: Vector2 = (g.get_canvas_transform() * g.P(gp)) / 4.0
	return Rect2(20, 40, 300, 140).has_point(n)


## a legal planting spot on the floor on screen, clear of other plants
func plant_spot() -> Vector2:
	var f: Dictionary = floor_on_screen()
	var h: Vector2 = f["heart"]
	for r: float in [150.0, 200.0, 250.0, 300.0]:
		for k in 16:
			var p: Vector2 = h + Vector2.from_angle(k * TAU / 16.0) * Vector2(r, r * 0.6)
			if not on_screen_native(p):
				continue
			var why: String = g.on_shown(func() -> String: return s7().why_not_spot(s7().fl(), p))
			var clear: bool = true
			for c: Dictionary in f["plants"]:
				if Vector2(c["pos"]).distance_to(p) < 70.0:
					clear = false
			if why == "" and clear:
				return p
	return Vector2.INF


func grown_on_screen() -> Dictionary:
	for c: Dictionary in floor_on_screen()["plants"]:
		if float(c["grow"]) >= 1.0 and c["graft"].is_empty() and String(c["species"]) == "sprout" and on_screen_native(Vector2(c["pos"]) + Vector2(0, -10)):
			return c
	return {}


func select(c: Dictionary) -> void:
	key(KEY_ESCAPE)
	await frames(2)
	click_ground(Vector2(c["pos"]) + Vector2(0, -10))
	await frames(3)


## Plant, Move and Compost through real input on whatever floor is on screen. `label` names the floor.
func exercise(label: String) -> void:
	var s: RtSim7 = s7()
	var f: Dictionary = floor_on_screen()
	var albi_floor: Dictionary = s.floors[s.cur]
	var albi_n0: int = albi_floor["plants"].size()
	var on_albi: bool = albi_floor == f
	s.food = 300.0
	# --- plant
	var n0: int = f["plants"].size()
	var p: Vector2 = plant_spot()
	key(KEY_ESCAPE)
	await frames(2)
	key(KEY_1)
	await frames(2)
	var aimed: bool = g.mode == "plant"
	click_ground(p)
	await frames(3)
	check(aimed and f["plants"].size() == n0 + 1 and Vector2(f["plants"][-1]["pos"]).distance_to(p) < 40.0, "%s: 1 + click plants a sprout on this floor (%d -> %d, mode was %s)" % [label, n0, f["plants"].size(), g.mode if not aimed else "plant"])
	f["plants"][-1]["grow"] = 1.0  # skip the seedling wait for the next two steps
	await frames(2)
	# --- Move
	var c: Dictionary = grown_on_screen()
	await select(c)
	var sel_ok: bool = g.selected == int(c.get("id", -2))
	key(KEY_G)
	await frames(2)
	var moving: bool = g.mode == "graft"
	var spots: Array = g.on_shown(func() -> Array: return s.move_spots(c))
	var to: Vector2 = Vector2.INF
	for q: Vector2 in spots:
		if on_screen_native(q) and q.distance_to(c["pos"]) > 120.0:
			var clear: bool = true
			for c2: Dictionary in f["plants"]:
				if c2 != c and Vector2(c2["pos"]).distance_to(q) < 70.0:
					clear = false
			if clear:
				to = q
				break
	hover_ground(to)
	await frames(2)
	var f0: float = s.food
	click_ground(to)
	await frames(3)
	var started: bool = not c["graft"].is_empty()
	for i in 400:
		if c["graft"].is_empty():
			break
		await process_frame
	check(sel_ok and moving and started and Vector2(c["pos"]).distance_to(to) < 1.0 and f["plants"].has(c) and s.food < f0, "%s: click + G + click moves the plant on this floor (selected %s, aim %s, started %s)" % [label, sel_ok, moving, started])
	# --- Compost
	await select(c)
	var n1: int = f["plants"].size()
	var f1: float = s.food
	key(KEY_K)
	await frames(2)
	key(KEY_K)
	await frames(3)
	# 77.70: the first Sprout on B2F / B3F is the free starter seed, which composts for 0 by design
	check(not f["plants"].has(c) and f["plants"].size() == n1 - 1 and (s.food > f1 or bool(c.get("starter_seed", false))), "%s: K, K composts it here (+%.0f Morsels%s)" % [label, s.food - f1, ", starter seed" if bool(c.get("starter_seed", false)) else ""])
	if not on_albi:
		check(albi_floor["plants"].size() == albi_n0 and s.floors[s.cur] == albi_floor, "%s: Albi's floor untouched and still current (%d plants)" % [label, albi_floor["plants"].size()])


func _run() -> void:
	await frames(5)
	var s: RtSim7 = s7()
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	g.idles.wait = 1e9
	g.paused = false
	g.speed = 2.0
	# B1F: a couple of grown sprouts, then descend (B1F keeps them as the Heartbud garden)
	for off: Vector2 in [Vector2(-180, 60), Vector2(170, 70)]:
		s.food = 100.0
		s.plant("sprout", Vector2(s.fl()["heart"]) + off)
		s.fl()["plants"][-1]["grow"] = 1.0
	await exercise("B1F")
	s.fl()["cleared"] = true
	var dwhy: String = s.descend()
	await frames(3)
	check(dwhy == "" and String(s.fl()["id"]) == "b2f" and not s.garden().is_empty(), "descend: Albi on B2F, B1F is the garden (%s)" % dwhy)
	s.fl()["next_arrival"] = 1e9
	await exercise("B2F")
	# view the garden through the HUD's floor action (same as clicking it)
	g._toggle_garden()
	await frames(3)
	check(g.viewing_garden and String(g.shown_floor()["id"]) == "b1f", "viewing the B1F garden")
	for c: Dictionary in g.shown_floor()["plants"]:
		c["grow"] = 1.0
	await exercise("B1F garden (viewed from B2F)")
	g._toggle_garden()
	await frames(3)
	check(not g.viewing_garden and String(s.fl()["id"]) == "b2f", "back on B2F")
	await exercise("B2F again")
	# debug floor jumps
	key(KEY_3, true)
	await frames(4)
	check(String(s.fl()["id"]) == "b3f", "Shift+3 -> B3F")
	s.fl()["next_arrival"] = 1e9
	s.food = 100.0
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-180, 60))
	s.fl()["plants"][-1]["grow"] = 1.0
	await exercise("B3F")
	key(KEY_2, true)
	await frames(4)
	await exercise("B2F after Shift+2")
	print("%d ok, %d failed" % [ok, bad])
	print("DONE")
	quit(1 if bad > 0 else 0)
