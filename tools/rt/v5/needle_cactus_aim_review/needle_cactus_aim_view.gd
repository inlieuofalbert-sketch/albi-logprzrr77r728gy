extends "res://scripts/rt/v5/redesign_game5ab.gd"

const AIM_ART := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d.png")
const AIM_METADATA := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d.json")
const CELL := Vector2(40, 36)
const ANCHOR := Vector2(18, 29)
const SHOOTER := Vector2(166, 177)
const CUE_LENGTH := 0.85
const FIRE_AT := 0.24
const FLIGHT := 0.32
const TARGET_OFFSETS := [
	Vector2(70, 0), Vector2(50, -36), Vector2(0, -45), Vector2(-52, -35),
	Vector2(-69, 0), Vector2(-50, 35), Vector2(0, 45), Vector2(50, 35),
]

var cue_time := 0.0


func phase_label() -> String:
	return String(AIM_METADATA.data["directions"][_aim_index()]).to_upper()


func _aim_index() -> int:
	return clampi(floori(cue_time / CUE_LENGTH), 0, TARGET_OFFSETS.size() - 1)


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var index := _aim_index()
	var age := cue_time - index * CUE_LENGTH
	var target: Vector2 = SHOOTER + TARGET_OFFSETS[index]
	var hit := target - Vector2(0, 6)
	if target.y < SHOOTER.y:
		_draw_target(target, age)
	_draw_cactus(index, age)
	if target.y >= SHOOTER.y:
		_draw_target(target, age)
	var muzzle_data: Array = AIM_METADATA.data["fire_muzzles"][index]
	var muzzle := SHOOTER + Vector2(muzzle_data[0], muzzle_data[1]) - ANCHOR
	if age >= FIRE_AT and age < FIRE_AT + FLIGHT:
		_draw_projectile(muzzle, hit, (age - FIRE_AT) / FLIGHT)
	if age >= FIRE_AT + FLIGHT and age < FIRE_AT + FLIGHT + 0.18:
		_draw_impact(hit, (age - FIRE_AT - FLIGHT) / 0.18)
	draw_set_transform(Vector2.ZERO)


func _draw_cactus(index: int, age: float) -> void:
	var frame := 0
	if age >= FIRE_AT - 0.14 and age < FIRE_AT:
		frame = 1
	elif age >= FIRE_AT and age < FIRE_AT + 0.10:
		frame = 2
	elif age >= FIRE_AT + 0.10 and age < FIRE_AT + 0.23:
		frame = 3
	var region := Rect2(Vector2(frame * CELL.x, index * CELL.y), CELL)
	draw_texture_rect_region(AIM_ART, Rect2(SHOOTER - ANCHOR, CELL), region)


func _draw_target(point: Vector2, age: float) -> void:
	var walk: Dictionary = WALK["rat"]
	var tex := FeedV2View.tex(walk["atlas"])
	var anchor: Vector2 = walk["anchor"]
	var hit_age := age - FIRE_AT - FLIGHT
	var flinch := 1.0 - clampf(hit_age / 0.17, 0.0, 1.0) if hit_age >= 0.0 else 0.0
	var push := (point - SHOOTER).normalized() * 4.0 * flinch
	var tint := Color.WHITE.lerp(Color("f2ba8a"), flinch * 0.85)
	var cell := Vector2(80, 56)
	draw_texture_rect_region(tex, Rect2((point - anchor + push).round(), cell), Rect2(Vector2.ZERO, cell), tint)


func _draw_projectile(muzzle: Vector2, hit: Vector2, progress: float) -> void:
	var tip := muzzle.lerp(hit, progress)
	var direction := muzzle.direction_to(hit)
	var traveled := muzzle.distance_to(tip)
	var tail := tip - direction * minf(9.0, traveled)
	var trail := tip - direction * minf(17.0, traveled)
	draw_line(trail.round(), tail.round(), Color("81a14e"), 1.0)
	draw_line(tail.round(), tip.round(), Color("273829"), 3.0)
	draw_line(tail.round(), tip.round(), Color("e8eeab"), 1.0)
	draw_rect(Rect2(tip.round(), Vector2.ONE), Color("ffffd0"))


func _draw_impact(point: Vector2, progress: float) -> void:
	for particle in range(5):
		var offset := Vector2.from_angle(particle * TAU / 5.0) * (2.0 + 7.0 * progress)
		draw_rect(Rect2((point + offset).round(), Vector2.ONE), Color(Color("d9e894"), 1.0 - progress))
