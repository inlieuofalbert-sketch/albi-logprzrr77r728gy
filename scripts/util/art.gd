class_name Art
extends RefCounted
## Loads optional art straight from PNG files (no import step needed while art is
## being iterated). Returns null when the file is missing, so callers can keep their
## placeholder. Art lives in res://assets/sprites/ and res://assets/ui/.

static var _cache: Dictionary = {}


## `mipmaps` = true for UI art drawn smaller than its file (smooth downscale).
static func texture(path: String, mipmaps: bool = false) -> Texture2D:
	var key: String = path + ("#mip" if mipmaps else "")
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	var global: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(global):
		var img := Image.load_from_file(global)
		if img != null:
			if mipmaps:
				img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
