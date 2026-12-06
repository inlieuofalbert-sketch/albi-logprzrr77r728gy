extends "res://scripts/rt/v5/redesign_game5ab.gd"

const REACTIONS := preload("res://art/wide_maw_reactions_8d_v1/wide_maw_reactions_8d.tres")
const META := preload("res://art/wide_maw_reactions_8d_v1/wide_maw_reactions_8d.json")
const RAT_WALK := preload("res://tools/rt/v5/wide_maw_reactions_8d_review/rat_8d_walk.png")
const RAT_ATTACK := preload("res://tools/rt/v5/wide_maw_reactions_8d_review/rat_8d_attack.png")
const PLANT := Vector2(172, 175)
const SLICE := 1.60
const HURT_AT := 0.20
const DEFEAT_AT := 0.72
const RAT_FACING := [2, 1, 0, 7, 6, 5, 4, 3]
const RADIAL := [
	Vector2(1, 0), Vector2(0.8, -0.6), Vector2(0, -1), Vector2(-0.8, -0.6),
	Vector2(-1, 0), Vector2(-0.8, 0.6), Vector2(0, 1), Vector2(0.8, 0.6),
]

var cue_time := 0.0


func _index() -> int:
	return clampi(floori(cue_time / SLICE + 0.0001), 0, 7)


func phase_label() -> String:
	var facing := _index()
	var age := cue_time - facing * SLICE
	var direction := String(META.data["directions"][facing]).replace("_", "-").to_upper()
	var phase := "APPROACH"
	if age >= DEFEAT_AT:
		phase = "DEFEAT"
	elif age >= HURT_AT + 0.45:
		phase = "RECOVERED"
	elif age >= HURT_AT:
		phase = "HURT"
	return "%s  %s" % [direction, phase]


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var index := _index()
	var age := cue_time - index * SLICE
	var facing: String = META.data["directions"][index]
	var anchor: Array = META.data["root_anchors"][index]
	var sprite := REACTIONS.get_frame_texture("hurt_" + facing, 8)
	if age >= DEFEAT_AT:
		var frame := clampi(floori((age - DEFEAT_AT) * 20.0 + 0.0001), 0, 14)
		sprite = REACTIONS.get_frame_texture("defeat_" + facing, frame)
	elif age >= HURT_AT and age < HURT_AT + 0.45:
		var frame := clampi(floori((age - HURT_AT) * 20.0 + 0.0001), 0, 8)
		sprite = REACTIONS.get_frame_texture("hurt_" + facing, frame)
	var dir: Vector2 = RADIAL[index]
	if dir.y < 0.0:
		_draw_rat(index, age, dir)
	draw_texture(sprite, PLANT - Vector2(anchor[0], anchor[1]))
	if dir.y >= 0.0:
		_draw_rat(index, age, dir)
	draw_set_transform(Vector2.ZERO)


func _draw_rat(index: int, age: float, dir: Vector2) -> void:
	var texture := RAT_WALK
	var frame := posmod(floori(age * 15.0), 8)
	var lunge := 0.0
	for hit: float in [HURT_AT, DEFEAT_AT]:
		var elapsed := age - hit
		if elapsed >= -0.16 and elapsed < 0.22:
			texture = RAT_ATTACK
			frame = clampi(floori((elapsed + 0.16) * 23.0), 0, 8)
			lunge = smoothstep(-0.16, 0.0, elapsed) * (1.0 - smoothstep(0.0, 0.22, elapsed))
	var distance := 25.0 + 12.0 * (1.0 - smoothstep(0.0, HURT_AT, age)) - 6.0 * lunge
	distance += 17.0 * smoothstep(0.99, 1.52, age)
	var foot := (PLANT + dir * distance + Vector2(0, -2)).round()
	var cell := Vector2(64, 64)
	var row: int = RAT_FACING[index]
	draw_texture_rect_region(texture, Rect2(foot - Vector2(32, 39), cell), Rect2(Vector2(frame, row) * cell, cell))
