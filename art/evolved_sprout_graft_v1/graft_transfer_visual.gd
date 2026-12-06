extends Node2D

const START_GROW := 0.34
const FINISH_GROW := 0.78
const START_WITHER := 0.48
const FINISH_WITHER := 0.93

var _path := Curve2D.new()
var _origin := Vector2.ZERO
var _target := Vector2.ZERO
var _origin_anchor := Vector2.ZERO
var _target_anchor := Vector2.ZERO
var _origin_texture: Texture2D
var _target_texture: Texture2D
var _progress := 0.0


func configure(route: PackedVector2Array, origin_anchor: Vector2, target_anchor: Vector2) -> void:
	_path.clear_points()
	for point in route:
		_path.add_point(point)
	if route.size() < 2:
		_origin_texture = null
		_target_texture = null
		queue_redraw()
		return
	_origin = route[0]
	_target = route[-1]
	_origin_anchor = origin_anchor
	_target_anchor = target_anchor
	_progress = 0.0
	queue_redraw()


func present(progress: float, origin_pose: Texture2D, target_pose: Texture2D) -> void:
	_progress = clampf(progress, 0.0, 1.0)
	_origin_texture = origin_pose
	_target_texture = target_pose
	queue_redraw()


func origin_pose_point(cell_point: Vector2) -> Vector2:
	return _origin + (cell_point - _origin_anchor) * _origin_scale()


func target_pose_point(cell_point: Vector2) -> Vector2:
	return _target + (cell_point - _target_anchor) * _target_scale()


func _origin_scale() -> Vector2:
	var t := smoothstep(START_WITHER, FINISH_WITHER, _progress)
	return Vector2(1.0 - 0.24 * t, 1.0 - 0.72 * t)


func _target_scale() -> Vector2:
	var t := smoothstep(START_GROW, FINISH_GROW, _progress)
	return Vector2(0.67 + t * 0.33, 0.35 + t * 0.65)


func _draw() -> void:
	if _path.point_count < 2:
		return
	_draw_pulse()
	var wither := smoothstep(START_WITHER, FINISH_WITHER, _progress)
	var grow := smoothstep(START_GROW, START_GROW + 0.13, _progress)
	var dry := Color.WHITE.lerp(Color("a69159"), wither)
	dry.a = 1.0 - smoothstep(0.58, FINISH_WITHER, _progress)
	_draw_pose(_origin_texture, _origin, _origin_anchor, _origin_scale(), dry)
	_draw_pose(_target_texture, _target, _target_anchor, _target_scale(), Color(1.0, 1.0, 1.0, grow))
	_draw_dirt(_target, (_progress - START_GROW) * 3.0, false)
	_draw_dirt(_origin, (_progress - 0.62) * 4.3, true)


func _draw_pose(texture: Texture2D, root: Vector2, anchor: Vector2, stretch: Vector2, tint: Color) -> void:
	if texture == null or tint.a <= 0.0:
		return
	var point := (root - anchor * stretch).round()
	draw_texture_rect(texture, Rect2(point, (texture.get_size() * stretch).round()), false, tint)


func _draw_pulse() -> void:
	if _progress <= 0.04 or _progress >= 0.63:
		return
	var length := _path.get_baked_length()
	var travel := smoothstep(0.04, 0.36, _progress)
	var strength := 1.0 - smoothstep(0.40, 0.63, _progress)
	var distance := travel * length
	for i in 7:
		var offset := distance - i * 3.4
		if offset <= 0.0:
			continue
		var point := _path.sample_baked(offset).round()
		var alpha := strength * (1.0 - float(i) / 8.0)
		draw_rect(Rect2(point + Vector2(-2, 0), Vector2(5, 2)), Color(0.12, 0.18, 0.14, alpha))
		draw_rect(Rect2(point, Vector2(2, 1)), Color(0.70, 0.69, 0.35, alpha))


func _draw_dirt(root: Vector2, age: float, inward: bool) -> void:
	if age < 0.0 or age >= 1.0:
		return
	var spread := 1.0 - age if inward else age
	for i in 5:
		var direction := Vector2.from_angle(float(i) * TAU / 5.0)
		var offset := direction * Vector2(3.0 + 8.0 * spread, 2.0 + 4.0 * spread)
		draw_rect(Rect2((root + offset).round(), Vector2(2, 1)), Color(0.63, 0.55, 0.33, (1.0 - age) * 0.72))
