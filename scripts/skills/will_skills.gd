class_name WillSkills
extends Node
## Will's F1–F9 hotbar (Ragnarok Online style).
##   - Press F1–F9 (or click the hotbar): the skill arms and a target ring follows
##     the mouse. Left click a valid target to cast; right click / Esc cancels.
##   - Out of range: Will walks into range first, then casts (any new manual
##     order cancels the pending cast).
##   - Costs SP (Sunflash costs Nature energy instead) and has a cooldown.
##   - Works between surges too. Disabled while knocked down, in menus or in
##     Garden Edit Mode. Numbers live in SkillBook ([DEFAULT]).

signal skills_changed()

const PICK_RADIUS: float = 1.4        ## How close the cursor must be to a vermin / plant.
const PROJECTILE_SPEED: float = 18.0

@export_flags_3d_physics var ground_mask: int = 1
@export_flags_3d_physics var monster_mask: int = 8

static var instance: WillSkills = null

var book: SkillBook = SkillBook.new()
var cooldowns: Dictionary = {}        # skill id -> seconds left
var armed_index: int = -1

var _pending: Dictionary = {}         # {"index": int, "target": Variant, "repath": float}
var _pending_click: bool = false
var _hover_target: Variant = null      # Vermin / GardenPlant / Vector3 / edge uid (int)
var _hover_point: Vector3 = Vector3.ZERO
var _hover_reason: String = ""

var _ring: MeshInstance3D
var _ring_mesh: TorusMesh
var _ring_mat: StandardMaterial3D
var _ring_label: Label3D


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null
	UIState.targeting_skill = false


func _ready() -> void:
	_build_ring()
	var will: Player = _will()
	if will != null:
		will.manual_command.connect(_cancel_pending)
	PlayerProgress.knocked_out.connect(_on_knocked_out)


func _on_knocked_out() -> void:
	disarm()
	_cancel_pending()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var slot: int = Planting.hotkey_slot(key)   # F1–F9 or 1–9 → 1..9 (0 = not a hotbar key)
		var index: int = index_for_hotkey(slot)
		if index >= 0 and not key.ctrl_pressed and not key.shift_pressed and not key.alt_pressed \
				and not GardenEditMode.active:
			activate(index)
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE and armed_index >= 0:
			disarm()
			get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and armed_index >= 0:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_pending_click = true
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			disarm()
			get_viewport().set_input_as_handled()


## Index in book.skills of the spell on hotbar key `hotkey` (1–9), or -1.
func index_for_hotkey(hotkey: int) -> int:
	for i: int in book.skills.size():
		if book.skills[i].hotkey == hotkey:
			return i
	return -1


## Press a spell (index into book.skills). Arms the skill for targeting.
func activate(index: int) -> void:
	if index < 0 or index >= book.skills.size():
		return
	var reason: String = ready_reason(book.skills[index])
	if reason != "":
		GardenNetwork.log_event("%s: %s" % [book.skills[index].display_name, reason], Color(1.0, 0.7, 0.5))
		return
	if armed_index == index:
		disarm()
		return
	if Planting.instance != null:
		Planting.instance.cancel()   # a spell replaces planting
	armed_index = index
	UIState.targeting_skill = true
	_ring.visible = true
	_ring_label.visible = true
	skills_changed.emit()


func disarm() -> void:
	armed_index = -1
	_pending_click = false
	UIState.targeting_skill = false
	if _ring != null:
		_ring.visible = false
		_ring_label.visible = false
	skills_changed.emit()


## "" if the skill can be started now (ignores the target), else why not.
func ready_reason(skill: SkillData) -> String:
	if PlayerProgress.hp <= 0.0:
		return "Will is knocked down"
	if GardenEditMode.active:
		return "Leave Garden Edit first (E)"
	if UIState.menus_open > 0:
		return "Close the menu first"
	if cooldown_left(skill) > 0.0:
		return "Cooling down (%.1f s)" % cooldown_left(skill)
	if PlayerProgress.sp < float(skill.sp_cost):
		return "Need %d SP" % skill.sp_cost
	if GardenNetwork.energy < float(skill.energy_cost):
		return "Need %d Nature energy" % skill.energy_cost
	return ""


func cooldown_left(skill: SkillData) -> float:
	return float(cooldowns.get(skill.id, 0.0))


# ---------------------------------------------------------------------------
# Per frame
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	for id: String in cooldowns.keys():
		cooldowns[id] = maxf(0.0, float(cooldowns[id]) - delta)

	if armed_index >= 0:
		if ready_reason(book.skills[armed_index]) != "":
			disarm()
		else:
			_update_targeting()
	_update_pending(delta)


func _update_targeting() -> void:
	var skill: SkillData = book.skills[armed_index]
	_find_hover(skill)
	var ok: bool = _hover_reason == ""
	var ring_radius: float = skill.radius if skill.radius > 0.0 else 0.7
	_ring_mesh.inner_radius = ring_radius - 0.08
	_ring_mesh.outer_radius = ring_radius
	_ring_mat.albedo_color = Color(0.45, 1.0, 0.55, 0.8) if ok else Color(1.0, 0.35, 0.35, 0.8)
	var anchor: Vector3 = _target_position(_hover_target) if ok else _hover_point
	_ring.global_position = Vector3(anchor.x, 0.06, anchor.z)
	_ring_label.global_position = Vector3(anchor.x, 1.9, anchor.z)
	var will: Node3D = _will()
	var dist_note: String = ""
	if ok and will != null and _flat(anchor, will.global_position) > skill.cast_range:
		dist_note = "  (walks closer)"
	_ring_label.text = ("F%d %s%s" % [skill.hotkey, skill.display_name, dist_note]) if ok else _hover_reason
	_ring_label.modulate = Color(0.7, 1.0, 0.7) if ok else Color(1.0, 0.5, 0.5)

	if _pending_click:
		_pending_click = false
		if not ok:
			return
		_pending = {"index": armed_index, "target": _hover_target, "repath": 0.0}
		disarm()


func _update_pending(delta: float) -> void:
	if _pending.is_empty():
		return
	var skill: SkillData = book.skills[int(_pending["index"])]
	var target: Variant = _pending["target"]
	var will: Player = _will()
	if will == null or not _target_still_valid(skill, target) or ready_reason(skill) != "":
		if will != null and not _target_still_valid(skill, target):
			will.stop()
		_cancel_pending()
		return
	var pos: Vector3 = _target_position(target)
	if _flat(pos, will.global_position) > skill.cast_range:
		_pending["repath"] = float(_pending["repath"]) - delta
		if float(_pending["repath"]) <= 0.0:
			_pending["repath"] = 0.3
			will.move_to(pos)
		return
	will.stop()
	will.face_direction(pos - will.global_position)
	_cast(skill, target)
	_pending.clear()


func _cancel_pending() -> void:
	_pending.clear()


# ---------------------------------------------------------------------------
# Targeting
# ---------------------------------------------------------------------------

func _find_hover(skill: SkillData) -> void:
	_hover_target = null
	_hover_reason = ""
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		_hover_reason = "No camera"
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(mouse)
	var to: Vector3 = from + cam.project_ray_normal(mouse) * 1000.0
	var space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
	var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, ground_mask))
	if ground.is_empty():
		_hover_reason = "Point at the floor"
		return
	_hover_point = ground["position"]
	var world: GardenWorld = GardenWorld.find(get_tree())
	var will: Node3D = _will()

	match skill.target:
		SkillData.Target.ENEMY:
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, monster_mask))
			var v: Vermin = hit.get("collider") as Vermin
			if v == null:
				v = _nearest_in_group(&"vermin", _hover_point) as Vermin
			if v == null or v.is_dead():
				_hover_reason = "Point at a vermin"
			else:
				_hover_target = v
		SkillData.Target.PLANT:
			var p: GardenPlant = _nearest_in_group(&"garden_plant", _hover_point) as GardenPlant
			if p == null or p.is_dead():
				_hover_reason = "Point at one of your plants"
			elif skill.effect_id == "heal_plant" and not p.is_wounded():
				_hover_reason = "This plant is at full health"
			else:
				_hover_target = p
		SkillData.Target.AREA:
			_hover_target = _hover_point
		SkillData.Target.ROOT_SEGMENT:
			var edge: int = world.pick_edge(_hover_point) if world != null else 0
			if edge == 0:
				_hover_reason = "Point at a root"
			elif not GardenNetwork.is_root_severed(edge):
				_hover_reason = "This root is healthy"
			else:
				_hover_target = edge
		SkillData.Target.CREEP_PATH:
			if world == null or will == null:
				_hover_reason = "No garden here"
			else:
				_hover_reason = world.check_root_knot(_hover_point, will.global_position, true)
				if _hover_reason == "":
					_hover_target = _hover_point


func _nearest_in_group(group: StringName, point: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = PICK_RADIUS
	for node: Node in get_tree().get_nodes_in_group(group):
		var n := node as Node3D
		if n == null:
			continue
		var d: float = _flat(n.global_position, point)
		if d < best_d:
			best_d = d
			best = n
	return best


func _target_still_valid(skill: SkillData, target: Variant) -> bool:
	match skill.target:
		SkillData.Target.ENEMY:
			return is_instance_valid(target) and not (target as Vermin).is_dead()
		SkillData.Target.PLANT:
			return is_instance_valid(target) and not (target as GardenPlant).is_dead()
		SkillData.Target.ROOT_SEGMENT:
			return GardenNetwork.is_root_severed(int(target))
	return true


func _target_position(target: Variant) -> Vector3:
	if target is Node3D and is_instance_valid(target):
		return (target as Node3D).global_position
	if target is Vector3:
		return target
	if target is int:
		var world: GardenWorld = GardenWorld.find(get_tree())
		if world != null:
			return world.edge_midpoint(int(target))
	return _hover_point


# ---------------------------------------------------------------------------
# Effects
# ---------------------------------------------------------------------------

func _cast(skill: SkillData, target: Variant) -> void:
	if not PlayerProgress.try_spend_sp(skill.sp_cost):
		return
	if skill.energy_cost > 0 and not GardenNetwork.try_spend(0, skill.energy_cost):
		PlayerProgress.sp += float(skill.sp_cost)   # Refund: shouldn't happen (checked above).
		return
	cooldowns[skill.id] = skill.cooldown_sec
	var power: float = skill.power_at(PlayerProgress.level)
	var will: Node3D = _will()
	var pos: Vector3 = _target_position(target)
	if will is Player:
		(will as Player).play_cast(pos)

	match skill.effect_id:
		"ranged_projectile":
			_shoot_seed(will.global_position + Vector3.UP * 1.0, target as Vermin, power)
		"lash_slow":
			var v := target as Vermin
			v.take_damage(power, "will")
			v.apply_slow(skill.magnitude, skill.duration)
			_burst(pos, 0.9, Color(0.55, 0.35, 0.15))
		"free_root_knot":
			var world: GardenWorld = GardenWorld.find(get_tree())
			if world != null and world.add_root_knot(pos, true) != 0:
				GardenNetwork.log_event("Creep Surge: the roots push forward.", Color(0.6, 0.9, 0.5))
			_burst(pos, 1.5, Color(0.35, 0.7, 0.3))
		"attack_speed_buff":
			(target as GardenPlant).add_haste(skill.magnitude, skill.duration)
			_burst(pos, 1.0, Color(1.0, 0.95, 0.4))
		"heal_plant":
			(target as GardenPlant).heal(power)
			_burst(pos, 1.0, Color(0.4, 1.0, 0.5))
		"shield_plant":
			(target as GardenPlant).add_shield(power, skill.duration)
			_burst(pos, 1.1, Color(0.6, 0.45, 0.25))
		"sun_burst":
			for node: Node in get_tree().get_nodes_in_group(&"vermin"):
				var v := node as Vermin
				if v != null and not v.is_dead() and _flat(v.global_position, pos) <= skill.radius:
					v.take_damage(power, "will")
					if not v.is_dead():
						v.apply_stun(skill.magnitude)
			_burst(pos, skill.radius, Color(1.0, 0.92, 0.45))
		"slow_cloud":
			var cloud := SporeCloud.new()
			cloud.radius = skill.radius
			cloud.lifetime = skill.duration
			cloud.slow_mult = skill.magnitude
			get_tree().current_scene.add_child(cloud)
			cloud.global_position = Vector3(pos.x, 0.0, pos.z)
		"repair_root":
			if GardenNetwork.repair_root(int(target), true):
				GardenNetwork.log_event("Reconnect: root stitched back together.", Color(0.6, 0.9, 0.5))
			_burst(pos, 0.8, Color(0.4, 1.0, 0.5))
	skills_changed.emit()


func _shoot_seed(from: Vector3, target: Vermin, damage: float) -> void:
	var aim: Vector3 = target.global_position + Vector3.UP * 0.4
	Fx.projectile(get_tree(), "seed", from, aim, PROJECTILE_SPEED, func() -> void:
		if is_instance_valid(target) and not target.is_dead():
			target.take_damage(damage, "will"))


## Spell flash: the concept's green leafy burst (or leaf-heal sparkles for green
## healing colours). Falls back to an expanding ring if the effect art is missing.
func _burst(pos: Vector3, radius: float, color: Color) -> void:
	var fx_name: String = "leaf_heal" if (color.g > 0.9 and color.r < 0.5) else "spell_burst"
	var fx: AnimatedSprite3D = Fx.play(get_tree(), fx_name, pos + Vector3.UP * 0.6, 14.0)
	if fx != null:
		var k: float = clampf(radius / 1.2, 0.8, 2.2)
		fx.scale = Vector3.ONE * k
		if fx_name == "spell_burst" and not (color.g > color.r):
			fx.modulate = color.lerp(Color.WHITE, 0.35)   # sun / bark spells keep their hue
		return
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.85
	mesh.outer_radius = 1.0
	ring.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.layers = 2
	get_tree().current_scene.add_child(ring)
	ring.global_position = Vector3(pos.x, 0.1, pos.z)
	ring.scale = Vector3.ONE * 0.2
	var tween: Tween = ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE * maxf(radius, 0.5), 0.35)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tween.chain().tween_callback(ring.queue_free)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _build_ring() -> void:
	var holder := Node3D.new()
	holder.top_level = true
	add_child(holder)
	_ring = MeshInstance3D.new()
	_ring_mesh = TorusMesh.new()
	_ring.mesh = _ring_mesh
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = _ring_mat
	_ring.layers = 2
	_ring.visible = false
	holder.add_child(_ring)
	_ring_label = Label3D.new()
	_ring_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ring_label.no_depth_test = true
	_ring_label.font_size = 28
	_ring_label.pixel_size = 0.004
	_ring_label.outline_size = 6
	_ring_label.visible = false
	holder.add_child(_ring_label)


func _will() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
