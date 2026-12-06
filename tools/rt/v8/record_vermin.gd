extends SceneTree
## 77.49 capture: B1F with wandering rats and roaches turning through all 8 directions (normalized 8D packs),
## nobody hunting, so the clip is just vermin walking about.  SHOTS=dir, --write-movie out.avi --fixed-fps 60
var g: Node
var n := 0
var dir := ""


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = g.sim
	if n == 2:
		g.speed = 1.0
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		s.cfg["vermin"]["attraction_by_rank"] = [0, 0, 0, 0, 0]
		s.cfg["vermin"]["plant_notice"] = 0
		s.albi["hp"] = 1e9
		if g.idles != null:
			g.idles.wait = 1e9
		var spots: Array = [Vector2(110, 175), Vector2(170, 215), Vector2(300, 205), Vector2(370, 170), Vector2(420, 220), Vector2(80, 230), Vector2(250, 240), Vector2(395, 245)]
		for i in spots.size():
			var e: Dictionary = s.spawn_at("rat" if i < 5 else "roach", s.native_to_ground(spots[i]))
			e["aware"] = false
	if dir != "" and n in [240, 420]:
		DirAccess.make_dir_recursive_absolute(dir)
		var img: Image = root.get_viewport().get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_NEAREST)
		img.save_png(dir.path_join("vermin_%d.png" % n))
	if n >= 600:
		quit(0)
	return false
