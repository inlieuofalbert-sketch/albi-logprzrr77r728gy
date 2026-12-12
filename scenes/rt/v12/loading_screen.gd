extends Control
## 77.80 loading screen: Will's ChatGPT loading art (painted bar removed) with a REAL bar: it fills from the
## threaded load of the sewer map, then hands over. Same spot and colours as the painted one (amber fill, cream rim).

const TARGET := "res://scenes/rt/v12/SewerStudio.tscn"   # 77.131 sewer-only studio; the game is SewerLive.tscn
const ART := "res://assets/ui/loading/albi_loading_screen_v2_clean.png"
const IMG := Vector2(1672, 941)
const BAR := Rect2(60, 838, 312, 26)        # where the painted bar sat, in image pixels
const LABEL_AT := Vector2(64, 792)

var art: TextureRect
var frame: Panel
var fill: ColorRect
var label: Label
var shown := 0.0
var done := false
var t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	art = TextureRect.new()
	art.texture = load(ART)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	frame = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.16, 0.18, 0.95)
	sb.border_color = Color(0.98, 0.84, 0.55)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)
	fill = ColorRect.new()
	fill.color = Color(0.98, 0.74, 0.26)
	frame.add_child(fill)
	label = Label.new()
	label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.06))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	ResourceLoader.load_threaded_request(TARGET)
	_layout()
	resized.connect(_layout)


func _layout() -> void:
	var s: float = min(size.x / IMG.x, size.y / IMG.y)
	var off: Vector2 = (size - IMG * s) / 2.0
	frame.position = off + BAR.position * s
	frame.size = BAR.size * s
	label.position = off + LABEL_AT * s
	label.add_theme_font_size_override("font_size", int(30 * s))


func _process(dt: float) -> void:
	t += dt
	if OS.get_environment("LOAD_SHOT") != "" and Engine.get_process_frames() == 12:
		get_viewport().get_texture().get_image().save_png(OS.get_environment("LOAD_SHOT"))
	var prog: Array = []
	var st := ResourceLoader.load_threaded_get_status(TARGET, prog)
	var target := float(prog[0]) if prog.size() > 0 else 0.0
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		target = 1.0
	shown = move_toward(shown, target, dt * 1.8)
	var inner := frame.size - Vector2(8, 8)
	fill.position = Vector2(4, 4)
	fill.size = Vector2(inner.x * shown, inner.y)
	label.text = "LOADING" + ".".repeat(1 + int(t * 3.0) % 3)
	if st == ResourceLoader.THREAD_LOAD_LOADED and shown >= 0.999 and not done:
		done = true
		label.text = "LOADING..."
		await get_tree().process_frame
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(TARGET))
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		label.text = "Could not load the map"
