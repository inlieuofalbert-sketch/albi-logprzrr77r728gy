extends SceneTree
## Engine-rendered capture of the Sprout dock build through the normal game scene, driven by the keys and
## clicks a player uses (1 + click to plant, click to select, E, tray card, H, U, F8, F9).
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 --write-movie out.avi \
##       --fixed-fps 60 -s res://tools/rt/v4/record_v4.gd      (SHOTS=dir, SPEED default 3)
const H := Vector2(960, 650)
const SPOTS: Array = [Vector2(-200, 60), Vector2(200, 60), Vector2(0, 230)]
var g: Node
var n := 0
var stage := 0
var stage_t := 0.0
var shots_dir := ""
var shot_at: Dictionary = {}
var log: Array = []
var planted := 0
var bulb_id := -1


func _initialize() -> void:
	OS.set_environment("RT_SEED", OS.get_environment("RT_SEED") if OS.has_environment("RT_SEED") else "7")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v4_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v4/RedesignGame_v4.tscn").instantiate()
	root.add_child(g)


func say(t: String) -> void:
	var line: String = "[%6.1f s sim | frame %d] %s" % [g.sim.t, n, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if not shot_at.has(name):
		shot_at[name] = n + 2


func key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	g._unhandled_input(ev)


func click(world: Vector2, offset: Vector2 = Vector2.ZERO) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = g.get_canvas_transform() * (g.P(world) + offset)
	g._unhandled_input(ev)


func s() -> RtSim4:
	return g.sim


func slots() -> String:
	return "%d/%d" % [s().slots_used(s().fl()), s().capacity(s().fl())]


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n == 1:
		g.speed = float(OS.get_environment("SPEED")) if OS.has_environment("SPEED") else 3.0
		say("start B1F")
	for k in shot_at.keys():
		if int(shot_at[k]) == n and shots_dir != "":
			root.get_viewport().get_texture().get_image().save_png(shots_dir.path_join("%s.png" % k))
	match stage:
		0:
			if planted < 3 and int(s().seen["meals"]) >= 1 and s().food >= s().price("sprout"):
				key(KEY_1)
				click(H + SPOTS[planted])
				planted += 1
				say("1 PLANT + click: common Sprout #%d (%s)" % [planted, slots()])
				if planted == 1:
					shot("01_plant_sprout")
			if planted == 3:
				stage = 1
		1:
			var all_grown: bool = s().fl()["plants"].all(func(c: Dictionary) -> bool: return float(c["grow"]) >= 1.0)
			if s().fl()["plants"].size() < 3:
				stage = 0
				planted = s().fl()["plants"].size()
			elif all_grown and s().food >= 6.0:
				var hud0: RedesignHud4 = g.hud
				if not has_meta("cap_hint"):
					set_meta("cap_hint", s().t)
					(hud0.dock_btns["plant"]["btn"] as Button).mouse_entered.emit()  # pointer over PLANT at 3/3
					say("hover PLANT at %s: \"%s\"" % [slots(), hud0.dock_tips["plant"]])
					shot("01_plant_at_capacity_hint")
					return false
				if s().t - float(get_meta("cap_hint")) < 1.0:
					return false
				(hud0.dock_btns["plant"]["btn"] as Button).mouse_exited.emit()
				var c: Dictionary = s().fl()["plants"][0]
				click(c["pos"], Vector2(0, -30))
				say("click selects %s (%s)" % [c["name"], slots()])
				key(KEY_E)
				say("E: Evolve tray (%s)" % ", ".join(PackedStringArray(s().evolve_options(c).map(func(o: Dictionary) -> String: return "%s %s" % [o["label"], o["cost"] if o["why"] == "" else "- " + o["why"]]))))
				shot("02_evolve_tray_at_3of3")
				stage = 2
				stage_t = s().t
		2:
			if s().t - stage_t > 1.5:
				var hud: RedesignHud4 = g.hud
				var c2: Dictionary = s().plant_by_id(s().fl(), g.selected)
				var opts: Array = s().evolve_options(c2)
				var kids: Array = hud.tray_box.get_children().filter(func(x: Node) -> bool: return not x.is_queued_for_deletion())
				var f0: float = s().food
				for i in opts.size():
					if opts[i]["id"] == "bulb":
						(kids[i] as Button).pressed.emit()
				bulb_id = g.selected
				say("tray after accepting: %s; dock \"%s\"" % ["open" if hud.tray.visible else "closed", hud.sel_state.text])
				say("Bulb card: -%d Morsels, unit id %d kept, %s while growing, Albi %s" % [int(f0 - s().food), bulb_id, slots(), "biting" if int(s().albi["target"]) >= 0 else "idle"])
				stage = 3
				stage_t = s().t
		3:
			if s().t - stage_t > 2.0:
				shot("03_bulb_growing_slot_held")
				key(KEY_F8)
				say("F8 save mid-growth (%d%%, %s)" % [roundi(float(s().plant_by_id(s().fl(), bulb_id).get("bulb_p", 0.0)) * 100), slots()])
				stage = 4
		4:
			var b: Dictionary = s().plant_by_id(s().fl(), bulb_id)
			if not b.is_empty() and float(b.get("bulb_p", 0.0)) >= 1.0:
				g.selected = bulb_id
				var hud4: RedesignHud4 = g.hud
				g._refresh_ui()
				(hud4.dock_btns["evolve"]["btn"] as Button).mouse_entered.emit()
				say("simulation maturity: %s; dock \"%s\"; EVOLVE disabled: \"%s\"" % [slots(), hud4.sel_state.text, hud4.dock_tips["evolve"]])
				shot("04_bulb_mature_2of5")
				stage = 5
				stage_t = s().t
				set_meta("unhover", true)
			elif b.is_empty():
				say("Bulb lost while growing")
				stage = 5
		5:
			if has_meta("unhover") and s().t - stage_t > 0.5:
				remove_meta("unhover")
				((g.hud as RedesignHud4).dock_btns["evolve"]["btn"] as Button).mouse_exited.emit()
			if s().t - stage_t > 3.0:
				key(KEY_F9)
				say("F9 load: back to the mid-growth save (%s, %d%%)" % [slots(), roundi(float(s().plant_by_id(s().fl(), bulb_id).get("bulb_p", 0.0)) * 100)])
				shot("05_reloaded_mid_growth")
				stage = 6
				stage_t = s().t
		6:
			var b2: Dictionary = s().plant_by_id(s().fl(), bulb_id)
			if not b2.is_empty() and float(b2.get("bulb_p", 0.0)) >= 1.0 and s().t - stage_t > 1.0:
				say("matured again after reload: %s, grants %d" % [slots(), int(s().stats.get("bulb_grants", 0))])
				stage = 7
				stage_t = s().t
		7:
			if s().t - stage_t > 1.5:
				if float(s().albi["hp"]) >= float(s().albi["max_hp"]):
					s().albi["hp"] = float(s().albi["max_hp"]) - 5.0  # capture harness: room for a heal
				for c3: Dictionary in s().fl()["plants"]:
					if String(c3["species"]) == "sprout":
						g.selected = int(c3["id"])
						break
				key(KEY_E)
				var m0: float = s().mage_mana
				key(KEY_H)
				say("H: Nature Heal with the tray open (Mage Mana %d -> %d)" % [int(m0), int(s().mage_mana)])
				shot("06_nature_heal_tray_open")
				stage = 8
				stage_t = s().t
		8:
			if s().t - stage_t > 2.0:
				key(KEY_U)
				say("U: upgrade grid replaces the tray")
				shot("07_grid_replaces_tray")
				stage = 9
				stage_t = s().t
		9:
			if s().t - stage_t > 3.0:
				key(KEY_ESCAPE)
				stage = 99
	if g.sim.phase != "play" and stage < 99:
		say("Albi fell")
		stage = 99
	if stage == 99 or n > 60 * 240:
		say("end: %s, Morsels %d, bulb charges %d, grants %d, kills %d, paid %d/%d" % [slots(), int(s().food), int(s().stats.get("bulb_charges", 0)), int(s().stats.get("bulb_grants", 0)), int(s().stats["kills"]), int(s().stats["bodies_paid"]), (s().stats["paid_ids"] as Array).size()])
		var fa := FileAccess.open(OS.get_environment("LOG") if OS.has_environment("LOG") else "user://record_v4_log.txt", FileAccess.WRITE)
		fa.store_string("\n".join(PackedStringArray(log)))
		fa.close()
		return true
	return false
