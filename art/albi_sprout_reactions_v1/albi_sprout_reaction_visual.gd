extends RefCounted

const GRIN := preload("res://art/albi_sprout_reactions_v1/albi_proud_grin.png")
const BODY_SIZE := Vector2(80, 56)
const ANCHOR := Vector2(61, 38)
const GRIN_TIMES := [0.26, 0.36, 0.45, 0.56, 0.68, 0.84, 1.02, 1.17, 1.29, 1.41, 1.50, 1.58, 1.96]


static func draw_graft(view: CanvasItem, base: Texture2D, root: Vector2, scale_by: float, progress: float, time: float) -> void:
	var watch_origin := smoothstep(0.0, 0.19, progress)
	var watch_target := smoothstep(0.20, 0.53, progress)
	var attention := lerpf(-watch_origin, 1.0, watch_target) * (1.0 - smoothstep(0.74, 0.92, progress))
	var nod := _bump((progress - 0.77) / 0.21)
	_draw(view, base, root, scale_by, attention, 0.075 * nod, time, -1)


static func draw_compost(view: CanvasItem, base: Texture2D, root: Vector2, scale_by: float, side: float, progress: float, receipt_age: float, time: float) -> void:
	var attention := side * smoothstep(0.0, 0.26, progress) * (1.0 - smoothstep(0.73, 0.97, progress))
	var inhale := _bump((progress - 0.63) / 0.37) * -0.045
	var grin := -1
	if receipt_age >= 0.0:
		grin = _grin_frame(receipt_age * 2.8)
	_draw(view, base, root, scale_by, attention, inhale, time, grin)


static func draw_evolution(view: CanvasItem, base: Texture2D, root: Vector2, scale_by: float, side: float, growth: float, hit_age: float, time: float) -> void:
	var attention := side * smoothstep(-0.14, 0.37, growth)
	var brace := _bump((growth - 0.13) / 0.60) * 0.06
	var perk := _bump((growth - 0.67) / 0.36) * 0.085
	var grin := -1
	if hit_age >= 0.0:
		attention *= 1.0 - smoothstep(0.0, 0.19, hit_age)
		grin = _grin_frame(hit_age * 2.7)
	var hit_nod := _bump(hit_age / 0.32) * 0.075
	_draw(view, base, root, scale_by, attention, brace - perk + hit_nod, time, grin)


static func _bump(t: float) -> float:
	return sin(PI * clampf(t, 0.0, 1.0))


static func _grin_frame(time: float) -> int:
	for index in GRIN_TIMES.size():
		if time < GRIN_TIMES[index]:
			return index
	return -1


static func _draw(view: CanvasItem, base: Texture2D, root: Vector2, scale_by: float, lean: float, nod: float, time: float, grin: int) -> void:
	var breath := 0.018 * sin(time * TAU / 1.66)
	var transform := Transform2D(
		Vector2(scale_by, 0.0),
		Vector2(-lean * scale_by * 0.15, (1.0 - nod + breath) * scale_by),
		root
	)
	view.draw_set_transform_matrix(transform)
	var rect := Rect2(-ANCHOR, BODY_SIZE)
	if grin >= 0:
		var cell := Vector2(grin % 8, floori(float(grin) / 8.0))
		view.draw_texture_rect_region(GRIN, rect, Rect2(cell * BODY_SIZE, BODY_SIZE))
	else:
		view.draw_texture_rect(base, rect, false)
	view.draw_set_transform(Vector2.ZERO)
