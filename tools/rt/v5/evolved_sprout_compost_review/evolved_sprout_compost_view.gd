extends "res://scripts/rt/v5/redesign_game5ab.gd"

const COMPOST := preload("res://art/evolved_sprout_compost_v1/compost_visual.gd")
const NEEDLE := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d_frames.tres")
const MAW := preload("res://art/wide_maw_8d_v1/wide_maw_8d_frames.tres")
const SECTION_FRAMES := 62
const ACTION_START := 0.45
const ACTION_DURATION := 1.90
const REFUND_AT := 2.37
const DEPOSIT := Vector2(240, 170)

var compost_visual: COMPOST
var active_case := -1
var cue_time := 0.0:
	set(value):
		cue_time = value
		if compost_visual != null:
			_update_compost()


func _ready() -> void:
	super._ready()
	compost_visual = COMPOST.new()
	compost_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(compost_visual)
	_update_compost()


func _tick() -> int:
	return roundi(cue_time * 20.0)


func _elapsed() -> float:
	return float(_tick() % SECTION_FRAMES) / 20.0


func _is_wide_maw() -> bool:
	return _tick() >= SECTION_FRAMES


func phase_label() -> String:
	var phase := "SELECTED"
	if _elapsed() >= REFUND_AT:
		phase = "REFUND RECEIVED"
	elif _elapsed() >= ACTION_START + 0.45 * ACTION_DURATION:
		phase = "NUTRIENTS RETURN"
	elif _elapsed() >= ACTION_START:
		phase = "COMPOSTING"
	return "%s  %s" % ["WIDE MAW" if _is_wide_maw() else "NEEDLE CACTUS", phase]


func _update_compost() -> void:
	if s5() == null:
		return
	compost_visual.position = P(s5().fl()["heart"]) - Vector2(240, 166) * S
	compost_visual.scale = Vector2(S, S)
	var use_maw := _is_wide_maw()
	var next_case := int(use_maw)
	if next_case != active_case:
		active_case = next_case
		var route := PackedVector2Array([
			Vector2(308, 188), Vector2(289, 196), Vector2(268, 195), Vector2(252, 183), DEPOSIT,
		]) if use_maw else PackedVector2Array([
			Vector2(164, 186), Vector2(188, 197), Vector2(210, 198), Vector2(228, 184), DEPOSIT,
		])
		var sprite := MAW.get_frame_texture("idle_west", 0) if use_maw else NEEDLE.get_frame_texture("idle_east", 0)
		var anchor := Vector2(34, 36) if use_maw else Vector2(18, 29)
		compost_visual.configure(route, sprite, anchor)
	var progress := (_elapsed() - ACTION_START) / ACTION_DURATION
	var refund_feedback := 0.0
	if _elapsed() >= REFUND_AT:
		refund_feedback = 1.0 - smoothstep(REFUND_AT, REFUND_AT + 0.50, _elapsed())
	compost_visual.present(progress, refund_feedback)
