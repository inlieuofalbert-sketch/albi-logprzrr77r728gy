class_name VerminLooks
extends RefCounted
## 77.65 presentation of the rat / roach variants (art/vermin_variants_v1/vermin_appearance.gd, the pack's own
## profiles: a tint plus a length / girth stretch around the sprite's floor or grip anchor). Gameplay rows live in
## data/rt_balance_v7.json vermin_variants; this only draws. Kinds without profiles (drain rat, drain beetle, ...)
## and look 0 come back unchanged.

const APPEARANCE := preload("res://art/vermin_variants_v1/vermin_appearance.gd")
const ROW_VEC: Array = [Vector2(0, 1), Vector2(-0.7071, 0.7071), Vector2(-1, 0), Vector2(-0.7071, -0.7071),
		Vector2(0, -1), Vector2(0.7071, -0.7071), Vector2(1, 0), Vector2(0.7071, 0.7071)]  # Vermin8D rows S..SE


static var tint_only: bool = false  # tests: measure a variant's colour on the same pixels (stretch off)


static func has_profiles(kind: String) -> bool:
	return kind == "rat" or kind == "roach"


static func profile(kind: String, look: int) -> Dictionary:
	if not has_profiles(kind):
		return {}
	return APPEARANCE.profile(StringName(kind), look)


static func tint(kind: String, look: int) -> Color:
	var p: Dictionary = profile(kind, look)
	return Color.WHITE if p.is_empty() else (p["tint"] as Color)


## Screen-space facing (any length; ZERO = side-on) -> per-axis scale for the sprite around its anchor.
static func stretch(kind: String, look: int, facing: Vector2) -> Vector2:
	var p: Dictionary = profile(kind, look)
	if p.is_empty() or look == 0 or tint_only:
		return Vector2.ONE
	return APPEARANCE.visual_scale(p, facing)


static func row_vec(row: int) -> Vector2:
	return ROW_VEC[posmod(row, 8)]
