class_name VineNet
extends RefCounted
## Supply-vine routes for one floor, on the 480 x 270 native grid (presentation only: the simulation decides
## connectivity; this only draws the links it reports). Routes are A* paths cached per link, rebuilt only when
## an endpoint moves. Cost per cell: 0.35 on an existing vine, 0.70 on a stone seam (dark pixels of the
## floor plate), 1.0 elsewhere; a 45-degree bend adds 2. Leaves are seeded per link (stable between frames).

const W := 480
const H := 270
const DIRS: Array = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]

var base: PackedFloat32Array
var on_vine: PackedByteArray
var routes: Dictionary = {}  # key -> {a, b, pts: PackedVector2Array, leaves: Array, born: float}


func _init(floor_tex: Texture2D) -> void:
	base.resize(W * H)
	base.fill(1.0)
	on_vine.resize(W * H)
	on_vine.fill(0)
	if floor_tex == null:
		return
	var img: Image = floor_tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	for y in mini(H, img.get_height()):
		for x in mini(W, img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5 and (c.r + c.g + c.b) / 3.0 < 0.19:  # mortar / crack seams
				base[y * W + x] = 0.70


func route(key: String, a: Vector2, b: Vector2, now: float) -> Dictionary:
	var r: Dictionary = routes.get(key, {})
	if not r.is_empty() and r["a"].distance_to(a) < 1.0 and r["b"].distance_to(b) < 1.0:
		return r
	var pts: PackedVector2Array = _astar(Vector2i(a.round()), Vector2i(b.round()))
	pts[0] = a
	pts[pts.size() - 1] = b
	r = {"a": a, "b": b, "pts": pts, "leaves": _leaves(key, pts), "born": now if r.is_empty() else float(r["born"])}
	routes[key] = r
	for p: Vector2 in pts:
		var x: int = (int(p.x) / 2) * 2
		var y: int = (int(p.y) / 2) * 2
		var i: int = y * W + x
		if i >= 0 and i < on_vine.size():
			on_vine[i] = 1
	return r


func forget(key: String) -> void:
	routes.erase(key)


func _cost(x: int, y: int) -> float:
	var i: int = y * W + x
	return 0.35 if on_vine[i] == 1 else base[i]


## A* on 2 x 2 native cells (cost of a cell = its top-left native pixel), weighted heuristic: a drawing aid,
## so a slightly-suboptimal but fast route is fine. Returns native pixel points (each coarse step filled in).
func _astar(a0: Vector2i, b0: Vector2i) -> PackedVector2Array:
	var coarse: PackedVector2Array = _astar2(a0 / 2, b0 / 2)
	var out := PackedVector2Array()
	for i in coarse.size():
		var p: Vector2 = coarse[i] * 2.0
		if i > 0:
			var q: Vector2 = coarse[i - 1] * 2.0
			out.append((p + q) * 0.5)
		out.append(p)
	return out


func _astar2(a: Vector2i, b: Vector2i) -> PackedVector2Array:
	var CW: int = W / 2
	var CH: int = H / 2
	a = a.clamp(Vector2i.ZERO, Vector2i(CW - 1, CH - 1))
	b = b.clamp(Vector2i.ZERO, Vector2i(CW - 1, CH - 1))
	var pad: int = 8
	var lo: Vector2i = Vector2i(maxi(0, mini(a.x, b.x) - pad), maxi(0, mini(a.y, b.y) - pad))
	var hi: Vector2i = Vector2i(mini(CW - 1, maxi(a.x, b.x) + pad), mini(CH - 1, maxi(a.y, b.y) + pad))
	var bw: int = hi.x - lo.x + 1
	var bh: int = hi.y - lo.y + 1
	# state = (cell, incoming dir); dir 8 = start
	var n: int = bw * bh * 9
	var g := PackedFloat32Array()
	g.resize(n)
	g.fill(INF)
	var from := PackedInt32Array()
	from.resize(n)
	from.fill(-1)
	var heap: Array = []  # [f, state]
	var s0: int = ((a.y - lo.y) * bw + (a.x - lo.x)) * 9 + 8
	g[s0] = 0.0
	_push(heap, [_h(a, b), s0])
	var goal: int = -1
	var guard: int = 0
	while not heap.is_empty() and guard < 200000:
		guard += 1
		var top: Array = _pop(heap)
		var st: int = top[1]
		var cell: int = st / 9
		var d: int = st % 9
		var cx: int = cell % bw + lo.x
		var cy: int = cell / bw + lo.y
		if cx == b.x and cy == b.y:
			goal = st
			break
		if float(top[0]) > g[st] + _h(Vector2i(cx, cy), b) + 0.001:
			continue
		for k in 8:
			var nx: int = cx + DIRS[k].x
			var ny: int = cy + DIRS[k].y
			if nx < lo.x or ny < lo.y or nx > hi.x or ny > hi.y:
				continue
			var step: float = _cost(nx * 2, ny * 2) * (1.4142 if k % 2 == 1 else 1.0)
			if d != 8 and d != k:
				var turn: int = mini(absi(d - k), 8 - absi(d - k))
				step += 2.0 * turn
			var ns: int = ((ny - lo.y) * bw + (nx - lo.x)) * 9 + k
			var ng: float = g[st] + step
			if ng < g[ns]:
				g[ns] = ng
				from[ns] = st
				_push(heap, [ng + _h(Vector2i(nx, ny), b), ns])
	var out := PackedVector2Array()
	if goal < 0:
		out.append(Vector2(a))
		out.append(Vector2(b))
		return out
	var s: int = goal
	while s >= 0:
		var c2: int = s / 9
		out.append(Vector2(c2 % bw + lo.x, c2 / bw + lo.y))
		s = from[s]
	out.reverse()
	return out


func _h(p: Vector2i, b: Vector2i) -> float:
	var dx: int = absi(p.x - b.x)
	var dy: int = absi(p.y - b.y)
	return 0.9 * (maxi(dx, dy) + 0.4142 * mini(dx, dy))


func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i: int = heap.size() - 1
	while i > 0:
		var p: int = (i - 1) / 2
		if float(heap[p][0]) <= float(heap[i][0]):
			break
		var t: Array = heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p


func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i: int = 0
	while true:
		var l: int = i * 2 + 1
		var r: int = l + 1
		var m: int = i
		if l < heap.size() and float(heap[l][0]) < float(heap[m][0]):
			m = l
		if r < heap.size() and float(heap[r][0]) < float(heap[m][0]):
			m = r
		if m == i:
			break
		var t: Array = heap[m]
		heap[m] = heap[i]
		heap[i] = t
		i = m
	return top


## seeded leaves: one in three at a bend, never closer than 16 px to the last; side alternates
func _leaves(key: String, pts: PackedVector2Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var out: Array = []
	var last: float = -99.0
	var run: float = 0.0
	for i in range(1, pts.size() - 1):
		run += pts[i].distance_to(pts[i - 1])
		var d1: Vector2 = pts[i] - pts[i - 1]
		var d2: Vector2 = pts[i + 1] - pts[i]
		var bend: bool = d1 != d2
		if run - last >= 16.0 and ((bend and rng.randf() < 0.34) or run - last >= 30.0):
			out.append({"i": i, "side": 1 if out.size() % 2 == 0 else -1, "dir": d2.normalized()})
			last = run
	return out
