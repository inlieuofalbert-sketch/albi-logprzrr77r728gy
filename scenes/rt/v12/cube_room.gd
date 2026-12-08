class_name CubeRoom
extends Node2D
## 77.72 proposal: the room engine for the cube-ish look. A map is a grid of cells with a material and a height;
## every cell is drawn by the same rules at the locked 50 deg camera, so the whole map follows one language:
##   - a cell is CELL_W px wide; its top face is CELL_D px deep; each height unit adds UNIT_H px of front face
##   - cut-away walls: wall cells are tall blocks drawn with a dark CAP (their top face) and a lit inner rim; there
##     is no ceiling, everything outside the grid is void (black), so the room reads as a diorama
##   - only south-facing front faces are visible (the camera looks north); a front face hidden by the next row's
##     block is skipped
##   - every visible front face drops soft ambient occlusion onto the floor in front of it (the soft layer)
##   - raised rows become separate sprites placed at their front edge, so they Y-sort with actors and overlap
##     creatures correctly; flat floor is one base sprite underneath everything
## Materials are data (rooms JSON "materials"); patterns are drawn per pixel at the native grid (crisp), the AO and
## light are drawn at canvas resolution (soft).

const CELL_W := 16
const CELL_D := 12
const UNIT_H := 10

var grid: Array = []          # rows of strings, one char per cell
var legend: Dictionary = {}   # char -> {mat, h}
var mats: Dictionary = {}     # name -> palette / pattern rules
var origin := Vector2.ZERO    # screen offset of cell (0,0)'s top-left at height 0
var cols := 0
var rows := 0
var size_px := Vector2i.ZERO
var floor_sprite: Sprite2D
var ao_sprite: Sprite2D
var row_sprites: Array = []


static func load_room(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func build(room: Dictionary, ysort_parent: Node2D) -> void:
	grid = room["grid"]
	legend = room["legend"]
	mats = room["materials"]
	origin = Vector2(room.get("origin", [0, 0])[0], room.get("origin", [0, 0])[1])
	rows = grid.size()
	cols = String(grid[0]).length()
	size_px = Vector2i(cols * CELL_W, int(origin.y) + rows * CELL_D + 4)
	var base := Image.create(size_px.x, size_px.y, false, Image.FORMAT_RGBA8)
	base.fill(_col("void", "top"))
	var ao := Image.create(size_px.x, size_px.y, false, Image.FORMAT_RGBA8)
	# pass 1: every cell's floor-level top (h = 0 cells, and the ground under raised cells)
	for r in rows:
		for c in cols:
			var cell: Dictionary = cell_at(c, r)
			if int(cell["h"]) == 0:
				_top(base, c, r, 0, cell)
	# pass 2: raised blocks, one image per row so they can Y-sort
	for r in rows:
		var img := Image.create(size_px.x, size_px.y, false, Image.FORMAT_RGBA8)
		var any := false
		for c in cols:
			var cell: Dictionary = cell_at(c, r)
			var h: int = int(cell["h"])
			if h <= 0:
				continue
			any = true
			var front: Dictionary = cell_at(c, r + 1)
			var hidden: int = int(front["h"]) if r + 1 < rows else 0
			if hidden < h:
				_front(img, c, r, hidden, h, cell)
				_ao_band(ao, c, r, h - hidden, String(cell["mat"]))
			_top(img, c, r, h, cell)
			_rims(img, c, r, h, cell)
		if any:
			var s := Sprite2D.new()
			s.texture = ImageTexture.create_from_image(img)
			s.centered = false
			var front_y: float = origin.y + (r + 1) * CELL_D
			s.position = Vector2(0, front_y)
			s.offset = Vector2(0, -front_y)
			ysort_parent.add_child(s)
			row_sprites.append(s)
	floor_sprite = Sprite2D.new()
	floor_sprite.texture = ImageTexture.create_from_image(base)
	floor_sprite.centered = false
	floor_sprite.z_index = -30
	add_child(floor_sprite)
	ao_sprite = Sprite2D.new()
	ao_sprite.texture = ImageTexture.create_from_image(ao)
	ao_sprite.centered = false
	ao_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ao_sprite.z_index = -29
	add_child(ao_sprite)


func cell_at(c: int, r: int) -> Dictionary:
	if r < 0 or r >= rows or c < 0 or c >= cols:
		return {"mat": "void", "h": 0}
	var ch: String = String(grid[r])[c]
	return legend.get(ch, {"mat": "floor", "h": 0})


## Screen y of a cell row's top edge at a given height.
func top_y(r: int, h: int) -> int:
	return int(origin.y) + r * CELL_D - h * UNIT_H


func foot(c: float, r: float) -> Vector2:
	return Vector2(c * CELL_W, origin.y + r * CELL_D)


# ---------------------------------------------------------------- drawing rules
func _col(mat: String, part: String, k: int = 0) -> Color:
	var m: Dictionary = mats.get(mat, mats["floor"])
	var arr: Array = m.get(part, m.get("top", ["#000000"]))
	return Color(String(arr[clampi(k, 0, arr.size() - 1)]))


func _hash(a: int, b: int) -> float:
	var n: int = (a * 73856093) ^ (b * 19349663)
	return float(posmod(n, 1000)) / 1000.0


func _top(img: Image, c: int, r: int, h: int, cell: Dictionary) -> void:
	var mat: String = String(cell["mat"])
	var m: Dictionary = mats.get(mat, mats["floor"])
	var pat: String = String(m.get("top_pattern", "slab"))
	var x0: int = c * CELL_W
	var y0: int = top_y(r, h)
	for y in CELL_D:
		for x in CELL_W:
			var gx: int = x0 + x
			var gy: int = y0 + y
			if gy < 0 or gy >= img.get_height():
				continue
			var col: Color
			match pat:
				"cap":  # cut wall top: dark mass, the light comes from inside the room
					col = _col(mat, "top", 0 if _hash(gx / 8, gy / 6) < 0.7 else 1)
				"grate":
					col = _col(mat, "top", 0)
					if x >= 2 and x < CELL_W - 2 and y >= 2 and y < CELL_D - 2:
						col = _col(mat, "top", 1) if (x % 4 < 2) else _col(mat, "top", 2)
				"crate":
					col = _col(mat, "top", 1 if (x % 5 == 0) else 0)
					if y == 0:
						col = _col(mat, "top", 2)
				_:  # slab: large quiet slabs spanning several cells (slab size in cells), soft bevel
					var sw: int = int(m.get("slab", [2, 2])[0]) * CELL_W
					var sd: int = int(m.get("slab", [2, 2])[1]) * CELL_D
					var off: int = (sw / 2) if ((gy - int(origin.y)) / sd) % 2 == 1 else 0
					var lx: int = posmod(gx + off, sw)
					var ly: int = posmod(gy - int(origin.y) + h * UNIT_H, sd)
					var tone: float = _hash((gx + off) / sw, (gy - int(origin.y)) / sd + h * 7)
					col = _col(mat, "top", 0 if tone < 0.55 else (1 if tone < 0.85 else 2))
					if lx == 0 or ly == 0:
						col = _col(mat, "grout", 0)
					elif lx == 1 or ly == 1:
						col = col.lightened(0.10)
					elif lx == sw - 1 or ly == sd - 1:
						col = col.darkened(0.12)
			img.set_pixel(gx, gy, col)


func _front(img: Image, c: int, r: int, h_from: int, h_to: int, cell: Dictionary) -> void:
	var mat: String = String(cell["mat"])
	var m: Dictionary = mats.get(mat, mats["floor"])
	var pat: String = String(m.get("front_pattern", "plain"))
	var x0: int = c * CELL_W
	var y_top: int = top_y(r, h_to) + CELL_D
	var y_bot: int = top_y(r, h_from) + CELL_D
	for y in range(y_top, y_bot):
		var k: float = float(y - y_top) / maxf(1.0, float(y_bot - y_top - 1))
		for x in CELL_W:
			var gx: int = x0 + x
			if y < 0 or y >= img.get_height():
				continue
			var col: Color = _col(mat, "front", 0 if k < 0.3 else (1 if k < 0.75 else 2))
			match pat:
				"brick":
					var row: int = (y - y_top) / 6
					var off: int = 4 if row % 2 else 0
					if (y - y_top) % 6 == 5 or (gx + off) % 12 == 0:
						col = _col(mat, "grout", 0)
					elif _hash((gx + off) / 12, row + r * 31) < 0.25:
						col = col.darkened(0.12)
				"crate":
					if x % 5 == 0 or y == y_top + (y_bot - y_top) / 2:
						col = _col(mat, "front", 2)
				_:
					if x == 0 and _hash(c, r) < 0.5:
						col = col.darkened(0.15)
			img.set_pixel(gx, y, col)
		# outline under the face
	for x in CELL_W:
		if y_bot - 1 >= 0 and y_bot - 1 < img.get_height():
			img.set_pixel(x0 + x, y_bot - 1, _col("void", "top"))
		if y_top >= 0 and y_top < img.get_height():
			img.set_pixel(x0 + x, y_top, _col(mat, "rim", 0))  # the lit lip where top meets front


## Dark outlines where a raised block meets a lower neighbour on the left / right / back (crisp block edges).
func _rims(img: Image, c: int, r: int, h: int, cell: Dictionary) -> void:
	var y0: int = top_y(r, h)
	var ink: Color = _col("void", "top")
	for side: int in [-1, 1]:
		var n: Dictionary = cell_at(c + side, r)
		if int(n["h"]) < h:
			var x: int = c * CELL_W + (0 if side < 0 else CELL_W - 1)
			for y in range(y0, y0 + CELL_D):
				if y >= 0 and y < img.get_height():
					img.set_pixel(x, y, ink)
	var back: Dictionary = cell_at(c, r - 1)
	if int(back["h"]) < h:
		for x in CELL_W:
			if y0 >= 0:
				img.set_pixel(c * CELL_W + x, y0, ink)
	if String(cell["mat"]) == "wall" or String(mats.get(String(cell["mat"]), {}).get("top_pattern", "")) == "cap":
		# inner rim: the cap's edge toward a lower (room-side) neighbour catches the room light
		for side2: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var n2: Dictionary = cell_at(c + side2.x, r + side2.y)
			if int(n2["h"]) >= h:
				continue
			for i in (CELL_W if side2.y != 0 else CELL_D):
				var px: int = c * CELL_W + (i if side2.y != 0 else (1 if side2.x < 0 else CELL_W - 2))
				var py: int = y0 + (CELL_D - 2 if side2.y != 0 else i)
				if py >= 0 and py < img.get_height():
					img.set_pixel(px, py, _col(String(cell["mat"]), "rim", 0))


func _ao_band(ao: Image, c: int, r: int, dh: int, mat: String) -> void:
	var depth: int = clampi(4 + dh * 3, 5, 16)
	var strength: float = clampf(0.30 + dh * 0.10, 0.35, 0.70)
	var y0: int = top_y(r, 0) + CELL_D
	for y in depth:
		var a: float = pow(1.0 - float(y) / depth, 2.0) * strength
		for x in range(-2, CELL_W + 2):
			var gx: int = c * CELL_W + x
			var gy: int = y0 + y
			if gx < 0 or gx >= ao.get_width() or gy >= ao.get_height():
				continue
			var cur: float = ao.get_pixel(gx, gy).a
			if a > cur:
				ao.set_pixel(gx, gy, Color(0, 0, 0, a))
