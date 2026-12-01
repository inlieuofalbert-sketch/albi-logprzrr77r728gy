class_name Scope
extends RefCounted
## Which game systems are switched on. The switches live in data/scope.json
## (December 2026 scope freeze): parked systems stay in the code but are off.
## A switch that's missing from the file counts as on.

const PATH := "res://data/scope.json"

static var _flags: Dictionary = {}
static var _loaded: bool = false


## True if the system named `flag` is switched on.
static func on(flag: String) -> bool:
	if not _loaded:
		_load()
	return bool(_flags.get(flag, true))


static func _load() -> void:
	_loaded = true
	var f: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_warning("Scope: %s not found, every system is on." % PATH)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_flags = parsed
	else:
		push_warning("Scope: %s is not a JSON object, every system is on." % PATH)
