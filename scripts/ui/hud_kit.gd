class_name HudKit
extends RefCounted
## Concept-art HUD building blocks (wood + brass frames with vines, from the
## ChatGPT UI kit in res://assets/ui/kit/, icons cut from the concept image).
## Every piece degrades to a plain panel if its PNG is missing.

const KIT: String = "res://assets/ui/kit/"
const ICONS: String = "res://assets/ui/icons/"
const CREAM := Color(0.98, 0.93, 0.80)
const OUTLINE := Color(0.10, 0.06, 0.04)

static var _font: Font


static func kit(name: String) -> Texture2D:
	return Art.texture(KIT + name + ".png", true)


static func icon(name: String) -> Texture2D:
	return Art.texture(ICONS + name + ".png", true)


## A frame image stretched to `size` at `pos` (local to `parent`).
static func frame(parent: Control, piece: String, pos: Vector2, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = kit(piece)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = pos
	t.size = size
	parent.add_child(t)
	return t


## Rect inside a frame from fractions of its size (measured on the kit art).
static func inner(f: TextureRect, x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(f.position + f.size * Vector2(x0, y0), f.size * Vector2(x1 - x0, y1 - y0))


## Serif font like the concept's HUD lettering.
static func font() -> Font:
	if _font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman"])
		sf.font_weight = 700
		_font = sf
	return _font


static func label(text: String, size: int, color: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", maxi(3, size / 5))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Bar that fills its trough with the kit's red/blue strip.
static func bar(piece: String) -> TextureProgressBar:
	var b := TextureProgressBar.new()
	b.texture_progress = kit(piece)
	b.nine_patch_stretch = true
	b.stretch_margin_left = 6
	b.stretch_margin_right = 6
	b.stretch_margin_top = 4
	b.stretch_margin_bottom = 4
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b


## A full-screen holder for HUD pieces (no input of its own).
static func root(layer: CanvasLayer) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c
