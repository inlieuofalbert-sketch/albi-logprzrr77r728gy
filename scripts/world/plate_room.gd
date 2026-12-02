class_name PlateRoom
extends Node3D
## FF9-style "plate" screen: one finished painting (the plate) is the whole
## background, seen from one fixed camera, and invisible walkable floors are fitted
## to it. Art first, collision second, the way FF9 built its rooms.
##
## Put this node under the NavigationRegion3D (so the nav bake sees its floors).
## Everything comes from a JSON file (see assets/environment/plates/*.json):
##   image   : plate PNG, same folder as the JSON
##   camera  : pitch_deg, fov_deg (vertical, of the plate), distance, focus [x,y,z]
##   walk    : list of {name, points: [[px, py, height], ...]} traced on the plate
##             in image pixels; every point is projected from the plate camera onto
##             the plane y = height, so stairs are just polygons with mixed heights
##   markers : {node path relative to the scene root: [px, py, height]} to move
##             Hearts, surge entrances, the player spawn onto the plate
##   remove  : [node paths] taken out of this screen before they start (e.g. the
##             second test Heart: Grove Hearts are rare)
##   segment_images : (optional) {"<copy index>": "file.png"} swaps in a variant
##             segment (nest breach, stairs, gate...). Variants keep the same bands
##             and edges, so the floors, water mask and front layer still fit.
##   segment_fronts : (optional) {"<copy>": "file.png"} foreground layer for a variant
##   segment_walk : (optional) {"<copy>": [walk areas]} replaces "walk" for that copy
##             (e.g. the walkway around a stairwell)
##   segment_water : (optional) {"<copy>": [rects]} replaces "water" for that copy
##   nests   : (optional) [{entrance: node path, hp, hole: [x, y, wall_base_y, segment]}]
##             a destroyable Vermin Nest in front of a painted breach; its
##             SurgeEntrance stops spawning when it falls. `hole` places the glow.
##   exits   : (optional) [{name, segment, rect: [x0,y0,x1,y1] plate px, message,
##             unlocked_by?, open_message?}]; open_message shows once unlocked.
##   nests   : (optional) [{entrance, hp, hole: [x, y, base_y, segment], side}]
##   exits[].to : (optional) {floor: "b2f_tunnel.json", spawn: [x, y, h, seg]} travels to
##             another floor (fade). "locked": true exits only travel once unlocked.
##   packs   : (optional) [{type, at: [x, y, h, seg], count, spread}] vermin that guard a spot.
##   boss    : (optional) {type, hp, segment, spawn: [x, y, h], gate: [x, y, base_y],
##             open_image, open_message, defeat_message, unlocks: [exit names]}.
##             The lair (segment_images[segment]) opens once every nest is gone.
##             walking into the rect shows the message (stairs, gates...)
##   front_image : (optional) same-size PNG with only the foreground (railing,
##             parapet) opaque; drawn IN FRONT of characters (layered plate)
##   markers may add a 4th value: which side-by-side copy (segment) they sit in
##   water   : (optional) [[x0, y0, x1, y1], ...] plate-pixel rectangles that are
##             water; they get animated ripples, shimmer and sparkles
##             (shaders/plate_backdrop.gdshader). "flow": +1 east / -1 west.
##
##   repeat  : (optional) how many copies of the plate sit side by side (long
##             tunnels). With repeat > 1 or "projection": "ortho" the camera is
##             orthographic and scrolls left/right with the player; the plate is
##             drawn as world-space quads far behind everything (exact for ortho).
##
## When enabled it removes the old blockout (and its projected paint), fixes the
## camera, and shows the plate behind the 3D world.
## Ctrl+K toggles the floor debug view (green = walkable).

@export_file("*.json") var plate_file: String = "res://assets/environment/plates/b1f_tunnel.json"
@export var enabled: bool = true
@export var remove_paths: Array[NodePath] = [NodePath("../SewerBlockout")]
@export var camera_path: NodePath = NodePath("../../CameraController")
@export var environment_path: NodePath = NodePath("../../WorldEnvironment")

const FLOOR_THICKNESS: float = 0.2
const MASK_PX_PER_M: float = 8.0
const BACKDROP_SHADER: Shader = preload("res://shaders/plate_backdrop.gdshader")
const FRONT_SHADER: Shader = preload("res://shaders/plate_front.gdshader")
const LAYOUT_PATH := "res://data/layout.json"   ## which B1F layout Albie mode loads
const BACKDROP_DISTANCE: float = 400.0   # ortho plate quads sit this far behind the camera's focus
const FRONT_DISTANCE: float = 1.0        # foreground layer: just in front of the camera

## Top-down mask of the walkable floor (white = walkable), for effects that must
## stay on the floor (creep). Null when no plate is active.
static var instance: PlateRoom          ## the floor Will is on (camera, clamping, exits)
static var floors: Dictionary = {}      ## plate_file -> PlateRoom (floors loaded so far)
static var walk_mask: ImageTexture
static var walk_mask_rect: Rect2

var _data: Dictionary = {}
var _img_size := Vector2(1672.0, 941.0)
var _cam_xform := Transform3D.IDENTITY
var _fov: float = 32.0
var _debug_meshes: Array[MeshInstance3D] = []
var _bg_layer: CanvasLayer
var _bg_rect: TextureRect
var _player: Node3D
var _walk_polys: Array[PackedVector2Array] = []   # walkable areas, world xz
var _ortho: bool = false
var _ortho_size: float = 24.0
var _repeat: int = 1
var _seg_width: float = 0.0     # world width of one plate copy (ortho)
var _cam: Camera3D
var _scroll_min_x: float = 0.0
var _scroll_max_x: float = 0.0
## Albie mode: he can't walk, so A/D (or the arrows) pan the camera along the
## tunnel; Space snaps it back to him.
const PAN_SPEED: float = 22.0   ## [DEFAULT] metres per second
var _pan: float = 0.0
var _bg_mats: Dictionary = {}       # segment -> ShaderMaterial of its plate quad
var _unlocked: Dictionary = {}      # names unlocked by beating bosses ("lair", exits)
var _shake: float = 0.0
var _boss: Vermin
var _primary: bool = false      # the first floor (Grove Heart, creep mask)
var _traveling: bool = false


func _ready() -> void:
	if not enabled:
		return
	if instance == null:
		instance = self
		_primary = true
	# Albie mode: data/layout.json picks which B1F layout loads (the two-screen
	# feeding chamber, or the old eight-screen tunnel).
	if Scope.on("albie") and plate_file.get_file() == "b1f_tunnel.json":
		var pick: String = String(DataFile.load_json(LAYOUT_PATH).get("b1f", ""))
		if pick != "":
			plate_file = plate_file.get_base_dir().path_join(pick)
	floors[plate_file] = self
	_data = _read_json(plate_file)
	if _data.is_empty():
		push_warning("PlateRoom: could not read %s" % plate_file)
		return
	# The old blockout's parent is still setting up its children, so the node itself
	# can't be removed here; empty it instead (before the nav bake and ProjectedPaint).
	for p: NodePath in remove_paths:
		var n: Node = get_node_or_null(p)
		if n != null:
			for c: Node in n.get_children():
				n.remove_child(c)
				c.free()
			if n is Node3D:
				(n as Node3D).visible = false
	var tex: Texture2D = _load_texture(plate_file.get_base_dir().path_join(String(_data["image"])))
	if tex != null:
		_img_size = Vector2(tex.get_size())
	_setup_camera_math()
	var floors: int = _build_floors()
	_build_walk_mask()
	_build_path_grid()
	_setup_background(tex)
	# Move markers now: every later node (Hearts, entrances, player) is already in the
	# tree but not ready yet, so Hearts register their creep at the plate position.
	_place_markers()
	# After every node is ready: lock the camera.
	_finish.call_deferred()
	if _primary:
		PlayerProgress.revived.connect(_on_will_revived)
	print("PlateRoom: %s, %d walkable areas, plate %dx%d" % [plate_file.get_file(), floors, _img_size.x, _img_size.y])


func _finish() -> void:
	if instance == self:
		_take_camera()
	# One-path plate screens need no pathfinding (and the navmesh bake doesn't
	# cover very long tunnels): the player walks straight to the clicked spot and
	# closest_walkable() keeps them on the traced floor.
	if _player != null and "nav_agent" in _player:
		_player.set("nav_agent", null)
	var root: Node = get_tree().current_scene
	_spawn_nests(root)
	_spawn_packs()
	if not _primary:
		return
	# Old ProjectedPaint / PaintCapture belong to the removed blockout.
	for name: String in ["ProjectedPaint", "PaintCapture"]:
		var old: Node = root.get_node_or_null(name)
		if old != null:
			old.process_mode = Node.PROCESS_MODE_DISABLED


## Point the scene camera at this floor.
func _take_camera() -> void:
	var cam := get_node_or_null(camera_path) as Camera3D
	if cam != null:
		if "target" in cam:
			cam.set("target", null)
		cam.attributes = null
		cam.global_transform = _cam_xform
		cam.set_physics_process(false)
		_cam = cam
		if _ortho:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = _ortho_size
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
			cam.far = BACKDROP_DISTANCE + 200.0
			_scroll_camera(10.0)   # start centred on the player, no slide-in
		else:
			cam.fov = _fov
			get_viewport().size_changed.connect(_fit_aspect.bind(cam))
			_fit_aspect(cam)


func _place_markers() -> void:
	var markers: Dictionary = _data.get("markers", {})
	var root: Node = get_tree().current_scene if get_tree().current_scene != null else owner
	if root == null:
		root = get_parent().get_parent()
	_player = root.get_node_or_null(String(_data.get("player_path", "Actors/Player"))) as Node3D
	for path: String in _data.get("remove", []):
		var gone: Node = root.get_node_or_null(path)
		if gone != null:
			gone.get_parent().remove_child(gone)
			gone.queue_free()
	for path: String in markers:
		var n := root.get_node_or_null(path) as Node3D
		var m: Array = markers[path]
		if n == null:
			push_warning("PlateRoom: marker node %s not found" % path)
			continue
		var seg: int = int(m[3]) if m.size() > 3 else 0
		n.global_position = image_to_world(Vector2(m[0], m[1]), float(m[2]), seg)


## Plates have no walls, so keep the player on the traced walkable floor: if
## they step off every walk polygon, put them back on the closest edge point.
func _physics_process(delta: float) -> void:
	if _player == null or not is_inside_tree() or instance != self or _traveling:
		return
	var pos: Vector3 = _player.global_position
	var p2 := Vector2(pos.x, pos.z)
	var c2: Vector2 = closest_walkable(p2)
	# (Far off this floor = being moved to another floor this frame: leave him be.)
	if c2.distance_to(p2) > 0.001 and c2.distance_to(p2) < 60.0:
		_player.global_position = Vector3(c2.x, pos.y, c2.y)
	_scroll_camera(delta)
	_check_exits()


var _exit_inside: Dictionary = {}

const NEST_GLOW: Shader = preload("res://shaders/soft_glow.gdshader")


func _spawn_nests(root: Node) -> void:
	var world: Node = GardenWorld.find(get_tree())
	for n: Dictionary in _data.get("nests", []):
		var entrance := root.get_node_or_null(String(n["entrance"])) as SurgeEntrance
		if entrance == null:
			push_warning("PlateRoom: nest entrance %s not found" % n["entrance"])
			continue
		var v := Vermin.new()
		v.setup("nest")
		v.max_hp = float(n.get("hp", 400.0))
		v.hp = v.max_hp
		(world if world != null else self).add_child(v)
		v.global_position = entrance.global_position
		var glow: MeshInstance3D = null
		if n.has("hole"):
			var h: Array = n["hole"]
			glow = _make_nest_glow(wall_point(Vector2(h[0], h[1]), float(h[2]), int(h[3])))
		v.died.connect(_on_nest_destroyed.bind(entrance, glow, String(n.get("side", ""))))


## A point on the vertical back wall: plate pixel `px`, with the wall's foot at
## pixel row `base_y` (ortho plates).
func wall_point(px: Vector2, base_y: float, seg: int) -> Vector3:
	var foot: Vector3 = image_to_world(Vector2(px.x, base_y), 0.0, seg)
	var m_per_px: float = _ortho_size / _img_size.y
	var pitch: float = absf(deg_to_rad(float(_data["camera"].get("pitch_deg", -40.0))))
	var h: float = (base_y - px.y) * m_per_px / cos(pitch)
	return foot + Vector3.UP * h


func _make_nest_glow(pos: Vector3, color: Color = Color(0.65, 0.35, 0.95), size: Vector2 = Vector2(6.5, 5.5)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	mi.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = NEST_GLOW
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("strength", 0.35)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_transform = Transform3D(_cam_xform.basis, pos)
	# Slow, sickly pulse while the nest lives.
	var t: Tween = mi.create_tween().set_loops()
	t.tween_property(mat, "shader_parameter/strength", 0.6, 1.4).set_trans(Tween.TRANS_SINE)
	t.tween_property(mat, "shader_parameter/strength", 0.25, 1.4).set_trans(Tween.TRANS_SINE)
	return mi


func _on_nest_destroyed(_v: Vermin, killer: String, entrance: SurgeEntrance, glow: MeshInstance3D, side: String) -> void:
	if is_instance_valid(entrance):
		entrance.remove_from_group(SurgeEntrance.GROUP)
		var boom: AnimatedSprite3D = Fx.play(get_tree(), "spell_burst", entrance.global_position + Vector3.UP * 1.5, 10.0)
		if boom != null:
			boom.scale = Vector3.ONE * 3.0
	if is_instance_valid(glow):
		var t: Tween = glow.create_tween()
		t.tween_property(glow.material_override, "shader_parameter/strength", 0.0, 1.5)
		t.tween_callback(glow.queue_free)
	var where: String = (" " + side) if side != "" else ""
	GardenNetwork.log_event("Nest destroyed! No more vermin from the%s tunnel. +%d Biomass" % [where, Vermin.NEST_BOUNTY_BIOMASS], Color(0.6, 1.0, 0.55))
	GardenNetwork.add_biomass(Vermin.NEST_BOUNTY_BIOMASS)   # nests pay big (data/vermin.json)
	PlayerProgress.add_xp(Vermin.NEST_BOUNTY_XP)
	# Albie mode: the nest's ground becomes Albie's creep (a forward patch to plant on).
	var world: GardenWorld = GardenWorld.find(get_tree())
	if Scope.on("albie") and world != null and is_instance_valid(entrance):
		var r: float = DataFile.num(GardenWorld.CREEP_DATA, "claimed_nest_radius", 8.0)
		if world.claim_ground(entrance.global_position, r) != 0:
			GardenNetwork.log_event("The nest's ground is Albie's now.", Color(0.6, 1.0, 0.55))
	var left: int = 0
	for node: Node in get_tree().get_nodes_in_group(&"vermin"):
		var other := node as Vermin
		if other != null and other.is_static() and not other.is_dead():
			left += 1
	if left == 0:
		var b: Dictionary = _data.get("boss", {})
		if bool(b.get("from_last_nest", false)) and is_instance_valid(entrance):
			_emerge_from_nest(entrance)   # the Rat King climbs out of the last breach
		else:
			GardenNetwork.log_event("Every nest on %s is gone... something stirs in the boss lair." % get_floor_name(), Color(1.0, 0.8, 0.4))
			_open_lair()


# ---------------------------------------------------------------------------
# Floors: stairs between plates
# ---------------------------------------------------------------------------

## The Grove Heart's floor (surge vermin live there), or the current floor.
static func home() -> PlateRoom:
	for f: PlateRoom in floors.values():
		if f._primary:
			return f
	return instance


# ---------------------------------------------------------------------------
# Pathfinding: a walk grid over the traced floors, so vermin and Will go round
# holes (the B1F stairwell) instead of getting stuck on them.
# ---------------------------------------------------------------------------

const PATH_CELL: float = 0.5
var _grid: AStarGrid2D
var _grid_origin: Vector2 = Vector2.ZERO


func _build_path_grid() -> void:
	if _walk_polys.is_empty():
		return
	var b := Rect2(_walk_polys[0][0], Vector2.ZERO)
	for poly: PackedVector2Array in _walk_polys:
		for v: Vector2 in poly:
			b = b.expand(v)
	b = b.grow(PATH_CELL)
	_grid_origin = b.position
	var size := Vector2i(ceili(b.size.x / PATH_CELL), ceili(b.size.y / PATH_CELL))
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, size)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_grid.fill_solid_region(_grid.region, true)
	for poly: PackedVector2Array in _walk_polys:
		var pb := Rect2(poly[0], Vector2.ZERO)
		for v: Vector2 in poly:
			pb = pb.expand(v)
		var c0: Vector2i = _to_cell2(pb.position)
		var c1: Vector2i = _to_cell2(pb.end)
		for y: int in range(maxi(0, c0.y), mini(size.y, c1.y + 1)):
			for x: int in range(maxi(0, c0.x), mini(size.x, c1.x + 1)):
				if Geometry2D.is_point_in_polygon(_cell_center(Vector2i(x, y)), poly):
					_grid.set_point_solid(Vector2i(x, y), false)


func _to_cell2(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - _grid_origin.x) / PATH_CELL), floori((p.y - _grid_origin.y) / PATH_CELL))


func _cell_center(c: Vector2i) -> Vector2:
	return _grid_origin + (Vector2(c) + Vector2(0.5, 0.5)) * PATH_CELL


func _open(c: Vector2i) -> bool:
	return _grid.is_in_boundsv(c) and not _grid.is_point_solid(c)


func _nearest_open(c: Vector2i) -> Vector2i:
	if _open(c):
		return c
	for r: int in range(1, 12):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if absi(dx) == r or absi(dy) == r:
					var n := c + Vector2i(dx, dy)
					if _open(n):
						return n
	return c


## True if the straight line a→b stays on walkable cells.
func _clear_line(a: Vector2, b: Vector2) -> bool:
	var steps: int = maxi(1, ceili(a.distance_to(b) / (PATH_CELL * 0.5)))
	for i: int in range(steps + 1):
		if not _open(_to_cell2(a.lerp(b, float(i) / float(steps)))):
			return false
	return true


## Walkable route from → to (world points at from.y), corners only. Ends at the
## closest walkable point to `to`. Without a grid: just [to].
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var end2: Vector2 = closest_walkable(Vector2(to.x, to.z))
	if _grid == null:
		out.append(Vector3(end2.x, from.y, end2.y))
		return out
	var start2 := Vector2(from.x, from.z)
	if _clear_line(start2, end2):
		out.append(Vector3(end2.x, from.y, end2.y))
		return out
	var ids: Array[Vector2i] = _grid.get_id_path(_nearest_open(_to_cell2(start2)), _nearest_open(_to_cell2(end2)), true)
	var anchor: Vector2 = start2
	for k: int in range(1, ids.size()):
		var here: Vector2 = _cell_center(ids[k])
		var ahead: Vector2 = _cell_center(ids[k + 1]) if k + 1 < ids.size() else end2
		if not _clear_line(anchor, ahead):
			out.append(Vector3(here.x, from.y, here.y))
			anchor = here
	out.append(Vector3(end2.x, from.y, end2.y))
	return out


## True on the Grove Heart's floor (surges only count down while Will is here).
func is_home_floor() -> bool:
	return _primary


## Fade out, switch to another floor (loading it the first time), fade in.
## Every floor stays loaded, side by side far apart in the world (its JSON
## camera "focus" puts it there), so plants, nests and bosses keep their state.
func travel(to: Dictionary) -> void:
	if _traveling:
		return
	_traveling = true
	var path: String = plate_file.get_base_dir().path_join(String(to["floor"]))
	var fade := _make_fade()
	var t: Tween = fade.create_tween()
	t.tween_property(fade, "color:a", 1.0, 0.35)
	await t.finished
	var dest: PlateRoom = floors.get(path) as PlateRoom
	if dest == null:
		dest = PlateRoom.new()
		dest.name = "PlateRoom_" + path.get_file().get_basename()
		dest.plate_file = path
		dest.remove_paths = []
		dest.camera_path = camera_path
		dest.environment_path = environment_path
		get_parent().add_child(dest)
		await get_tree().process_frame   # its _finish runs deferred
		await get_tree().process_frame
	_traveling = false
	instance = dest
	dest._arrive(to.get("spawn", []))
	var t2: Tween = fade.create_tween()
	t2.tween_interval(0.1)
	t2.tween_property(fade, "color:a", 0.0, 0.45)
	t2.tween_callback(fade.get_parent().queue_free)


## Knocked down on another floor: Will gets back up at the Grove Heart, so the
## view goes home with him.
func _on_will_revived() -> void:
	if instance == self:
		return
	_switch_home.call_deferred()


func _switch_home() -> void:
	instance = self
	_take_camera()
	var fade := _make_fade()
	fade.color.a = 1.0
	var t: Tween = fade.create_tween()
	t.tween_property(fade, "color:a", 0.0, 0.6)
	t.tween_callback(fade.get_parent().queue_free)
	GardenNetwork.log_event("Will wakes up beside the Grove Heart on %s." % get_floor_name(), Color(0.75, 0.9, 1.0))


func _arrive(spawn: Array) -> void:
	_take_camera()
	if _player != null:
		if _player.has_method("stop"):
			_player.call("stop")
		if "_attack_target" in _player:
			_player.set("_attack_target", null)
		var seg: int = int(spawn[3]) if spawn.size() > 3 else 0
		var px := Vector2(spawn[0], spawn[1]) if spawn.size() >= 2 else _img_size * Vector2(0.5, 0.75)
		var h: float = float(spawn[2]) if spawn.size() > 2 else 0.0
		_player.global_position = image_to_world(px, h, seg) + Vector3.UP * 0.1
		if _player is CharacterBody3D:
			(_player as CharacterBody3D).velocity = Vector3.ZERO
	# Don't bounce straight back through the exit we arrived on.
	for e: Dictionary in _data.get("exits", []):
		_exit_inside[String(e.get("name", ""))] = _in_exit(e)
	_scroll_camera(10.0)
	var title: String = String(_data.get("title", ""))
	GardenNetwork.log_event(get_floor_name() + ("  ·  " + title if title != "" else ""), Color(0.75, 0.9, 1.0))


func _in_exit(e: Dictionary) -> bool:
	if _player == null:
		return false
	var r: Array = e["rect"]
	var seg: int = int(e.get("segment", 0))
	var a: Vector3 = image_to_world(Vector2(r[0], r[1]), 0.0, seg)
	var b: Vector3 = image_to_world(Vector2(r[2], r[3]), 0.0, seg)
	var p: Vector3 = _player.global_position
	return p.x >= minf(a.x, b.x) - 0.6 and p.x <= maxf(a.x, b.x) + 0.6 \
		and p.z >= minf(a.z, b.z) - 0.6 and p.z <= maxf(a.z, b.z) + 1.2


func _make_fade() -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect


## Vermin packs that guard a spot on this floor (they don't join surges).
func _spawn_packs() -> void:
	var world: Node = GardenWorld.find(get_tree())
	for pk: Dictionary in _data.get("packs", []):
		var at: Array = pk["at"]
		var seg: int = int(at[3]) if at.size() > 3 else 0
		var centre: Vector3 = image_to_world(Vector2(at[0], at[1]), float(at[2]), seg)
		var spread: float = float(pk.get("spread", 2.0))
		for i: int in int(pk.get("count", 1)):
			var v := Vermin.new()
			v.setup(String(pk.get("type", "rat")))
			v.room = self
			(world if world != null else self).add_child(v)
			var p: Vector3 = centre + Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread * 0.4, spread * 0.4))
			var c: Vector2 = closest_walkable(Vector2(p.x, p.z))
			v.global_position = Vector3(c.x, p.y, c.y)
			v.set_guard(v.global_position)
			v.died.connect(_on_pack_vermin_died)


func _on_pack_vermin_died(_v: Vermin, killer: String) -> void:
	if killer == "will":
		PlayerProgress.add_xp(8)   ## [DEFAULT] per pack vermin Will finishes


# ---------------------------------------------------------------------------
# Boss lair
# ---------------------------------------------------------------------------

## Every nest is gone: the lair gate bursts and the floor boss comes out.
## Boss without a lair (boss.from_last_nest): the last breach shakes, then the
## boss crawls out of it after boss.emerge_delay seconds.
func _emerge_from_nest(entrance: SurgeEntrance) -> void:
	var b: Dictionary = _data.get("boss", {})
	if b.is_empty() or _unlocked.has("lair"):
		return
	_unlocked["lair"] = true
	var breach: Vector3 = entrance.global_position
	var spawn_at: Vector3 = entrance.spawn_point()
	GardenNetwork.log_event(String(b.get("stir_message", "Every nest is gone... the last breach is shaking.")), Color(1.0, 0.8, 0.4))
	_shake = 1.0
	var glow: MeshInstance3D = _make_nest_glow(breach + Vector3.UP * 1.5, Color(0.95, 0.3, 0.2), Vector2(7.0, 6.0))
	set_meta("lair_glow", glow)
	var delay: float = float(b.get("emerge_delay", 3.0))
	await get_tree().create_timer(delay * 0.5, false).timeout   # pauses with the game (level-up picks)
	if not is_inside_tree():
		return
	_shake = 1.0
	await get_tree().create_timer(delay * 0.5, false).timeout   # pauses with the game (level-up picks)
	if not is_inside_tree():
		return
	var boom: AnimatedSprite3D = Fx.play(get_tree(), "spell_burst", breach + Vector3.UP * 1.5, 9.0)
	if boom != null:
		boom.scale = Vector3.ONE * 5.0
	_shake = 1.2
	_spawn_boss(spawn_at)
	_boss_roar(breach)


func _open_lair() -> void:
	var b: Dictionary = _data.get("boss", {})
	if b.is_empty() or _unlocked.has("lair"):
		return
	_unlocked["lair"] = true
	var seg: int = int(b.get("segment", 0))
	var open_file: String = String(b.get("open_image", ""))
	if open_file != "" and _bg_mats.has(seg):
		var tex: Texture2D = _load_texture(plate_file.get_base_dir().path_join(open_file))
		if tex != null:
			(_bg_mats[seg] as ShaderMaterial).set_shader_parameter("plate", tex)
	var gate_pos: Vector3 = Vector3.ZERO
	if b.has("gate"):
		var g: Array = b["gate"]
		gate_pos = wall_point(Vector2(g[0], g[1]), float(g[2]), seg)
		var boom: AnimatedSprite3D = Fx.play(get_tree(), "spell_burst", gate_pos, 9.0)
		if boom != null:
			boom.scale = Vector3.ONE * 5.0
		# A dull red glow from the lair while the boss lives.
		var glow: MeshInstance3D = _make_nest_glow(gate_pos, Color(0.95, 0.3, 0.2), Vector2(9.0, 7.0))
		set_meta("lair_glow", glow)
	_shake = 1.2
	var sp: Array = b.get("spawn", [_img_size.x * 0.5, _img_size.y * 0.7, 0.0])
	_spawn_boss(image_to_world(Vector2(sp[0], sp[1]), float(sp[2]) if sp.size() > 2 else 0.0, seg))


## The Rat King's entrance roar (data/vermin.json boss.entrance_roar_*): buds near
## the breach are dazed and hurt, so he isn't shredded before he reaches Albie.
func _boss_roar(at: Vector3) -> void:
	var r: float = Vermin.boss_num("entrance_roar_radius", 0.0)
	if r <= 0.0:
		return
	var stun_sec: float = Vermin.boss_num("entrance_roar_stun_sec", 5.0)
	var frac: float = Vermin.boss_num("entrance_roar_damage_frac", 0.0)
	var hit: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"garden_plant"):
		var p := n as GardenPlant
		if p == null or p.is_dead():
			continue
		var d: Vector3 = p.global_position - at
		if Vector2(d.x, d.z).length() > r:
			continue
		if frac > 0.0:
			p.take_damage(p.max_hp * frac)
		p.stun(stun_sec)
		hit += 1
	if hit > 0:
		GardenNetwork.log_event("The Rat King ROARS! %d bud%s dazed." % [hit, "" if hit == 1 else "s"], Color(1.0, 0.55, 0.4))


## Puts the floor boss into the world at `pos` (from the lair or the last nest).
func _spawn_boss(pos: Vector3) -> void:
	var b: Dictionary = _data.get("boss", {})
	var v := Vermin.new()
	v.setup(String(b.get("type", "rat_king")))
	if b.has("hp"):
		v.max_hp = float(b["hp"])
		v.hp = v.max_hp
	var world: Node = GardenWorld.find(get_tree())
	(world if world != null else self).add_child(v)
	v.global_position = pos
	v.room = self
	v.set_home(pos)
	v.died.connect(_on_boss_defeated)
	_boss = v
	GardenNetwork.log_event(String(b.get("open_message", "The lair gate bursts open!")), Color(1.0, 0.5, 0.4))


## Run time when the floor boss died ("" while it lives). Albie mode: the layer is cleared.
var cleared_at: String = ""


func boss_out() -> bool:
	return _unlocked.has("lair") and _boss != null and is_instance_valid(_boss)


func _on_boss_defeated(v: Vermin, _killer: String) -> void:
	var b: Dictionary = _data.get("boss", {})
	_boss = null
	cleared_at = RunState.clock_text()
	var boom: AnimatedSprite3D = Fx.play(get_tree(), "spell_burst", v.global_position + Vector3.UP * 1.5, 9.0)
	if boom != null:
		boom.scale = Vector3.ONE * 4.0
	_shake = 0.8
	if has_meta("lair_glow"):
		var glow := get_meta("lair_glow") as MeshInstance3D
		if is_instance_valid(glow):
			var t: Tween = glow.create_tween()
			t.tween_property(glow.material_override, "shader_parameter/strength", 0.0, 2.0)
			t.tween_callback(glow.queue_free)
	for name: String in b.get("unlocks", []):
		_unlocked[name] = true
		_exit_inside[name] = false   # re-announce if Will is standing in it
	PlayerProgress.add_xp(int(b.get("xp", 300)))   ## [DEFAULT] boss bounty
	GardenNetwork.log_event(String(b.get("defeat_message", "The floor boss is dead!")), Color(1.0, 0.85, 0.35))
	if Scope.on("albie"):
		GardenNetwork.log_event("[Layer cleared in %s] Attempt #%d." % [RunState.clock_text(), RunState.attempt_number()], Color(1.0, 0.85, 0.35))


## The living floor boss (for the HUD bar), or null.
func get_boss() -> Vermin:
	if _boss != null and is_instance_valid(_boss) and not _boss.is_dead():
		return _boss
	return null


## Debug: unlock every exit on this floor (stairs etc.) without the boss fight.
func debug_unlock_exits() -> void:
	for e: Dictionary in _data.get("exits", []):
		_unlocked[String(e.get("unlocked_by", e.get("name", "")))] = true
	GardenNetwork.log_event("[debug] every exit on %s unlocked" % get_floor_name(), Color(0.7, 0.7, 1.0))


## Debug: destroy every nest at once (opens the lair).
func debug_destroy_nests() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := node as Vermin
		if v != null and v.is_static() and not v.is_dead():
			v.take_damage(999999.0, "debug")


## Exits (stairs, gates): a message when the player steps into one.
func _check_exits() -> void:
	for e: Dictionary in _data.get("exits", []):
		var inside: bool = _in_exit(e)
		var key: String = String(e.get("name", ""))
		if inside and not bool(_exit_inside.get(key, false)):
			var msg: String = String(e.get("message", ""))
			var gate: String = String(e.get("unlocked_by", key))
			var open: bool = _unlocked.has(gate)
			if open and e.has("open_message"):
				msg = String(e["open_message"])
			var parked: bool = e.has("to") and not Scope.on("floor_travel")
			if parked and open:
				# Parked (scope freeze): the demo is one layer, so no travel to other floors.
				msg = String(e.get("parked_message", "The way on is caved in. (This demo ends on this floor.)"))
			if msg != "":
				GardenNetwork.log_event(msg, Color(1.0, 0.85, 0.45))
			if e.has("to") and not parked and (open or not bool(e.get("locked", false))):
				_exit_inside[key] = true
				travel(e["to"])
				return
		_exit_inside[key] = inside


## Closest point (world xz) that lies on a walkable area.
func closest_walkable(p: Vector2) -> Vector2:
	if _walk_polys.is_empty():
		return p
	var best := p
	var best_d: float = INF
	for poly: PackedVector2Array in _walk_polys:
		if Geometry2D.is_point_in_polygon(p, poly):
			return p
		for i: int in poly.size():
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
			var d: float = q.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = q
	# Nudge just inside so the next frame counts as "on the floor".
	return best + (best - p).normalized() * 0.01


## Long (ortho) plates: the camera slides along the tunnel with the player, never
## past the first or last copy. Snapped to whole screen pixels so the art doesn't shimmer.
func _scroll_camera(delta: float) -> void:
	if _cam == null or not _ortho:
		return
	var view_half_w: float = _ortho_size * 0.5 * (get_viewport().get_visible_rect().size.x / get_viewport().get_visible_rect().size.y)
	var seg_half: float = _seg_width * 0.5
	var lo: float = _scroll_min_x - seg_half + view_half_w
	var hi: float = _scroll_max_x + seg_half - view_half_w
	var follow: float = _cam_xform.origin.x + (_player.global_position.x - _plate_center_x())
	if Scope.on("albie") and UIState.menus_open == 0:
		_pan += Input.get_axis(&"move_left", &"move_right") * PAN_SPEED * get_process_delta_time()
	var want: float = clampf(follow + _pan, lo, maxf(lo, hi))
	_pan = want - follow   # never pan past either end of the floor
	var x: float = lerpf(_cam.global_position.x, want, 1.0 - exp(-6.0 * delta))
	var px: float = _ortho_size / get_viewport().get_visible_rect().size.y
	x = roundf(x / px) * px
	var y: float = _cam_xform.origin.y
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		var amp: float = 0.25 * minf(_shake, 0.6)
		x += roundf(randf_range(-amp, amp) / px) * px
		y += roundf(randf_range(-amp, amp) / px) * px
	_cam.global_position = Vector3(x, y, _cam_xform.origin.z)


var _front_mats: Array[ShaderMaterial] = []


## Look B background grade (data/look.json) on every plate and foreground layer.
## Called after the plates are built and when Ctrl+L toggles it.
func apply_look() -> void:
	var g: Dictionary = Look.plate_grade()
	var mats: Array = _bg_mats.values()
	mats.append_array(_front_mats)
	for m: Variant in mats:
		var sm := m as ShaderMaterial
		if sm == null:
			continue
		for k: String in g.keys():
			sm.set_shader_parameter(k, g[k])


## Camera shake (bites, bosses). Keeps the stronger of the two.
func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## World x under the centre of the first plate copy, on the floor.
func _plate_center_x() -> float:
	return image_to_world(_img_size * 0.5, 0.0).x


## Same framing as the plate whatever the window shape: the plate is letterboxed,
## and the camera's FOV is kept on the axis the plate fills.
func _fit_aspect(cam: Camera3D) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var plate_aspect: float = _img_size.x / _img_size.y
	if vp.x / vp.y >= plate_aspect:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.fov = _fov
	else:
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_fov) * 0.5) * plate_aspect))


func _setup_camera_math() -> void:
	var c: Dictionary = _data["camera"]
	_fov = float(c.get("fov_deg", 32.0))
	_repeat = maxi(1, int(_data.get("repeat", 1)))
	_ortho = String(c.get("projection", "persp")) == "ortho" or _repeat > 1
	_ortho_size = float(c.get("ortho_size", 24.0))
	var pitch: float = deg_to_rad(float(c.get("pitch_deg", -42.0)))
	var yaw: float = deg_to_rad(float(c.get("yaw_deg", 0.0)))
	var f: Array = c.get("focus", [0, 0, 0])
	var focus := Vector3(f[0], f[1], f[2])
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var back: Vector3 = basis.z   # camera looks down -Z
	_cam_xform = Transform3D(basis, focus + back * float(c.get("distance", 42.0)))
	_seg_width = _ortho_size * (_img_size.x / _img_size.y)
	# Scroll range: camera centre goes from the middle of the first copy to the
	# middle of the last one.
	_scroll_min_x = _cam_xform.origin.x
	_scroll_max_x = _cam_xform.origin.x + _seg_width * float(_repeat - 1)


## Plate pixel -> point on the horizontal plane y = height, seen from the plate
## camera. `segment` picks which side-by-side copy (ortho / long tunnels).
func image_to_world(px: Vector2, height: float, segment: int = 0) -> Vector3:
	var ndc := Vector2(px.x / _img_size.x * 2.0 - 1.0, 1.0 - px.y / _img_size.y * 2.0)
	var aspect: float = _img_size.x / _img_size.y
	var basis: Basis = _cam_xform.basis
	var o: Vector3
	var dir: Vector3
	if _ortho:
		var half_h: float = _ortho_size * 0.5
		o = _cam_xform.origin + basis.x * (ndc.x * half_h * aspect + _seg_width * float(segment)) + basis.y * (ndc.y * half_h)
		dir = -basis.z
	else:
		var t: float = tan(deg_to_rad(_fov) * 0.5)
		o = _cam_xform.origin
		dir = (basis * Vector3(ndc.x * t * aspect, ndc.y * t, -1.0)).normalized()
	if absf(dir.y) < 0.0001:
		return o
	var k: float = (height - o.y) / dir.y
	return o + dir * k


func _build_floors() -> int:
	var walk: Array = _data.get("walk", [])
	var count: int = 0
	for seg: int in _repeat:
		for area: Dictionary in _walk_for(seg):
			if _add_area(area, seg):
				count += 1
	return count


func _walk_for(seg: int) -> Array:
	var over: Dictionary = _data.get("segment_walk", {})
	return over.get(str(seg), _data.get("walk", []))


func _add_area(area: Dictionary, seg: int) -> bool:
	var pts: Array = area["points"]
	if pts.size() < 3:
		return false
	var world := PackedVector3Array()
	var flat := PackedVector2Array()
	for p: Array in pts:
		var w: Vector3 = image_to_world(Vector2(p[0], p[1]), float(p[2]), seg)
		world.append(w)
		flat.append(Vector2(w.x, w.z))
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(flat)
	if tris.is_empty():
		push_warning("PlateRoom: could not triangulate %s" % area.get("name", "?"))
		return false
	var faces := PackedVector3Array()
	for i: int in tris:
		faces.append(world[i])
	_add_floor("%s_%d" % [String(area.get("name", "walk")), seg], faces)
	return true


func _build_walk_mask() -> void:
	var polys: Array[PackedVector2Array] = []
	var bounds := Rect2()
	var first: bool = true
	var areas: Array = []
	for seg: int in _repeat:
		for area: Dictionary in _walk_for(seg):
			areas.append([area, seg])
	for pair: Array in areas:
		var area: Dictionary = pair[0]
		var poly := PackedVector2Array()
		for p: Array in area["points"]:
			var w: Vector3 = image_to_world(Vector2(p[0], p[1]), float(p[2]), int(pair[1]))
			poly.append(Vector2(w.x, w.z))
			if first:
				bounds = Rect2(Vector2(w.x, w.z), Vector2.ZERO)
				first = false
			else:
				bounds = bounds.expand(Vector2(w.x, w.z))
		polys.append(poly)
	_walk_polys = polys
	if first or not _primary:
		return   # the creep mask belongs to the Grove Heart's floor
	bounds = bounds.grow(0.5)
	var size := Vector2i(ceili(bounds.size.x * MASK_PX_PER_M), ceili(bounds.size.y * MASK_PX_PER_M))
	var img := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	# Only test the pixels inside each polygon's own bounding box (long tunnels).
	for poly: PackedVector2Array in polys:
		var pb := Rect2(poly[0], Vector2.ZERO)
		for v: Vector2 in poly:
			pb = pb.expand(v)
		var x0: int = maxi(0, floori((pb.position.x - bounds.position.x) * MASK_PX_PER_M))
		var x1: int = mini(size.x - 1, ceili((pb.end.x - bounds.position.x) * MASK_PX_PER_M))
		var y0: int = maxi(0, floori((pb.position.y - bounds.position.y) * MASK_PX_PER_M))
		var y1: int = mini(size.y - 1, ceili((pb.end.y - bounds.position.y) * MASK_PX_PER_M))
		for y: int in range(y0, y1 + 1):
			for x: int in range(x0, x1 + 1):
				var pt := bounds.position + Vector2(x + 0.5, y + 0.5) / MASK_PX_PER_M
				if Geometry2D.is_point_in_polygon(pt, poly):
					img.set_pixel(x, y, Color.WHITE)
	walk_mask = ImageTexture.create_from_image(img)
	walk_mask_rect = bounds


func _exit_tree() -> void:
	floors.erase(plate_file)
	if _primary:
		walk_mask = null
	if instance == self:
		instance = null


## Walkable areas in world xz (for the minimap).
func get_walk_polys() -> Array[PackedVector2Array]:
	return _walk_polys


## Floor label for the HUD (e.g. "B1F"), from the JSON "floor" field.
func get_floor_name() -> String:
	return String(_data.get("floor", "B1F"))


func _add_floor(area_name: String, faces: PackedVector3Array) -> void:
	# Top faces must point up for the nav bake and click rays.
	var up_faces := PackedVector3Array()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		if (b - a).cross(c - a).y > 0.0:
			up_faces.append_array([a, c, b])
		else:
			up_faces.append_array([a, b, c])
	var body := StaticBody3D.new()
	body.name = "Walk_" + area_name
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(up_faces)
	shape.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	# Debug view (hidden): green see-through floor.
	var am := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var lifted := PackedVector3Array()
	for v: Vector3 in up_faces:
		lifted.append(v + Vector3(0.0, 0.03, 0.0))
	arrays[Mesh.ARRAY_VERTEX] = lifted
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.2, 1.0, 0.3, 0.35)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_debug_meshes.append(mi)


func _setup_background(tex: Texture2D) -> void:
	if _ortho:
		_setup_background_quads(tex)
		_setup_front_quads()
		apply_look()
		return
	var env_node := get_node_or_null(environment_path) as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env: Environment = env_node.environment
		env.background_mode = Environment.BG_CANVAS
		env.background_canvas_max_layer = -1
		env.fog_enabled = false
		env.ssao_enabled = false
		env.glow_enabled = false
	_bg_layer = CanvasLayer.new()
	_bg_layer.layer = -1
	_bg_rect = TextureRect.new()
	_bg_rect.texture = tex
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var backing := ColorRect.new()
	backing.color = Color(0.02, 0.02, 0.025)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_layer.add_child(backing)
	_bg_layer.add_child(_bg_rect)
	get_tree().root.add_child.call_deferred(_bg_layer)


## Ortho plates: each copy of the plate is a quad facing the camera, far behind
## everything. With an orthographic camera its size and position on screen don't
## depend on distance, so it lines up exactly with the projected floors.
func _setup_background_quads(tex: Texture2D) -> void:
	var env_node := get_node_or_null(environment_path) as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env: Environment = env_node.environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.02, 0.025)
		env.fog_enabled = false
		env.ssao_enabled = false
		env.glow_enabled = false
	if tex == null:
		return
	var mask: Texture2D = _build_water_mask()
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.width = 256
	noise.height = 256
	var fnl := FastNoiseLite.new()
	fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnl.frequency = 0.02
	noise.noise = fnl
	var basis: Basis = _cam_xform.basis
	for seg: int in _repeat:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(_seg_width, _ortho_size)
		mi.mesh = quad
		var seg_tex: Texture2D = tex
		var variant: String = String(_data.get("segment_images", {}).get(str(seg), ""))
		if variant != "":
			var vt: Texture2D = _load_texture(plate_file.get_base_dir().path_join(variant))
			if vt != null:
				seg_tex = vt
		var mat := ShaderMaterial.new()
		mat.shader = BACKDROP_SHADER
		mat.set_shader_parameter("plate", seg_tex)
		var seg_mask: Texture2D = mask
		if _data.get("segment_water", {}).has(str(seg)):
			seg_mask = _build_water_mask(seg)
		mat.set_shader_parameter("water_mask", seg_mask)
		mat.set_shader_parameter("noise", noise)
		mat.set_shader_parameter("plate_size", _img_size)
		mat.set_shader_parameter("flow_dir", float(_data.get("flow", 1.0)))
		mat.set_shader_parameter("segment_index", float(seg))
		mi.material_override = mat
		_bg_mats[seg] = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = Transform3D(basis, _cam_xform.origin + basis.x * (_seg_width * float(seg)) - basis.z * BACKDROP_DISTANCE)


## Foreground layer: same framing as the plate, drawn just in front of the
## camera so railings and parapets cover characters who walk behind them.
func _setup_front_quads() -> void:
	var file: String = String(_data.get("front_image", ""))
	if file == "":
		return
	var basis: Basis = _cam_xform.basis
	var fronts: Dictionary = _data.get("segment_fronts", {})
	for seg: int in _repeat:
		var tex: Texture2D = _load_texture(plate_file.get_base_dir().path_join(String(fronts.get(str(seg), file))))
		if tex == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = FRONT_SHADER   # alpha-cut + the look-B grade
		mat.set_shader_parameter("tex", tex)
		_front_mats.append(mat)
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(_seg_width, _ortho_size)
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = Transform3D(basis, _cam_xform.origin + basis.x * (_seg_width * float(seg)) - basis.z * FRONT_DISTANCE)


## Plate-sized mask (white = water) from the JSON "water" rectangles.
func _build_water_mask(seg: int = -1) -> Texture2D:
	var img := Image.create(int(_img_size.x), int(_img_size.y), false, Image.FORMAT_L8)
	var rects: Array = _data.get("water", [])
	if seg >= 0 and _data.get("segment_water", {}).has(str(seg)):
		rects = _data["segment_water"][str(seg)]
	for r: Array in rects:
		img.fill_rect(Rect2i(int(r[0]), int(r[1]), int(r[2]) - int(r[0]), int(r[3]) - int(r[1])), Color.WHITE)
	return ImageTexture.create_from_image(img)


## Albie mode: Space snaps the view back to Albie. Caught in _input so a focused
## hotbar button can't swallow it, and a quick tap between frames still counts.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_SPACE \
			and Scope.on("albie") and UIState.menus_open == 0 and _pan != 0.0:
		_pan = 0.0
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if instance != self:
		return
	if key != null and key.pressed and not key.echo and key.keycode == KEY_K and key.ctrl_pressed:
		for mi: MeshInstance3D in _debug_meshes:
			mi.visible = not mi.visible
		get_viewport().set_input_as_handled()


static func _read_json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


static func _load_texture(path: String) -> Texture2D:
	var global: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(global):
		push_warning("PlateRoom: plate image missing: %s" % path)
		return null
	var img := Image.load_from_file(global)
	return ImageTexture.create_from_image(img) if img != null else null
