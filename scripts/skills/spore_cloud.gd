class_name SporeCloud
extends Node3D
## Will's Spore Cloud (F8): a lingering disc that keeps slowing vermin inside it.

var radius: float = 3.5
var lifetime: float = 6.0
var slow_mult: float = 0.4

var _age: float = 0.0
var _tick: float = 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.6
	disc.mesh = mesh
	disc.position.y = 0.3
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.7, 0.85, 0.45, 0.28)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.material_override = _mat
	disc.layers = 2
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	_mat.albedo_color.a = 0.28 * clampf((lifetime - _age) / 1.0, 0.0, 1.0)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	for node: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := node as Vermin
		if v == null or v.is_dead():
			continue
		if Vector2(v.global_position.x - global_position.x, v.global_position.z - global_position.z).length() <= radius:
			v.apply_slow(slow_mult, 0.5)
