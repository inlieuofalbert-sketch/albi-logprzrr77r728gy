extends SceneTree
## Stills of the eco v1 UI in EcoGame_v7: Sprout Care (upkeep, Graft / Move, Compost confirm, Sell), the Graft /
## Move destination preview, and the Feed / Tend upgrade tabs.
var g: Node
var n := 0
var dir := ""


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	dir = OS.get_environment("SHOTS")
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(name + ".png"))


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = g.sim
	if n == 1:
		g.paused = true
		var f: Dictionary = s.fl()
		f["first_done"] = true
		f["next_arrival"] = 1e9
		s.food = 40.0
		f["bulb_slots"] = 2
		for off: Vector2 in [Vector2(-200, 90), Vector2(210, 120), Vector2(-60, 240)]:
			s.plant("sprout", f["heart"] + off)
		for c: Dictionary in f["plants"]:
			c["grow"] = 1.0
		f["plants"][0]["hp"] = 4.0
		s.food = 14.0
		g.selected = int(f["plants"][0]["id"])
	if n == 6:
		g.hud.press_compost()
	if n == 10:
		shot("v7_sprout_care")
	if n == 12:
		g._aim_graft()
		g.mouse = s.fl()["heart"] + Vector2(-380, 260)
	if n == 18:
		shot("v7_graft_preview")
	if n == 20:
		g.mode = ""
		g.toggle_upgrades(true)
		g.hud.grid_panel.open_tab("Tend")
	if n == 26:
		shot("v7_tend_tab")
		g.hud.grid_panel.open_tab("Hunt")
	if n == 30:
		shot("v7_hunt_tab")
		return true
	return false
