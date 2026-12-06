extends "res://scripts/rt/v5/redesign_game5ab.gd"

const EVOLUTION := preload("res://art/wide_maw_evolve_8d_v1/wide_maw_evolve_8d.tres")
const META := preload("res://art/wide_maw_evolve_8d_v1/wide_maw_evolve_8d.json")
const IDLES := preload("res://art/wide_maw_8d_v1/wide_maw_8d_frames.tres")
const IDLE_META := preload("res://art/wide_maw_8d_v1/wide_maw_8d.json")
const ROOT := Vector2(174, 176)
const GROUP_FRAMES := 40
const HOLD_FRAMES := 3
const EVOLVE_FRAMES := 32

var cue_time := 0.0


func _tick() -> int:
	return clampi(roundi(cue_time * 20.0), 0, 8 * GROUP_FRAMES - 1)


func _facing() -> int:
	return floori(float(_tick()) / GROUP_FRAMES)


func phase_label() -> String:
	var direction := String(META.data["directions"][_facing()]).replace("_", "-").to_upper()
	var age := _tick() % GROUP_FRAMES
	var state := "EVOLVING"
	if age <= HOLD_FRAMES:
		state = "SPROUT"
	elif age >= HOLD_FRAMES + EVOLVE_FRAMES:
		state = "WIDE MAW"
	return "%s  %s" % [direction, state]


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var index := _facing()
	var direction: String = META.data["directions"][index]
	var age := _tick() % GROUP_FRAMES - HOLD_FRAMES
	var root: Array
	var frame: Texture2D
	if age < EVOLVE_FRAMES:
		root = META.data["root_anchors"][index]
		frame = EVOLUTION.get_frame_texture("evolve_wide_maw_" + direction, maxi(0, age))
	else:
		root = IDLE_META.data["root_anchors"][index]
		frame = IDLES.get_frame_texture("idle_" + direction, 0)
	draw_texture(frame, ROOT - Vector2(root[0], root[1]))
	draw_set_transform(Vector2.ZERO)
