extends Node2D
## Title screen for the hex prototype (decision 86, prototype stage): the original Albie in his pot,
## dancing, and plain accessible menu buttons. No music yet: decision 87's Albie Radio needs licensed
## or original tracks first. The mage is not drawn (Will chose to keep the mage off-screen).

const SETTINGS_PATH: String = "user://settings.json"
const BEAT: float = 60.0 / 96.0

var clock: float = 0.0
var font: Font
var art: Dictionary = {}
var settings: Dictionary = {"reduce_motion": false, "sound": true}
var motion_btn: Button
var sound_btn: Button
var help: PanelContainer


func _ready() -> void:
	font = ThemeDB.fallback_font
	for n: String in ["backdrop", "pot_content", "pot_hungry", "pot_smug", "pot_fed"]:
		var path: String = "res://assets/hex/%s.png" % n
		if ResourceLoader.exists(path):
			art[n] = load(path)
	if FileAccess.file_exists(SETTINGS_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if saved is Dictionary:
			for k: String in saved:
				settings[k] = saved[k]
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(1180, 430)
	box.custom_minimum_size = Vector2(440, 0)
	box.add_theme_constant_override("separation", 12)
	layer.add_child(box)
	var play := _button("Play B1F")
	play.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/hex/HexFloor.tscn"))
	box.add_child(play)
	var rules := _button("How to play")
	rules.pressed.connect(func() -> void: help.visible = not help.visible)
	box.add_child(rules)
	motion_btn = _button("")
	motion_btn.pressed.connect(_toggle.bind("reduce_motion"))
	box.add_child(motion_btn)
	sound_btn = _button("")
	sound_btn.pressed.connect(_toggle.bind("sound"))
	box.add_child(sound_btn)
	var quit := _button("Quit")
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	play.grab_focus()
	help = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.06, 0.07, 0.97)
	st.border_color = Color(0.78, 0.6, 0.32)
	st.set_border_width_all(2)
	st.set_content_margin_all(20)
	help.add_theme_stylebox_override("panel", st)
	help.position = Vector2(120, 140)
	help.custom_minimum_size = Vector2(1000, 0)
	var lbl := Label.new()
	lbl.text = "Albie is a cactus familiar in a young mage's room. His pot is secretly linked to an ancient Leyline Pot in the sewers below, where a little clone of him grows.\n\nDown there you open vermin pipes on purpose, because Albie must eat. Every pipe raises the tide, and a full tide brings a major wave.\n\nGrow roots, grow plants, feed them, beat a major wave, and root your way to the passage down.\n\nIn the game: click a thing to select it, click it again to act. F1 shows the full rules."
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(960, 0)
	lbl.add_theme_font_size_override("font_size", 21)
	help.add_child(lbl)
	help.visible = false
	layer.add_child(help)
	_labels()


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440, 64)
	b.add_theme_font_size_override("font_size", 24)
	return b


func _toggle(key: String) -> void:
	settings[key] = not bool(settings.get(key, false))
	var f: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))
	_labels()


func _labels() -> void:
	motion_btn.text = "Reduce motion: %s" % ("on" if bool(settings.get("reduce_motion", false)) else "off")
	sound_btn.text = "Sound effects: %s" % ("on" if bool(settings.get("sound", true)) else "off")


func _process(delta: float) -> void:
	clock += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		help.visible = false


func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	if art.has("backdrop"):
		var tex: Texture2D = art["backdrop"]
		var k: float = maxf(view.x / tex.get_width(), view.y / tex.get_height())
		var size := Vector2(tex.get_width(), tex.get_height()) * k
		draw_texture_rect(tex, Rect2((view - size) / 2.0, size), false, Color(0.45, 0.48, 0.5))
	else:
		draw_rect(Rect2(Vector2.ZERO, view), Color(0.05, 0.06, 0.07))
	# a warm window-light square behind Albie, like the mage's room upstairs
	draw_rect(Rect2(Vector2(250, 300), Vector2(560, 560)), Color(0.93, 0.84, 0.66, 0.92))
	draw_rect(Rect2(Vector2(250, 300), Vector2(560, 330)), Color(0.72, 0.86, 0.9, 0.95))
	draw_rect(Rect2(Vector2(250, 300), Vector2(560, 560)), Color(0.36, 0.25, 0.14), false, 10.0)
	# Albie dances to the beat (or stands still with reduced motion)
	var calm: bool = bool(settings.get("reduce_motion", false))
	var beat: int = int(clock / BEAT)
	var faces: Array[String] = ["pot_content", "pot_smug", "pot_hungry", "pot_smug"]
	var face: String = faces[(beat / 2) % faces.size()]
	if art.has(face):
		var tex2: Texture2D = art[face]
		var wide: float = 420.0
		var size2 := Vector2(wide, wide * tex2.get_height() / tex2.get_width())
		var base := Vector2(530, 840)
		var phase: float = fmod(clock, BEAT) / BEAT
		var sway: float = 0.0 if calm else sin(clock * PI / BEAT) * 0.09
		var hop: float = 0.0 if calm else (1.0 - absf(sin(phase * PI))) * -4.0 + absf(sin(phase * PI)) * 14.0
		draw_set_transform(base, sway, Vector2.ONE)
		draw_texture_rect(tex2, Rect2(Vector2(-wide / 2.0, -size2.y - hop), size2), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# title
	_text(Vector2(1400, 220), "ALBIE MUST EAT", 84, Color(0.98, 0.92, 0.78), 1000.0)
	_text(Vector2(1400, 290), "B1F prototype: the greed test", 30, Color(0.7, 0.9, 0.75), 1000.0)
	_text(Vector2(960, 1050), "Placeholder art and sound. No music yet.", 18, Color(0.7, 0.72, 0.72), 1200.0)


func _text(pos: Vector2, text: String, size: int, color: Color, w: float) -> void:
	draw_string_outline(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 10, Color(0, 0, 0, 0.9))
	draw_string(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)
