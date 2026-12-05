extends SceneTree
## Acceptance checks for the Sprout dock build (RtSim4 + RedesignGame_v4 + RedesignHud4), catalog 77.37.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v4/v4_checks.gd
## UI actions go through the dock / tray / grid handlers and the key router (what the buttons and keys call).

const H := Vector2(960, 650)
const SPOTS: Array = [Vector2(-200, 60), Vector2(200, 60), Vector2(0, 230)]
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "7")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v4_test/hive.json"))
	g = load("res://scenes/rt/v4/RedesignGame_v4.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	g.paused = true
	t_plant_is_sprout()
	t_bulb_at_cap_in_combat()
	t_save_mid_growth()
	t_bulb_death()
	t_old_saves()
	t_trays()
	t_bulb_art()
	t_quick_nursery()
	t_dock_polish()
	print("\n%d ok, %d failed" % [ok, bad])
	var fa := FileAccess.open("res://docs/rt/v4/v4_checks_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	return true


func hud() -> RedesignHud4:
	return g.hud as RedesignHud4


func key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	g._unhandled_input(ev)


func fresh() -> RtSim4:
	g.new_run({})
	g.paused = true
	return g.sim as RtSim4


func ticks(k: int) -> void:
	for i in k:
		g.sim_tick()
		g.sim.events.clear()


func click_plant(pos: Vector2) -> void:
	key(KEY_1)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = g.get_canvas_transform() * g.P(pos)
	g._unhandled_input(ev)


func three_grown(s: RtSim4) -> Array:
	s.food = 40.0  # precondition: Morsels for three Sprouts and the Bulb
	for off: Vector2 in SPOTS:
		click_plant(H + off)
	ticks(int(60 * 8.5))
	return s.fl()["plants"].map(func(c: Dictionary) -> int: return int(c["id"]))


func press_tray(id: String) -> bool:
	g._refresh_ui()
	var s: RtSim4 = g.sim
	var c: Dictionary = s.plant_by_id(s.fl(), g.selected)
	var opts: Array = s.evolve_options(c)
	var kids: Array = hud().tray_box.get_children().filter(func(x: Node) -> bool: return not x.is_queued_for_deletion())
	for i in opts.size():
		if opts[i]["id"] == id and i < kids.size():
			(kids[i] as Button).pressed.emit()
			return true
	return false


func t_plant_is_sprout() -> void:
	var s: RtSim4 = fresh()
	s.food = 30.0
	click_plant(H + SPOTS[0])
	var c: Dictionary = s.fl()["plants"][-1] if s.fl()["plants"].size() > 0 else {}
	check(not c.is_empty() and c["species"] == "sprout" and float(c["grow"]) == 0.0, "dock 1 PLANT creates a common Sprout seedling on legal creep")
	var n0: int = s.fl()["plants"].size()
	key(KEY_2)
	check(s.plant("bulb", H + SPOTS[1]) != "" and s.fl()["plants"].size() == n0, "the direct-plant Bulb command is gone (key 2 retired; plant(\"bulb\") refused: %s)" % s.why_not_plant("bulb"))
	g.selected = int(c["id"])
	check(s.evolve_options(c).is_empty() and s.why_not_bulb(c) == "Still a sleeping seedling.", "a seedling offers no evolution until it has grown")


func t_bulb_at_cap_in_combat() -> void:
	var s: RtSim4 = fresh()
	var ids: Array = three_grown(s)
	check(s.slots_used(s.fl()) == 3 and s.capacity(s.fl()) == 3, "three grown Sprouts: 3/3")
	check(s.why_not_plant("sprout").begins_with("At capacity"), "planting is blocked at 3/3")
	# wait for active combat
	var fighting: bool = false
	for i in 60 * 30:
		g.sim_tick()
		g.sim.events.clear()
		if int(s.albi["target"]) >= 0:
			fighting = true
			break
	var target: Dictionary = s.plant_by_id(s.fl(), int(ids[0]))
	var tid: int = int(target["id"])
	var pos: Vector2 = target["pos"]
	var tree0: Dictionary = s.supply_tree(s.fl())
	g.selected = tid
	key(KEY_E)
	check(hud().tray.visible and not hud().grid_panel.visible, "E opens the Evolve tray (grid closed)")
	var food0: float = s.food
	var charges0: int = int(s.stats.get("bulb_charges", 0))
	check(press_tray("bulb"), "Bulb card pressed in the tray")
	var c: Dictionary = s.plant_by_id(s.fl(), tid)
	check(fighting and int(s.albi["target"]) >= 0, "the evolution happened during active combat (Albi biting)")
	check(food0 - s.food == 6.0 and int(s.stats["bulb_charges"]) == charges0 + 1, "charged once: %d Morsels" % int(food0 - s.food))
	check(not c.is_empty() and c["species"] == "bulb" and c["pos"] == pos and int(c["id"]) == tid, "same unit id (%d) and position" % tid)
	check(s.supply_tree(s.fl()) == tree0, "root links unchanged (supply tree identical)")
	check(s.slots_used(s.fl()) == 3 and s.capacity(s.fl()) == 3, "while growing the readout stays 3/3 (slot held)")
	check(not hud().tray.visible and g.selected == tid, "accepting the Bulb closes the tray; the transforming plant stays selected")
	key(KEY_E)
	press_tray("bulb")
	check(food0 - s.food == 6.0 and hud().tray.visible, "re-opened tray: pressing Bulb again spends nothing (no longer a Sprout)")
	g.paused = false
	var t0: float = s.t
	var bites0: int = int(s.stats["albi_bites"])
	var bulb_bites: int = 0
	var grants_seen: int = 0
	for i in 60 * 7:
		g._process(1.0 / 60.0)
	g.paused = true
	check(s.t > t0 + 6.0 and int(s.stats["albi_bites"]) >= bites0, "combat keeps running with the tray open (sim +%.1f s)" % (s.t - t0))
	check(float(s.plant_by_id(s.fl(), tid).get("bulb_p", 0.0)) >= 1.0 and int(s.stats.get("bulb_grants", 0)) == 1, "simulation maturity after ~6 s: one capacity grant")
	check(s.slots_used(s.fl()) == 2 and s.capacity(s.fl()) == 5, "3/3 became 2/5 at maturity")
	check(s.supply_tree(s.fl()).has(tid) and s.supply_tree(s.fl())[tid] == tree0[tid], "the mature Bulb keeps its root link")
	# Bulbs never attack
	var b: Dictionary = s.plant_by_id(s.fl(), tid)
	var r: Dictionary = s.spawn_at("rat", b["pos"] + Vector2(30, 0))
	r["path_to"] = r["pos"]
	var bulb_bit: bool = false
	for i in 120:
		s.step(1.0 / 60.0)
		for e: Dictionary in s.events:
			if e["fx"] == "plant_bite" and int(e["id"]) == tid:
				bulb_bit = true
		s.events.clear()
	check(not bulb_bit, "a mature support Bulb has no melee attack")
	check(s.why_not_plant("sprout") == "" or s.food < s.price("sprout"), "planting is open again (2/5)")


func t_save_mid_growth() -> void:
	var s: RtSim4 = fresh()
	var ids: Array = three_grown(s)
	var tid: int = int(ids[1])
	g.selected = tid
	key(KEY_E)
	var food0: float = s.food
	press_tray("bulb")
	var spent: float = food0 - s.food
	# growing bulb does not attack
	var c: Dictionary = s.plant_by_id(s.fl(), tid)
	var r: Dictionary = s.spawn_at("rat", c["pos"] + Vector2(30, 0))
	r["path_to"] = r["pos"]
	var bit: bool = false
	for i in 90:
		s.step(1.0 / 60.0)
		for e: Dictionary in s.events:
			if e["fx"] == "plant_bite" and int(e["id"]) == tid:
				bit = true
		s.events.clear()
	check(not bit and float(c["bulb_p"]) > 0.2 and float(c["bulb_p"]) < 1.0, "the growing Bulb does not attack (decision: it is busy growing) - %d%% grown" % roundi(float(c["bulb_p"]) * 100))
	var p_saved: float = float(c["bulb_p"])
	var food_saved: float = s.food
	key(KEY_F8)
	ticks(60 * 8)
	check(int(s.stats.get("bulb_grants", 0)) == 1 and s.capacity(s.fl()) == 5, "(before reload) it matured once")
	key(KEY_F9)
	var s2: RtSim4 = g.sim
	var c2: Dictionary = s2.plant_by_id(s2.fl(), tid)
	check(absf(float(c2.get("bulb_p", -1.0)) - p_saved) < 0.001 and s2.food == food_saved and s2.capacity(s2.fl()) == 3 and s2.slots_used(s2.fl()) == 3, "reload mid-growth: Bulb %d%% grown, Morsels %d, 3/3 restored" % [roundi(p_saved * 100), int(food_saved)])
	check(int(s2.stats.get("bulb_charges", 0)) == 1 and spent == 6.0, "one charge in total, not re-charged by the reload")
	ticks(60 * 8)
	check(int(s2.stats.get("bulb_grants", 0)) == 1 and s2.capacity(s2.fl()) == 5 and s2.slots_used(s2.fl()) == 2, "after reload it matures once: one grant, 2/5")


func t_bulb_death() -> void:
	var s: RtSim4 = fresh()
	var ids: Array = three_grown(s)
	g.selected = int(ids[0])
	key(KEY_E)
	press_tray("bulb")
	ticks(60 * 7)
	s.food = 40.0
	for off: Vector2 in [Vector2(-330, -10), Vector2(330, -10), Vector2(-120, 300)]:
		s.plant("sprout", H + off)
	var count: int = s.fl()["plants"].size()
	check(s.slots_used(s.fl()) == 5 and s.capacity(s.fl()) == 5, "Bulb mature, five Sprouts: 5/5")
	var bulb: Dictionary = s.plant_by_id(s.fl(), int(ids[0]))
	s._plant_dies(s.fl(), bulb)
	check(s.capacity(s.fl()) == 3 and s.fl()["plants"].size() == count - 1, "the Bulb dies: capacity 5 -> 3, the other %d plants stay alive" % (count - 1))
	check(s.why_not_plant("sprout").begins_with("At capacity"), "over cap (5/3): fresh planting blocked")
	# a growing Bulb that dies granted nothing
	var s2: RtSim4 = fresh()
	var ids2: Array = three_grown(s2)
	g.selected = int(ids2[2])
	key(KEY_E)
	press_tray("bulb")
	ticks(60 * 2)
	s2._plant_dies(s2.fl(), s2.plant_by_id(s2.fl(), int(ids2[2])))
	check(s2.capacity(s2.fl()) == 3 and s2.fl()["plants"].size() == 2 and int(s2.stats.get("bulb_grants", 0)) == 0, "a growing Bulb that dies: no capacity change, other plants alive")


func t_old_saves() -> void:
	# a v3-format save with Bulbs planted the old (direct) way: one mature, one still growing
	var s3 := RtSim3.new({}, 3)
	s3.food = 100.0
	s3.plant("bulb", H + Vector2(-200, 60))
	s3.plant("bulb", H + Vector2(200, 60))
	s3.plant("sprout", H + Vector2(0, 230))
	s3.fl()["plants"][0]["grow"] = 0.999
	for i in 30:
		s3.step(1.0 / 60.0)
	s3.events.clear()
	var cap3: int = s3.capacity(s3.fl())
	var used3: int = s3.slots_used(s3.fl())
	var path := "user://rt_v4_test/legacy_v3_save.txt"
	s3.save_to(path)
	var s4 := RtSim4.new({}, 3)
	check(s4.load_from(path), "a v3 test save with existing Bulbs loads into v4")
	check(s4.capacity(s4.fl()) == cap3 and s4.slots_used(s4.fl()) == used3, "same readout after load: %d/%d" % [used3, cap3])
	for i in 60 * 20:
		s4.step(1.0 / 60.0)
		s4.events.clear()
	check(s4.capacity(s4.fl()) == 7 and s4.slots_used(s4.fl()) == 1, "the legacy growing Bulb matures under its old rule (+2 once): 1/7")
	var legacy: Dictionary = s4.fl()["plants"][0]
	s4._plant_dies(s4.fl(), legacy)
	check(s4.capacity(s4.fl()) == 5 and s4.fl()["plants"].size() == 2, "losing a legacy Bulb removes its bonus; others stay")


func t_trays() -> void:
	var s: RtSim4 = fresh()
	three_grown(s)
	g.selected = int(s.fl()["plants"][0]["id"])
	key(KEY_E)
	key(KEY_U)
	check(hud().grid_panel.visible and not hud().tray.visible, "U while Evolve is open: the grid replaces the tray")
	key(KEY_E)
	check(hud().tray.visible and not hud().grid_panel.visible, "E while the grid is open: the tray replaces the grid")
	g._refresh_ui()
	var tr: Rect2 = Rect2(hud().tray.position, hud().tray.size)
	var albi_body := Rect2(223, 120, 37, 50)
	check(Rect2(0, 0, 480, 270).encloses(tr) and not tr.intersects(albi_body), "the tray fits the 480x270 native grid above the dock and leaves Albi visible (%s)" % str(tr))
	var gr: Rect2 = Rect2(hud().grid_panel.position, hud().grid_panel.size)
	check(not gr.intersects(albi_body) and gr.end.y <= 236.0, "the grid also leaves Albi and the dock clear (%s)" % str(gr))
	var small: Array = []
	for nd: Node in hud().tray.find_children("*", "Label", true, false) + hud().grid_panel.find_children("*", "Label", true, false):
		var l: Label = nd
		if l.visible and l.text != "" and l.get_theme_font_size("font_size") < BotanicalHud.fs(5):
			small.append(l.text)
	check(small.is_empty(), "no tray or grid text below the HUD minimum (fs 5 = %d px at native, %d px on screen)" % [BotanicalHud.fs(5), BotanicalHud.fs(5) * 2])
	var opts: Array = s.evolve_options(s.plant_by_id(s.fl(), g.selected))
	var reasons: Array = opts.map(func(o: Dictionary) -> String: return "%s: %s" % [o["id"], o["why"] if o["why"] != "" else o["cost"]])
	check(opts.size() >= 3 and opts[0]["id"] == "bulb" and opts.filter(func(o: Dictionary) -> bool: return o["why"] != "").size() >= 1, "tray shows live costs and real lock reasons %s" % str(reasons))
	s.albi["hp"] = 10.0
	s.mage_mana = 8.0
	s.heal_cd = 0.0
	key(KEY_H)
	check(s.mage_mana == 5.0 and float(s.albi["hp"]) == 13.0 and hud().tray.visible, "Nature Heal (H) works with the Evolve tray open")
	key(KEY_U)
	s.heal_cd = 0.0
	key(KEY_H)
	check(s.mage_mana == 2.0 and float(s.albi["hp"]) == 16.0 and hud().grid_panel.visible, "...and with the upgrade grid open")
	var f0: float = s.food
	hud().grid_panel.open_tab("Hunt")
	hud().grid_panel._tile_pressed(0)
	s.food = 10.0
	hud().grid_panel.buy_selected()
	check(s.rank("long_vine") == 1 and s.food == 6.0, "upgrade purchases still work from the grid (Long Vine)")
	key(KEY_ESCAPE)


func t_bulb_art() -> void:
	var s: RtSim4 = fresh()
	var ids: Array = three_grown(s)
	var tid: int = int(ids[0])
	g.selected = tid
	s.evolve_bulb(tid)
	var c: Dictionary = s.plant_by_id(s.fl(), tid)
	var seen: Array = []
	for i in 60 * 7:
		g.sim_tick()
		g.sim.events.clear()
		var ps: Dictionary = g._plant_sprite(c, s.plant_ends(c)[0])
		var idx: int = g.bulb_frames.find(ps["tex"])
		var key2: String = "idle" if ps["tex"] == g.bulb_idle else str(idx)
		if seen.is_empty() or seen[-1] != key2:
			seen.append(key2)
		if i == 0:
			check(ps["rect"] == Rect2(-g.SPROUT_ANCHOR * g.S, Vector2(80, 56) * g.S) and g.SPROUT_ANCHOR == Vector2(61, 38), "Bulb frames are 80x56 at the Sprout's pivot (61,38)")
	check(seen == ["0", "1", "2", "3", "4", "5", "6", "idle"] or seen == ["1", "2", "3", "4", "5", "6", "idle"], "growth frames play once, hold the last pose while growing, then the mature sprite at simulation maturity %s" % str(seen))


func t_quick_nursery() -> void:
	var s: RtSim4 = fresh()
	s.seen["bulb"] = true
	s.food = 50.0
	var t_base: float = s.bulb_time()
	s.buy_upgrade("quick_nursery")
	check(t_base == 6.0 and absf(s.bulb_time() - 5.4) < 0.001, "Quick Nursery shortens Bulb growth 6.0 -> %.1f s" % s.bulb_time())


func dock_btn(id: String) -> Button:
	return hud().dock_btns[id]["btn"]


func t_dock_polish() -> void:
	# 1. Plant at capacity: visible, explains itself on hover and on keyboard focus
	var s: RtSim4 = fresh()
	var ids: Array = three_grown(s)
	g.selected = -1
	g._refresh_ui()
	var pb: Button = dock_btn("plant")
	const CAP := "At capacity. Evolve a Sprout into a Bulb."
	check(pb.is_visible_in_tree() and pb.disabled and hud().dock_tips["plant"] == CAP, "3/3: PLANT stays visible (disabled) with the capacity hint")
	pb.mouse_entered.emit()
	g._refresh_ui()
	check(hud().hint.visible and hud().hint_label.text == CAP, "hover shows: %s" % hud().hint_label.text)
	pb.mouse_exited.emit()
	check(not hud().hint.visible, "the hint hides when the pointer leaves")
	key(KEY_TAB)
	check(hud().focus_id == "plant" and pb.has_focus() and hud().hint.visible and hud().hint_label.text == CAP, "keyboard focus (Tab) lands on PLANT and shows the same hint")
	var r: Rect2 = Rect2(hud().hint.position, hud().hint.size)
	check(Rect2(0, 0, 480, 270).encloses(r) and r.end.y <= 236.0, "the hint sits above the dock inside the native grid (%s)" % str(r))
	key(KEY_TAB)
	check(hud().focus_id == "evolve" and not hud().hint_label.text.begins_with("At capacity"), "Tab moves focus to EVOLVE (%s)" % hud().hint_label.text)
	dock_btn("evolve").release_focus()
	key(KEY_1)
	check(hud().hint.visible and hud().hint_label.text == CAP and g.mode == "", "pressing 1 at capacity shows the hint and does not start placement")
	# another reason blocks planting: show that reason instead
	var s0: RtSim4 = fresh()
	s0.food = 0.0
	g._refresh_ui()
	check(dock_btn("plant").disabled and hud().dock_tips["plant"] == "Not enough Morsels (%d needed)." % s0.price("sprout"), "below capacity but short on Morsels: %s" % hud().dock_tips["plant"])
	s0.food = 30.0
	g._refresh_ui()
	check(not dock_btn("plant").disabled and hud().dock_tips["plant"].begins_with("Plant a common Sprout"), "plantable: %s" % hud().dock_tips["plant"])
	# 2. three-card Sprout tray; accepting closes it, dock says Bulb growing, then Mature
	s = fresh()
	ids = three_grown(s)
	var tid: int = int(ids[0])
	g.selected = tid
	key(KEY_E)
	g._refresh_ui()
	var cards: Array = hud().tray_box.get_children().filter(func(x: Node) -> bool: return not x.is_queued_for_deletion())
	var opts: Array = s.evolve_options(s.plant_by_id(s.fl(), tid))
	check(cards.size() == 3 and opts.map(func(o: Dictionary) -> String: return o["id"]) == ["bulb", "tank", "suncabbage"], "the Sprout tray keeps its three cards (Bulb, Tank, Suncabbage)")
	press_tray("bulb")
	g._refresh_ui()
	check(not hud().tray.visible and g.selected == tid and hud().sel_state.text.begins_with("Bulb growing"), "conversion accepted: tray closed, Bulb still selected, dock reads \"%s\"" % hud().sel_state.text)
	check(not dock_btn("evolve").disabled, "EVOLVE stays available while the Bulb grows (tray explains it)")
	ticks(60 * 7)
	g._refresh_ui()
	check(hud().sel_state.text == "Mature · +2 capacity" and s.slots_used(s.fl()) == 2 and s.capacity(s.fl()) == 5, "maturity: dock reads \"%s\", 3/3 -> %d/%d" % [hud().sel_state.text, s.slots_used(s.fl()), s.capacity(s.fl())])
	check(dock_btn("evolve").disabled and hud().dock_tips["evolve"] == "No further evolution.", "a mature Bulb disables EVOLVE: \"%s\"" % hud().dock_tips["evolve"])
	dock_btn("evolve").mouse_entered.emit()
	check(hud().hint.visible and hud().hint_label.text == "No further evolution.", "its hint shows on hover")
	dock_btn("evolve").mouse_exited.emit()
	key(KEY_E)
	check(not hud().tray.visible and hud().hint_label.text == "No further evolution.", "E on a mature Bulb keeps the tray shut and shows the reason")
	# 3. a growing Bulb's death frees its occupied slot and grants nothing
	var s2: RtSim4 = fresh()
	var ids2: Array = three_grown(s2)
	g.selected = int(ids2[1])
	key(KEY_E)
	press_tray("bulb")
	ticks(60 * 2)
	check(s2.slots_used(s2.fl()) == 3 and s2.capacity(s2.fl()) == 3, "growing Bulb holds its slot: 3/3")
	s2._plant_dies(s2.fl(), s2.plant_by_id(s2.fl(), int(ids2[1])))
	ticks(60 * 6)
	check(s2.slots_used(s2.fl()) == 2 and s2.capacity(s2.fl()) == 3 and int(s2.stats.get("bulb_grants", 0)) == 0, "growing Bulb dies: its slot is freed (2/3) and it never grants capacity (grants %d)" % int(s2.stats.get("bulb_grants", 0)))
	g._refresh_ui()
	check(hud().dock_tips["plant"] != CAP, "PLANT is open again after the loss (%s)" % hud().dock_tips["plant"])
	# mid-growth reload keeps the dock state
	var s3: RtSim4 = fresh()
	var ids3: Array = three_grown(s3)
	g.selected = int(ids3[2])
	key(KEY_E)
	press_tray("bulb")
	ticks(60 * 2)
	key(KEY_F8)
	ticks(60 * 6)
	key(KEY_F9)
	g._refresh_ui()
	var s3b: RtSim4 = g.sim
	check(g.selected == int(ids3[2]) and hud().sel_state.text.begins_with("Bulb growing") and not hud().tray.visible and s3b.slots_used(s3b.fl()) == 3 and s3b.capacity(s3b.fl()) == 3, "mid-growth reload: the Bulb stays selected, dock reads \"%s\", 3/3" % hud().sel_state.text)
	ticks(60 * 6)
	g._refresh_ui()
	check(hud().sel_state.text == "Mature · +2 capacity" and s3b.capacity(s3b.fl()) == 5 and int(s3b.stats.get("bulb_grants", 0)) == 1, "after reload it matures once: 2/5")
