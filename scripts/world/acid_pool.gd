class_name AcidPool
extends Node3D
## Lingering Acid (Acid Vat trait): a short-lived puddle that burns vermin
## standing in it. Ignores armor. Numbers [DEFAULT].

const RADIUS: float = 1.5
const LIFETIME: float = 3.0
const DPS: float = 3.0

var _age: float = 0.0
var _tick: float = 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = RADIUS
	mesh.bottom_radius = RADIUS
	mesh.height = 0.03
	disc.mesh = mesh
	disc.position.y = 0.04
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.6, 1.0, 0.2, 0.45)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = _mat
	disc.layers = 2
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	_mat.albedo_color.a = 0.45 * clampf((LIFETIME - _age) / 0.8, 0.0, 1.0)
	_tick += delta
	if _tick < 0.5:
		return
	for node: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := node as Vermin
		if v == null or v.is_dead() or v.flying:
			continue
		if Vector2(v.global_position.x - global_position.x, v.global_position.z - global_position.z).length() <= RADIUS:
			v.take_damage(DPS * _tick, "acid")
	_tick = 0.0
