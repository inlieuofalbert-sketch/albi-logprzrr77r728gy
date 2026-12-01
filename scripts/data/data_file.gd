class_name DataFile
extends RefCounted
## Balance numbers live in JSON files under res://data/ (one read per file, cached).
## A missing file or key falls back to the default the caller passes.


static var _cache: Dictionary = {}


## The whole file as a Dictionary (empty if missing or not a JSON object).
static func load_json(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var out: Dictionary = {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("DataFile: %s not found, using built-in defaults." % path)
	else:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			out = parsed
		else:
			push_warning("DataFile: %s is not a JSON object, using built-in defaults." % path)
	_cache[path] = out
	return out


## One number from a file, or `default`.
static func num(path: String, key: String, default: float) -> float:
	return float(load_json(path).get(key, default))
