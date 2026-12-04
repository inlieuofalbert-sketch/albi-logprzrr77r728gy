extends Control
## Title for the real-time rebuild prototype v1. Separate from the archived hex builds' title.

const GAME_SCENE: String = "res://scenes/rt/RtGame.tscn"


func _ready() -> void:
	if "--rt-selftest" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		return
	var bg := ColorRect.new()
	bg.color = Color8(16, 40, 42)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.position = Vector2(560, 180)
	box.custom_minimum_size = Vector2(800, 0)
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	var albi := TextureRect.new()
	albi.texture = load("res://assets/hex/pot_content.png")
	albi.custom_minimum_size = Vector2(260, 290)
	albi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	albi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(albi)
	_label(box, "Albi Must Eat", 64, Color8(232, 184, 72))
	_label(box, "Real-time prototype v1  (the hex builds V2 and V3.4 are archived separately)", 22, Color8(210, 230, 220))
	var seed_txt: String = "No preserved seed."
	if FileAccess.file_exists("user://rt_v1/lineage.json"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://rt_v1/lineage.json"))
		if d is Dictionary and not d.is_empty():
			var bal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rt_balance_v1.json"))
			var tr: Dictionary = bal["traits"].get(d.get("trait", ""), {})
			var sp: String = String(bal["plants"].get(d.get("species", ""), {}).get("label", "?"))
			seed_txt = "Preserved seed: %s, a %s with %s (%s). It sprouts free in your next opening." % [d.get("name", "?"), sp, tr.get("label", "?"), tr.get("text", "")]
	_label(box, seed_txt, 20, Color8(150, 220, 80))
	_button(box, "Play", func() -> void: get_tree().change_scene_to_file(GAME_SCENE))
	_button(box, "Forget the preserved seed", func() -> void:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v1/lineage.json"))
		get_tree().reload_current_scene())
	_button(box, "Quit", func() -> void: get_tree().quit())


func _label(box: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	box.add_child(l)


func _button(box: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 28)
	b.custom_minimum_size = Vector2(0, 56)
	b.pressed.connect(cb)
	box.add_child(b)
