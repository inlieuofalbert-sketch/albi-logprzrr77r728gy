class_name ProjectedPaint
extends Node
## Projects the painted chunks of a map back onto its blockout (projected-paint
## pipeline, step 4). Reads the capture manifest written by PaintCapture, loads
## each chunk's newest painting (<chunk>_paint_v2.png, else _paint_v1.png; falls back
## to the grey capture if a painting is missing), and gives every blockout mesh the projection shader.
##
## Ctrl+O toggles the paint on/off (to compare against the grey blockout).
## Notes:
##   - Paintings are read straight from the PNGs (editor/dev builds). Exported
##     builds will switch to imported textures later.
##   - The painting is unshaded (its lighting is baked); characters' shadows on the
##     painted floor come later (Locked Game Spec §6 "Lighting").

@export var map_id: String = "sewer_f1_s1"
@export var blockout_path: NodePath
## Newest painting pass first; falls back down the list, then to the grey capture.
@export var paint_suffixes: PackedStringArray = PackedStringArray(["_paint_v2", "_paint_v1"])
@export var enabled: bool = true

const SHADER: Shader = preload("res://shaders/projected_paint.gdshader")

var _material: ShaderMaterial
var _strength: float = 1.0


func _ready() -> void:
	if not enabled:
		return
	var blockout: Node = get_node_or_null(blockout_path)
	if blockout == null:
		push_warning("ProjectedPaint: blockout_path not set.")
		return
	var dir: String = "res://assets/environment/%s/captures" % map_id
	var manifest: Dictionary = _read_manifest(dir.path_join("manifest.json"))
	if manifest.is_empty():
		push_warning("ProjectedPaint: no manifest in %s (capture with Ctrl+P first)." % dir)
		return

	var chunks: Array = manifest["chunks"]
	var fov: float = float(manifest["fov"])
	var size: Array = manifest["image_size"]
	var aspect: float = float(size[0]) / float(size[1])
	var images: Array[Image] = []
	var matrices := PackedFloat32Array()   # mat4 array, column-major, 16 floats per chunk
	var painted: int = 0
	var paint_size := Vector2i.ZERO
	for c: Dictionary in chunks:
		var base: String = String(c["file"]).get_basename()
		var img: Image = null
		for suffix: String in paint_suffixes:
			img = _load_image(dir.path_join(base + suffix + ".png"))
			if img != null:
				break
		if img != null:
			painted += 1
		else:
			img = _load_image(dir.path_join(String(c["file"])))
		if img == null:
			push_warning("ProjectedPaint: missing image for %s" % base)
			continue
		if paint_size == Vector2i.ZERO:
			paint_size = img.get_size()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_size() != paint_size:
			img.resize(paint_size.x, paint_size.y, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		images.append(img)
		var vp: Projection = _view_projection(c, fov, aspect)
		for col: Vector4 in [vp.x, vp.y, vp.z, vp.w]:
			matrices.append_array(PackedFloat32Array([col.x, col.y, col.z, col.w]))
	if images.is_empty():
		return

	var tex := Texture2DArray.new()
	tex.create_from_images(images)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("paints", tex)
	_material.set_shader_parameter("proj", matrices)
	_material.set_shader_parameter("chunk_count", images.size())

	var meshes: int = _apply(blockout)
	print("ProjectedPaint: %d chunks (%d painted) on %d blockout meshes" % [images.size(), painted, meshes])


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _material != null and key != null and key.pressed and not key.echo and key.keycode == KEY_O and key.ctrl_pressed:
		_strength = 0.0 if _strength > 0.5 else 1.0
		_material.set_shader_parameter("paint_strength", _strength)
		get_viewport().set_input_as_handled()


## Gives every visible blockout mesh the projection material, remembering its
## original grey colour as the fallback for surfaces no chunk covers.
func _apply(node: Node) -> int:
	var count: int = 0
	for child: Node in node.get_children():
		var mi := child as MeshInstance3D
		if mi != null and mi.mesh != null:
			var fallback := Color(0.5, 0.5, 0.5)
			var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
			if mat != null:
				fallback = mat.albedo_color if mat.albedo_texture == null else Color(0.55, 0.55, 0.55)
			mi.material_override = _material
			mi.set_instance_shader_parameter("fallback_color", fallback)
			count += 1
		count += _apply(child)
	return count


static func _view_projection(c: Dictionary, fov: float, aspect: float) -> Projection:
	var o: Array = c["origin"]
	var bx: Array = c["basis_x"]
	var by: Array = c["basis_y"]
	var bz: Array = c["basis_z"]
	var basis := Basis(Vector3(bx[0], bx[1], bx[2]), Vector3(by[0], by[1], by[2]), Vector3(bz[0], bz[1], bz[2]))
	var cam := Transform3D(basis, Vector3(o[0], o[1], o[2]))
	var projection: Projection = Projection.create_perspective(fov, aspect, 0.05, 4000.0)
	return projection * Projection(cam.affine_inverse())


static func _read_manifest(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}


static func _load_image(path: String) -> Image:
	var global: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(global):
		return null
	var img := Image.load_from_file(global)
	return img
