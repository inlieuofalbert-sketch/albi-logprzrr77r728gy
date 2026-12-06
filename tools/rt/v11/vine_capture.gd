extends SceneTree
## Captures the grab vine mid-reach, at the grab and mid-drag (rat at left, roach at right) for before/after review.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s res://tools/rt/v11/vine_capture.gd -- <out_dir>
var g: Node
var n := 0
var stage := 0
var out_dir := "/tmp/vine_cap"
var taken: Dictionary = {}


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func native_to_screen(p: Vector2) -> Vector2:
	var f: Dictionary = g.sim.fl()
	var local: Vector2 = g.P(f["heart"]) - Vector2(240, 166) * g.S + p * g.S
	return g.get_canvas_transform() * local


func shot(name: String, nat_center: Vector2, half: Vector2) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	var c: Vector2 = native_to_screen(nat_center) / Vector2(1920, 1080) * Vector2(img.get_size())
	var rect := Rect2i(Vector2i(c - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop: Image = img.get_region(rect)
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
	crop.save_png(out_dir + "/" + name + ".png")
	print("shot ", name, " ", rect)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null:
		return false
	var s: RtSim7 = g.sim
	if n == 2:
		g.paused = true
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		s.ranks["long_vine"] = 5
		s.ranks["vine_capacity"] = 1
		s._apply_upgrades(false)
		if g.idles != null:
			g.idles.wait = 1e9
		var e: Dictionary = s.spawn_at("rat", s.native_to_ground(Vector2(70, 205)))
		s._kill(s.fl(), e, "test")
		var e2: Dictionary = s.spawn_at("roach", s.native_to_ground(Vector2(410, 215)))
		s._kill(s.fl(), e2, "test")
		stage = 1
		return false
	if stage == 1:
		g.sim_tick()
		g.queue_redraw()
		if not s.meal.is_empty():
			var ph: String = String(s.meal["phase"])
			var key: String = "%s_%s" % [String(s.meal["kind"]), ph]
			var want: bool = false
			if ph == "extend" and float(s.meal.get("ext", 0.0)) > 60.0 and not taken.has(key):
				want = true
			elif ph == "grip" and not taken.has(key):
				want = true
			elif ph == "drag" and float(s.meal.get("drag", 0.0)) > 25.0 and not taken.has(key):
				want = true
			if want:
				taken[key] = n + 2
		for k: String in taken.keys():
			if int(taken[k]) == n:
				var mid: Vector2 = Vector2(240, 190)
				shot(k, mid, Vector2(560, 260))
		if n > 60 * 40 or (n > 300 and s.meal.is_empty() and s.fl()["bodies"].is_empty()):
			quit()
			return true
	return false
