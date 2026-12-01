class_name SunShaft
extends Marker3D
## A spot where sunlight reaches the sewer (a grate or crack to the surface).
## Will can grow ivy here in Garden Edit Mode; connected ivy feeds nature energy
## to the network (+2/min day, +1/min night). Placed by the level designer.

const GROUP: StringName = &"sun_shaft"
const BEAM_SHADER: Shader = preload("res://shaders/light_shaft.gdshader")

var ivy_uid: int = 0
var _ivy: MeshInstance3D


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	# Soft light beam: a camera-facing quad that fades out toward the floor and the
	# edges (no hard cylinder). Looks like the light shafts painted in the plates.
	var beam := MeshInstance3D.new()
	var quad := QuadMesh.new()
	# Look B: cold daylight falling from the street grates (data/look.json).
	var w: float = float(Look.shaft("width", 2.2))
	var h: float = float(Look.shaft("height", 7.0))
	quad.size = Vector2(w, h)
	beam.mesh = quad
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = BEAM_SHADER
	var c: Variant = Look.shaft("color", null)
	if c is Array:
		beam_mat.set_shader_parameter("color", Color(float(c[0]), float(c[1]), float(c[2])))
	beam_mat.set_shader_parameter("strength", float(Look.shaft("strength", 0.35)))
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = h * 0.5
	add_child(beam)

	# Ivy column, hidden until grown.
	_ivy = MeshInstance3D.new()
	var ivy_mesh := CylinderMesh.new()
	ivy_mesh.top_radius = 0.12
	ivy_mesh.bottom_radius = 0.3
	ivy_mesh.height = 4.0
	_ivy.mesh = ivy_mesh
	_ivy.position.y = 2.0
	_ivy.visible = false
	add_child(_ivy)


func show_ivy(material: Material) -> void:
	_ivy.visible = true
	_ivy.material_override = material
