extends SceneTree
## One in-game screenshot per floor (HUD on, a few vermin about) through EcoGame_v7. B2F is reached by the real
## stability-check descent; B3F by the debug floor selector (no progression rule yet).
var g: Node
var n := 0
var dir := ""
var plan: Array = [["b1f", 150], ["b2f", 330], ["b3f", 510]]


func _initialize() -> void:
	OS.set_environment("RT_SEED", "7")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	dir = OS.get_environment("SHOTS")
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(name + ".png"))
	print("shot ", name, " floor ", g.sim.fl()["id"], " label ", g.sim.fl()["label"])


func populate(kinds: Array) -> void:
	var s: RtSim7 = g.sim
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	var spots: Array = [Vector2(-330, 70), Vector2(300, -40), Vector2(420, 160)]
	for i in kinds.size():
		var e: Dictionary = s.spawn_at(kinds[i], s.fl()["heart"] + spots[i])
		e["aware"] = false
	if not s.fl()["plants"].is_empty():
		return
	s.food = 20.0
	s.plant("sprout", s.fl()["heart"] + Vector2(-200, 110))
	for c: Dictionary in s.fl()["plants"]:
		c["grow"] = 1.0


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = g.sim
	if n == 2:
		g.speed = 1.0
		populate(["rat", "roach"])
	if n == 150:
		shot("floor_B1F_Upper_Sewer")
		s.fl()["enemies"].clear()
		s.fl()["cleared"] = true
		var why: String = s.descend()
		print("descend: '", why, "'")
		g.viewing_garden = false
		populate(["drain_rat", "drain_beetle", "rat"])
	if n == 330:
		shot("floor_B2F_Old_Stone_Vault")
		g.goto_floor("b3f")
		populate(["drain_rat", "drain_beetle", "roach"])
	if n == 510:
		shot("floor_B3F_Deep_Sewer")
		return true
	return false
