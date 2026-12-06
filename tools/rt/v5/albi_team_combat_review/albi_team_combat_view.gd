extends "res://scripts/rt/v5/redesign_game5ab.gd"

const NEEDLE := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d_frames.tres")
const NEEDLE_META := preload("res://art/needle_cactus_8d_v1/needle_cactus_8d.json")
const MAW := preload("res://art/wide_maw_8d_v1/wide_maw_8d_frames.tres")
const MAW_META := preload("res://art/wide_maw_8d_v1/wide_maw_8d.json")
const RAT_WALK := preload("res://tools/rt/v5/albi_team_combat_review/rat_8d_walk.png")
const RAT_HURT := preload("res://tools/rt/v5/albi_team_combat_review/rat_8d_hurt.png")

const NEEDLE_ROOT := Vector2(155, 183)
const MAW_ROOT := Vector2(306, 184)
const ALBI_ROOT := Vector2(240, 166)
const NEEDLE_RAT := Vector2(210, 175)
const MAW_RAT := Vector2(278, 184)
const ALBI_RAT := Vector2(240, 176)

const LAUNCH_AT := 1.17
const NEEDLE_HIT := 1.45
const MAW_START := 1.40
const MAW_HIT := 1.70
const ALBI_START := 1.80
const ALBI_HIT := 1.95

var cue_time := 0.0


func phase_label() -> String:
	if cue_time < LAUNCH_AT:
		return "RATS APPROACH"
	if cue_time < NEEDLE_HIT:
		return "NEEDLE FIRES"
	if cue_time < MAW_HIT:
		return "NEEDLE HITS"
	if cue_time < ALBI_HIT:
		return "WIDE MAW SNAPS"
	if cue_time < 2.25:
		return "ALBI BITES"
	return "RATS RECOIL"


func _draw_heart(f: Dictionary) -> void:
	if legacy_view or f["garden"]:
		super._draw_heart(f)
		return
	var root := P(f["heart"])
	draw_set_transform(root - ALBI_ROOT * S, 0.0, Vector2(S, S))
	_draw_rat(ALBI_RAT, Vector2(0, 57), ALBI_HIT, 4, 0)
	var age := cue_time - ALBI_START
	var tick := floori(age * 60.0 + 0.0001)
	if tick >= 0 and tick < 24:
		_cell(rv_tex(FeedV2View.atlas_paths("rat")["bite"]), tick, CELL_ORIGIN, BODY_CELL)
	else:
		var tex: Texture2D = _heart_sprite(f)["tex"]
		var brace := sin(PI * clampf((cue_time - 1.37) / 0.43, 0.0, 1.0)) * 0.06
		var breath := sin(cue_time * TAU / 1.55) * 0.018
		draw_set_transform(root, 0.0, Vector2(S, S * (1.0 - brace + breath)))
		draw_texture(tex, Vector2(-61, -38))
		draw_set_transform(root - ALBI_ROOT * S, 0.0, Vector2(S, S))
	_draw_impact(Vector2(240, 159), cue_time - ALBI_HIT, Color("f3cb86"))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - ALBI_ROOT * S
	draw_set_transform(origin, 0.0, Vector2(S, S))
	_draw_rat(NEEDLE_RAT, Vector2(-59, 23), NEEDLE_HIT, 5, 1)
	_draw_rat(MAW_RAT, Vector2(-35, 27), MAW_HIT, 5, 1)
	_draw_cactus()
	_draw_maw()
	_draw_needle()
	_draw_impact(NEEDLE_RAT - Vector2(0, 5), cue_time - NEEDLE_HIT, Color("e0ef9a"))
	var contact: Array = MAW_META.data["bite_contacts"][4]
	var anchor: Array = MAW_META.data["root_anchors"][4]
	var point := MAW_ROOT + Vector2(contact[0] - anchor[0], contact[1] - anchor[1])
	_draw_impact(point, cue_time - MAW_HIT, Color("f3cb86"))
	draw_set_transform(Vector2.ZERO)


func _draw_cactus() -> void:
	var sprite := NEEDLE.get_frame_texture("idle_east", 0)
	if cue_time >= LAUNCH_AT - 0.14 and cue_time < LAUNCH_AT + 0.23:
		var frame := 0 if cue_time < LAUNCH_AT else (1 if cue_time < LAUNCH_AT + 0.10 else 2)
		sprite = NEEDLE.get_frame_texture("shoot_east", frame)
	draw_texture(sprite, NEEDLE_ROOT - Vector2(18, 29))


func _draw_maw() -> void:
	var sprite := MAW.get_frame_texture("idle_west", 0)
	var frame := floori((cue_time - MAW_START) * 20.0 + 0.0001)
	if frame >= 0 and frame < 13:
		sprite = MAW.get_frame_texture("bite_west", frame)
	draw_texture(sprite, MAW_ROOT - Vector2(34, 36))


func _draw_needle() -> void:
	if cue_time < LAUNCH_AT or cue_time >= NEEDLE_HIT:
		return
	var coordinate: Array = NEEDLE_META.data["fire_muzzles"][0]
	var muzzle := NEEDLE_ROOT + Vector2(coordinate[0], coordinate[1]) - Vector2(18, 29)
	var target := NEEDLE_RAT - Vector2(0, 5)
	var point := muzzle.lerp(target, inverse_lerp(LAUNCH_AT, NEEDLE_HIT, cue_time))
	var back := point - muzzle.direction_to(target) * minf(8.0, muzzle.distance_to(point))
	draw_line(back.round(), point.round(), Color("344427"), 3.0)
	draw_line(back.round(), point.round(), Color("e1ef94"), 1.0)


func _draw_rat(contact: Vector2, approach_offset: Vector2, hit_at: float, inbound: int, outbound: int) -> void:
	var hit_age := cue_time - hit_at
	var approach := smoothstep(0.08, hit_at, cue_time)
	var recoil := smoothstep(0.0, 0.34, hit_age)
	var retreat := smoothstep(0.39, 1.05, hit_age)
	var path_dir := approach_offset.normalized()
	var foot := contact + approach_offset * (1.0 - approach) + path_dir * (8.0 * recoil + 24.0 * retreat)
	var texture := RAT_WALK
	var row := inbound if hit_age < 0.38 else outbound
	var frame := posmod(floori(cue_time * 15.0), 8)
	if hit_age >= 0.0 and hit_age < 0.38:
		texture = RAT_HURT
		frame = mini(4, floori(hit_age * 16.0))
	var cell := Vector2(64, 64)
	draw_texture_rect_region(texture, Rect2(foot.round() - Vector2(32, 39), cell), Rect2(Vector2(frame, row) * cell, cell))


func _draw_impact(point: Vector2, age: float, tint: Color) -> void:
	if age < 0.0 or age >= 0.17:
		return
	var life := age / 0.17
	for i in 4:
		var offset := Vector2.from_angle(0.3 + i * TAU / 4.0) * (2.0 + life * 6.0)
		draw_rect(Rect2((point + offset).round(), Vector2(2, 1)), Color(tint, 1.0 - life))
