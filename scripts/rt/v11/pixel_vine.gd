class_name PixelVine
extends RefCounted
## 77.68: draws the grab vine on the game's native pixel grid (one native px = one cell), so it matches the
## pixel-art floor and sprites instead of rendering as smooth strokes at screen resolution. Shapes, colours and
## leaf/hook layout are the same as the 77.48 leafy rootvine; only the rasterisation changes:
##   - stem: a plus-shaped 3-cell brush stamped along the path, a 1-cell dark outline around it, and the
##     path's own cells lifted one row as the highlight (light from above);
##   - leaves: the same quad, filled per cell, a 1-cell dark rim and a stepped vein, drawn under the stem so the
##     stem covers the leaf's base;
##   - hook curl: stepped 1-cell lines with a 1-cell dark shadow underneath.
## Every cell is a draw_rect run in native units, so nothing is antialiased or drawn between pixels.

const EMPTY := 0
const OUTLINE := 1
const BODY := 2
const HIGHLIGHT := 3


## The stem. `path` is in native px.
static func stem(ci: CanvasItem, path: PackedVector2Array, dark: Color, mid: Color, hi: Color) -> void:
	if path.size() < 2:
		return
	var cells: Array[Vector2i] = line_cells(simplify(path, 0.7))
	var box := _box(cells, 3)
	var w: int = box.size.x
	var grid := PackedByteArray()
	grid.resize(w * box.size.y)
	for c: Vector2i in cells:
		for o: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = c + o - box.position
			grid[q.y * w + q.x] = BODY
	for c: Vector2i in cells:
		var q: Vector2i = c + Vector2i.UP - box.position
		if grid[q.y * w + q.x] == BODY:
			grid[q.y * w + q.x] = HIGHLIGHT
	_outline(grid, w, box.size.y)
	_runs(ci, grid, w, box, {OUTLINE: dark, BODY: mid, HIGHLIGHT: hi})


## One leaf: the 77.48 quad [base, e1, tip, e2], filled per cell with an edge and a vein.
static func leaf(ci: CanvasItem, quad: PackedVector2Array, fill: Color, edge: Color, vein: Color) -> void:
	var lo := Vector2i(floori(quad[0].x), floori(quad[0].y))
	var hi := lo
	for p: Vector2 in quad:
		lo = Vector2i(mini(lo.x, floori(p.x)), mini(lo.y, floori(p.y)))
		hi = Vector2i(maxi(hi.x, floori(p.x)), maxi(hi.y, floori(p.y)))
	var box := Rect2i(lo - Vector2i.ONE, hi - lo + Vector2i(3, 3))
	var w: int = box.size.x
	var grid := PackedByteArray()
	grid.resize(w * box.size.y)
	var count: int = 0
	for y in range(1, box.size.y - 1):
		for x in range(1, w - 1):
			var centre := Vector2(box.position.x + x + 0.5, box.position.y + y + 0.5)
			if Geometry2D.is_point_in_polygon(centre, quad):
				grid[y * w + x] = BODY
				count += 1
	# a leaf too small to cover a cell still shows as one cell at its widest point
	if count == 0:
		var mid_p: Vector2 = (quad[0] + quad[2]) * 0.5
		var q := Vector2i(floori(mid_p.x), floori(mid_p.y)) - box.position
		grid[q.y * w + q.x] = BODY
		count = 1
	if count >= 3:
		var vein_end: Vector2 = quad[0].lerp(quad[2], 0.74)
		for c: Vector2i in line_cells(PackedVector2Array([quad[0], vein_end])):
			var q: Vector2i = c - box.position
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < box.size.y and grid[q.y * w + q.x] == BODY:
				grid[q.y * w + q.x] = HIGHLIGHT
	_outline(grid, w, box.size.y)
	_runs(ci, grid, w, box, {OUTLINE: edge, BODY: fill, HIGHLIGHT: vein})


## A 1-cell stepped line with a dark cell under each lit cell (the hook curl).
static func thin(ci: CanvasItem, path: PackedVector2Array, dark: Color, lit: Color) -> void:
	var cells: Array[Vector2i] = line_cells(path)
	if cells.is_empty():
		return
	var box := _box(cells, 2)
	var w: int = box.size.x
	var grid := PackedByteArray()
	grid.resize(w * box.size.y)
	for c: Vector2i in cells:
		var q: Vector2i = c + Vector2i.DOWN - box.position
		grid[q.y * w + q.x] = OUTLINE
	for c: Vector2i in cells:
		var q: Vector2i = c - box.position
		grid[q.y * w + q.x] = BODY
	_runs(ci, grid, w, box, {OUTLINE: dark, BODY: lit})


## The cells a polyline passes through, 8-connected with no doubled corners (clean pixel-art steps).
static func line_cells(path: PackedVector2Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(1, path.size()):
		var a := Vector2i(floori(path[i - 1].x), floori(path[i - 1].y))
		var b := Vector2i(floori(path[i].x), floori(path[i].y))
		var dx: int = absi(b.x - a.x)
		var dy: int = -absi(b.y - a.y)
		var sx: int = 1 if a.x < b.x else -1
		var sy: int = 1 if a.y < b.y else -1
		var err: int = dx + dy
		var p := a
		while true:
			if out.is_empty() or out[-1] != p:
				out.append(p)
			if p == b:
				break
			var e2: int = 2 * err
			if e2 >= dy:
				err += dy
				p.x += sx
			if e2 <= dx:
				err += dx
				p.y += sy
	# drop L-corners: a cell whose neighbours on both sides touch diagonally is redundant
	var clean: Array[Vector2i] = []
	for i in out.size():
		if i > 0 and i < out.size() - 1:
			var p0: Vector2i = clean[-1] if not clean.is_empty() else out[i - 1]
			var p2: Vector2i = out[i + 1]
			if absi(p2.x - p0.x) == 1 and absi(p2.y - p0.y) == 1:
				continue
		clean.append(out[i])
	return clean


## Ramer-Douglas-Peucker: drops sub-pixel wiggle so the stepped line has clean, even runs (no 1-cell jaggies).
## The end points (the surfacing hole and the tip on the corpse) are always kept.
static func simplify(path: PackedVector2Array, eps: float) -> PackedVector2Array:
	if path.size() < 3:
		return path
	var keep := PackedByteArray()
	keep.resize(path.size())
	keep[0] = 1
	keep[path.size() - 1] = 1
	var stack: Array[Vector2i] = [Vector2i(0, path.size() - 1)]
	while not stack.is_empty():
		var span: Vector2i = stack.pop_back()
		var a: Vector2 = path[span.x]
		var b: Vector2 = path[span.y]
		var far: float = -1.0
		var at: int = -1
		for i in range(span.x + 1, span.y):
			var d: float = Geometry2D.get_closest_point_to_segment(path[i], a, b).distance_to(path[i])
			if d > far:
				far = d
				at = i
		if at >= 0 and far > eps:
			keep[at] = 1
			stack.append(Vector2i(span.x, at))
			stack.append(Vector2i(at, span.y))
	var out := PackedVector2Array()
	for i in path.size():
		if keep[i] == 1:
			out.append(path[i])
	return out


static func _box(cells: Array[Vector2i], pad: int) -> Rect2i:
	var lo: Vector2i = cells[0]
	var hi: Vector2i = cells[0]
	for c: Vector2i in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	return Rect2i(lo - Vector2i(pad, pad), hi - lo + Vector2i(pad * 2 + 1, pad * 2 + 1))


static func _outline(grid: PackedByteArray, w: int, h: int) -> void:
	for y in h:
		for x in w:
			if grid[y * w + x] != EMPTY:
				continue
			if (x > 0 and grid[y * w + x - 1] >= BODY) or (x < w - 1 and grid[y * w + x + 1] >= BODY) \
					or (y > 0 and grid[(y - 1) * w + x] >= BODY) or (y < h - 1 and grid[(y + 1) * w + x] >= BODY):
				grid[y * w + x] = OUTLINE


## Draws each horizontal run of one colour as a single native-px rect.
static func _runs(ci: CanvasItem, grid: PackedByteArray, w: int, box: Rect2i, cols: Dictionary) -> void:
	for y in box.size.y:
		var x: int = 0
		while x < w:
			var v: int = grid[y * w + x]
			if v == EMPTY:
				x += 1
				continue
			var x0: int = x
			while x < w and grid[y * w + x] == v:
				x += 1
			ci.draw_rect(Rect2(box.position.x + x0, box.position.y + y, x - x0, 1), cols[v])
