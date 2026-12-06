extends "res://scripts/rt/v5/redesign_game5ab.gd"

const APPEARANCE := preload("res://art/vermin_variants_v1/vermin_appearance.gd")
const RAT_ART := preload("res://tools/rt/v5/vermin_variants_review/rat_8d_walk.png")
const ROACH_ART := preload("res://tools/rt/v5/vermin_variants_review/roach_8d_walk.png")
const TILE := Vector2(64, 64)
const PIVOT := Vector2(32, 39)
const PREVIEW_ROWS := [6, 7, 0, 5]
const VECTORS := [Vector2.RIGHT, Vector2(0.8, 0.6), Vector2.DOWN, Vector2(0.8, -0.6)]

var cue_time := 0.0


func phase_label() -> String:
	return "B1F  RAT AND ROACH VARIANTS"


func _draw() -> void:
	super._draw()
	if s5() == null:
		return
	var origin := P(s5().fl()["heart"]) - Vector2(240, 166) * S
	var segment := clampi(floori(cue_time / 1.0), 0, 3)
	var floor_facing: Vector2 = VECTORS[segment]
	var drift := floor_facing * smoothstep(0.0, 1.0, fmod(cue_time, 1.0)) * 12.0
	var row: int = PREVIEW_ROWS[segment]
	for index in 4:
		var x := 132.0 + 72.0 * index
		_draw_vermin(origin, &"rat", RAT_ART, index, row, floor_facing, Vector2(x, 135) + drift)
		_draw_vermin(origin, &"roach", ROACH_ART, index, row, floor_facing, Vector2(x, 195) + drift)
	draw_set_transform(Vector2.ZERO)


func _draw_vermin(origin: Vector2, species: StringName, texture: Texture2D, index: int, row: int, facing: Vector2, point: Vector2) -> void:
	var appearance := APPEARANCE.profile(species, index)
	var stretch := APPEARANCE.visual_scale(appearance, facing)
	var frame := posmod(floori(cue_time * 15.0) + index * 2, 8)
	draw_set_transform(origin + point.round() * S, 0.0, stretch * S)
	draw_texture_rect_region(texture, Rect2(-PIVOT, TILE), Rect2(Vector2(frame, row) * TILE, TILE), appearance["tint"])
