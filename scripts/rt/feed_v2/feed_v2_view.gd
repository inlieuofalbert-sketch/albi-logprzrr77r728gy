class_name FeedV2View
extends Node2D
## Draws a FeedV2Runtime view: five tracks in the Dec 5 back-to-front order
##   body / rear / prey / front / mouth_front
## plus a sixth slot, prey_back, behind the body, used only while a real-position corpse that lay
## behind Albi slides out from behind him (same prey track, drawn earlier; never during a feed).
## (the scene draws the existing stone lip above this node). Every track is a Sprite2D on the native
## grid: position = cell origin, 1 px = 1 native px; the parent scales x2 into the 960 x 540 viewport.
## Atlases are the installed packages under res://art/, unchanged; nothing is drawn twice (one body).

const CW: int = 80
const CH: int = 56
const ART: String = "res://art/"

static var _tex: Dictionary = {}  # path -> Texture2D
static var _kits: Dictionary = {}

var tracks: Dictionary = {}  # name -> Sprite2D
var last: Dictionary = {}


static func atlas_paths(sp: String) -> Dictionary:
	return {
		"feed_body": ART + "albi_vine_feed_v1/%s/body_atlas.png" % sp,
		"feed_rear": ART + "albi_vine_feed_v1/%s/rear_atlas.png" % sp,
		"feed_front": ART + "albi_vine_feed_v1/%s/front_atlas.png" % sp,
		"feed_mouth": ART + "albi_vine_feed_v1/%s/mouth_front_atlas.png" % sp,
		"feed_prey": ART + "albi_vine_feed_v1/%s/prey_atlas.png" % sp,
		"cont_rear": ART + "albi_continuous_feed_v1/%s/rear_atlas.png" % sp,
		"cont_front": ART + "albi_continuous_feed_v1/%s/front_atlas.png" % sp,
		"hold_rear": ART + "albi_vine_hold_v1/%s/rear_atlas.png" % sp,
		"hold_front": ART + "albi_vine_hold_v1/%s/front_atlas.png" % sp,
		"root_rear": ART + "albi_mouth_entry_v2/%s/rear_atlas.png" % sp,
		"root_front": ART + "albi_mouth_entry_v2/%s/front_atlas.png" % sp,
		"root_mouth": ART + "albi_mouth_entry_v2/%s/mouth_front_atlas.png" % sp,
		"root_prey": ART + "albi_mouth_entry_v2/%s/prey_atlas.png" % sp,
		"bite": ART + "albi_defensive_bite_v1/body_bite_atlas.png",
		"pose": ART + "albi_feed_runtime_v2/pose_%s.png" % sp,
		"corpse_entry": ART + "albi_feed_runtime_v2/corpse_entry_%s.png" % sp,
		"rat_walk": ART + "albi_rat_approach_v1/walk_atlas.png",
		"rat_settle": ART + "albi_rat_approach_v1/settle_atlas.png",
		"roach_walk": ART + "albi_roach_v1/walk_atlas.png",
	}


static func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path)
	return _tex[path]


static func kits() -> Dictionary:
	if _kits.is_empty():
		for sp: String in ["rat", "roach"]:
			_kits[sp] = JSON.parse_string(FileAccess.get_file_as_string(ART + "albi_feed_runtime_v2/runtime_%s.json" % sp))
	return _kits


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for n: String in ["prey_back", "body", "rear", "prey", "front", "mouth"]:
		var s := Sprite2D.new()
		s.name = n
		s.centered = false
		s.region_enabled = true
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.visible = false
		add_child(s)
		tracks[n] = s


func show_view(vw: Dictionary) -> void:
	last = vw
	var paths: Dictionary = atlas_paths(String(vw.get("species", "rat")))
	for n: String in ["body", "rear", "front", "mouth"]:
		var s: Sprite2D = tracks[n]
		var t = vw.get(n)
		if t == null:
			s.visible = false
			continue
		s.texture = tex(paths[t[0]])
		var i: int = int(t[1])
		s.region_rect = Rect2((i % 8) * CW, (i / 8) * CH, CW, CH)
		s.position = Vector2.ZERO
		s.visible = true
	var pr = vw.get("prey")
	var back: bool = pr != null and bool(pr.get("back", false))
	tracks["prey_back"].visible = false
	tracks["prey"].visible = false
	var ps: Sprite2D = tracks["prey_back" if back else "prey"]
	if pr == null:
		return
	ps.texture = tex(paths[pr["key"]])
	var cols: int = 4 if pr["key"] == "corpse_entry" else 8
	var i2: int = int(pr["frame"])
	var cell: Vector2 = Vector2((i2 % cols) * CW, (i2 / cols) * CH)
	var off: Vector2i = pr["off"]
	if pr["clip"]:
		# authored frames are 80 x 56 cells: keep exactly the part of the shifted pose inside the cell
		var x0: int = maxi(0, -off.x)
		var y0: int = maxi(0, -off.y)
		ps.region_rect = Rect2(cell.x + x0, cell.y + y0, CW - absi(off.x), CH - absi(off.y))
		ps.position = Vector2(maxi(0, off.x), maxi(0, off.y))
	else:
		ps.region_rect = Rect2(cell, Vector2(CW, CH))
		ps.position = Vector2(off)
	ps.visible = true


## Render the current view to an Image in software (cell-sized canvas, or a larger canvas whose top-left
## is the cell origin minus pad). Used by the headless checks; same rules as the sprites above.
static func compose(vw: Dictionary, pad: int = 0) -> Image:
	var img := Image.create(CW + 2 * pad, CH + 2 * pad, false, Image.FORMAT_RGBA8)
	var paths: Dictionary = atlas_paths(String(vw.get("species", "rat")))
	for n: String in ["prey_back", "body", "rear", "prey", "front", "mouth"]:
		var t = vw.get("prey") if n == "prey_back" else vw.get(n)
		if t == null:
			continue
		if n.begins_with("prey") and bool(t.get("back", false)) != (n == "prey_back"):
			continue
		if n.begins_with("prey"):
			var src: Image = _img(paths[t["key"]])
			var cols: int = 4 if t["key"] == "corpse_entry" else 8
			var i: int = int(t["frame"])
			var cell := Rect2i((i % cols) * CW, (i / cols) * CH, CW, CH)
			var off: Vector2i = t["off"]
			if t["clip"]:
				var x0: int = maxi(0, -off.x)
				var y0: int = maxi(0, -off.y)
				img.blend_rect(src, Rect2i(cell.position + Vector2i(x0, y0), Vector2i(CW - absi(off.x), CH - absi(off.y))), Vector2i(pad + maxi(0, off.x), pad + maxi(0, off.y)))
			else:
				img.blend_rect(src, cell, Vector2i(pad, pad) + off)
		else:
			var src2: Image = _img(paths[t[0]])
			var j: int = int(t[1])
			img.blend_rect(src2, Rect2i((j % 8) * CW, (j / 8) * CH, CW, CH), Vector2i(pad, pad))
	return img


static var _imgs: Dictionary = {}


static func _img(path: String) -> Image:
	if not _imgs.has(path):
		var im: Image = tex(path).get_image()
		im.convert(Image.FORMAT_RGBA8)
		_imgs[path] = im
	return _imgs[path]


## Draw a view straight onto any CanvasItem (inside that item's own _draw), in the item's current
## transform, with the 80 x 56 cell's top-left at `origin`. Same track order and clipping as the sprites.
static func draw_on(ci: CanvasItem, vw: Dictionary, origin: Vector2, mod: Color = Color(1, 1, 1)) -> void:
	var paths: Dictionary = atlas_paths(String(vw.get("species", "rat")))
	for n: String in ["prey_back", "body", "rear", "prey", "front", "mouth"]:
		var t = vw.get("prey") if n == "prey_back" else vw.get(n)
		if t == null:
			continue
		if n.begins_with("prey"):
			if bool(t.get("back", false)) != (n == "prey_back"):
				continue
			var tx: Texture2D = tex(paths[t["key"]])
			var cols: int = 4 if t["key"] == "corpse_entry" else 8
			var i: int = int(t["frame"])
			var cell: Vector2 = Vector2((i % cols) * CW, (i / cols) * CH)
			var off: Vector2i = t["off"]
			if t["clip"]:
				var x0: int = maxi(0, -off.x)
				var y0: int = maxi(0, -off.y)
				var sz: Vector2 = Vector2(CW - absi(off.x), CH - absi(off.y))
				ci.draw_texture_rect_region(tx, Rect2(origin + Vector2(maxi(0, off.x), maxi(0, off.y)), sz), Rect2(cell + Vector2(x0, y0), sz), mod)
			else:
				ci.draw_texture_rect_region(tx, Rect2(origin + Vector2(off), Vector2(CW, CH)), Rect2(cell, Vector2(CW, CH)), mod)
		else:
			var j: int = int(t[1])
			ci.draw_texture_rect_region(tex(paths[t[0]]), Rect2(origin, Vector2(CW, CH)), Rect2((j % 8) * CW, (j / 8) * CH, CW, CH), mod)
