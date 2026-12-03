extends Node2D
## The 960x540 internal world for render_test.gd.

const SPRITES: Array = [["clone_content", 55], ["unit_rat_s", 20], ["unit_rat_m", 30], ["unit_blank", 26], ["unit_brute", 40]]
const ROWS: Array[String] = ["A runtime nearest", "B offline pre-scaled", "C linear (current)"]
var pan := Vector2.ZERO
var src: Dictionary = {}
var pre: Dictionary = {}
var font: Font
var linear_layer: Node2D


func _ready() -> void:
	font = ThemeDB.fallback_font
	for s: Array in SPRITES + [["block_floor_a", 0]]:
		var n: String = s[0]
		if ResourceLoader.exists("res://assets/hex/%s.png" % n):
			src[n] = load("res://assets/hex/%s.png" % n)
		if ResourceLoader.exists("res://assets/render_test/%s_pre.png" % n):
			pre[n] = load("res://assets/render_test/%s_pre.png" % n)
	linear_layer = Node2D.new()
	linear_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	linear_layer.draw.connect(_draw_row.bind(2, true))
	add_child(linear_layer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW and linear_layer != null:
		linear_layer.queue_redraw()


func _hex(c: Vector2, w: float, squash: float, col: Color) -> void:
	# pointy-top hex; squash = projected height / width
	var hw: float = w / 2.0
	var tip: float = w * squash / 2.0 * 1.1547
	var side: float = tip / 2.0
	var pts := PackedVector2Array([c + Vector2(0, -tip), c + Vector2(hw, -side), c + Vector2(hw, side),
			c + Vector2(0, tip), c + Vector2(-hw, side), c + Vector2(-hw, -side)])
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0, 0.8), 1.0)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.09, 0.12, 0.12))
	draw_set_transform(pan, 0.0, Vector2.ONE)
	_draw_row(0, false)
	_draw_row(1, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# projection comparison
	draw_string(font, Vector2(640, 40), "hex squash", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.9, 0.8))
	for k: int in range(2):
		var sq: float = [0.66, 0.81][k]
		for i: int in range(3):
			_hex(Vector2(680 + i * 74.0 + (37.0 if k == 1 else 0.0), 80 + k * 60), 74.0, sq, Color(0.3, 0.45, 0.35))
		draw_string(font, Vector2(640, 64 + k * 60), "35 deg 0.66" if k == 0 else "current 0.81", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.9, 1.0))


func _draw_row(r: int, on_layer: bool) -> void:
	var ci: CanvasItem = linear_layer if on_layer else self
	ci.draw_set_transform(pan, 0.0, Vector2.ONE)
	var y: float = 110.0 + r * 120.0
	ci.draw_string(font, Vector2(8, y - 50), ROWS[r], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.9, 0.8))
	var x: float = 150.0
	for i: int in range(6):
		var c := Vector2(150.0 + i * 74.0, y + 6)
		var hw: float = 37.0
		var tip: float = 74.0 * 0.66 / 2.0 * 1.1547
		var pts := PackedVector2Array([c + Vector2(0, -tip), c + Vector2(hw, -tip / 2.0), c + Vector2(hw, tip / 2.0),
				c + Vector2(0, tip), c + Vector2(-hw, tip / 2.0), c + Vector2(-hw, -tip / 2.0)])
		ci.draw_colored_polygon(pts, Color(0.24, 0.28, 0.27) if i % 2 == 0 else Color(0.2, 0.24, 0.23))
	for s: Array in SPRITES:
		var n: String = s[0]
		var tall: float = float(s[1])
		var tex: Texture2D = pre.get(n) if r == 1 else src.get(n)
		if tex != null:
			var size := Vector2(tex.get_width(), tex.get_height())
			if r != 1:
				size = Vector2(size.x * tall / size.y, tall)
			ci.draw_texture_rect(tex, Rect2((Vector2(x, y + 6) - Vector2(size.x / 2.0, size.y)).round(), size), false)
		x += 74.0
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
