extends "res://scripts/rt/v5/redesign_game5ab.gd"

const TRANSFER := preload("res://art/evolved_sprout_graft_v1/graft_transfer_visual.gd")
const NEEDLE := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d_frames.tres")
const MAW := preload("res://art/wide_maw_8d_v1/wide_maw_8d_frames.tres")
const ORIGIN := Vector2(147, 172)
const DESTINATION := Vector2(292, 187)
const DURATION := 2.55
const SECTION_FRAMES := 68
const ORIGIN_ATTACK := 0.51
const TARGET_ATTACK := 0.66

var visual: TRANSFER
var active_case := -1
var cue_time := 0.0:
	set(value):
		cue_time = value
		if visual != null:
			_sync_graft()


func _ready() -> void:
	super._ready()
	visual = TRANSFER.new()
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(visual)
	_sync_graft()


func _tick() -> int:
	return roundi(cue_time * 20.0)


func _is_maw() -> bool:
	return _tick() >= SECTION_FRAMES


func _elapsed() -> float:
	return float(_tick() % SECTION_FRAMES) / 20.0


func _progress() -> float:
	return clampf((_elapsed() - 0.24) / DURATION, 0.0, 1.0)


func phase_label() -> String:
	var t := _progress()
	var phase := "ROOTED"
	if t >= 0.94:
		phase = "GRAFT COMPLETE"
	elif t >= 0.75:
		phase = "OLD GRAFT WITHERS"
	elif t >= 0.42:
		phase = "BOTH ACTIVE"
	elif t > 0.0:
		phase = "NEW GRAFT FORMS"
	return ("%s  %s" % ["WIDE MAW" if _is_maw() else "NEEDLE CACTUS", phase])


func _sync_graft() -> void:
	if s5() == null:
		return
	var floor := s5().fl()
	visual.position = P(floor["heart"]) - Vector2(240, 166) * S
	visual.scale = Vector2(S, S)
	var next_case := int(_is_maw())
	if next_case != active_case:
		active_case = next_case
		var anchor := Vector2(21, 36) if _is_maw() else Vector2(18, 29)
		visual.configure(PackedVector2Array([
			ORIGIN, Vector2(167, 190), Vector2(200, 202), Vector2(232, 203),
			Vector2(261, 199), DESTINATION,
		]), anchor, anchor)
	var t := _progress()
	visual.present(t, _pose(t - ORIGIN_ATTACK), _pose(t - TARGET_ATTACK))


func _pose(relative_time: float) -> Texture2D:
	var art := MAW if _is_maw() else NEEDLE
	var seconds := relative_time * DURATION
	if _is_maw():
		var frame := floori((seconds + 0.30) * 20.0 + 0.0001)
		if frame >= 0 and frame < 13:
			return art.get_frame_texture("bite_east", frame)
	else:
		if seconds >= -0.14 and seconds < 0.23:
			var frame := 0 if seconds < 0.0 else (1 if seconds < 0.10 else 2)
			return art.get_frame_texture("shoot_east", frame)
	return art.get_frame_texture("idle_east", 0)


func _draw() -> void:
	super._draw()
	if s5() == null or visual == null:
		return
	draw_set_transform(visual.position, 0.0, visual.scale)
	var t := _progress()
	var reach := 29.0 if _is_maw() else 62.0
	var cell_point := Vector2(40, 28) if _is_maw() else Vector2(35, 16)
	_draw_action(t - ORIGIN_ATTACK, visual.origin_pose_point(cell_point), ORIGIN + Vector2(reach, -9))
	_draw_action(t - TARGET_ATTACK, visual.target_pose_point(cell_point), DESTINATION + Vector2(reach, -8))
	draw_set_transform(Vector2.ZERO)


func _draw_action(age: float, muzzle: Vector2, goal: Vector2) -> void:
	var duration := 0.08 if _is_maw() else 0.16
	if age < 0.0 or age >= duration:
		return
	if _is_maw():
		var glow := Color(0.87, 0.84, 0.50, 1.0 - age / duration)
		for i in 3:
			var offset := Vector2(5.0 + 50.0 * age, (i - 1) * 3.0)
			draw_rect(Rect2((muzzle + offset).round(), Vector2(3, 1)), glow)
		return
	var head := muzzle.lerp(goal, age / duration).round()
	var direction := muzzle.direction_to(goal)
	var tail := (head - direction * minf(7.0, muzzle.distance_to(head))).round()
	draw_line(tail, head, Color("b8bc74"), 1.0)
