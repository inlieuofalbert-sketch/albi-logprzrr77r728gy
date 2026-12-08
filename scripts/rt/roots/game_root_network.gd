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
