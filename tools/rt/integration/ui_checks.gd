extends SceneTree
## Checks for the botanical UI v1 integration (catalog 77.21) in the real game scene.
## Run in a 960 x 540 window (exact x2) with a display:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/integration/ui_checks.gd
## Clicks and keys go through the window's real input path (Viewport.push_input in window pixels), so the
## stretch transform, the native SubViewport mapping and click-through blocking are all exercised.

var g: Node
var n: int = 0
var ok: int = 0
var bad: int = 0


func check(cond: bool, what: String) -> void:
	if cond:
		ok += 1
		print("ok   ", what)
	else:
		bad += 1
		print("FAIL ", what)


func _initialize() -> void:
	OS.set_environment("RT_SEED", "3")
	OS.set_environment("RT_FREEZE", "1")
	g = load("res://scenes/rt/integration/IntegrationGame_v1.tscn").instantiate()
	root.add_child(g)


## window pixel for a native-grid point (native x2 at 960 x 540)
func win(native: Vector2) -> Vector2:
	return native * 2.0


func click(native: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var m := InputEventMouseMotion.new()
	m.position = win(native)
	m.global_position = m.position
	root.push_input(m)
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = win(native)
		e.global_position = e.position
		root.push_input(e)


func key(k: int) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = pressed
		root.push_input(e)


func _process(_d: float) -> bool:
	n += 1
	var sim: RtSim = g.sim
	var hud: BotanicalHud = g.hud
	match n:
		3:
			check(root.size == Vector2i(960, 540), "window is 960x540 (got %s)" % root.size)
			check(hud.sv.size == Vector2i(960, 540) and hud.root.size == Vector2(480, 270) and hud.root.scale == Vector2(2, 2), "HUD layout on the 480x270 native grid, drawn x2 so text gets full window resolution")
			check(hud.face is FontFile and String(hud.face.resource_path).is_empty() == false or hud.face.get_font_name() != "", "HUD font loaded: %s" % hud.face.get_font_name())
			check(hud.view.size == Vector2(1920, 1080) and hud.view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "native HUD shown x4 on the 1080p canvas with nearest filtering (= exact x2 in the window)")
			check(hud.root.theme != null and ResourceLoader.exists(BotanicalHud.THEME_PATH), "reusable theme resource loaded (%s)" % BotanicalHud.THEME_PATH)
			check(hud.hp_text.text == "HEALTH  %d/%d" % [ceili(float(sim.albi["hp"])), int(sim.albi["max_hp"])], "health island bound to Albi's HP (%s)" % hud.hp_text.text)
			check(hud.food_text.text == "FOOD  %d" % floori(sim.food), "food island bound to food (%s)" % hud.food_text.text)
			check(not hud.alert.visible, "no alert while nothing is wrong")
			check(not hud.insp.visible, "inspector hidden with no plant selected")
			check(not hud.floor_panel.visible, "floor-action panel hidden while no floor action is allowed")
			check(hud.food_sub.text == "", "no invented 'root link' readout (food sub-line empty without a garden)")
			check(hud.cells[0]["btn"].disabled == (sim.food < sim.price("spitter")), "SPITTER cell disabled exactly when food < price")
			sim.food = 40.0
		5:
			check(not hud.cells[0]["btn"].disabled and hud.food_text.text == "FOOD  40", "cells and food update when food changes")
			var plants0: int = sim.fl()["plants"].size()
			click(Vector2(87 + 36, 241 + 9))  # cell 1, in window pixels via the real input path
			check(g.mode == "plant" and g.plant_species == "spitter", "clicking cell 1 (window px %s) aims a Spitter" % win(Vector2(123, 250)))
			check(sim.fl()["plants"].size() == plants0, "that click did not also plant in the world")
			check(hud.alert.visible and hud.alert_title.text.begins_with("PLANTING"), "planting shows a real alert: %s" % hud.alert_title.text)
			set_meta("plants0", plants0)
		7:
			click(Vector2(400, 20))  # food island, while placement is armed
			check(sim.fl()["plants"].size() == int(get_meta("plants0")) and g.mode == "plant", "click on a HUD island never reaches the world (no plant, placement still armed)")
			click(Vector2(87 + 36, 241 + 9))
			check(g.mode == "", "clicking the active cell again cancels placement")
		9:
			key(KEY_2)
			check(g.mode == "plant" and g.plant_species == "gulper", "key 2 aims a Gulper")
			key(KEY_ESCAPE)
			check(g.mode == "", "Esc cancels")
			var sp: float = g.speed
			key(KEY_S)
			check(g.speed != sp, "S toggles speed (x%d)" % int(g.speed))
			key(KEY_S)
			var pz: bool = g.paused
			click(Vector2(181 + 88 + 6, 6 + 4 + 5))  # pause button in the floor island
			check(g.paused != pz, "pause button works through the native mapping")
			click(Vector2(181 + 88 + 6, 6 + 4 + 5))
			check(g.paused == pz, "pause button resumes")
			key(KEY_3)
			check(sim.albi["damage"] > 0, "key 3 routes to the existing Sharpen-bite purchase")
		11:
			# world clicks still work where there is no HUD: place a Gulper on the creep, then select it
			key(KEY_2)
			var h: Vector2 = sim.fl()["heart"]
			var spot: Vector2 = h + Vector2(150, 40)
			var canvas: Vector2 = g.P(spot)
			click(canvas / 4.0)
			check(sim.fl()["plants"].size() == int(get_meta("plants0")) + 1, "a world click outside the HUD still plants (%d plants)" % sim.fl()["plants"].size())
			set_meta("spot", canvas)
		13:
			var c: Vector2 = get_meta("spot")
			click((c + Vector2(0, -30)) / 4.0)
			g._refresh_ui()
			check(g.selected >= 0 and hud.insp.visible, "clicking a plant selects it and opens the inspector")
			check(hud.insp_name.text == String(sim.plant_by_id(sim.fl(), g.selected)["name"]).to_upper(), "inspector shows the selected plant's real name (%s)" % hud.insp_name.text)
			check(hud.graft_btn.disabled, "graft disabled while the plant is still growing (%s)" % hud.graft_btn.text)
			key(KEY_TAB)
			g._refresh_ui()
			check(not hud.insp.visible, "Tab hides the inspector")
			key(KEY_TAB)
			g._refresh_ui()
			check(hud.insp.visible, "Tab shows it again")
		15:
			sim.albi["hp"] = float(sim.albi["max_hp"]) * 0.3
		17:
			check(hud.alert.visible and hud.alert_title.text == "ALBI IS HURT", "low health raises the hurt alert")
			sim.albi["hp"] = float(sim.albi["max_hp"])
		19:
			check(not hud.alert.visible, "alert clears when the condition ends")
			print("UI CHECKS: %d ok, %d failed" % [ok, bad])
			quit(1 if bad > 0 else 0)
	return false
