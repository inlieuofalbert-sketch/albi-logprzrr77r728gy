extends Node2D
## Decision 103/104 test bench: the 35-degree pointy-top board (projected height/width about 0.66) in a
## 960x540 internal world, shown in either display mode, with native-resolution UI that moves into the
## spare space around the world instead of leaving it as empty borders.
##   F2  display mode: pixel-perfect (whole-number scale, default) / full-screen (fractional scale)
##   F3  filter in full-screen mode: nearest / linear
##   F4  show anchors and sprite boxes
##   F5  pause or resume the moving pack
##   Click a hex next to a root to grow or remove a root; click anything to select it.
##   Esc quits (or returns to the title when launched from it).
## The playable V2 board (HexFloor) is not changed by this scene.

const W: int = 960
const H: int = 540
const SETTINGS_PATH: String = "user://settings.json"

var vp: SubViewport
var world: Node2D
var view: TextureRect
var panel: PanelContainer
var info: RichTextLabel
var mode: String = "pixel"
var linear: bool = false
var scale_now: float = 2.0


func _ready() -> void:
	# draw in real window pixels: the project's 1920x1080 canvas stretch would hide the true scale
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if FileAccess.file_exists(SETTINGS_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if saved is Dictionary:
			mode = String(saved.get("display_mode", "pixel"))
	vp = SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	vp.snap_2d_vertices_to_pixel = true
	add_child(vp)
	world = Node2D.new()
	world.set_script(load("res://scripts/hex/perspective_world.gd"))
	vp.add_child(world)
	view = TextureRect.new()
	view.texture = vp.get_texture()
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.07, 0.88)
	st.border_color = Color(0.78, 0.6, 0.32)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", st)
	layer.add_child(panel)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.add_theme_font_size_override("normal_font_size", 17)
	info.add_theme_font_size_override("bold_font_size", 17)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(info)
	get_viewport().size_changed.connect(_fit)
	_fit()


## Window size -> world scale and position, then the UI goes wherever there is room.
func _fit() -> void:
	var win: Vector2 = get_viewport_rect().size
	var fit: float = minf(win.x / W, win.y / H)
	scale_now = maxf(1.0, floorf(fit)) if mode == "pixel" else fit
	view.size = Vector2(W, H) * scale_now
	view.position = ((win - view.size) / 2.0).floor()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if (mode == "full" and linear) else CanvasItem.TEXTURE_FILTER_NEAREST
	var side: float = view.position.x
	var below: float = win.y - (view.position.y + view.size.y)
	# adaptive UI (decision 104): use a side border if there is one, then a bottom band, else overlay
	var where: String
	if side >= 300.0:
		where = "side border"
		panel.position = Vector2(view.position.x + view.size.x + 12.0, 12.0)
		panel.custom_minimum_size = Vector2(side - 24.0, 0)
	elif below >= 140.0:
		where = "bottom band"
		panel.position = Vector2(12.0, view.position.y + view.size.y + 8.0)
		panel.custom_minimum_size = Vector2(win.x - 24.0, 0)
	else:
		where = "overlay (no spare space)"
		panel.position = Vector2(win.x - 432.0, 12.0)
		panel.custom_minimum_size = Vector2(420.0, 0)
	panel.size = Vector2.ZERO
	panel.set_meta("where", where)
	info.custom_minimum_size = Vector2(panel.custom_minimum_size.x - 24.0, 0)
	_update_info()
	queue_redraw()


func _draw() -> void:
	# the spare space around the world stays dark, not engine grey
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.03, 0.04, 0.045))


func _update_info() -> void:
	var win: Vector2 = get_viewport_rect().size
	var m: Vector2 = world.mouse
	var h: Vector2i = world.hover
	info.text = ("[b]35-degree test (decisions 103/104)[/b]\nWindow %dx%d   |   %s x%s%s\nWorld %dx%d shown at %dx%d, borders %d / %d px\nUI: %s\n\nMouse in world: %d, %d   hex: %s\nSelected: %s\nTop face height/width: %.3f   (target 0.66)\n\n" % [
		int(win.x), int(win.y), "PIXEL-PERFECT" if mode == "pixel" else "FULL-SCREEN", _fmt(scale_now),
		"" if mode == "pixel" else ("  linear" if linear else "  nearest"),
		W, H, int(view.size.x), int(view.size.y), int(view.position.x), int(view.position.y),
		panel.get_meta("where", ""), int(m.x), int(m.y), "-" if h == world.NONE else str(h),
		world.selected_name(), world.face_ratio()]
		+ "F2 mode   F3 filter   F4 anchors   F5 pause   F6 tile art   F7 grid\nClick next to a root to grow it; click a root to remove it.\nClick Albie to cycle his faces; click the pipe to turn the valve.")


func _fmt(k: float) -> String:
	return str(int(k)) if is_equal_approx(k, roundf(k)) else "%.2f" % k


func _to_world(p: Vector2) -> Vector2:
	return ((p - view.position) / scale_now).floor()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		world.set_mouse(_to_world(event.position))
		_update_info()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		world.set_mouse(_to_world(event.position))
		world.click()
		_update_info()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F2:
				mode = "full" if mode == "pixel" else "pixel"
				_save_mode()
				_fit()
			KEY_F3:
				linear = not linear
				_fit()
			KEY_F4:
				world.debug = not world.debug
			KEY_F5:
				world.paused = not world.paused
			KEY_F6:
				world.use_tiles = not world.use_tiles
			KEY_F7:
				world.grid = not world.grid
			KEY_ESCAPE:
				if ResourceLoader.exists("res://scenes/hex/Title.tscn") and get_tree().current_scene == self:
					get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
					get_tree().change_scene_to_file("res://scenes/hex/Title.tscn")
				else:
					get_tree().quit()


func _save_mode() -> void:
	var settings: Dictionary = {}
	if FileAccess.file_exists(SETTINGS_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if saved is Dictionary:
			settings = saved
	settings["display_mode"] = mode
	var f: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))
