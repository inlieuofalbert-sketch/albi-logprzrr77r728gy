extends "res://scripts/rt/v5/redesign_game5ab.gd"

const CACTUS := preload("res://art/sprout_idle_loops_v1/needle_cactus_idle.tres")
const CACTUS_META := preload("res://art/sprout_idle_loops_v1/needle_cactus_idle.json")
const MAW := preload("res://art/sprout_idle_loops_v1/wide_maw_idle.tres")
const MAW_META := preload("res://art/sprout_idle_loops_v1/wide_maw_idle.json")
const SEGMENT_FRAMES := 46
const TOTAL_FRAMES := SEGMENT_FRAMES * 8

var cue_time := 0.0


func _idle_tick() -> int:
	return clampi(roundi(cue_time * 20.0), 0, TOTAL_FRAMES - 1)


func _facing() -> int:
	return floori(float(_idle_tick()) / SEGMENT_FRAMES)


func phase_label() -> String:
	return String(MAW_META.data["directions"][_facing()]).replace("_", "-").to_upper()


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var index := _facing()
	var seconds := float(_idle_tick() % SEGMENT_FRAMES) / 20.0
	_draw_idle(CACTUS, CACTUS_META.data, index, seconds, Vector2(172, 181))
	_draw_idle(MAW, MAW_META.data, index, seconds, Vector2(306, 181))
	draw_set_transform(Vector2.ZERO)


func _draw_idle(frames: SpriteFrames, meta: Dictionary, index: int, seconds: float, point: Vector2) -> void:
	var animation := "idle_" + String(meta["directions"][index])
	var durations: Array = meta["frame_ticks"]
	var total_ticks := 0
	for duration in durations:
		total_ticks += int(duration)
	var tick := posmod(floori(seconds * float(meta["ticks_per_second"])), total_ticks)
	var frame := 0
	while tick >= int(durations[frame]):
		tick -= int(durations[frame])
		frame += 1
	var anchor: Array = meta["root_anchors"][index]
	draw_texture(frames.get_frame_texture(animation, frame), point - Vector2(anchor[0], anchor[1]))
