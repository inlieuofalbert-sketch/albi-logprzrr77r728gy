class_name BotanicalPanel
extends Control
## One HUD "island" from the approved botanical UI v1 (catalog 77.21): deep-teal ink fill, offset shadow,
## leaf-green edge, aged-gold top rule and two static leaf-green corner accents. Drawn on the native grid.
## Plain Control (absolute layout): children are placed at panel-relative native pixels. Nothing animates.

const INK := Color("112b30")
const SHADOW := Color("0b1e24")
const EDGE := Color("65764e")
const GOLD := Color("b2a06c")
const ACCENT := Color("7f985b")
const DANGER := Color("b2a06c")

var leaf_icon: bool = false
var leaf_color: Color = Color("a8c76b")
var warn_icon: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP  # a click on any island never reaches the world


func set_icon(leaf: bool, warn: bool = false, c: Color = Color("a8c76b")) -> void:
	leaf_icon = leaf
	warn_icon = warn
	leaf_color = c
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(Vector2(1, 2), size), SHADOW)
	draw_rect(r, INK)
	draw_rect(Rect2(0.5, 0.5, size.x - 1, size.y - 1), EDGE, false, 1)
	draw_line(Vector2(3, 1.5), Vector2(size.x - 4, 1.5), GOLD, 1)
	for p: Vector2 in [Vector2(1, 1), Vector2(size.x - 5, 1)]:
		draw_rect(Rect2(p, Vector2(4, 2)), ACCENT)
	if leaf_icon:
		leaf(self, Vector2(7, 7), leaf_color)
	if warn_icon:
		draw_colored_polygon(PackedVector2Array([Vector2(12, 7), Vector2(17, 17), Vector2(7, 17)]), DANGER)
		draw_rect(Rect2(11, 10, 1, 4), INK)
		draw_rect(Rect2(11, 15, 1, 1), INK)


static func leaf(ci: CanvasItem, p: Vector2, c: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 4), p + Vector2(3, 0), p + Vector2(8, 0), p + Vector2(7, 4), p + Vector2(3, 6)]), c)
	ci.draw_line(p + Vector2(0, 7), p + Vector2(6, 2), Color("536d43"), 1)
