extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4:
		quit(1)
		return
	root.content_scale_size = Vector2i(1920, 1080)
	var scene: PackedScene = load("res://scenes/rt/v5/RedesignGame_v5ab.tscn")
	var view: Script = load(args[0])
	if scene == null or view == null or not view.can_instantiate():
		quit(1)
		return
	var game = scene.instantiate()
	game.set_script(view)
	root.add_child(game)
	game.set_process(false)
	game.s5().walls(game.s5().fl()).clear()
	var overlay := CanvasLayer.new()
	overlay.layer = 80
	game.add_child(overlay)
	var caption := Label.new()
	caption.position = Vector2(848, 840)
	caption.add_theme_font_size_override("font_size", 39)
	caption.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.02, 0.95))
	caption.add_theme_constant_override("shadow_offset_x", 2)
	caption.add_theme_constant_override("shadow_offset_y", 3)
	overlay.add_child(caption)
	var phases: Array[String] = []
	var frame_count := args[2].to_int()
	var start_index := args[3].to_int()
	for frame in frame_count:
		game.cue_time = frame / 20.0
		game.env.clock = game.cue_time
		caption.text = game.phase_label()
		if not phases.has(caption.text):
			phases.append(caption.text)
		game.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.resize(480, 270, Image.INTERPOLATE_NEAREST)
		image = image.get_region(Rect2i(84, 85, 312, 146))
		if image.save_png(args[1].path_join("needle%03d.png" % (start_index + frame))) != OK:
			quit(2)
			return
		await process_frame
	print("Captured ", frame_count, " frames. Albi evolution reactions: ", phases)
	quit(0 if phases.size() >= 5 else 3)













