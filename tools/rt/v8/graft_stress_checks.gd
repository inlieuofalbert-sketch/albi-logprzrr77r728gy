extends SceneTree
## 77.57b Graft / Move stress test on every plant type and the edge cases around a move, through real key / mouse
## events (G, Esc, K, E, F8/F9, Shift+1/2, clicks on the floor and on the Move button), with the ghost hovered.
## Runs with whichever HUD the env picks (default FieldHud; RT_PAPER_HUD=1; RT_LEGACY_HUD=1).
## Pass = every check ok AND the log has no "SCRIPT ERROR" (grep it) AND the run reaches "DONE".
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/graft_stress_checks.gd

var g: Node
var ok := 0
var bad := 0
var lines: Array = []
const FORMS: Array = ["sprout", "tank", "tank_pads", "tank_hook", "tank_jaws", "needle", "suncabbage", "manawick", "dewcup"]


func check(c: bool, w: String) -> void:
	var t: String = ("ok   " if c else "FAIL ") + w
	print(t)
	lines.append(t)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "7")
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


func _win(native: Vector2) -> Vector2:
	return native / Vector2(480, 270) * Vector2(DisplayServer.window_get_size())


func _ground_native(gp: Vector2) -> Vector2:
	return (g.get_canvas_transform() * g.P(gp)) / 4.0


func click_native(p: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = _win(p)
		ev.global_position = ev.position
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func click_ground(gp: Vector2) -> void:
	click_native(_ground_native(gp))


func hover_ground(gp: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _win(_ground_native(gp))
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func move_button() -> Button:
	if g.hud is FieldHud:
		return (g.hud as FieldHud).hb["move"]
	if g.hud is PaperHud:
		return (g.hud as PaperHud).card_move
	return null


## legacy HUD: G always aims and the refusal comes on the click; both mean "no move, no charge"
func refused() -> bool:
	if g.hud is PaperHud:
		return g.mode == ""
	var r: bool = g.mode == "graft" or g.mode == ""
	key(KEY_ESCAPE)
	return r


func make(sp: String, off: Vector2, grow: float = 1.0) -> Dictionary:
	var s: RtSim7 = s7()
	s.food = 200
	var why: String = s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = grow
	if sp != "sprout":
		c["species"] = sp
		var pc: Dictionary = s.cfg["plants"][sp]
		c["hp"] = float(pc["hp"])
		c["max_hp"] = float(pc["hp"])
		if sp == "bulb":
			c["bulb_p"] = 1.0
	return c


func select(c: Dictionary) -> void:
	key(KEY_ESCAPE)
	await frames(2)
	click_ground(Vector2(c["pos"]) + Vector2(0, -10))
	await frames(3)


func spots_for(c: Dictionary) -> Array:
	return s7().move_spots(c)


func far_spot(c: Dictionary) -> Vector2:
	var sp: Array = spots_for(c)
	var best: Vector2 = sp[0]
	for p: Vector2 in sp:
		if not Rect2(20, 40, 300, 140).has_point(_ground_native(p)) or _occupied(p):
			continue
		if not Rect2(20, 40, 300, 140).has_point(_ground_native(best)) or absf(p.distance_to(c["pos"]) - 200.0) < absf(best.distance_to(c["pos"]) - 200.0):
			best = p
	return best


func _occupied(p: Vector2) -> bool:
	for c2: Dictionary in s7().fl()["plants"]:
		if Vector2(c2["pos"]).distance_to(p) < 60.0 or (not c2["graft"].is_empty() and Vector2(c2["graft"]["to"]).distance_to(p) < 60.0):
			return true
	return false


func wait_move(c: Dictionary, max_frames: int = 900) -> bool:
	for i in max_frames:
		if c["graft"].is_empty():
			return true
		await process_frame
	return c["graft"].is_empty()


func clear_floor() -> void:
	var s: RtSim7 = s7()
	g.selected = -1
	g.mode = ""
	for c: Dictionary in s.fl()["plants"].duplicate():
		s.fl()["plants"].erase(c)
	s.fl()["enemies"].clear()
	await frames(2)


func _run() -> void:
	await frames(5)
	var s: RtSim7 = s7()
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	if g.idles != null:
		g.idles.wait = 1e9
	g.paused = false
	g.speed = 2.0  # quicker runs; the 3 s move takes 1.5 s of wall time
	print("HUD: ", "FieldHud" if g.hud is FieldHud else ("PaperHud" if g.hud is PaperHud else "legacy"))
	# ---------- A: every form, keyboard G + ghost sweep + invalid click + valid click, then the Move button
	for sp: String in FORMS:
		await clear_floor()
		var c: Dictionary = make(sp, Vector2(-180, 60))
		await frames(2)
		await select(c)
		check(g.selected == int(c["id"]), "%s: selected by a floor click" % sp)
		s.food = 30
		key(KEY_G)
		await frames(2)
		check(g.mode == "graft", "%s: G starts Move (mode '%s')" % [sp, g.mode])
		# sweep the ghost over legal and illegal places (Albi, walls, off the floor, the plant itself)
		var heart: Vector2 = s.fl()["heart"]
		for q: Vector2 in [heart, heart + Vector2(0, -600), heart + Vector2(-2000, 0), Vector2(c["pos"]), heart + Vector2(900, 400)] + spots_for(c).slice(0, 12):
			hover_ground(q)
			await frames(1)
		var f0: float = s.food
		click_ground(heart)  # on Albi: refused
		await frames(2)
		print("   %s after Albi click: graft=%s food %s->%s mode=%s why=%s" % [sp, c["graft"], f0, s.food, g.mode, s.why_not_move(c, heart)])
		check(c["graft"].is_empty() and not c.has("graft_paid") and g.mode == "graft", "%s: an illegal spot is refused, nothing charged" % sp)
		var to: Vector2 = far_spot(c)
		hover_ground(to)
		await frames(2)
		click_ground(to)
		await frames(2)
		var started: bool = not c["graft"].is_empty()
		check(started and int(c.get("graft_paid", 0)) == s.price("graft") and absf(f0 - s.food - s.price("graft")) < 1.01, "%s: a legal spot starts the move, charged %d once" % [sp, s.price("graft")])
		var done: bool = await wait_move(c)
		check(done and Vector2(c["pos"]).distance_to(to) < 1.0 and s.fl()["plants"].has(c), "%s: the move completes at the clicked spot" % sp)
		# second move via the Move button (FieldHud / PaperHud), back near the start
		var mb: Button = move_button()
		if mb != null:
			await select(c)
			click_native(mb.get_global_rect().get_center())
			await frames(2)
			check(g.mode == "graft", "%s: the Move button starts Move" % sp)
			var to2: Vector2 = far_spot(c)
			click_ground(to2)
			await frames(2)
			var done2: bool = await wait_move(c)
			check(done2 and Vector2(c["pos"]).distance_to(to2) < 1.0, "%s: second move by button completes" % sp)
	# ---------- B: plants that can't move refuse cleanly
	for case: Array in [["bulb", 1.0], ["sprout", 0.4]]:
		await clear_floor()
		var c2: Dictionary = make(String(case[0]), Vector2(-180, 60), float(case[1]))
		await frames(2)
		await select(c2)
		var f1: float = s.food
		key(KEY_G)
		await frames(2)
		check(refused() and s.food == f1 and c2["graft"].is_empty(), "%s (grow %.1f): G is refused with no charge (mode '%s')" % [case[0], case[1], g.mode])
	# ---------- C: edge cases on Sprouts
	await clear_floor()
	var a: Dictionary = make("sprout", Vector2(-180, 60))
	var b: Dictionary = make("sprout", Vector2(170, 70))
	await frames(2)
	# C1 G then Esc
	await select(a)
	var f2: float = s.food
	key(KEY_G)
	await frames(2)
	key(KEY_ESCAPE)
	await frames(2)
	check(g.mode == "" and int(a.get("graft_paid", 0)) == 0 and a["graft"].is_empty() and s.food >= f2 - 1.01, "G then Esc cancels Move, nothing charged")
	# C2 move twice while moving; C3 move B at the same time
	key(KEY_G)
	await frames(2)
	click_ground(far_spot(a))
	await frames(2)
	var f3: float = s.food
	key(KEY_G)
	await frames(2)
	check(refused() and s.food == f3, "G on a plant that is already moving is refused")
	await select(b)
	print("   B: selected=", g.selected, " b=", b["id"], " a moving=", not a["graft"].is_empty())
	key(KEY_G)
	await frames(2)
	var tb: Vector2 = far_spot(b)
	print("   B: mode=", g.mode, " why=", s.why_not_move(b, tb), " food=", s.food)
	click_ground(tb)
	await frames(2)
	print("   B after click: b graft=", b["graft"], " a graft=", a["graft"], " mode=", g.mode, " sel=", g.selected, " tb=", tb, " a.pos=", a["pos"])
	check(not a["graft"].is_empty() and not b["graft"].is_empty(), "two plants can move at once")
	var da: bool = await wait_move(a)
	var db: bool = await wait_move(b)
	check(da and db, "both moves complete")
	# C4 compost a moving plant (K twice)
	await select(a)
	key(KEY_G)
	await frames(2)
	click_ground(far_spot(a))
	await frames(2)
	var f4: float = s.food
	var n4: int = s.fl()["plants"].size()
	key(KEY_K)
	await frames(2)
	key(KEY_K)
	await frames(3)
	var gone4: bool = not s.fl()["plants"].has(a)
	print("   compost while moving: composted=", gone4, " food ", f4, " -> ", s.food, " why=", s.why_not_compost(a) if not gone4 else "")
	check(gone4 or s.fl()["plants"].size() == n4, "Compost on a moving plant either composts it or refuses (no half state)")
	if gone4:
		check(s.food - f4 <= float(s.price("graft")) + float(s.compost_return(a)) + 0.01 and s.food >= f4, "composting a moving plant pays at most refund + compost once (+%.0f)" % (s.food - f4))
	else:
		await wait_move(a)
	# C5 a plant killed mid-move: one refund, plant gone, no errors
	await clear_floor()
	var k: Dictionary = make("sprout", Vector2(-180, 60))
	await frames(2)
	await select(k)
	key(KEY_G)
	await frames(2)
	click_ground(far_spot(k))
	await frames(3)
	var f5: float = s.food
	k["hp"] = 0.0
	s._plant_dies(s.fl(), k)
	await frames(10)
	check(not s.fl()["plants"].has(k) and absf(s.food - f5 - s.price("graft")) < 0.01, "a plant killed mid-move is removed and its move refunded once (+%.0f)" % (s.food - f5))
	check(not (g.hud is PaperHud) or g.selected == -1 or s.plant_by_id(s.fl(), g.selected).size() > 0, "the dead plant's card / selection is cleared")
	# C6 save mid-move (F8), load (F9): the move resumes and completes
	var m6: Dictionary = make("sprout", Vector2(-180, 60))
	await frames(2)
	await select(m6)
	key(KEY_G)
	await frames(2)
	var to6: Vector2 = far_spot(m6)
	click_ground(to6)
	await frames(4)
	key(KEY_F8)
	await frames(3)
	key(KEY_F9)
	await frames(4)
	var m6b: Dictionary = s7().plant_by_id(s7().fl(), int(m6["id"]))
	check(not m6b.is_empty(), "after F8 / F9 mid-move the plant is still there (moving %s)" % (not m6b.is_empty() and not m6b["graft"].is_empty()))
	if not m6b.is_empty():
		var d6: bool = await wait_move(m6b)
		check(d6 and Vector2(m6b["pos"]).distance_to(to6) < 1.0, "the loaded move completes at the same spot")
	s = s7()
	s.fl()["next_arrival"] = 1e9
	# C7 not enough Morsels
	await clear_floor()
	var p7: Dictionary = make("sprout", Vector2(-180, 60))
	await frames(2)
	await select(p7)
	s.food = 0
	key(KEY_G)
	await frames(2)
	check(refused() and p7["graft"].is_empty(), "with 0 Morsels G is refused")
	s.food = 50
	# C8 a dormant plant
	p7["owed"] = 2
	p7["dormant"] = true
	await frames(2)
	key(KEY_G)
	await frames(2)
	print("   dormant: dormant=", s.is_dormant(p7), " mode=", g.mode)
	if g.mode == "graft":
		click_ground(far_spot(p7))
		await frames(2)
		await wait_move(p7)
	check(s.fl()["plants"].has(p7), "Move on a dormant plant doesn't break it (mode was '%s')" % g.mode)
	p7.erase("dormant")
	p7["owed"] = 0
	key(KEY_ESCAPE)
	await frames(2)
	# C9 / C10 the notebook: G is held while it is open; a move in progress pauses under it and finishes after
	if g.hud is FieldHud:
		await select(p7)
		key(KEY_E)
		await frames(2)
		key(KEY_G)
		await frames(2)
		check(g.mode == "" and (g.hud as FieldHud).book_open(), "G does nothing while the notebook is open")
		key(KEY_ESCAPE)
		await frames(2)
		key(KEY_G)
		await frames(2)
		click_ground(far_spot(p7))
		await frames(2)
		var p0: float = float(p7["graft"].get("p", 1.0))
		key(KEY_U)
		await frames(20)
		var p1: float = float(p7["graft"].get("p", 1.0))
		check(p1 > p0 or p7["graft"].is_empty(), "a move in progress keeps going while the notebook is open (77.62; %.2f -> %.2f)" % [p0, p1])
		key(KEY_ESCAPE)
		await frames(2)
		check(await wait_move(p7), "and finishes after the notebook closes")
	# C11 evolve a moving plant (sim call): refused or harmless
	await select(p7)
	key(KEY_G)
	await frames(2)
	click_ground(far_spot(p7))
	await frames(2)
	var opts: Array = s.evolve_options(p7)
	var ew: String = s.evolve_option(int(p7["id"]), opts[0]) if not opts.is_empty() else "no options"
	await frames(5)
	print("   evolve while moving: '", ew, "' species=", p7["species"])
	check(s.fl()["plants"].has(p7), "Evolve during a move doesn't lose the plant ('%s')" % ew)
	await wait_move(p7)
	# C12 change floor mid-move and come back (Shift+2, Shift+1)
	key(KEY_ESCAPE)
	await frames(2)
	await select(p7)
	if String(p7["species"]) != "bulb":
		key(KEY_G)
		await frames(2)
		click_ground(far_spot(p7))
		await frames(2)
	key(KEY_2, true)
	await frames(10)
	key(KEY_1, true)
	await frames(10)
	s = s7()
	check(true, "floor switch mid-move survived (Shift+2 / Shift+1; floor %s)" % s.fl()["id"])
	# C13 Plant mode, then G
	await frames(5)
	key(KEY_ESCAPE)
	await frames(2)
	key(KEY_1)
	await frames(2)
	key(KEY_G)
	await frames(2)
	key(KEY_ESCAPE)
	await frames(2)
	check(true, "1 then G then Esc survived (mode '%s')" % g.mode)
	# C14 rapid clicking: 10 clicks on legal spots in one frame burst = one charge
	await clear_floor()
	var r14: Dictionary = make("sprout", Vector2(-180, 60))
	await frames(2)
	await select(r14)
	key(KEY_G)
	await frames(2)
	var f14: float = s.food
	var to14: Vector2 = far_spot(r14)
	for i in 10:
		click_ground(to14)
	await frames(3)
	check(int(r14.get("graft_paid", 0)) == s.price("graft") and f14 - s.food < 2.0 * s.price("graft"), "ten fast clicks on a legal spot charge one move (paid %d, Morsels -%.0f incl. any upkeep tick)" % [int(r14.get("graft_paid", 0)), f14 - s.food])
	await wait_move(r14)
	_finish()


func _finish() -> void:
	print("%d ok, %d failed" % [ok, bad])
	print("DONE")
	quit(1 if bad > 0 else 0)
