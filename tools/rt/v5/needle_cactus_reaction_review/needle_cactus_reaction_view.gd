extends "res://scripts/rt/v5/redesign_game5ab.gd"

const REACTIONS := preload("res://art/needle_cactus_reactions_v1/needle_cactus_reactions.tres")
const SHOOTER := Vector2(171, 195)
const ROOT_ANCHOR := Vector2(20, 30)
const HURT_AT := 0.95
const FATAL_AT := 2.45
const FPS := 20.0
const HIT_PARTICLES := [Vector2(-31, -25), Vector2(16, -36), Vector2(32, -17), Vector2(20, 8)]

var cue_time := 0.0


func phase_label() -> String:
	if cue_time < HURT_AT:
		return "RAT APPROACHES"
	if cue_time < HURT_AT + 0.40:
		return "HURT"
	if cue_time < FATAL_AT:
		return "RECOVERED"
	if cue_time < FATAL_AT + 0.60:
		return "DEFEAT"
	return "WITHERED"


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var idle := REACTIONS.get_frame_texture("hurt_east", 7)
	var sprite := idle
	var hurt_age := cue_time - HURT_AT
	var defeat_age := cue_time - FATAL_AT
	if defeat_age >= 0.0:
		sprite = REACTIONS.get_frame_texture("defeat_east", mini(11, floori(defeat_age * FPS + 0.0001)))
	elif hurt_age >= 0.0 and hurt_age < 0.40:
		sprite = REACTIONS.get_frame_texture("hurt_east", floori(hurt_age * FPS))
	draw_texture(sprite, SHOOTER - ROOT_ANCHOR)
	_draw_rat(origin)
	_draw_particles(hurt_age, false)
	_draw_particles(defeat_age, true)
	draw_set_transform(Vector2.ZERO)


func _draw_rat(origin: Vector2) -> void:
	var approach := smoothstep(0.04, 0.73, cue_time)
	var retreat := smoothstep(HURT_AT, HURT_AT + 0.29, cue_time)
	var stalk := smoothstep(1.90, 2.20, cue_time)
	var depart := smoothstep(2.85, 3.95, cue_time)
	var x := lerpf(249.0, 197.0, approach) + 11.0 * (retreat - stalk) + depart * 40.0
	for moment: float in [HURT_AT, FATAL_AT]:
		var age := cue_time - moment
		var bite := smoothstep(-0.15, 0.00, age) * (1.0 - smoothstep(0.0, 0.16, age))
		x -= bite * 7.0
	var moving := cue_time < 0.75 or cue_time >= 2.85 or (cue_time > 1.90 and cue_time < 2.20)
	var frame := posmod(floori(cue_time * 16.0), 24) if moving else 0
	var walk: Dictionary = WALK["rat"]
	var texture := FeedV2View.tex(walk["atlas"])
	var anchor: Vector2 = walk["anchor"]
	var point := Vector2(x, 195.0 + depart * 15.0).round()
	var facing := 1.0 if cue_time >= 2.85 else -1.0
	draw_set_transform(origin + point * S, 0.0, Vector2(facing, 1.0) * S)
	var rect := Rect2(Vector2(frame % 8 * 80, floori(frame / 8.0) * 56), Vector2(80, 56))
	draw_texture_rect_region(texture, Rect2(-anchor, Vector2(80, 56)), rect)
	draw_set_transform(origin, 0.0, Vector2(S, S))


func _draw_particles(age: float, fatal: bool) -> void:
	var lifetime := 0.38 if fatal else 0.20
	if age < 0.0 or age >= lifetime:
		return
	var start := SHOOTER + Vector2(9, -13)
	var tint := Color("b7bd6c") if fatal else Color("efd594")
	tint.a = 1.0 - age / lifetime
	var count := HIT_PARTICLES.size() if fatal else 2
	for i in count:
		var point: Vector2 = start + HIT_PARTICLES[i] * age + Vector2(0, 96.0 * age * age)
		draw_rect(Rect2(point.round(), Vector2(2, 1)), tint)
