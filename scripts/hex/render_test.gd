extends Node2D
## Decision 78/79 rendering comparison. Draws a 960x540 internal world into a SubViewport with
## nearest filtering, then shows it at the largest whole-number scale that fits the window, with
## native-resolution UI text on top. Three rows of the same sprites at the decision-79 target heights:
##   A  256-class source art shrunk by the engine with nearest filtering at runtime
##   B  art shrunk offline (Lanczos + hard alpha) to the exact target size, drawn 1:1
##   C  the current approach: source art shrunk with linear filtering (what HexFloor does today)
## Plus a 35-degree pointy-top hex row (height/width 0.66) next to the current squash (0.81).
## Arrow keys pan by whole internal pixels; Q/E pan by half a pixel to show shimmer. Esc quits.

const W: int = 960
const H: int = 540
const ROWS: Array[String] = ["A runtime nearest", "B offline pre-scaled", "C linear (current)"]
const SPRITES: Array = [["clone_content", 55], ["unit_rat_s", 20], ["unit_rat_m", 30], ["unit_blank", 26], ["unit_brute", 40]]

var vp: SubViewport
var world: Node2D
var view: TextureRect
var label: Label
var pan := Vector2.ZERO


func _ready() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	vp.snap_2d_vertices_to_pixel = true
	add_child(vp)
	world = Node2D.new()
	world.set_script(load("res://scripts/hex/render_test_world.gd"))
	vp.add_child(world)
	view = TextureRect.new()
	view.texture = vp.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(view)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	add_child(label)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var win: Vector2 = get_viewport_rect().size
	var k: int = maxi(1, int(minf(win.x / W, win.y / H)))
	view.size = Vector2(W, H) * k
	view.position = ((win - view.size) / 2.0).floor()
	label.position = Vector2(12, 8)
	label.text = "Window %dx%d  |  internal 960x540 at %dx (integer)  |  borders %dx%d px  |  UI text is native resolution" % [
		int(win.x), int(win.y), k, int(view.position.x), int(view.position.y)]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: world.pan.x -= 1
			KEY_RIGHT: world.pan.x += 1
			KEY_UP: world.pan.y -= 1
			KEY_DOWN: world.pan.y += 1
			KEY_Q: world.pan.x -= 0.5
			KEY_E: world.pan.x += 0.5
			KEY_ESCAPE: get_tree().quit()
		world.queue_redraw()
