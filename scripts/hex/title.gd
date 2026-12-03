extends Node2D
## Title screen (decisions 86, 101, 102; approved simplified concept of 12/3, title_study_concept_simple_v3).
## The mage's study at night, painted as one backdrop, with:
##   - upstairs Albie (approved idle loop, root mat removed) standing directly on the desk in his terracotta pot,
##     swaying gently to the beat
##   - the mage's study animation: slow breathing (shader, masked to his upper body); no page flipping
##   - independent weather layers on the window glass only: stars, drifting clouds, rain, cycling slowly
## No lamp, no gramophone, no root mat. Menu polish is frozen (Will, 12/3).
## Music goes through MusicDirector, which plays nothing until a track with cleared rights is listed.

const SETTINGS_PATH: String = "user://settings.json"
const BEAT: float = 60.0 / 96.0
const ALBIE_FOOT := Vector2(618, 946)  # pot base on the desk, where the concept's Albie stood
const ALBIE_K: float = 0.77
# weather cycle: [clouds, rain, stars, seconds]
const WEATHER: Array = [[0.25, 0.0, 1.0, 40.0], [0.7, 0.0, 0.5, 25.0], [0.85, 1.0, 0.0, 35.0], [0.5, 0.0, 0.6, 25.0]]

var clock: float = 0.0
var font: Font
var art: Dictionary = {}
var settings: Dictionary = {"reduce_motion": false, "sound": true, "music": true, "display_mode": "pixel"}
var motion_btn: Button
var sound_btn: Button
var music_btn: Button
var help: PanelContainer
var music: MusicDirector
var backdrop: Sprite2D
var mat: ShaderMaterial
var weather_i: int = 0
var weather_t: float = 0.0
var wx := Vector3(0.25, 0.0, 1.0)  # current clouds, rain, stars


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	font = ThemeDB.fallback_font
	for v: String in ["upstairs_albie_idle_nomat_v1", "title_logo_v1", "title_study_backdrop_v1", "title_study_masks_v1"]:
		var vpath: String = "res://assets/hex/v3/%s.png" % v
		if ResourceLoader.exists(vpath):
			art[v] = load(vpath)
	if FileAccess.file_exists(SETTINGS_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if saved is Dictionary:
			for k: String in saved:
				settings[k] = saved[k]
	if art.has("title_study_backdrop_v1"):
		backdrop = Sprite2D.new()
		backdrop.texture = art["title_study_backdrop_v1"]
		backdrop.centered = false
		backdrop.z_index = -10
		if art.has("title_study_masks_v1") and ResourceLoader.exists("res://shaders/title_study.gdshader"):
			mat = ShaderMaterial.new()
			mat.shader = load("res://shaders/title_study.gdshader")
			mat.set_shader_parameter("masks", art["title_study_masks_v1"])
			backdrop.material = mat
		add_child(backdrop)
	music = MusicDirector.new()
	add_child(music)
	music.set_enabled(bool(settings.get("music", true)))
	music.play_context("title")
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.05, 0.04, 0.06, 0.78)
	pst.border_color = Color(0.78, 0.6, 0.32)
	pst.set_border_width_all(2)
	pst.set_corner_radius_all(8)
	pst.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", pst)
	panel.position = Vector2(250, 238)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(360, 0)
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var play := _button("Play B1F")
	play.pressed.connect(func() -> void: get_tree().change_scene_to_file(String(ProjectSettings.get_setting("albie/hex/play_scene", "res://scenes/hex/HexFloor.tscn"))))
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
	music_btn = _button("")
	music_btn.pressed.connect(_toggle.bind("music"))
	box.add_child(music_btn)
	var lab := _button("35-degree board test")
	lab.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/hex/PerspectiveTest.tscn"))
	box.add_child(lab)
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
	help.position = Vector2(660, 180)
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
	b.custom_minimum_size = Vector2(360, 44)
	b.add_theme_font_size_override("font_size", 20)
	return b


func _toggle(key: String) -> void:
	settings[key] = not bool(settings.get(key, false))
	var f: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))
	if key == "music":
		music.set_enabled(bool(settings["music"]))
		music.play_context("title")
	_labels()


func _labels() -> void:
	motion_btn.text = "Reduce motion: %s" % ("on" if bool(settings.get("reduce_motion", false)) else "off")
	sound_btn.text = "Sound effects: %s" % ("on" if bool(settings.get("sound", true)) else "off")
	var none: bool = music.tracks.is_empty()
	music_btn.text = "Music: %s%s" % ["on" if bool(settings.get("music", true)) else "off", "  (no cleared tracks)" if none else ""]


func _process(delta: float) -> void:
	var calm: bool = bool(settings.get("reduce_motion", false))
	if not calm:
		clock += delta
		# weather layers drift from one state to the next on their own clock
		weather_t += delta
		var cur: Array = WEATHER[weather_i]
		if weather_t > float(cur[3]):
			weather_t = 0.0
			weather_i = (weather_i + 1) % WEATHER.size()
		var want: Array = WEATHER[weather_i]
		wx = wx.lerp(Vector3(float(want[0]), float(want[1]), float(want[2])), minf(1.0, delta * 0.25))
	if backdrop != null:
		var view: Vector2 = get_viewport_rect().size
		var tex: Texture2D = backdrop.texture
		var k: float = maxf(view.x / tex.get_width(), view.y / tex.get_height())
		backdrop.scale = Vector2(k, k)
		backdrop.position = (view - Vector2(tex.get_width(), tex.get_height()) * k) / 2.0
	if mat != null:
		mat.set_shader_parameter("t", clock)
		mat.set_shader_parameter("clouds", wx.x)
		mat.set_shader_parameter("rain", wx.y)
		mat.set_shader_parameter("stars", wx.z)
		mat.set_shader_parameter("breathe_px", 0.0 if calm else 2.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		help.visible = false


func _draw() -> void:
	if backdrop == null:
		draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.08, 0.06, 0.07))
	var calm: bool = bool(settings.get("reduce_motion", false))
	# Albie on the desk: approved idle loop (4 x 512, 180 ms), root mat removed, swaying from the pot base
	if art.has("upstairs_albie_idle_nomat_v1"):
		draw_set_transform(ALBIE_FOOT + Vector2(0, 4), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, 92.0, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var strip: Texture2D = art["upstairs_albie_idle_nomat_v1"]
		var frame: int = 0 if calm else int(clock * 1000.0 / 180.0) % 4
		var sway: float = 0.0 if calm else sin(clock * PI / BEAT) * 0.035
		var cell := Vector2(512, 512) * ALBIE_K
		draw_set_transform(ALBIE_FOOT, sway, Vector2.ONE)
		draw_texture_rect_region(strip, Rect2(Vector2(-256.0, -440.0) * ALBIE_K, cell), Rect2(frame * 512, 0, 512, 512))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if art.has("title_logo_v1"):
		var logo: Texture2D = art["title_logo_v1"]
		var lw: float = 470.0
		draw_texture_rect(logo, Rect2(Vector2(205, 40), Vector2(lw, lw * logo.get_height() / logo.get_width())), false)
	else:
		_text(Vector2(440, 140), "ALBIE MUST EAT", 60, Color(0.98, 0.92, 0.78), 700.0)
	_text(Vector2(430, 225), "B1F prototype: the greed test", 22, Color(0.75, 0.92, 0.78), 500.0)


func _text(pos: Vector2, text: String, size: int, color: Color, w: float) -> void:
	draw_string_outline(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 8, Color(0, 0, 0, 0.9))
	draw_string(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)
