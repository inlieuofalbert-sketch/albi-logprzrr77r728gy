class_name SewerBlockout
extends Node3D
## Grey-box blockout of a sewer map section, built from a list of boxes in code
## (easy to edit, no hand-placed scene nodes). This is the REAL collision and
## pathfinding, and the shapes ChatGPT paints over (projected-paint pipeline,
## Locked Game Spec §6).
##
## Colour code in captures (so ChatGPT can read the layout):
##   floor = light grey stone · walls = warm brick red · curbs/arches = pale stone
##   water = blue · drains/grates = near black · pillars/buttresses = dark brick
## Floors carry a faint 2 m slab grid and walls a brick-course grid (world-aligned),
## so every capture shows true perspective and neighbouring chunks line up.
##
## Cutaway rule (FF9 style): the camera looks north (-Z). Walls on the camera side
## (south) have collision but NO mesh, so they never block the view.
##
## Must be a child of the NavigationRegion3D so the navmesh bakes from it.
## Section 1 [DEFAULT layout]: the Garden Chamber (40×40 m, x -20..20) + the start
## of the East Avenue, a 20 m wide sewer avenue running east to x = 100.

const GROUP: StringName = &"blockout"

const WALL_H: float = 6.0
const CURB_H: float = 0.4

var _mats: Dictionary = {}


func _enter_tree() -> void:
	add_to_group(GROUP)
	_build()


## Areas the paintings must cover (x/z rects), captured region by region.
func get_paint_regions() -> Dictionary:
	return {
		# The north edge is pushed past the back wall by wall_height / tan(19°) ≈ 17 m:
		# that's how far the locked camera's top edge sees when Will stands at the
		# wall, so the full wall up to its top is always painted.
		"chamber": Rect2(Vector2(-20.0, -38.0), Vector2(40.0, 58.0)),
		"avenue": Rect2(Vector2(20.0, -28.0), Vector2(80.0, 38.0)),
	}


func _build() -> void:
	_mats = {
		"floor": _mat(Color(0.62, 0.64, 0.66), _grid_texture(2, Color(0.5, 0.52, 0.54)), 0.5),
		"wall": _mat(Color(0.62, 0.36, 0.28), _brick_texture(), 1.0),
		"stone": _mat(Color(0.78, 0.74, 0.66)),
		"water": _mat(Color(0.22, 0.5, 0.62)),
		"dark": _mat(Color(0.07, 0.07, 0.08)),
		"pillar": _mat(Color(0.48, 0.27, 0.21)),
	}

	# --- Garden Chamber: x -20..20, z -20..20 --------------------------------
	_box("ChamberFloor", Vector3(0, -0.5, 0), Vector3(40, 1, 40), "floor")
	# North (back) wall with a big arched outflow in the middle.
	_box("ChamberWallN_L", Vector3(-12.5, WALL_H / 2, -20.5), Vector3(15, WALL_H, 1), "wall")
	_box("ChamberWallN_R", Vector3(12.5, WALL_H / 2, -20.5), Vector3(15, WALL_H, 1), "wall")
	_box("ChamberArchTop", Vector3(0, 4.75, -20.5), Vector3(10, 2.5, 1), "stone")
	_box("ChamberArchOutflow", Vector3(0, 1.75, -21.5), Vector3(8, 3.5, 1), "dark")      # dark tunnel mouth
	# Grate bars across the dark outflow (thin dark-brick bars, not a solid panel).
	for i: int in 7:
		_box("ChamberArchBar_%d" % i, Vector3(-3.0 + i * 1.0, 1.75, -20.9), Vector3(0.15, 3.5, 0.15), "pillar", false)
	_box("ChamberArchSill", Vector3(0, 0.2, -20.2), Vector3(8, 0.4, 0.6), "stone")
	# Stone jambs close the 1 m gaps between the outflow and the wall halves.
	_box("ChamberArchJambL", Vector3(-4.5, 1.75, -20.5), Vector3(1, 3.5, 1), "stone")
	_box("ChamberArchJambR", Vector3(4.5, 1.75, -20.5), Vector3(1, 3.5, 1), "stone")
	# West wall (full) with a water channel along it.
	_box("ChamberWallW", Vector3(-20.5, WALL_H / 2, 0), Vector3(1, WALL_H, 42), "wall")
	_channel("ChamberChannelW", -18.5, -19.0, 19.0, true)
	# East wall: openings to the East Avenue (z -10..10).
	_box("ChamberWallE_N", Vector3(20.5, WALL_H / 2, -15.25), Vector3(1, WALL_H, 10.5), "wall")
	_box("ChamberWallE_S", Vector3(20.5, WALL_H / 2, 15.25), Vector3(1, WALL_H, 10.5), "wall")
	_box("AvenueArchTop", Vector3(20.5, 5.0, 0), Vector3(1.2, 2.0, 20), "stone")
	# Corner buttresses and wall pillars (dark brick).
	for z: float in [-12.0, 0.0, 12.0]:
		_box("ChamberPillarW_%d" % int(z), Vector3(-19.6, WALL_H / 2, z), Vector3(1.0, WALL_H, 1.4), "pillar")
	for x: float in [-14.0, -6.0, 6.0, 14.0]:
		_box("ChamberPillarN_%d" % int(x), Vector3(x, WALL_H / 2, -19.6), Vector3(1.4, WALL_H, 1.0), "pillar")
	# Floor drains (dark discs, visual only) at the surge entrances.
	_disc("DrainNW", Vector3(-16, 0.01, -14), 1.2)
	_disc("DrainNE", Vector3(16, 0.01, -14), 1.2)
	_disc("DrainS", Vector3(-2, 0.01, 17), 1.2)
	# Cutaway south side: collision only.
	_box("ChamberCutawayS", Vector3(0, WALL_H / 2, 20.5), Vector3(42, WALL_H, 1), "", true, false)

	# --- East Avenue: x 20..100, z -10..10 -----------------------------------
	_box("AvenueFloor", Vector3(60, -0.5, 0), Vector3(80, 1, 20), "floor")
	_box("AvenueWallN", Vector3(60, WALL_H / 2, -10.5), Vector3(80, WALL_H, 1), "wall")
	_channel("AvenueChannelN", -8.5, 21.0, 99.0, false)
	for x: float in [32.0, 44.0, 56.0, 68.0, 80.0, 92.0]:
		_box("AvenueButtress_%d" % int(x), Vector3(x, WALL_H / 2, -9.6), Vector3(1.6, WALL_H, 1.0), "pillar")
	# Side alcove with a grate halfway along (future side passage).
	_box("AvenueAlcove", Vector3(62, 1.75, -11.2), Vector3(6, 3.5, 0.6), "dark")
	_disc("AvenueDrain", Vector3(74, 0.01, 5), 1.2)
	# End wall for now (the avenue continues in section 2).
	_box("AvenueEndWall", Vector3(100.5, WALL_H / 2, 0), Vector3(1, WALL_H, 22), "wall")
	_box("AvenueCutawayS", Vector3(60, WALL_H / 2, 10.5), Vector3(80, WALL_H, 1), "", true, false)


## A water channel 3 m wide running along X (horizontal=false) or Z (horizontal=true)
## with pale stone curbs that keep walkers out of the water.
func _channel(node_name: String, center: float, from: float, to: float, along_z: bool) -> void:
	var length: float = to - from
	var mid: float = (from + to) * 0.5
	if along_z:
		_box(node_name + "_Water", Vector3(center, 0.01, mid), Vector3(2.4, 0.02, length), "water", false)
		_box(node_name + "_Curb", Vector3(center + 1.4, CURB_H / 2, mid), Vector3(0.4, CURB_H, length), "stone")
	else:
		_box(node_name + "_Water", Vector3(mid, 0.01, center), Vector3(length, 0.02, 2.4), "water", false)
		_box(node_name + "_Curb", Vector3(mid, CURB_H / 2, center + 1.4), Vector3(length, CURB_H, 0.4), "stone")
	# Invisible blocker over the water so the navmesh never routes through it.
	if along_z:
		_box(node_name + "_Block", Vector3(center, 1.0, mid), Vector3(2.4, 2.0, length), "", true, false)
	else:
		_box(node_name + "_Block", Vector3(mid, 1.0, center), Vector3(length, 2.0, 2.4), "", true, false)


func _box(node_name: String, pos: Vector3, size: Vector3, mat_key: String,
		collide: bool = true, visible_mesh: bool = true) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	if visible_mesh and mat_key != "":
		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		box.material = _mats[mat_key]
		mesh_inst.mesh = box
		mesh_inst.layers = 1
		body.add_child(mesh_inst)
	if collide:
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)


func _disc(node_name: String, pos: Vector3, radius: float) -> void:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.02
	cyl.material = _mats["dark"]
	mesh_inst.mesh = cyl
	mesh_inst.position = pos
	add_child(mesh_inst)


static func _mat(color: Color, texture: Texture2D = null, scale: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.95
	if texture == null:
		m.albedo_color = color
	else:
		m.albedo_color = Color.WHITE
		m.albedo_texture = texture
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true     # Grid lines continue across boxes and chunks.
		m.uv1_scale = Vector3.ONE * scale
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


## Light grey slab with a darker joint line around it (one tile = 1/scale metres).
static func _grid_texture(_unused: int, line: Color) -> ImageTexture:
	var size: int = 128
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	img.fill(Color(0.62, 0.64, 0.66))
	for i: int in size:
		for t: int in 3:
			img.set_pixel(i, t, line)
			img.set_pixel(t, i, line)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Brick courses: 0.5 m rows of 0.5 m bricks, offset every other row (1 tile = 1 m).
static func _brick_texture() -> ImageTexture:
	var size: int = 128
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	img.fill(Color(0.62, 0.36, 0.28))
	var mortar := Color(0.45, 0.27, 0.22)
	for y: int in size:
		for x: int in size:
			var row: int = int(y / 64.0)
			var bx: int = (x + (32 if row % 2 == 1 else 0)) % 64
			if y % 64 < 3 or bx < 3:
				img.set_pixel(x, y, mortar)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
