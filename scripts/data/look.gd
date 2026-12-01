class_name Look
extends RefCounted
## Look B settings (data/look.json, docs/ART_BIBLE.md): the background grade, the
## sprite outline and the light-shaft colour. `graded` can be flipped at run time
## (Ctrl+L) to compare against the raw plates.

const PATH := "res://data/look.json"

static var graded: bool = true


static func data() -> Dictionary:
	return DataFile.load_json(PATH)


static func on() -> bool:
	return bool(data().get("enabled", true))


## Background grade as shader parameters (identity when switched off).
static func plate_grade() -> Dictionary:
	var p: Dictionary = data().get("plate", {})
	if not on() or not graded:
		return {"grade_saturation": 1.0, "grade_brightness": 1.0, "grade_tint": Vector3.ONE, "grade_tint_amount": 0.0}
	var t: Array = p.get("tint", [1, 1, 1])
	return {
		"grade_saturation": float(p.get("saturation", 1.0)),
		"grade_brightness": float(p.get("brightness", 1.0)),
		"grade_tint": Vector3(float(t[0]), float(t[1]), float(t[2])),
		"grade_tint_amount": float(p.get("tint_amount", 0.0)),
	}


static func outline_on() -> bool:
	return on() and bool((data().get("outline", {}) as Dictionary).get("enabled", true))


static func outline_color() -> Color:
	var c: Array = (data().get("outline", {}) as Dictionary).get("color", [0.06, 0.035, 0.04])
	return Color(float(c[0]), float(c[1]), float(c[2]))


static func shaft(key: String, default: Variant) -> Variant:
	if not on():
		return default
	return (data().get("shafts", {}) as Dictionary).get(key, default)
