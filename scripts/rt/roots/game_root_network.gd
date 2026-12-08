class_name GameRootNetwork
extends RootNetwork
## 77.93 the package's RootNetwork driven by the simulation clock (RtSimRoots.tick), not by the scene tree, so
## gameplay (ant speed on grown roads, gnawing) and drawing read the same growth. Adds: exposed-stretch query,
## a severed state (the road is drawn cut and stops counting as a road) and nothing else.

var severed: Dictionary = {}


func _process(_delta: float) -> void:
	pass   # growth is advanced by tick() from the simulation clock


func tick(dt: float) -> void:
	var any: bool = false
	for link: Dictionary in links.values():
		if link.grown < link.length:
			link.grown = minf(link.length, link.grown + dt * grow_speed)
			any = true
	if any:
		queue_redraw()


func set_severed(id: StringName, on: bool) -> void:
	if on:
		severed[id] = true
	else:
		severed.erase(id)
	queue_redraw()


## True when `at` is within radius of this road's grown, exposed (not buried) stretch.
func on_exposed(id: StringName, at: Vector2, radius: float) -> bool:
	if not links.has(id):
		return false
	var link: Dictionary = links[id]
	var start := 0.0
	for buried in link.dips:
		if _near_road(link.spine, start, minf(buried.x, link.grown), at, radius):
			return true
		start = buried.y
	return _near_road(link.spine, start, link.grown, at, radius)


func ant_road_multiplier(at: Vector2, live_bloom_bonus: float, snap_distance: float = 4.0) -> float:
	# a severed road is not a road
	if severed.is_empty():
		return super.ant_road_multiplier(at, live_bloom_bonus, snap_distance)
	var keep: Dictionary = {}
	for id in severed:
		if links.has(id):
			keep[id] = links[id]
			links.erase(id)
	var m: float = super.ant_road_multiplier(at, live_bloom_bonus, snap_distance)
	for id2 in keep:
		links[id2] = keep[id2]
	return m


func spine(id: StringName) -> PackedVector2Array:
	return links[id].spine if links.has(id) else PackedVector2Array()


func _draw() -> void:
	super._draw()
	for id in severed:
		if not links.has(id):
			continue
		var link: Dictionary = links[id]
		var mid: Vector2 = _at(link.spine, link.length * 0.5)
		var dir: Vector2 = (_at(link.spine, link.length * 0.5 + 2.0) - mid).normalized()
		draw_line(mid - dir * 4.0, mid + dir * 4.0, Color("#0e1210"), 7.0)
		_surface_stamp(22, (mid - dir * 5.0).round())
		_surface_stamp(23, (mid + dir * 5.0).round())


# ======================= 77.110 big-map routing =======================
## On the big sewer map the grid covers the whole map, so `blocked` is filled lazily from the sewer's walkability
## (solid_fn: cell -> bool) and each route searches only a window around its two ends instead of the whole grid.
var solid_fn: Callable
var _checked: Dictionary = {}
const WINDOW_PAD := 24


func _passable(cell: Vector2i) -> bool:
	if solid_fn.is_valid() and not _checked.has(cell):
		_checked[cell] = true
		if bool(solid_fn.call(cell)):
			blocked[cell] = true
	return grid_region.has_point(cell) and not blocked.has(cell)


func route_between(source: Vector2, target: Vector2, link_seed: int, node_radius: float = -1.0) -> PackedVector2Array:
	if not solid_fn.is_valid():
		return super.route_between(source, target, link_seed, node_radius)
	if node_radius >= 0.0 and source.distance_to(target) > node_radius:
		return PackedVector2Array()
	var start := _to_cell(source)
	var goal := _to_cell(target)
	if not _passable(start) or not _passable(goal):
		return PackedVector2Array()
	if start == goal:
		return PackedVector2Array([source.round(), target.round()])
	var reversed := start.y > goal.y or (start.y == goal.y and start.x > goal.x)
	var lo := Vector2i(mini(start.x, goal.x), mini(start.y, goal.y)) - Vector2i(WINDOW_PAD, WINDOW_PAD)
	var hi := Vector2i(maxi(start.x, goal.x), maxi(start.y, goal.y)) + Vector2i(WINDOW_PAD, WINDOW_PAD)
	var reg := Rect2i(lo, hi - lo + Vector2i.ONE).intersection(grid_region)
	var grid := AStarGrid2D.new()
	grid.region = reg
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([floor_seed, link_seed])
	for y in range(reg.position.y, reg.end.y):
		for x in range(reg.position.x, reg.end.x):
			var cell := Vector2i(x, y)
			var cell_center := (Vector2(cell) + Vector2(0.5, 0.5)) * Vector2(grid_size)
			var out_of_range := node_radius >= 0.0 and cell != start and cell != goal and source.distance_to(cell_center) > node_radius
			grid.set_point_solid(cell, not _passable(cell) or out_of_range)
			grid.set_point_weight_scale(cell, rng.randf_range(1.0, 3.4))
	var cells := grid.get_id_path(goal if reversed else start, start if reversed else goal)
	if cells.is_empty():
		return PackedVector2Array()
	if reversed:
		cells.reverse()
	var spine := PackedVector2Array([source.round()])
	for i in range(cells.size()):
		var cell := cells[i]
		rng.seed = hash([floor_seed, link_seed, cell])
		var jitter := Vector2(rng.randf_range(-0.17, 0.17), rng.randf_range(-0.17, 0.17))
		spine.append(((Vector2(cell) + Vector2(0.5, 0.5) + jitter) * Vector2(grid_size)).round())
	spine.append(target.round())
	if not _path_clear(spine):
		spine = PackedVector2Array([source.round()])
		for cell in cells:
			spine.append(((Vector2(cell) + Vector2(0.5, 0.5)) * Vector2(grid_size)).round())
		spine.append(target.round())
	var softened := _round_bends(spine)
	var result := softened if _path_clear(softened) else spine
	if node_radius >= 0.0:
		for point in result:
			if source.distance_to(point) > node_radius + 0.5:
				return PackedVector2Array()
	return result


## Albi moved by `d` native px (a multiple of the grid): every spine, moss path and stamp shifts by -d so the
## network stays put on the map while the sim's frame follows Albi; the walkability cache is rebuilt lazily.
func shift_frame(d: Vector2) -> void:
	for link: Dictionary in links.values():
		var sp: PackedVector2Array = link.spine
		for i in sp.size():
			sp[i] -= d
		link.spine = sp
		for bud: Dictionary in link.decor:
			bud.point = (bud.point as Vector2) - d
			bud.tip = (bud.tip as Vector2) - d
	for mc: Dictionary in moss_connectors.values():
		var p: PackedVector2Array = mc.path
		for i in p.size():
			p[i] -= d
		mc.path = p
		for st: Dictionary in mc.stamps:
			st.point = (st.point as Vector2) - d
	var dc := Vector2i(int(round(d.x / grid_size.x)), int(round(d.y / grid_size.y)))
	grid_region.position -= dc
	blocked.clear()
	_checked.clear()
	queue_redraw()
