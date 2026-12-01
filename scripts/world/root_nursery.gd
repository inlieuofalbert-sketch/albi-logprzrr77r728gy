class_name RootNursery
extends Node3D
## A Root Nursery structure (built in Garden Edit Mode, tool 5). Joins the root
## network as a NURSERY node and registers its production queue with PlantLab.
## Pauses (keeps progress) while disconnected from every Heart.
## In the vertical slice vermin can't damage it [SLICE].
## Placeholder look: brown dome + bud; label shows what's growing.

var uid: int = 0
var display_name: String = ""

var _label: Label3D
var _bud: MeshInstance3D
var _bud_mat: StandardMaterial3D


func _ready() -> void:
	uid = GardenNetwork.add_node(GardenNetwork.NodeKind.NURSERY)
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		world.register_node(uid, global_position, 0.0, false)
		var link: int = world.find_link_target(global_position, uid)
		if link != 0:
			GardenNetwork.connect_nodes(link, uid)
	display_name = PlantLab.register_nursery(uid, self)
	_build_visual()


func _process(_delta: float) -> void:
	var queue: Array = PlantLab.get_queue(uid)
	var paused: bool = PlantLab.is_nursery_paused(uid)
	var text: String = display_name
	if paused:
		text += "\n⏸ Paused: not connected"
		_label.modulate = Color(1.0, 0.75, 0.3)
	elif not queue.is_empty():
		var item: Dictionary = queue[0]
		var form: UnitFormData = PlantLab.catalog.forms.get(String(item["form_id"]))
		text += "\nGrowing %s  %ds" % [form.display_name, ceili(float(item["remaining"]))]
		_label.modulate = Color(0.7, 1.0, 0.7)
	else:
		text += "\nIdle (press L)"
		_label.modulate = Color.WHITE
	_label.text = text
	# The bud swells while something grows.
	var grow: float = 0.0
	if not queue.is_empty():
		var head: Dictionary = queue[0]
		grow = 1.0 - float(head["remaining"]) / maxf(0.01, float(head["total"]))
	_bud.scale = Vector3.ONE * lerpf(0.6, 1.3, grow)
	_bud_mat.albedo_color = Color(0.5, 0.5, 0.5) if paused else Color(0.9, 0.4, 0.6)


func _build_visual() -> void:
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.9
	sphere.height = 0.9
	sphere.is_hemisphere = true
	dome.mesh = sphere
	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color(0.42, 0.28, 0.18)
	dome.material_override = dome_mat
	add_child(dome)

	_bud = MeshInstance3D.new()
	var bud_mesh := SphereMesh.new()
	bud_mesh.radius = 0.28
	bud_mesh.height = 0.6
	_bud.mesh = bud_mesh
	_bud_mat = StandardMaterial3D.new()
	_bud.material_override = _bud_mat
	_bud.position.y = 0.95
	add_child(_bud)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 28
	_label.pixel_size = 0.004
	_label.outline_size = 6
	_label.position.y = 1.8
	add_child(_label)
