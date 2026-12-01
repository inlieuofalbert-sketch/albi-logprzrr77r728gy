class_name SurgeEntrance
extends Marker3D
## A sewer grate / drain where vermin climb up from the lower floors during a
## surge. Placeholder look: dark disc + label (ChatGPT environment paint later).

const GROUP: StringName = &"surge_entrance"

@export var display_name: String = "Sewer grate"
@export var spawn_jitter: float = 1.0
## Placeholder disc + label. Off once the map's painting shows the drain.
@export var show_marker: bool = false


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if not show_marker:
		return
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.2
	mesh.bottom_radius = 1.2
	mesh.height = 0.04
	disc.mesh = mesh
	disc.position.y = 0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.07, 0.06)
	disc.material_override = mat
	add_child(disc)

	var label := Label3D.new()
	label.text = "%s ▼" % display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 28
	label.pixel_size = 0.004
	label.outline_size = 6
	label.modulate = Color(0.9, 0.75, 0.55)
	label.position.y = 0.8
	add_child(label)


func spawn_point() -> Vector3:
	var offset := Vector2(randf_range(-spawn_jitter, spawn_jitter), randf_range(-spawn_jitter, spawn_jitter))
	return global_position + Vector3(offset.x, 0.1, offset.y)
