extends SceneTree
## Stills of growing offspring as cactus seedlings (stages 1-4) and the wake clip, native and exact x2.
##   godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 -s res://tools/rt/integration/capture_sprouts.gd
## Plants are placed 1.5 s apart with test food so every stage shows at once (presentation capture only).
var s: Node
var n := 0
func _initialize() -> void:
	OS.set_environment("RT_SEED", "3"); OS.set_environment("RT_FREEZE", "1")
	s = load("res://scenes/rt/integration/IntegrationGame_v1.tscn").instantiate(); root.add_child(s)
func _shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	var out: String = OS.get_environment("OUT_DIR") if OS.has_environment("OUT_DIR") else "/tmp/sprout_caps"
	DirAccess.make_dir_recursive_absolute(out)
	img.resize(960, 540, Image.INTERPOLATE_NEAREST); img.save_png(out.path_join(name + "_2x.png"))
	img.resize(480, 270, Image.INTERPOLATE_NEAREST); img.save_png(out.path_join(name + "_native.png"))
	print("shot ", name)
func _process(_d: float) -> bool:
	n += 1
	var g: RtSim = s.sim
	var h: Vector2 = g.fl()["heart"]
	var spots: Array = [Vector2(-200, 30), Vector2(-120, 90), Vector2(130, 90), Vector2(210, 30)]
	for i in 4:
		if n == 2 + i * 90:
			g.food = 40.0
			print(g.plant("spitter" if i % 2 == 0 else "gulper", h + spots[i]))
	if n == 2 + 3 * 90 + 20:
		_shot("sprouts_growing_stages")
	if n == 2 + 3 * 90 + 75:
		_shot("sprouts_first_wakes")
	if n == 2 + 3 * 90 + 500:
		_shot("sprouts_grown_species")
		quit()
	return false
