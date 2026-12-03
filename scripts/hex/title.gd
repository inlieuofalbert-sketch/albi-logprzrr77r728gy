extends Node2D
## Title screen (decisions 86, 101, 102). The mage's study upstairs at night: the young mage is only
## partly in view, from behind, bent over a book at the left edge; the original Albie dances in his pot
## on the desk. The mage is a placeholder drawn in code until the ChatGPT art for it is approved.
## Music goes through MusicDirector, which plays nothing until a track with cleared rights is listed in
## data/music.json.

const SETTINGS_PATH: String = "user://settings.json"
const BEAT: float = 60.0 / 96.0
const HOOD := Color(0.24, 0.31, 0.17)
const HOOD_DARK := Color(0.15, 0.2, 0.11)
const TRIM := Color(0.55, 0.7, 0.3)
const HAIR := Color(0.33, 0.2, 0.12)
const SKIN := Color(0.86, 0.66, 0.52)

var clock: float = 0.0
var font: Font
var art: Dictionary = {}
var settings: Dictionary = {"reduce_motion": false, "sound": true, "music": true, "display_mode": "pixel"}
var motion_btn: Button
var sound_btn: Button
var music_btn: Button
var help: PanelContainer
var music: MusicDirector


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	font = ThemeDB.fallback_font
	for n: String in ["pot_content", "pot_hungry", "pot_smug", "pot_fed"]:
		var path: String = "res://assets/hex/%s.png" % n
		if ResourceLoader.exists(path):
			art[n] = load(path)
	# approved/accepted 12/3 art (assets/hex/v3)
	for v: String in ["upstairs_albie_idle_stable_v1", "title_logo_v1", "title_mage_back_v1"]:
		var vpath: String = "res://assets/hex/v3/%s.png" % v
		if ResourceLoader.exists(vpath):
			art[v] = load(vpath)
	if FileAccess.file_exists(SETTINGS_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if saved is Dictionary:
			for k: String in saved:
				settings[k] = saved[k]
	music = MusicDirector.new()
	add_child(music)
	music.set_enabled(bool(settings.get("music", true)))
	music.play_context("title")
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(1320, 400)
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
	b.custom_minimum_size = Vector2(440, 58)
	b.add_theme_font_size_override("font_size", 23)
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
	music_btn.text = "Music: %s%s" % ["on" if bool(settings.get("music", true)) else "off", "  (no cleared tracks yet)" if none else ""]


func _process(delta: float) -> void:
	clock += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		help.visible = false


# ---------- drawing ----------

func _draw() -> void:
	var calm: bool = bool(settings.get("reduce_motion", false))
	var flick: float = 0.0 if calm else sin(clock * 9.0) * 0.04 + sin(clock * 23.0) * 0.03
	# the room
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.17, 0.14, 0.12))
	for i: int in range(12):
		draw_rect(Rect2(i * 160, 0, 6, 780), Color(0.14, 0.11, 0.1))
	# night window behind Albie, with the leyline's glow far below
	var win := Rect2(560, 140, 560, 470)
	draw_rect(win, Color(0.07, 0.1, 0.2))
	draw_rect(Rect2(win.position + Vector2(0, win.size.y * 0.72), Vector2(win.size.x, win.size.y * 0.28)), Color(0.12, 0.25, 0.22, 0.6))
	for s: Vector2 in [Vector2(620, 190), Vector2(760, 230), Vector2(980, 180), Vector2(1060, 300), Vector2(690, 330), Vector2(900, 260)]:
		draw_circle(s, 2.0, Color(0.9, 0.95, 1.0, 0.8))
	draw_circle(Vector2(1010, 230), 34.0, Color(0.95, 0.93, 0.8))
	draw_circle(Vector2(1022, 222), 30.0, Color(0.07, 0.1, 0.2))
	draw_rect(win, Color(0.32, 0.22, 0.13), false, 14.0)
	draw_line(Vector2(840, 140), Vector2(840, 610), Color(0.32, 0.22, 0.13), 10.0)
	draw_line(Vector2(560, 375), Vector2(1120, 375), Color(0.32, 0.22, 0.13), 10.0)
	# bookshelf on the far left wall
	for row: int in range(4):
		var y: float = 120.0 + row * 150.0
		draw_rect(Rect2(0, y + 120, 420, 14), Color(0.3, 0.2, 0.12))
		for b: int in range(9):
			var hgt: float = 70.0 + float((b * 37 + row * 11) % 40)
			draw_rect(Rect2(14 + b * 44, y + 120 - hgt, 36, hgt), [Color(0.45, 0.2, 0.15), Color(0.2, 0.32, 0.2), Color(0.5, 0.42, 0.2), Color(0.25, 0.25, 0.4)][(b + row) % 4])
	# candle light
	var glow: float = 0.22 + flick
	for r: int in range(6):
		draw_circle(Vector2(620, 770), 380.0 - r * 55.0, Color(1.0, 0.75, 0.4, glow * 0.08))
	# the desk
	draw_rect(Rect2(0, 800, 1920, 280), Color(0.36, 0.23, 0.13))
	draw_rect(Rect2(0, 800, 1920, 16), Color(0.46, 0.31, 0.18))
	# candle
	draw_rect(Rect2(606, 720, 26, 86), Color(0.92, 0.88, 0.76))
	var fl := Vector2(619, 705 + flick * 30.0)
	draw_colored_polygon(PackedVector2Array([fl + Vector2(-8, 6), fl + Vector2(0, -22), fl + Vector2(8, 6), fl + Vector2(0, 12)]), Color(1.0, 0.78, 0.3))
	# the open book under the mage's hand
	_book(Vector2(560, 880), calm)
	# Albie dances on the desk, on his root mat
	_albie(Vector2(940, 885), calm)
	# the mage, only partly in view (decision 101)
	if art.has("title_mage_back_v1"):
		# 1024x1536 figure layer, figure starts at row 217; shown cut off by the left and bottom edges
		var t: Texture2D = art["title_mage_back_v1"]
		var k: float = 0.62
		var breathe: float = 0.0 if calm else sin(clock * 1.4) * 3.0
		draw_texture_rect(t, Rect2(Vector2(-150, 1080 - t.get_height() * k + 60 + breathe), t.get_size() * k), false)
	else:
		_mage(calm)
	# title and footer
	if art.has("title_logo_v1"):
		var logo: Texture2D = art["title_logo_v1"]
		var lw: float = 740.0
		draw_texture_rect(logo, Rect2(Vector2(1530 - lw / 2.0, 80), Vector2(lw, lw * logo.get_height() / logo.get_width())), false)
	else:
		_text(Vector2(1540, 200), "ALBIE MUST EAT", 84, Color(0.98, 0.92, 0.78), 900.0)
	_text(Vector2(1540, 318), "B1F prototype: the greed test", 30, Color(0.7, 0.9, 0.75), 900.0)
	_text(Vector2(1540, 1056), "Prototype art (ChatGPT, under review). No music yet.", 17, Color(0.75, 0.72, 0.66), 900.0)


func _book(at: Vector2, calm: bool) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-150, -40), at + Vector2(0, -28), at + Vector2(150, -40), at + Vector2(158, 24), at + Vector2(0, 34), at + Vector2(-158, 24)]), Color(0.3, 0.17, 0.1))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-140, -44), at + Vector2(0, -32), at + Vector2(0, 26), at + Vector2(-146, 16)]), Color(0.93, 0.88, 0.74))
	draw_colored_polygon(PackedVector2Array([at + Vector2(140, -44), at + Vector2(0, -32), at + Vector2(0, 26), at + Vector2(146, 16)]), Color(0.9, 0.85, 0.7))
	for i: int in range(5):
		draw_line(at + Vector2(-120, -26 + i * 10), at + Vector2(-20, -18 + i * 10), Color(0.4, 0.5, 0.35, 0.6), 2.0)
		draw_line(at + Vector2(20, -18 + i * 10), at + Vector2(120, -26 + i * 10), Color(0.4, 0.5, 0.35, 0.6), 2.0)
	# a page turns every few seconds
	var cycle: float = 0.0 if calm else fmod(clock, 6.0)
	if cycle > 5.0:
		var t: float = cycle - 5.0
		var tip: Vector2 = at + Vector2(140.0 * cos(t * PI), -44.0 - sin(t * PI) * 50.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -32), tip, tip + Vector2(0, 60), at + Vector2(0, 26)]), Color(0.97, 0.93, 0.8))


## Placeholder: the mage from behind, cut off by the left edge. Hood, hair, a shoulder, and one
## arm reaching to the book. Breathes slowly.
func _mage(calm: bool) -> void:
	var breathe: float = 0.0 if calm else sin(clock * 1.4) * 4.0
	var h := Vector2(170, 560 + breathe)
	# body and shoulders
	draw_colored_polygon(PackedVector2Array([Vector2(-60, 1080), Vector2(-60, 760 + breathe), h + Vector2(-120, 170), h + Vector2(150, 150), Vector2(400, 800 + breathe), Vector2(470, 1080)]), HOOD_DARK)
	# arm reaching to the book
	draw_colored_polygon(PackedVector2Array([h + Vector2(120, 170), Vector2(380, 790 + breathe), Vector2(470, 845), Vector2(440, 880), Vector2(300, 860), h + Vector2(60, 260)]), HOOD)
	draw_circle(Vector2(462, 862), 20.0, SKIN)
	# hood from behind, with a leaf trim
	var hood := PackedVector2Array()
	for i: int in range(32):
		var a: float = TAU * i / 32.0
		hood.append(h + Vector2(cos(a) * 118.0, sin(a) * 132.0))
	draw_colored_polygon(hood, HOOD)
	draw_colored_polygon(PackedVector2Array([h + Vector2(-60, 90), h + Vector2(60, 90), h + Vector2(90, 170), h + Vector2(-110, 180)]), HOOD)
	draw_colored_polygon(PackedVector2Array([h + Vector2(-40, -140), h + Vector2(-10, -205), h + Vector2(20, -128)]), HOOD)
	draw_arc(h, 112.0, deg_to_rad(200), deg_to_rad(340), 20, TRIM, 6.0)
	for i: int in range(5):
		var a2: float = deg_to_rad(210 + i * 30)
		var leaf: Vector2 = h + Vector2(cos(a2), sin(a2)) * 112.0
		draw_colored_polygon(PackedVector2Array([leaf + Vector2(-8, 0), leaf + Vector2(0, -14), leaf + Vector2(8, 0), leaf + Vector2(0, 6)]), TRIM.lightened(0.2))
	# hair peeking out of the hood towards the book
	draw_colored_polygon(PackedVector2Array([h + Vector2(95, -30), h + Vector2(125, 10), h + Vector2(112, 55), h + Vector2(90, 30)]), HAIR)
	# candle rim light on the hood edge
	draw_arc(h, 120.0, deg_to_rad(-40), deg_to_rad(40), 16, Color(1.0, 0.8, 0.5, 0.5), 4.0)


func _albie(base: Vector2, calm: bool) -> void:
	if art.has("upstairs_albie_idle_stable_v1"):
		# Will's approved idle loop (4 x 512, 180 ms a frame), still dancing to the beat
		var strip: Texture2D = art["upstairs_albie_idle_stable_v1"]
		var frame: int = 0 if calm else int(clock * 1000.0 / 180.0) % 4
		var k: float = 400.0 / 376.0
		var cell := Vector2(512, 512) * k
		var sway0: float = 0.0 if calm else sin(clock * PI / BEAT) * 0.06
		var ph: float = fmod(clock, BEAT) / BEAT
		var hop0: float = 0.0 if calm else absf(sin(ph * PI)) * 10.0
		draw_set_transform(base, sway0, Vector2.ONE)
		draw_texture_rect_region(strip, Rect2(Vector2(-cell.x / 2.0, -500.0 * k - hop0), cell), Rect2(frame * 512, 0, 512, 512))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var beat: int = int(clock / BEAT)
	var faces: Array[String] = ["pot_content", "pot_smug", "pot_hungry", "pot_smug"]
	var face: String = faces[(beat / 2) % faces.size()]
	if not art.has(face):
		return
	var tex2: Texture2D = art[face]
	var wide: float = 400.0
	var size2 := Vector2(wide, wide * tex2.get_height() / tex2.get_width())
	var phase: float = fmod(clock, BEAT) / BEAT
	var sway: float = 0.0 if calm else sin(clock * PI / BEAT) * 0.09
	var hop: float = 0.0 if calm else absf(sin(phase * PI)) * 14.0
	draw_set_transform(base, sway, Vector2.ONE)
	draw_texture_rect(tex2, Rect2(Vector2(-wide / 2.0, -size2.y - hop), size2), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _text(pos: Vector2, text: String, size: int, color: Color, w: float) -> void:
	draw_string_outline(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 10, Color(0, 0, 0, 0.9))
	draw_string(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)
