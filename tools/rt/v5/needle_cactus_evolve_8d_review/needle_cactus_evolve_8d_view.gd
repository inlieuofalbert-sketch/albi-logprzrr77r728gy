extends "res://scripts/rt/v5/redesign_game5ab.gd"

const EVOLUTION := preload("res://art/needle_cactus_evolve_8d_v1/needle_cactus_evolve_8d.tres")
const EVOLVE_META := preload("res://art/needle_cactus_evolve_8d_v1/needle_cactus_evolve_8d.json")
const CACTUS := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d_frames.tres")
const AIM_META := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d.json")
const RAT := preload("res://tools/rt/v5/needle_cactus_evolve_8d_review/rat_8d_walk.png")
const PLANT := Vector2(176, 175)
const GROUP_FRAMES := 48
const SPROUT_HOLD := 2
const EVOLVE_FRAMES := 28
const WINDUP_AT := 33
const FIRE_AT := 36
const HIT_AT := 42
const RAT_FACING := [2, 1, 0, 7, 6, 5, 4, 3]
const TARGETS := [
	Vector2(63, 0), Vector2(47, -31), Vector2(0, -38), Vector2(-47, -31),
	Vector2(-63, 0), Vector2(-47, 31), Vector2(0, 39), Vector2(47, 31),
]

var cue_time := 0.0


func _tick() -> int:
	return clampi(roundi(cue_time * 20.0), 0, 8 * GROUP_FRAMES - 1)


func _index() -> int:
	return floori(float(_tick()) / GROUP_FRAMES)


func phase_label() -> String:
	var direction := String(EVOLVE_META.data["directions"][_index()]).replace("_", "-").to_upper()
	var age := _tick() % GROUP_FRAMES
	var phase := "SPROUT"
	if age >= HIT_AT:
		phase = "RAT HIT"
	elif age >= FIRE_AT:
		phase = "FIRST SHOT"
	elif age >= SPROUT_HOLD + EVOLVE_FRAMES:
		phase = "NEEDLE CACTUS"
	elif age >= SPROUT_HOLD:
		phase = "EVOLVING"
	return "%s  %s" % [direction, phase]


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var index := _index()
	var age := _tick() % GROUP_FRAMES
	var direction: String = EVOLVE_META.data["directions"][index]
	var target: Vector2 = PLANT + TARGETS[index]
	if target.y < PLANT.y:
		_draw_rat(index, age, target)
	_draw_plant(direction, age)
	if target.y >= PLANT.y:
		_draw_rat(index, age, target)
	_draw_shot(index, age, target - Vector2(0, 6))
	draw_set_transform(Vector2.ZERO)


func _draw_plant(direction: String, age: int) -> void:
	if age < SPROUT_HOLD + EVOLVE_FRAMES:
		var evolve_frame := maxi(0, age - SPROUT_HOLD)
		var frame := EVOLUTION.get_frame_texture("evolve_needle_cactus_" + direction, evolve_frame)
		draw_texture(frame, PLANT - Vector2(32, 42))
		return
	var idle := CACTUS.get_frame_texture("idle_" + direction, 0)
	if age >= WINDUP_AT and age < FIRE_AT + 5:
		var frame := 0 if age < FIRE_AT else (1 if age < FIRE_AT + 2 else 2)
		idle = CACTUS.get_frame_texture("shoot_" + direction, frame)
	draw_texture(idle, PLANT - Vector2(18, 29))


func _draw_rat(index: int, age: int, target: Vector2) -> void:
	var dir := PLANT.direction_to(target)
	var move := (1.0 - smoothstep(21, 32, age)) * 12.0
	var recoil := smoothstep(HIT_AT - 1, HIT_AT + 4, age) * 5.0
	var foot := (target + dir * (move + recoil)).round()
	var frame := posmod(age, 8) if age >= 21 and age < 32 else 0
	var tint := Color.WHITE
	if age >= HIT_AT:
		tint = Color.WHITE.lerp(Color("eebe8c"), 1.0 - clampf(float(age - HIT_AT) / 5.0, 0.0, 1.0))
	var cell := Vector2(64, 64)
	var row: int = RAT_FACING[index]
	draw_texture_rect_region(RAT, Rect2(foot - Vector2(32, 39), cell), Rect2(Vector2(frame, row) * cell, cell), tint)


func _draw_shot(index: int, age: int, impact: Vector2) -> void:
	if age >= FIRE_AT and age < HIT_AT:
		var p: Array = AIM_META.data["fire_muzzles"][index]
		var muzzle := PLANT + Vector2(p[0], p[1]) - Vector2(18, 29)
		var tip := muzzle.lerp(impact, float(age - FIRE_AT) / (HIT_AT - FIRE_AT))
		var dir := muzzle.direction_to(impact)
		var tail := tip - dir * minf(8.0, muzzle.distance_to(tip))
		draw_line(tail.round(), tip.round(), Color("2a3922"), 3.0)
		draw_line(tail.round(), tip.round(), Color("f2f4ab"), 1.0)
		draw_rect(Rect2(tip.round(), Vector2.ONE), Color("ffffd3"))
	elif age >= HIT_AT and age < HIT_AT + 5:
		var progress := float(age - HIT_AT) / 5.0
		for i in 4:
			var offset := Vector2.from_angle(0.3 + i * TAU / 4.0) * (1.0 + 7.0 * progress)
			draw_rect(Rect2((impact + offset).round(), Vector2.ONE), Color(0.90, 0.95, 0.59, 1.0 - progress))
