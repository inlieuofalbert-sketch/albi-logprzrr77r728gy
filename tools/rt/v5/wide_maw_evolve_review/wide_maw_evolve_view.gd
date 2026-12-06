extends "res://scripts/rt/v5/redesign_game5ab.gd"

const MAW := preload("res://art/wide_maw_v1/wide_maw_frames.tres")
const META := preload("res://art/wide_maw_v1/wide_maw.json")
const PLANT := Vector2(178, 193)
const EVOLUTION := preload("res://art/wide_maw_evolve_v1/wide_maw_evolve.tres")
const EVOLVE_AT := 0.45
const ATTACK_AT := 2.35
const FPS := 20.0

var cue_time := 0.0


func phase_label() -> String:
	var age := cue_time - ATTACK_AT

	if cue_time < EVOLVE_AT:
		return "COMMON SPROUT"
	if cue_time < EVOLVE_AT + 1.60:
		return "EVOLVING"
	if age < 0.0:
		return "WIDE MAW"
	if age < 0.30:
		return "WIDE MAW OPENS"
	if age < 0.45:
		return "BITE CONNECTS"
	return "RAT RECOILS"


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var age := cue_time - ATTACK_AT
	var frame := floori(age * FPS + 0.0001)
	var sprite := MAW.get_frame_texture("idle_east", 0)
	if frame >= 0 and frame < MAW.get_frame_count("bite_east"):
		sprite = MAW.get_frame_texture("bite_east", frame)
	var root_anchor: Array = META.data["root_east"]
	var contact: Array = META.data["contact_east"]
	var bite_point := PLANT + Vector2(contact[0] - root_anchor[0], contact[1] - root_anchor[1])
	_draw_rat(origin, age, bite_point)
	if cue_time < EVOLVE_AT + 1.60:
		var evolve_frame := clampi(floori((cue_time - EVOLVE_AT) * FPS + 0.0001), 0, 31)
		draw_texture(EVOLUTION.get_frame_texture("evolve_wide_maw_east", evolve_frame), PLANT - Vector2(36, 43))
	else:
		draw_texture(sprite, PLANT - Vector2(root_anchor[0], root_anchor[1]))
	var contact_age := age - float(META.data["contact_frame"]) / FPS
	if contact_age >= 0.0 and contact_age < 0.20:
		_draw_impact(bite_point, contact_age)
	draw_set_transform(Vector2.ZERO)


func _draw_rat(origin: Vector2, age: float, bite_point: Vector2) -> void:
	var approach := smoothstep(-1.00, 0.30, age)
	var recoil := smoothstep(0.30, 0.58, age)
	var retreat := smoothstep(0.72, 1.72, age)
	var foot := Vector2(bite_point.x + lerpf(79.0, 4.0, approach) + recoil * 13.0 + retreat * 57.0, PLANT.y + retreat * 8.0)
	var moving := (age > -1.00 and age < 0.30) or age >= 0.72
	var direction := 1.0 if age >= 0.72 else -1.0
	var frame := posmod(floori(cue_time * 14.0), 24) if moving else 0
	var walk: Dictionary = WALK["rat"]
	var texture := FeedV2View.tex(walk["atlas"])
	var cell := Vector2(80, 56)
	var rect := Rect2(Vector2(frame % 8 * 80, floori(frame / 8.0) * 56), cell)
	var anchor: Vector2 = walk["anchor"]
	var tint := Color.WHITE.lerp(Color("f6bf88"), (1.0 - smoothstep(0.30, 0.52, age)) * float(age >= 0.30) * 0.7)
	draw_set_transform(origin + foot.round() * S, 0.0, Vector2(direction, 1.0) * S)
	draw_texture_rect_region(texture, Rect2(-anchor, cell), rect, tint)
	draw_set_transform(origin, 0.0, Vector2(S, S))


func _draw_impact(point: Vector2, age: float) -> void:
	var fraction := age / 0.20
	var color := Color(1.0, 0.89, 0.58, 1.0 - fraction)
	for angle in [-0.95, -0.26, 0.51]:
		var direction := Vector2.from_angle(angle)
		var start := point + direction * (2.0 + fraction * 8.0)
		draw_line(start.round(), (start + direction * 3.0).round(), color, 1.0)

