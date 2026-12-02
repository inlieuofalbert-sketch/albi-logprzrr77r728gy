extends CanvasLayer
## Autoload "PixelGrid": gives the 3D world the 32-bit pixel-art look by showing it
## on a ~640x360 grid (Style A-32). Block size = round(window height / 360), min 1.
## UI layers (9+) draw above it and stay sharp. OFF by default (2026-11-30): the
## plates and sprites already carry ChatGPT's pixel detail, and re-gridding them
## made them blockier than the concept. Ctrl+G toggles it for comparison.
## Ctrl+J saves a screenshot to res://screenshots/ (dev builds), for reviewing the look.

const SHADER: Shader = preload("res://shaders/pixel_grid.gdshader")
const TARGET_HEIGHT: float = 360.0

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # Ctrl+J works on pause screens too (offers, regrow)
	layer = 0
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	_rect.visible = false
	get_viewport().size_changed.connect(_update_block)
	_update_block()


func _update_block() -> void:
	var h: float = float(get_viewport().get_visible_rect().size.y)
	_mat.set_shader_parameter("block", maxf(1.0, roundf(h / TARGET_HEIGHT)))


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return   # Ctrl+G grid / Ctrl+J screenshot are dev tools
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_G and key.ctrl_pressed:
		_rect.visible = not _rect.visible
		get_viewport().set_input_as_handled()
	elif key != null and key.pressed and not key.echo and key.keycode == KEY_J and key.ctrl_pressed:
		save_screenshot()
		get_viewport().set_input_as_handled()


func save_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var dir: String = ProjectSettings.globalize_path("res://screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir.path_join("shot_%d.png" % Time.get_ticks_msec())
	img.save_png(path)
	img.save_png(dir.path_join("latest.png"))   # always the newest shot (handy for test tools)
	print("Screenshot saved: ", path)
