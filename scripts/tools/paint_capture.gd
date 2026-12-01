class_name PaintCapture
extends Node
## Renders the blockout in screen-sized CHUNKS from the exact game camera angle,
## for ChatGPT to paint over (Locked Game Spec §6, step 2 "Capture").
##
## Press Ctrl+P while the game runs. For every chunk it writes:
##   res://assets/environment/<map_id>/captures/<map_id>_<region>_rR_cC.png  (grey blockout render)
##   res://assets/environment/<map_id>/captures/manifest.json           (each chunk's camera)
## Chunks overlap by `overlap` so neighbouring paintings can be blended without seams.
## Gameplay objects (Will, plants, creep, Hearts, markers) are hidden while capturing:
## only the permanent architecture is painted. The manifest is what the projection
## step uses later to put each painting back exactly where it was captured.

@export var map_id: String = "sewer_f1_s1"
@export var camera_path: NodePath
@export var blockout_path: NodePath
@export var image_size: Vector2i = Vector2i(1920, 1080)
@export_range(0.0, 0.6) var overlap: float = 0.2
## Which blockout regions to capture (see SewerBlockout.get_paint_regions()).
@export var regions: PackedStringArray = PackedStringArray(["chamber"])
## 1.0 = each chunk is exactly one game screen. Higher = each chunk covers more
## ground (fewer paintings) but the painting is stretched more on screen.
@export_range(1.0, 2.0) var capture_scale: float = 1.25
## Nodes hidden during capture (gameplay layer).
@export var hide_paths: Array[NodePath] = []

var _busy: bool = false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_P and key.ctrl_pressed:
		get_viewport().set_input_as_handled()
		if not _busy:
			capture_all()


func capture_all() -> void:
	var cam: CameraController = get_node_or_null(camera_path) as CameraController
	var blockout: SewerBlockout = get_node_or_null(blockout_path) as SewerBlockout
	if cam == null or blockout == null:
		push_warning("PaintCapture: set camera_path and blockout_path.")
		return
	_busy = true
	var out_dir: String = "res://assets/environment/%s/captures" % map_id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	GardenNetwork.log_event("Capturing paint chunks... (game hidden for a moment)", Color(0.8, 0.9, 1.0))

	# Hide gameplay layer.
	var hidden: Array = []
	for p: NodePath in hide_paths:
		var n: Node3D = get_node_or_null(p) as Node3D
		if n != null and n.visible:
			n.visible = false
			hidden.append(n)

	# Off-screen viewport + camera with the game camera's exact lens and angle.
	var vp := SubViewport.new()
	vp.size = image_size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var shot := Camera3D.new()
	shot.fov = cam.fov
	shot.near = cam.near
	shot.far = cam.far
	shot.cull_mask = 1          # World layer only: no sprites.
	vp.add_child(shot)
	shot.rotation = Vector3(deg_to_rad(cam.pitch_degrees), deg_to_rad(cam.yaw_degrees), 0.0)
	shot.current = true

	var distance: float = cam.distance * capture_scale
	var chunks: Array = []
	var all_regions: Dictionary = blockout.get_paint_regions()
	for region: String in regions:
		if not all_regions.has(region):
			push_warning("PaintCapture: unknown region '%s'" % region)
			continue
		for c: Dictionary in _plan_chunks(cam, all_regions[region], distance):
			c["region"] = region
			chunks.append(c)
	var manifest: Dictionary = {
		"map_id": map_id,
		"image_size": [image_size.x, image_size.y],
		"fov": cam.fov,
		"pitch_degrees": cam.pitch_degrees,
		"yaw_degrees": cam.yaw_degrees,
		"distance": distance,
		"capture_scale": capture_scale,
		"overlap": overlap,
		"chunks": [],
	}
	for c: Dictionary in chunks:
		var focus: Vector3 = c["focus"]
		shot.global_position = focus - (-shot.global_basis.z) * distance
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = vp.get_texture().get_image()
		var file_name: String = "%s_%s_r%d_c%d.png" % [map_id, c["region"], int(c["row"]), int(c["col"])]
		img.save_png(ProjectSettings.globalize_path(out_dir.path_join(file_name)))
		var t: Transform3D = shot.global_transform
		(manifest["chunks"] as Array).append({
			"file": file_name,
			"region": c["region"],
			"row": c["row"],
			"col": c["col"],
			"focus": [focus.x, focus.y, focus.z],
			"origin": [t.origin.x, t.origin.y, t.origin.z],
			"basis_x": [t.basis.x.x, t.basis.x.y, t.basis.x.z],
			"basis_y": [t.basis.y.x, t.basis.y.y, t.basis.y.z],
			"basis_z": [t.basis.z.x, t.basis.z.y, t.basis.z.z],
		})

	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(out_dir.path_join("manifest.json")), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(manifest, "  "))
		f.close()

	vp.queue_free()
	for n: Node3D in hidden:
		n.visible = true
	_busy = false
	var msg: String = "Saved %d paint chunks to %s" % [chunks.size(), out_dir]
	print(msg)
	GardenNetwork.log_event(msg, Color(0.6, 1.0, 0.6))


## Grid of focus points covering `bounds` (x/z), spaced so neighbouring chunks
## overlap by `overlap` of the visible ground area. The visible ground is not
## centred on the focus point (the camera looks down at an angle), so the
## near/far edges are computed from the lens and pitch.
func _plan_chunks(cam: CameraController, bounds: Rect2, distance: float) -> Array:
	var pitch: float = deg_to_rad(-cam.pitch_degrees)            # positive = looking down
	var half_v: float = deg_to_rad(cam.fov) * 0.5
	var aspect: float = float(image_size.x) / float(image_size.y)
	var height: float = distance * sin(pitch) + cam.focus_offset.y
	var behind: float = distance * cos(pitch)                # camera sits this far +z of the focus
	# Ground hits relative to the focus point (+z = toward the camera / screen bottom).
	var z_near: float = behind - height / tan(pitch + half_v)
	var z_far: float = behind - height / tan(maxf(0.05, pitch - half_v))
	var depth: float = z_near - z_far
	var width: float = 2.0 * distance * tan(half_v) * aspect  # at the focus line
	var step_x: float = maxf(2.0, width * (1.0 - overlap))
	var step_z: float = maxf(2.0, depth * (1.0 - overlap))

	var xs: Array = _steps(bounds.position.x + width * 0.5, bounds.end.x - width * 0.5, step_x)
	var zs: Array = _steps(bounds.position.y - z_far, bounds.end.y - z_near, step_z)
	var chunks: Array = []
	for r: int in zs.size():
		for c: int in xs.size():
			chunks.append({"row": r, "col": c, "focus": Vector3(float(xs[c]), cam.focus_offset.y, float(zs[r]))})
	return chunks


## Evenly spaced values from `a` to `b` (inclusive), no further apart than `max_step`.
static func _steps(a: float, b: float, max_step: float) -> Array:
	if b <= a:
		return [(a + b) * 0.5]
	var n: int = ceili((b - a) / max_step)
	var out: Array = []
	for i: int in n + 1:
		out.append(lerpf(a, b, float(i) / float(n)))
	return out
