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
static var _standins: Dictionary = {}
static var _standins_loaded: bool = false


static func has_profiles(kind: String) -> bool:
	return kind == "rat" or kind == "roach" or is_standin(kind)


## 77.69: B3F/B4F mobs drawn with the rat / roach pack plus a fixed tint and stretch (data/anim_v7.json
## vermin_standins) until they get their own art. Their look index is ignored.
static func is_standin(kind: String) -> bool:
	if not _standins_loaded:
		_standins_loaded = true
		var anim: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
		if anim is Dictionary:
			for k: String in (anim as Dictionary).get("vermin_standins", {}):
				if k.begins_with("_"):
					continue
				var r: Dictionary = anim["vermin_standins"][k]
				var c: Array = r["tint"]
				_standins[k] = {"name": k, "tint": Color(float(c[0]), float(c[1]), float(c[2])),
						"length": float(r["length"]), "girth": float(r["girth"])}
	return _standins.has(kind)


static func profile(kind: String, look: int) -> Dictionary:
	if is_standin(kind):
		return _standins[kind]
	if not has_profiles(kind):
		return {}
	return APPEARANCE.profile(StringName(kind), look)


static func tint(kind: String, look: int) -> Color:
	var p: Dictionary = profile(kind, look)
	return Color.WHITE if p.is_empty() else (p["tint"] as Color)


## Screen-space facing (any length; ZERO = side-on) -> per-axis scale for the sprite around its anchor.
static func stretch(kind: String, look: int, facing: Vector2) -> Vector2:
	var p: Dictionary = profile(kind, look)
	if p.is_empty() or (look == 0 and not is_standin(kind)) or tint_only:
		return Vector2.ONE
	return APPEARANCE.visual_scale(p, facing)


static func row_vec(row: int) -> Vector2:
	return ROW_VEC[posmod(row, 8)]
