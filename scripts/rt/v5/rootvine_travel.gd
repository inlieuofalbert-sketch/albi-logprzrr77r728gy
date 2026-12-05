class_name RootvineTravel
extends RefCounted
## Path order: socket, authored staging anchor, then legal waypoints to the corpse.
## Supply the same path in world coordinates for both extension and drag.
var points: PackedVector2Array
var offsets := PackedFloat64Array()

func _init(path: PackedVector2Array) -> void:
	assert(path.size() >= 2, "Root path requires a socket and staging anchor.")
	points = path.duplicate()
	offsets.append(0.0)
	for index in range(1, points.size()):
		offsets.append(offsets[-1] + points[index - 1].distance_to(points[index]))

func reach_distance() -> float:
	return offsets[-1]

func drag_distance() -> float:
	return reach_distance() - offsets[1]

func visible_root(distance_from_socket: float) -> PackedVector2Array:
	var end := clampf(distance_from_socket, 0.0, reach_distance())
	var result := PackedVector2Array([points[0]])
	for index in range(1, points.size()):
		if offsets[index] <= end:
			if result[-1] != points[index]:
				result.append(points[index])
			continue
		var segment_length := offsets[index] - offsets[index - 1]
		var fraction := (end - offsets[index - 1]) / segment_length
		var tip := points[index - 1].lerp(points[index], fraction)
		if tip != result[-1]:
			result.append(tip)
		break
	return result

func during_drag(distance_traveled: float) -> PackedVector2Array:
	return visible_root(reach_distance() - clampf(distance_traveled, 0.0, drag_distance()))
