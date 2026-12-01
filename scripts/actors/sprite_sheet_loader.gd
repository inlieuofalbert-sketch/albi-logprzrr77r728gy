class_name SpriteSheetLoader
extends RefCounted
## Builds an 8-direction SpriteFrames from a character folder that holds a
## manifest.json plus one sheet per animation (the format used by Will's
## "The Mage's Journey" characters):
##   - each sheet = 8 rows × N frames; rows in the order S, SW, W, NW, N, NE, E, SE
##   - square cells (manifest "cell"), feet `feetPx` pixels above the cell bottom
##   - manifest "clips": [{anim, path, frames, fps, loop}]
## Animation names become `<anim>_<dir>` (idle_s, walk_ne, ...), matching Player.
## Sheets are read straight from the PNGs (dev builds; exports will use imports).

const ROW_DIRS: PackedStringArray = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]


## Returns {"frames": SpriteFrames, "cell": Vector2i, "feet_px": int, "body_px": int}
## or {} if the folder has no usable manifest.
static func load_character(dir: String) -> Dictionary:
	var manifest: Dictionary = _read_json(dir.path_join("manifest.json"))
	if manifest.is_empty():
		return {}
	var cell := Vector2i(int(manifest["cell"][0]), int(manifest["cell"][1]))
	var feet: int = int(manifest.get("feetPx", 0))
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var body_px: int = 0
	for clip: Dictionary in manifest.get("clips", []):
		var img: Image = _load_image(dir.path_join(String(clip["path"])))
		if img == null:
			push_warning("SpriteSheetLoader: missing %s in %s" % [clip["path"], dir])
			continue
		var sheet: Image = Art.outline_image(img, cell, Look.outline_color()) if Look.outline_on() else img
		var tex := ImageTexture.create_from_image(sheet)
		var count: int = int(clip["frames"])
		for row: int in ROW_DIRS.size():
			var anim := StringName("%s_%s" % [clip["anim"], ROW_DIRS[row]])
			frames.add_animation(anim)
			frames.set_animation_speed(anim, float(clip.get("fps", 8)))
			frames.set_animation_loop(anim, bool(clip.get("loop", true)))
			for f: int in count:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(f * cell.x, row * cell.y, cell.x, cell.y)
				frames.add_frame(anim, atlas)
		# Measure the character's height in pixels from the first idle (or first) frame.
		if body_px == 0 or String(clip["anim"]) == "idle":
			var used: Rect2i = img.get_region(Rect2i(0, 0, cell.x, cell.y)).get_used_rect()
			if used.size.y > 0:
				body_px = (cell.y - feet) - used.position.y
	# "side": the sheet only faces right/left (beat 'em up style); the Player then
	# only uses the e / w rows.
	return {"frames": frames, "cell": cell, "feet_px": feet, "body_px": body_px,
		"side": bool(manifest.get("side", false))}


static func _read_json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}


static func _load_image(path: String) -> Image:
	var global: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(global):
		return null
	return Image.load_from_file(global)
