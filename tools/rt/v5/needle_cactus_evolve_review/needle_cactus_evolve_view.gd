extends "res://scripts/rt/v5/redesign_game5ab.gd"

const EVOLVE := preload("res://art/needle_cactus_evolve_v1/needle_cactus_evolve.tres")
const CACTUS := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d_frames.tres")
const PLANT := Vector2(177, 193)
const TARGET := Vector2(314, 189)
const WINDUP := 2.22
const RELEASE := WINDUP + 0.14
const FLIGHT := 0.31
const EVOLVE_AT := 0.55
const EVOLVE_DURATION := 1.40

var cue_time := 0.0


func phase_label() -> String:
	if cue_time < EVOLVE_AT:
		return "COMMON SPROUT"
	if cue_time < EVOLVE_AT + EVOLVE_DURATION:
		return "EVOLVING"
	if cue_time < RELEASE:
		return "NEEDLE CACTUS"
	if cue_time < RELEASE + FLIGHT:
		return "FIRST SHOT"
	return "RAT HIT"


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	_draw_plant()
	_draw_rat(origin)
	_draw_shot()
	draw_set_transform(Vector2.ZERO)


func _draw_plant() -> void:
	if cue_time < EVOLVE_AT + EVOLVE_DURATION:
		var frame := clampi(floori((cue_time - EVOLVE_AT) * 20.0 + 0.0001), 0, 27)
		draw_texture(EVOLVE.get_frame_texture("evolve_needle_cactus", frame), PLANT - Vector2(32, 42))
		return
	var texture := CACTUS.get_frame_texture("idle_east", 0)
	if cue_time >= WINDUP and cue_time < RELEASE + 0.23:
		var frame := 0 if cue_time < RELEASE else (1 if cue_time < RELEASE + 0.10 else 2)
		texture = CACTUS.get_frame_texture("shoot_east", frame)
	draw_texture(texture, PLANT - Vector2(18, 29))


func _draw_rat(origin: Vector2) -> void:
	var hit_age := cue_time - RELEASE - FLIGHT
	var recoil := 1.0 - clampf(hit_age / 0.28, 0.0, 1.0) if hit_age >= 0.0 else 0.0
	var approach := smoothstep(0.48, 2.09, cue_time)
	var rat := TARGET + Vector2(40.0 * (1.0 - approach) + recoil * 5.0, 0)
	var frame := posmod(floori(cue_time * 14.0), 24) if cue_time < 2.09 else 0
	var walk: Dictionary = WALK["rat"]
	var texture := FeedV2View.tex(walk["atlas"])
	var cell := Vector2(80, 56)
	var anchor: Vector2 = walk["anchor"]
	var rect := Rect2(Vector2(frame % 8 * 80, floori(frame / 8.0) * 56), cell)
	var tint := Color.WHITE.lerp(Color("ffd4a0"), recoil * 0.80)
	draw_set_transform(origin + rat.round() * S, 0.0, Vector2(-1.0, 1.0) * S)
	draw_texture_rect_region(texture, Rect2(-anchor, cell), rect, tint)
	draw_set_transform(origin, 0.0, Vector2(S, S))


func _draw_shot() -> void:
	var age := cue_time - RELEASE
	var muzzle := PLANT + Vector2(17, -13)
	var hit := TARGET - Vector2(0, 7)
	if age >= 0.0 and age < FLIGHT:
		var tip := muzzle.lerp(hit, age / FLIGHT)
		var direction := muzzle.direction_to(hit)
		var traveled := muzzle.distance_to(tip)
		var tail := tip - direction * minf(10.0, traveled)
		var trail := tip - direction * minf(20.0, traveled)
		draw_line(trail.round(), tail.round(), Color("7d9f45"), 1.0)
		draw_line(tail.round(), tip.round(), Color("2b3e21"), 3.0)
		draw_line(tail.round(), tip.round(), Color("f1f1b3"), 1.0)
	elif age >= FLIGHT and age < FLIGHT + 0.22:
		var progress := (age - FLIGHT) / 0.22
		for i in 4:
			var offset := Vector2.from_angle((i + 0.2) * TAU / 4.0) * (1.0 + 7.0 * progress)
			draw_rect(Rect2((hit + offset).round(), Vector2.ONE), Color(0.88, 0.91, 0.55, 1.0 - progress))
