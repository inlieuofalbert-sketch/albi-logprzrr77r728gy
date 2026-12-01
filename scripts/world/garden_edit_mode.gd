class_name GardenEditMode
extends Node
## Garden Edit Mode (between surges). Press E to toggle.
## While active, left click uses the selected tool instead of walking; WASD still
## moves Will so he can get in range. Right click or Esc leaves edit mode.
##
## Tools (keys 1–4):
##   1 Root Knot: extends creep; links to the nearest connected root within 6 m
##   2 Grow Ivy: on a sun shaft; connected ivy produces nature energy
##   3 Repair Root: fixes a severed (red) root
##   4 Remove Root Knot: deletes a knot and its roots (no refund)
##   5 Root Nursery: production structure on connected creep (30 biomass + 15 nature energy)
##
## Everything checks the Stage 4 rules first and shows the reason in red if not allowed.

enum Tool { ROOT_KNOT, IVY, REPAIR, REMOVE, NURSERY }

const TOOL_NAMES: PackedStringArray = ["Root Knot", "Grow Ivy", "Repair Root", "Remove Root Knot", "Root Nursery"]

## True while edit mode is on (Player reads this to stop click-to-walk).
static var active: bool = false

@export_flags_3d_physics var ground_mask: int = 1

var _tool: Tool = Tool.ROOT_KNOT
var _cursor_valid: bool = false
var _cursor_pos: Vector3 = Vector3.ZERO
var _pending_click: bool = false
var _reason: String = ""

var _ghost: MeshInstance3D
var _ghost_creep: MeshInstance3D
var _cursor_label: Label3D
var _will_ring: MeshInstance3D
var _panel: PanelContainer
var _panel_label: Label
var _mat_ok: StandardMaterial3D
var _mat_bad: StandardMaterial3D


func _ready() -> void:
	active = false
	_mat_ok = _make_material(Color(0.4, 1.0, 0.5, 0.55))
	_mat_bad = _make_material(Color(1.0, 0.3, 0.3, 0.55))
	_build_world_helpers()
	_build_panel()
	_set_active(false)


func _exit_tree() -> void:
	active = false


func _unhandled_input(event: InputEvent) -> void:
	if UIState.menus_open > 0 or not Scope.on("garden_edit_mode"):
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.physical_keycode == KEY_E:
			_set_active(not active)
			get_viewport().set_input_as_handled()
			return
		if not active:
			return
		match key.physical_keycode:
			KEY_1: _tool = Tool.ROOT_KNOT
			KEY_2: _tool = Tool.IVY
			KEY_3: _tool = Tool.REPAIR
			KEY_4: _tool = Tool.REMOVE
			KEY_5: _tool = Tool.NURSERY
			KEY_ESCAPE: _set_active(false)
			_: return
		get_viewport().set_input_as_handled()
	elif active and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_pending_click = true
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_set_active(false)
			get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if not active:
		return
	var world: GardenWorld = GardenWorld.find(get_tree())
	var will: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if world == null or will == null:
		return

	_update_cursor()
	_will_ring.global_position = Vector3(will.global_position.x, 0.03, will.global_position.z)

	# Work out what the current tool would do here, and whether it's allowed.
	var shaft: SunShaft = null
	var edge_uid: int = 0
	var knot_uid: int = 0
	var focus: Vector3 = _cursor_pos
	if not _cursor_valid:
		_reason = "Point at the floor"
	else:
		match _tool:
			Tool.ROOT_KNOT:
				_reason = world.check_root_knot(_cursor_pos, will.global_position)
			Tool.IVY:
				shaft = _nearest_shaft(_cursor_pos, 2.0)
				_reason = world.check_ivy(shaft, will.global_position)
				if shaft != null:
					focus = shaft.global_position
			Tool.REPAIR:
				edge_uid = world.pick_edge(_cursor_pos)
				_reason = world.check_repair(edge_uid, will.global_position)
				if edge_uid != 0:
					focus = world.edge_midpoint(edge_uid)
			Tool.NURSERY:
				_reason = world.check_nursery(_cursor_pos, will.global_position)
			Tool.REMOVE:
				knot_uid = world.pick_root_knot(_cursor_pos)
				_reason = world.check_remove(knot_uid)
				if knot_uid != 0:
					focus = world.get_node_position(knot_uid)

	_update_ghost(focus)

	if _pending_click:
		_pending_click = false
		if _cursor_valid and _reason == "":
			match _tool:
				Tool.ROOT_KNOT: world.add_root_knot(_cursor_pos)
				Tool.IVY: world.grow_ivy(shaft)
				Tool.REPAIR: GardenNetwork.repair_root(edge_uid)
				Tool.REMOVE: world.remove_root_knot(knot_uid)
				Tool.NURSERY: world.add_nursery(_cursor_pos)

	_refresh_panel()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _set_active(value: bool) -> void:
	active = value
	_pending_click = false
	_panel.visible = value
	_ghost.visible = value
	_ghost_creep.visible = value
	_cursor_label.visible = value
	_will_ring.visible = value
	if value:
		_refresh_panel()


func _update_cursor() -> void:
	_cursor_valid = false
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(mouse)
	var to: Vector3 = from + cam.project_ray_normal(mouse) * 1000.0
	var query := PhysicsRayQueryParameters3D.create(from, to, ground_mask)
	var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var normal: Vector3 = hit["normal"]
	if normal.y < 0.7:
		return  # Walls and pillar sides aren't buildable.
	_cursor_pos = hit["position"]
	_cursor_valid = true


func _update_ghost(focus: Vector3) -> void:
	var ok: bool = _reason == ""
	var mat: StandardMaterial3D = _mat_ok if ok else _mat_bad
	_ghost.material_override = mat
	_ghost_creep.material_override = mat
	_ghost.global_position = Vector3(focus.x, 0.2, focus.z)
	_ghost_creep.global_position = Vector3(focus.x, 0.02, focus.z)
	_ghost_creep.visible = _tool == Tool.ROOT_KNOT
	_cursor_label.global_position = Vector3(focus.x, 1.4, focus.z)
	_cursor_label.modulate = Color(0.6, 1.0, 0.6) if ok else Color(1.0, 0.45, 0.45)
	_cursor_label.text = _action_text() if ok else _reason


func _action_text() -> String:
	match _tool:
		Tool.ROOT_KNOT: return "Place Root Knot (%d Biomass)" % GardenWorld.ROOT_KNOT_COST_BIOMASS
		Tool.IVY: return "Grow Ivy (%d Biomass)" % GardenWorld.IVY_COST_BIOMASS
		Tool.REPAIR: return "Repair Root (%d Biomass)" % GardenNetwork.economy.root_repair_biomass
		Tool.REMOVE: return "Remove Root Knot (no refund)"
		Tool.NURSERY: return "Build Root Nursery (%d Biomass, %d Nature)" % [
			GardenNetwork.economy.nursery_build_biomass, GardenNetwork.economy.nursery_build_energy]
	return ""


func _nearest_shaft(pos: Vector3, max_dist: float) -> SunShaft:
	var best: SunShaft = null
	var best_d: float = max_dist
	for node: Node in get_tree().get_nodes_in_group(SunShaft.GROUP):
		var shaft := node as SunShaft
		if shaft == null:
			continue
		var d: float = Vector2(shaft.global_position.x - pos.x, shaft.global_position.z - pos.z).length()
		if d <= best_d:
			best_d = d
			best = shaft
	return best


func _refresh_panel() -> void:
	var lines: PackedStringArray = ["GARDEN EDIT   (E / Esc / right-click to exit)"]
	for i: int in TOOL_NAMES.size():
		var marker: String = "▶" if i == int(_tool) else "  "
		lines.append("%s [%d] %s" % [marker, i + 1, TOOL_NAMES[i]])
	lines.append("")
	lines.append(_action_text() if _reason == "" else "✖ " + _reason)
	_panel_label.text = "\n".join(lines)


func _build_world_helpers() -> void:
	var holder := Node3D.new()
	holder.top_level = true
	add_child(holder)

	_ghost = MeshInstance3D.new()
	var knot := CylinderMesh.new()
	knot.top_radius = 0.2
	knot.bottom_radius = 0.38
	knot.height = 0.4
	_ghost.mesh = knot
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(_ghost)

	_ghost_creep = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = GardenWorld.ROOT_KNOT_CREEP_RADIUS
	disc.bottom_radius = GardenWorld.ROOT_KNOT_CREEP_RADIUS
	disc.height = 0.02
	disc.radial_segments = 32
	_ghost_creep.mesh = disc
	_ghost_creep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(_ghost_creep)

	_cursor_label = Label3D.new()
	_cursor_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cursor_label.no_depth_test = true
	_cursor_label.font_size = 36
	_cursor_label.pixel_size = 0.004
	_cursor_label.outline_size = 8
	holder.add_child(_cursor_label)

	# Will's build radius (12 m), drawn as a thin ring on the floor.
	_will_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	var r: float = GardenNetwork.economy.place_radius_will_m
	ring.inner_radius = r - 0.06
	ring.outer_radius = r + 0.06
	ring.rings = 96
	_will_ring.mesh = ring
	_will_ring.material_override = _make_material(Color(0.6, 0.9, 1.0, 0.5))
	_will_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(_will_ring)


func _build_panel() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 11
	add_child(canvas)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_panel)
	_panel_label = Label.new()
	_panel_label.add_theme_font_size_override("font_size", 20)
	_panel.add_child(_panel_label)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.no_depth_test = true
	return mat
