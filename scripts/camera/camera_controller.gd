class_name CameraController
extends Camera3D
## FF9-style locked-angle camera (Godot 4.3+).
##
## - Fixed pitch/yaw: the view never rotates, so painted decals and set dressing
##   always read exactly as composed.
## - Smooth follow with optional dead zone, velocity look-ahead and level bounds.
## - Fades foreground occluders (pillars, arches, foliage) when they block the player.
## - Optional auto-focus for depth of field so sprites always stay sharp.
##
## Put this script directly on a Camera3D. Assign `target` (normally the Player).

const GROUP: StringName = &"camera_controller"
## Any node in this group (or with an ancestor in it) that the occlusion ray hits
## will have all of its GeometryInstance3D descendants faded out.
const OCCLUDER_GROUP: StringName = &"camera_occluder"
const MAX_OCCLUDER_HITS_PER_RAY: int = 8

@export var target: Node3D

@export_group("Framing")
@export_range(-89.0, -5.0) var pitch_degrees: float = -35.0
@export_range(-180.0, 180.0) var yaw_degrees: float = 0.0
@export var distance: float = 16.0
## Point on the target the camera centers on (e.g. chest height instead of feet).
@export var focus_offset: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var follow_speed: float = 6.0   ## Higher = tighter. 0 or less = locked/snap.

@export_group("Dead Zone")
## The target can move this far (meters, ground plane) before the camera starts following.
@export var dead_zone_radius: float = 0.0

@export_group("Look Ahead")
@export var look_ahead_enabled: bool = true
@export var look_ahead_time: float = 0.35      ## Seconds of target velocity to lead by.
@export var look_ahead_max: float = 2.0        ## Max lead distance in meters.
@export var look_ahead_smoothing: float = 3.0  ## Lower = lazier, more cinematic pan.

@export_group("Bounds")
## Clamp the focus point so the camera never shows past the edge of your art.
@export var use_bounds: bool = false
@export var bounds_min: Vector3 = Vector3(-50.0, -10.0, -50.0)
@export var bounds_max: Vector3 = Vector3(50.0, 10.0, 50.0)

@export_group("Occluder Fade")
@export var occluder_fade_enabled: bool = true
## Physics layer(s) that occluder colliders live on (default: layer 5 "CameraOccluder" = value 16).
@export_flags_3d_physics var occluder_mask: int = 16
@export_range(0.0, 1.0) var occluder_faded_transparency: float = 0.7
@export var occluder_fade_speed: float = 8.0
## Heights above the target's origin to cast rays at (feet, body, head).
@export var occluder_probe_heights: PackedFloat32Array = PackedFloat32Array([0.3, 1.0, 1.6])

@export_group("Depth Of Field")
## If this camera's `attributes` is a CameraAttributesPractical, keep the DOF
## focus band centered on the target so sprites are never blurred.
@export var auto_focus_dof: bool = true
@export var dof_near_margin: float = 4.0
@export var dof_far_margin: float = 6.0

var _focus: Vector3 = Vector3.ZERO        # Smoothed point the camera looks at.
var _look_ahead: Vector3 = Vector3.ZERO   # Smoothed lead offset.
var _last_target_pos: Vector3 = Vector3.ZERO
var _fades: Dictionary = {}               # occluder root Node -> current transparency
var _geometry_cache: Dictionary = {}      # occluder root Node -> Array of GeometryInstance3D


func _ready() -> void:
	add_to_group(GROUP)
	# Follow AFTER the player has moved this physics tick (player priority is 0).
	process_physics_priority = 10
	current = true
	apply_angle()
	snap_to_target()


func _physics_process(delta: float) -> void:
	if target == null:
		return

	var target_focus: Vector3 = _get_target_focus()
	var goal: Vector3 = _apply_dead_zone(target_focus) + _update_look_ahead(delta)
	if use_bounds:
		goal = goal.clamp(bounds_min, bounds_max)

	if follow_speed <= 0.0:
		_focus = goal
	else:
		_focus = _focus.lerp(goal, _smooth_factor(follow_speed, delta))

	_place_camera()
	_update_dof(target_focus)
	_update_occluders(delta)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Re-applies pitch/yaw. Call after changing them at runtime (e.g. camera zones).
func apply_angle() -> void:
	# Node3D's default rotation order is YXZ: yaw first, then pitch. No roll.
	rotation = Vector3(deg_to_rad(pitch_degrees), deg_to_rad(yaw_degrees), 0.0)


## Instantly jump to the target (use on spawn, teleport, scene change).
func snap_to_target() -> void:
	if target == null:
		return
	_last_target_pos = target.global_position
	_look_ahead = Vector3.ZERO
	_focus = _get_target_focus()
	if use_bounds:
		_focus = _focus.clamp(bounds_min, bounds_max)
	_place_camera()


## Horizontal "screen up" direction on the ground plane (y = 0, normalized).
func get_flat_forward() -> Vector3:
	var forward: Vector3 = -global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return Vector3.FORWARD
	return forward.normalized()


## Horizontal "screen right" direction on the ground plane (y = 0, normalized).
func get_flat_right() -> Vector3:
	return get_flat_forward().cross(Vector3.UP)


# ---------------------------------------------------------------------------
# Follow
# ---------------------------------------------------------------------------

func _get_target_focus() -> Vector3:
	return target.global_position + focus_offset


func _place_camera() -> void:
	# The angle never changes, so position is just "focus point, backed off along the view".
	global_position = _focus - (-global_basis.z) * distance


func _apply_dead_zone(target_focus: Vector3) -> Vector3:
	if dead_zone_radius <= 0.0:
		return target_focus
	# Measure only on the ground plane; vertical changes (stairs) follow normally.
	var current_center: Vector3 = _focus - _look_ahead
	var offset := Vector3(target_focus.x - current_center.x, 0.0, target_focus.z - current_center.z)
	var dist: float = offset.length()
	var result := Vector3(current_center.x, target_focus.y, current_center.z)
	if dist > dead_zone_radius:
		result += offset * ((dist - dead_zone_radius) / dist)
	return result


func _update_look_ahead(delta: float) -> Vector3:
	var pos: Vector3 = target.global_position
	if not look_ahead_enabled or delta <= 0.0:
		_last_target_pos = pos
		_look_ahead = Vector3.ZERO
		return _look_ahead

	# Velocity from position change works for any target (player, NPC, cutscene marker).
	var velocity: Vector3 = (pos - _last_target_pos) / delta
	_last_target_pos = pos
	velocity.y = 0.0

	var desired: Vector3 = (velocity * look_ahead_time).limit_length(look_ahead_max)
	_look_ahead = _look_ahead.lerp(desired, _smooth_factor(look_ahead_smoothing, delta))
	return _look_ahead


# ---------------------------------------------------------------------------
# Depth of field
# ---------------------------------------------------------------------------

func _update_dof(target_focus: Vector3) -> void:
	if not auto_focus_dof:
		return
	var attrs := attributes as CameraAttributesPractical
	if attrs == null:
		return
	var d: float = global_position.distance_to(target_focus)
	attrs.dof_blur_far_distance = d + dof_far_margin
	attrs.dof_blur_near_distance = maxf(0.1, d - dof_near_margin)


# ---------------------------------------------------------------------------
# Foreground occluder fading
# ---------------------------------------------------------------------------

func _update_occluders(delta: float) -> void:
	var blocking: Dictionary = {}
	if occluder_fade_enabled and target != null:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		for h: float in occluder_probe_heights:
			_collect_occluders(space, global_position, target.global_position + Vector3(0.0, h, 0.0), blocking)

	for node: Variant in blocking.keys():
		if not _fades.has(node):
			_fades[node] = 0.0

	var t: float = _smooth_factor(occluder_fade_speed, delta)
	var finished: Array = []
	for node: Variant in _fades.keys():
		if not is_instance_valid(node):
			finished.append(node)
			continue
		var goal: float = occluder_faded_transparency if blocking.has(node) else 0.0
		var value: float = lerpf(float(_fades[node]), goal, t)
		if goal == 0.0 and value < 0.01:
			value = 0.0  # Exactly 0 returns the mesh to the cheaper opaque pipeline.
			finished.append(node)
		_fades[node] = value
		_apply_transparency(node as Node, value)

	for node: Variant in finished:
		_fades.erase(node)
		_geometry_cache.erase(node)


func _collect_occluders(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, out: Dictionary) -> void:
	var exclude: Array[RID] = []
	for _i: int in MAX_OCCLUDER_HITS_PER_RAY:
		var query := PhysicsRayQueryParameters3D.create(from, to, occluder_mask, exclude)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return
		exclude.append(hit["rid"])
		var root: Node = _find_occluder_root(hit["collider"] as Node)
		if root != null:
			out[root] = true


func _find_occluder_root(node: Node) -> Node:
	var n: Node = node
	while n != null:
		if n.is_in_group(OCCLUDER_GROUP):
			return n
		n = n.get_parent()
	return null


func _apply_transparency(root: Node, value: float) -> void:
	if root == null:
		return
	if not _geometry_cache.has(root):
		var list: Array = root.find_children("*", "GeometryInstance3D", true, false)
		if root is GeometryInstance3D:
			list.append(root)
		_geometry_cache[root] = list
	for gi: Variant in _geometry_cache[root]:
		if is_instance_valid(gi):
			(gi as GeometryInstance3D).transparency = value


func _smooth_factor(speed: float, delta: float) -> float:
	# Frame-rate independent exponential smoothing.
	if speed <= 0.0:
		return 1.0
	return 1.0 - exp(-speed * delta)
