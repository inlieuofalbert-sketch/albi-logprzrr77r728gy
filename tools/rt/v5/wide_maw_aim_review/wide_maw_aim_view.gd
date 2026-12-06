extends "res://scripts/rt/v5/redesign_game5ab.gd"

const MAW := preload("res://art/wide_maw_8d_v1/wide_maw_8d_frames.tres")
const META := preload("res://art/wide_maw_8d_v1/wide_maw_8d.json")
const RAT_WALK := preload("res://tools/rt/v5/wide_maw_aim_review/rat_8d_walk.png")
const RAT_HURT := preload("res://tools/rt/v5/wide_maw_aim_review/rat_8d_hurt.png")
const PLANT := Vector2(166, 176)
const SLICE := 0.95
const START_BITE := 0.15
const CONTACT := 0.45
const RAT_FACING := [2, 1, 0, 7, 6, 5, 4, 3]
const APPROACH := [
	Vector2(1, 0), Vector2(0.80, -0.60), Vector2(0, -1), Vector2(-0.80, -0.60),
	Vector2(-1, 0), Vector2(-0.80, 0.60), Vector2(0, 1), Vector2(0.80, 0.60),
]

var cue_time := 0.0


func _facing_index() -> int:
	return clampi(floori(cue_time / SLICE + 0.0001), 0, 7)


func phase_label() -> String:
	return String(META.data["directions"][_facing_index()]).replace("_", "-").to_upper()


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	var index := _facing_index()
	var age := cue_time - index * SLICE
	var dir: Vector2 = APPROACH[index]
	var facing: String = META.data["directions"][index]
	var root_data: Array = META.data["root_anchors"][index]
	var hit_data: Array = META.data["bite_contacts"][index]
	var anchor := Vector2(root_data[0], root_data[1])
	var point := PLANT + Vector2(hit_data[0], hit_data[1]) - anchor
	var sprite := MAW.get_frame_texture("idle_" + facing, 0)
	var frame := floori((age - START_BITE) * 20.0 + 0.0001)
	if frame >= 0 and frame < 13:
		sprite = MAW.get_frame_texture("bite_" + facing, frame)
	if dir.y < 0.0:
		_draw_target(index, age, point, dir)
	draw_texture(sprite, PLANT - anchor)
	if dir.y >= 0.0:
		_draw_target(index, age, point, dir)
	if age >= CONTACT and age < CONTACT + 0.15:
		_draw_impact(point, age - CONTACT)
	draw_set_transform(Vector2.ZERO)


func _draw_target(index: int, age: float, point: Vector2, dir: Vector2) -> void:
	var approach := smoothstep(0.0, CONTACT, age)
	var recoil := smoothstep(CONTACT, CONTACT + 0.25, age)
	var distance := lerpf(27.0, 7.0, approach) + recoil * 12.0
	var foot := (point + dir * distance + Vector2(0, 7)).round()
	var frame := posmod(floori(age * 15.0), 8)
	var texture := RAT_WALK
	if age >= CONTACT:
		texture = RAT_HURT
		frame = mini(4, floori((age - CONTACT) * 18.0))
	var row: int = RAT_FACING[index]
	var cell := Vector2(64, 64)
	draw_texture_rect_region(texture, Rect2(foot - Vector2(32, 39), cell), Rect2(Vector2(frame, row) * cell, cell))


func _draw_impact(point: Vector2, age: float) -> void:
	var progress := age / 0.15
	var tint := Color(1.0, 0.88, 0.60, 1.0 - progress)
	for i in 4:
		var dir := Vector2.from_angle(0.4 + i * TAU / 4.0)
		var tip := (point + dir * (2.0 + progress * 6.0)).round()
		draw_rect(Rect2(tip, Vector2(2, 1)), tint)
