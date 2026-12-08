extends Node2D
class_name RootNetwork
## Visual route and reveal. Gameplay supplies explicit connections and walkable cells.
## Store the floor seed + the stable seed for each link to replay its visual route.

const ROOT_ATLAS = preload("res://art/root_surface_v1/Root_Network_Atlas.png")
const SURFACE_ATLAS = preload("res://art/root_surface_v1/Root_Surface_Atlas.png")
const LINK_ROLES := [&"albi", &"mage_healer", &"root_node"]
const SURFACE_ACCENTS := [6, 7, 8, 9, 10, 11, 12, 13, 18, 19, 20, 21]
const CELL_PIXELS := 24
const ROOT_SHADOW := Color("#201e17")
const ROOT_SIDE := Color("#554129")
const ROOT_FACE := Color("#8d653b")
const ROOT_LIGHT := Color("#c49a55")
const DECOR_XY := [
	Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2),
	Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3),
	Vector2i(4, 3), Vector2i(5, 3)
]

@export var grow_speed := 68.0
var grid_region := Rect2i()
var grid_size := Vector2i(12, 12)
var floor_seed := 1
var blocked: Dictionary = {}
var links: Dictionary = {}
var surface_growth := false
var moss_connectors: Dictionary = {}

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)

func configure(region: Rect2i, cell_size: Vector2i, solids: Array[Vector2i], world_seed: int = 1, exposed: bool = false) -> void:
	grid_region = region
	grid_size = Vector2i(maxi(1, cell_size.x), maxi(1, cell_size.y))
	floor_seed = world_seed
	surface_growth = exposed
	blocked.clear()
	for cell in solids:
		if grid_region.has_point(cell):
			blocked[cell] = true
	links.clear()
	moss_connectors.clear()
	queue_redraw()

func route_between(source: Vector2, target: Vector2, link_seed: int, node_radius: float = -1.0) -> PackedVector2Array:
	if node_radius >= 0.0 and source.distance_to(target) > node_radius:
		return PackedVector2Array()
	var start := _to_cell(source)
	var goal := _to_cell(target)
	if not _passable(start) or not _passable(goal):
		return PackedVector2Array()
	if start == goal:
		return PackedVector2Array([source.round(), target.round()])
	var reversed := start.y > goal.y or (start.y == goal.y and start.x > goal.x)
	var grid := AStarGrid2D.new()
	grid.region = grid_region
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([floor_seed, link_seed])
	for y in range(grid_region.position.y, grid_region.end.y):
		for x in range(grid_region.position.x, grid_region.end.x):
			var cell := Vector2i(x, y)
			var cell_center := (Vector2(cell) + Vector2(0.5, 0.5)) * Vector2(grid_size)
			var out_of_range := node_radius >= 0.0 and cell != start and cell != goal and source.distance_to(cell_center) > node_radius
			grid.set_point_solid(cell, blocked.has(cell) or out_of_range)
			grid.set_point_weight_scale(cell, rng.randf_range(1.0, 3.4))
	var cells := grid.get_id_path(goal if reversed else start, start if reversed else goal)
	if cells.is_empty():
		return PackedVector2Array()
	if reversed:
		cells.reverse()
	var spine := PackedVector2Array([source.round()])
	for i in range(cells.size()):
		var cell := cells[i]
		# Seed by cell rather than traversal order, so the shape reverses predictably.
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

func is_link_role(role: StringName) -> bool:
	return role in LINK_ROLES

func add_link(
	id: StringName, source: Vector2, target: Vector2, link_seed: int,
	animate: bool = true, source_role: StringName = &"", target_role: StringName = &""
) -> bool:
	if not is_link_role(source_role) or not is_link_role(target_role):
		return false
	var path := route_between(source, target, link_seed)
	if path.is_empty():
		return false
	var length := _length(path)
	var dips := _dips(length, link_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([floor_seed, link_seed, &"buds"])
	var decor: Array[Dictionary] = []
	var distance := rng.randf_range(13.0, 23.0)
	while distance < length - 8.0:
		var point := _at(path, distance)
		var facing := (_at(path, distance + 3.0) - point).normalized()
		var sign_side := -1.0 if rng.randf() < 0.5 else 1.0
		var branch_tip := (point + facing.orthogonal() * sign_side * rng.randf_range(4.0, 9.0)).round()
		if _passable(_to_cell(branch_tip)) and _above_dips(dips, distance):
			var sprite_bounds := Rect2(branch_tip - Vector2(12, 14), Vector2(24, 24))
			if _box_clear(sprite_bounds):
				decor.append({"at":distance, "point":point.round(), "tip":branch_tip,
					"tile":rng.randi_range(0, (SURFACE_ACCENTS.size() if surface_growth else DECOR_XY.size()) - 1), "flip":sign_side < 0.0})
		distance += rng.randf_range(13.0, 25.0)
	links[id] = {"spine":path, "length":length, "grown":0.0 if animate else length, "decor":decor, "dips":dips}
	set_process(animate or _is_growing())
	queue_redraw()
	return true

func _dips(length: float, link_seed: int) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	if not surface_growth or length < 62.0:
		return spans
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([floor_seed, link_seed, &"buried"])
	var at := rng.randf_range(27.0, 36.0)
	var budget := length * 0.23
	while at + 26.0 < length and budget >= 10.0:
		var size := minf(rng.randf_range(12.0, 19.0), budget)
		spans.append(Vector2(at, at + size))
		budget -= size
		at += size + rng.randf_range(48.0, 72.0)
	return spans

func _above_dips(dips: Array[Vector2], distance: float) -> bool:
	for buried in dips:
		if distance > buried.x - 7.0 and distance < buried.y + 7.0:
			return false
	return true

func _paint_sections(link: Dictionary) -> void:
	var start := 0.0
	for buried in link.dips:
		if link.grown < buried.x:
			break
		_paint(_section(link.spine, start, buried.x))
		_surface_stamp(22, _at(link.spine, buried.x).round())
		if link.grown >= buried.y:
			_surface_stamp(23, _at(link.spine, buried.y).round())
		start = buried.y
	if start < link.grown:
		_paint(_section(link.spine, start, link.grown))

func _surface_stamp(index: int, pivot: Vector2) -> void:
	# Atlas cells share a 12,14 planted pivot.
	var uv := Vector2((index % 6) * CELL_PIXELS, floori(index / 6.0) * CELL_PIXELS)
	var region := Rect2(uv, Vector2(24, 24))
	draw_texture_rect_region(SURFACE_ATLAS, Rect2(pivot - Vector2(12, 14), Vector2(24, 24)), region)

func _section(path: PackedVector2Array, start: float, end: float) -> PackedVector2Array:
	var points := PackedVector2Array([_at(path, start).round()])
	var at := 0.0
	for i in range(1, path.size()):
		at += path[i - 1].distance_to(path[i])
		if at >= end:
			break
		if at > start:
			points.append(path[i])
	points.append(_at(path, end).round())
	return points

func add_moss_connector(
	id: StringName, node_id: StringName, node_position: Vector2, unit_position: Vector2,
	radius: float, unit_role: StringName, connector_seed: int, add_ivy: bool = false
) -> bool:
	# The caller resolves node_id to a live Root Node and supplies that node's radius.
	if node_id == &"" or unit_role == &"" or is_link_role(unit_role) or radius <= 0.0:
		return false
	var path := route_between(node_position, unit_position, connector_seed, radius)
	if path.is_empty():
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([floor_seed, connector_seed, &"moss"])
	var stamps: Array[Dictionary] = []
	var distance := 5.0
	var length := _length(path)
	while distance <= length:
		var spot := _at(path, distance).round()
		if _box_clear(Rect2(spot - Vector2(10, 9), Vector2(20, 15))):
			stamps.append({"point":spot, "tile":rng.randi_range(18, 21)})
			if add_ivy and rng.randf() < 0.35:
				stamps.append({"point":spot + Vector2(0, -3), "tile":rng.randi_range(14, 17)})
		distance += rng.randf_range(7.0, 11.0)
	moss_connectors[id] = {"owner":node_id, "path":path, "stamps":stamps}
	queue_redraw()
	return true

func remove_moss_connector(id: StringName) -> void:
	moss_connectors.erase(id)
	queue_redraw()

func remove_node_connectors(node_id: StringName) -> void:
	for id in moss_connectors.keys():
		if moss_connectors[id].owner == node_id:
			moss_connectors.erase(id)
	queue_redraw()

func ant_road_multiplier(at: Vector2, live_bloom_bonus: float, snap_distance: float = 4.0) -> float:
	# Gameplay checks the living Ant Bloom and passes its bonus, expressed as a fraction.
	if live_bloom_bonus <= 0.0 or snap_distance < 0.0:
		return 1.0
	for link in links.values():
		var start := 0.0
		for buried in link.dips:
			if _near_road(link.spine, start, minf(buried.x, link.grown), at, snap_distance):
				return 1.0 + live_bloom_bonus
			start = buried.y
		if _near_road(link.spine, start, link.grown, at, snap_distance):
			return 1.0 + live_bloom_bonus
	return 1.0

func _near_road(path: PackedVector2Array, start: float, end: float, at: Vector2, radius: float) -> bool:
	if end <= start:
		return false
	var segment := _section(path, start, end)
	for i in range(1, segment.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(at, segment[i - 1], segment[i])
		if at.distance_squared_to(nearest) <= radius * radius:
			return true
	return false

func remove_link(id: StringName) -> void:
	links.erase(id)
	set_process(_is_growing())
	queue_redraw()

func _process(delta: float) -> void:
	for link in links.values():
		link.grown = minf(link.length, link.grown + delta * grow_speed)
	queue_redraw()
	set_process(_is_growing())

func _is_growing() -> bool:
	for link in links.values():
		if link.grown < link.length:
			return true
	return false

func _draw() -> void:
	for connector in moss_connectors.values():
		draw_polyline(connector.path, Color("#29382a"), 7.0, false)
		draw_polyline(connector.path, Color("#536c3e"), 4.0, false)
		draw_polyline(connector.path, Color("#82934e"), 1.0, false)
		for sprig in connector.stamps:
			_surface_stamp(sprig.tile, sprig.point)
	for link in links.values():
		var visible := _prefix(link.spine, link.grown)
		_paint_sections(link)
		for bud in link.decor:
			if bud.at > link.grown:
				break
			var offshoot := PackedVector2Array([bud.point, (bud.point.lerp(bud.tip, 0.6) + Vector2(1, 0)).round(), bud.tip])
			draw_polyline(offshoot, ROOT_SHADOW, 3.0, false)
			draw_polyline(offshoot, ROOT_LIGHT.darkened(0.14), 1.0, false)
			var index: int = bud.tile
			if surface_growth:
				if bud.flip:
					draw_set_transform(bud.tip, 0.0, Vector2(-1, 1))
					_surface_stamp(SURFACE_ACCENTS[index], Vector2.ZERO)
					draw_set_transform(Vector2.ZERO)
				else:
					_surface_stamp(SURFACE_ACCENTS[index], bud.tip)
				continue
			var stamp_origin: Vector2 = bud.tip - Vector2(12, 14)
			var region := Rect2(Vector2(DECOR_XY[index] * CELL_PIXELS), Vector2(24, 24))
			if bud.flip:
				draw_set_transform(bud.tip, 0.0, Vector2(-1, 1))
				draw_texture_rect_region(ROOT_ATLAS, Rect2(Vector2(-12, -14), Vector2(24, 24)), region)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture_rect_region(ROOT_ATLAS, Rect2(stamp_origin, Vector2(24, 24)), region)
		if link.grown < link.length and visible.size() > 1 and _above_dips(link.dips, link.grown):
			var tip := visible[visible.size() - 1].round()
			draw_rect(Rect2(tip - Vector2(2, 1), Vector2(4, 3)), ROOT_SIDE)
			draw_rect(Rect2(tip - Vector2(1, 1), Vector2(2, 1)), Color("#e3c56f"))

func _paint(points: PackedVector2Array) -> void:
	if points.size() < 2:
		return
	draw_polyline(points, ROOT_SHADOW, 7.0, false)
	draw_polyline(points, ROOT_SIDE, 5.0, false)
	draw_polyline(points, ROOT_FACE, 3.0, false)
	var ridge := PackedVector2Array()
	for point in points:
		ridge.append(point + Vector2(0, -1))
	draw_polyline(ridge, ROOT_LIGHT, 1.0, false)

func _to_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / grid_size.x), floori(point.y / grid_size.y))

func _passable(cell: Vector2i) -> bool:
	return grid_region.has_point(cell) and not blocked.has(cell)

func _box_clear(bounds: Rect2) -> bool:
	var first := _to_cell(bounds.position)
	var last := _to_cell(bounds.end - Vector2(0.01, 0.01))
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if not _passable(Vector2i(x, y)):
				return false
	return true

func _path_clear(path: PackedVector2Array) -> bool:
	for i in range(1, path.size()):
		var steps := maxi(1, ceili(path[i - 1].distance_to(path[i]) / 1.5))
		for j in range(steps + 1):
			if not _passable(_to_cell(path[i - 1].lerp(path[i], float(j) / steps))):
				return false
	return true

func _round_bends(path: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([path[0]])
	for i in range(1, path.size() - 1):
		var entry := path[i].lerp(path[i - 1], 0.38)
		var exit := path[i].lerp(path[i + 1], 0.38)
		for j in range(5):
			var u := float(j) / 4.0
			var point := entry.lerp(path[i], u).lerp(path[i].lerp(exit, u), u).round()
			if point != out[out.size() - 1]:
				out.append(point)
	out.append(path[path.size() - 1])
	return out

func _length(path: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total

func _at(path: PackedVector2Array, distance: float) -> Vector2:
	var remaining := maxf(0.0, distance)
	for i in range(1, path.size()):
		var span := path[i - 1].distance_to(path[i])
		if span > 0.0 and remaining <= span:
			return path[i - 1].lerp(path[i], remaining / span)
		remaining -= span
	return path[path.size() - 1]

func _prefix(path: PackedVector2Array, distance: float) -> PackedVector2Array:
	var result := PackedVector2Array([path[0]])
	var remaining := maxf(0.0, distance)
	for i in range(1, path.size()):
		var span := path[i - 1].distance_to(path[i])
		if remaining < span:
			var partial := path[i - 1].lerp(path[i], remaining / span).round()
			if partial != result[result.size() - 1]:
				result.append(partial)
			break
		if path[i] != result[result.size() - 1]:
			result.append(path[i])
		remaining -= span
	return result
