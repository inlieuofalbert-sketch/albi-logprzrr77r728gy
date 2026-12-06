extends Node2D

const GOLD := Color("d6ba64")
const SOIL := Color("64513a")
const PULSE_SPACING := 0.065

var _route := Curve2D.new()
var _sprite: Texture2D
var _anchor := Vector2.ZERO
var _root := Vector2.ZERO
var _deposit := Vector2.ZERO
var _progress := 0.0
var _refund_flash := 0.0


func configure(route: PackedVector2Array, sprite: Texture2D, anchor: Vector2) -> void:
	_route.clear_points()
	for point in route:
		_route.add_point(point)
	_sprite = sprite
	_anchor = anchor
	_root = route[0] if not route.is_empty() else Vector2.ZERO
	_deposit = route[-1] if not route.is_empty() else Vector2.ZERO
	present(0.0)


func present(progress: float, refund_flash: float = 0.0) -> void:
	_progress = clampf(progress, 0.0, 1.0)
	_refund_flash = clampf(refund_flash, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if _route.point_count == 0:
		return
	var collapse := smoothstep(0.0, 0.46, _progress)
	var gathered := (1.0 - smoothstep(0.69, 0.90, _progress)) * smoothstep(0.24, 0.49, _progress)
	_draw_mulch(gathered)
	_draw_sprite(collapse)
	_draw_leaves()
	_draw_deposit()


func _draw_sprite(collapse: float) -> void:
	if _sprite == null or collapse >= 1.0:
		return
	var squash := Vector2(1.0 + sin(collapse * PI) * 0.14, 1.0 - collapse * 0.84)
	var fade := 1.0 - smoothstep(0.56, 1.0, collapse)
	var tone := Color.WHITE.lerp(Color("817c41"), collapse * 0.87)
	tone.a = fade
	draw_texture_rect(_sprite, Rect2((_root - _anchor * squash).round(), (_sprite.get_size() * squash).round()), false, tone)


func _draw_leaves() -> void:
	for i in 8:
		var age := (_progress - 0.10 - (i % 3) * 0.025) / 0.37
		if age <= 0.0 or age >= 1.0:
			continue
		var angle := float(i) * TAU / 8.0
		var reach := sin(age * PI) * (5.0 + 2.0 * (i % 4))
		var offset := Vector2.from_angle(angle) * reach * Vector2(1.0, 0.45)
		offset.y -= (1.0 - age) * (9.0 + 2.0 * (i % 3))
		var tint := Color("9aa05a").lerp(SOIL, age)
		tint.a = sin(age * PI)
		draw_rect(Rect2((_root + offset).round(), Vector2(2, 1)), tint)


func _draw_mulch(amount: float) -> void:
	if amount <= 0.0:
		return
	for i in 15:
		var offset := Vector2((i * 7) % 17 - 8, (i * 3) % 5 - 2)
		var shade := SOIL.lerp(GOLD, float(i % 3) * 0.18)
		shade.a = amount
		draw_rect(Rect2((_root + offset).round(), Vector2(2, 1)), shade)


func _draw_deposit() -> void:
	if _route.point_count > 1:
		var length := _route.get_baked_length()
		for i in 4:
			var pulse := (_progress - 0.45 - float(i) * PULSE_SPACING) / 0.34
			if pulse <= 0.0 or pulse >= 1.0:
				continue
			var position_on_route := _route.sample_baked(smoothstep(0.0, 1.0, pulse) * length).round()
			var alpha := sin(pulse * PI)
			draw_rect(Rect2(position_on_route - Vector2.ONE, Vector2(4, 3)), Color(0.52, 0.41, 0.21, alpha * 0.47))
			draw_rect(Rect2(position_on_route, Vector2(2, 1)), Color(GOLD, alpha))
	if _refund_flash <= 0.0:
		return
	var radius := 5.0 + 8.0 * (1.0 - _refund_flash)
	for i in 6:
		var offset := Vector2.from_angle(i * TAU / 6.0) * Vector2(radius, radius * 0.55)
		draw_rect(Rect2((_deposit + offset).round(), Vector2.ONE), Color(GOLD, _refund_flash))
