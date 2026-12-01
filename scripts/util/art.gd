class_name Art
extends RefCounted
## Loads optional art straight from PNG files (no import step needed while art is
## being iterated). Returns null when the file is missing, so callers can keep their
## placeholder. Art lives in res://assets/sprites/ and res://assets/ui/.

static var _cache: Dictionary = {}


## A copy of `path` with a 1-pixel dark outline round every opaque shape (look B:
## creatures and buds read against the dark tunnel). `cell` = frame size, so the
## outline never bleeds into the next frame. Cached.
static func outlined_texture(path: String, cell: Vector2i) -> Texture2D:
	var key: String = "%s#outline%dx%d" % [path, cell.x, cell.y]
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	var global: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(global):
		var img := Image.load_from_file(global)
		if img != null:
			tex = ImageTexture.create_from_image(outline_image(img, cell, Look.outline_color()))
	_cache[key] = tex
	return tex


## Adds a 1-px outline (4-neighbour) in `color` around opaque pixels. Uses the
## engine's own blits (fast even for Albie's big sheets): a dark silhouette is
## stamped one pixel left, right, up and down, then the art goes back on top.
## `cell` is kept for callers; a shape touching its frame's very edge could bleed
## one pixel into the next frame (our sprites keep a transparent margin).
static func outline_image(src_img: Image, _cell: Vector2i, color: Color) -> Image:
	var img: Image = src_img.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var full := Rect2i(0, 0, w, h)
	var solid: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	solid.fill(Color(color.r, color.g, color.b, 1.0))
	var silhouette: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	silhouette.blit_rect_mask(solid, img, full, Vector2i.ZERO)
	var out: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		out.blend_rect(silhouette, full, d)
	out.blend_rect(img, full, Vector2i.ZERO)
	return out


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
