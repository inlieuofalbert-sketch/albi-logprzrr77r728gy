class_name Player
extends CharacterBody3D
## Will: Ragnarok Online-style player controller (Godot 4.7, PC). Locked camera.
## - Left click: walk there, pathfinding around obstacles (NavigationAgent3D).
## - Hold left click: keep walking toward the cursor, like RO.
## - WASD / arrows: optional camera-relative movement (cancels click-walk).
## - Left click a vermin: walk up and auto-attack it until it dies (RO basic attack).
## - Knocked down at 0 HP: lies still, then gets up beside the nearest living Heart.
## - Gravity via get_gravity().
## - 8-directional AnimatedSprite3D chosen from facing vs. the CURRENT camera angle,
##   updated every frame so the sprite turns correctly while the camera orbits.
##
## Children:
##   AnimatedSprite3D     (required)
##   NavigationAgent3D    (optional: without it, click-walk goes in a straight line)
##   Label3D              (optional, assign to `debug_label`)

## Index order matters: 0 = N (back to camera), clockwise as seen on screen.
const DIRECTION_SUFFIXES: PackedStringArray = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const SECTOR: float = TAU / 8.0

## Emitted when the player gives Will a new order by hand (click, WASD).
## Pending skill casts listen to this and cancel.
signal manual_command()

@export_group("Movement")
@export var move_speed: float = 5.0
@export var acceleration: float = 40.0
@export var deceleration: float = 50.0
@export var gravity_multiplier: float = 1.0
@export var keyboard_movement_enabled: bool = true

@export_group("Click To Move")
@export var click_to_move_enabled: bool = true
@export_flags_3d_physics var click_collision_mask: int = 1  ## Layers the click ray can hit (ground).
@export var arrive_distance: float = 0.2
@export var hold_repath_interval: float = 0.1  ## Seconds between re-targets while holding the button.
@export var stuck_timeout: float = 0.5         ## Give up if blocked this long.
## Optional marker (ring mesh, decal...) shown at the destination. Put it in Main, NOT under Player.
@export var click_marker: Node3D

@export_group("Basic attack [DEFAULT]")
## Seed Shot: Will's auto-attack flings seeds (ranged, no cooldown beyond attack speed).
@export var attack_range: float = 7.0
@export var attack_interval: float = 0.9
## Standing still with no orders, Will shoots the nearest vermin in range on his own.
@export var auto_attack: bool = true
@export_flags_3d_physics var monster_click_mask: int = 8  ## Physics layer 4 "Monsters".

@export_group("Animation")
@export var walk_prefix: String = "walk_"
@export var idle_prefix: String = "idle_"
@export_range(0.0, 20.0) var direction_hysteresis_degrees: float = 6.0
@export var debug_label: Label3D

@export_group("Sprite Setup")
## Character folder with manifest.json + 8-direction sheets (see SpriteSheetLoader).
## Empty = keep whatever SpriteFrames the scene assigns.
@export_dir var sprite_dir: String = "res://assets/characters/will_v2"
## How tall Will stands in the world (metres); sets pixel_size from the sheet.
@export var sprite_height_m: float = 1.8
@export var configure_sprite_on_ready: bool = true
## Characters live on render layer 2 so Decals (cull mask layer 1) never paint onto them.
@export_flags_3d_render var sprite_render_layers: int = 2

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var nav_agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D") as NavigationAgent3D

var _facing: Vector3 = Vector3.BACK
var _dir_index: int = 4  # "s"
const SIDE_METRES_PER_PIXEL: float = 17.5 / 1080.0
var _cast_time: float = 0.0   # > 0 while the cast animation owns the sprite
var _side_only: bool = false   # sheet only faces left/right: use the e / w rows
var _is_moving: bool = false

var _has_destination: bool = false
var _destination: Vector3 = Vector3.ZERO
var _using_nav: bool = false
var _click_held: bool = false
var _pending_click: bool = false
var _pending_click_pos: Vector2 = Vector2.ZERO
var _repath_timer: float = 0.0
var _stuck_time: float = 0.0

var _warned_missing: Dictionary = {}
var _attack_target: Vermin = null
var _attack_timer: float = 0.0

## Albie mode (data/scope.json "albie"): the hero is Albie, rooted on the Grove
## Heart. He never walks, only shoots what comes into range; the camera pans instead.
const ALBIE_SPRITE_DIR := "res://assets/characters/albie"
const ALBIE_MOUTH_HEIGHT: float = 1.9   ## [DEFAULT] where his seed spit starts (m)
var _rooted: bool = false
var _last_heart_hp: float = -1.0   # Albie mode: last seen Heart HP, to spot hits


func _ready() -> void:
	_ensure_key_action(&"move_up", PackedInt32Array([KEY_W, KEY_UP]))
	_ensure_key_action(&"move_down", PackedInt32Array([KEY_S, KEY_DOWN]))
	_ensure_key_action(&"move_left", PackedInt32Array([KEY_A, KEY_LEFT]))
	_ensure_key_action(&"move_right", PackedInt32Array([KEY_D, KEY_RIGHT]))

	_rooted = Scope.on("albie")
	if _rooted:
		RunState.ensure(get_tree())   # run tracker: regrow on death, attempt counter
		var abilities := AlbieAbilities.new()   # Q Big Bite, E Tongue Grab
		abilities.name = "AlbieAbilities"
		abilities.albie = self
		add_child(abilities)
		var mutations := MutationDirector.new()   # level-up offers, Bramble Border
		mutations.name = "MutationDirector"
		add_child(mutations)
		var alerts := ThreatAlerts.new()   # "your bud is under attack" off-screen
		alerts.name = "ThreatAlerts"
		add_child(alerts)
		sprite_dir = ALBIE_SPRITE_DIR
		click_to_move_enabled = false
		keyboard_movement_enabled = false   # A/D and the arrows pan the camera instead (PlateRoom)

	if configure_sprite_on_ready:
		_configure_sprite()

	if nav_agent != null:
		nav_agent.path_desired_distance = 0.4
		nav_agent.target_desired_distance = arrive_distance
		nav_agent.avoidance_enabled = false

	_set_marker_visible(false)
	add_to_group(&"player")
	PlayerProgress.knocked_out.connect(_on_knocked_out)
	PlayerProgress.revived.connect(_on_revived)

	_load_sprite_sheets()

	# Grey capsule stand-in until SpriteFrames are assigned.
	var placeholder: Node3D = get_node_or_null("PlaceholderBody") as Node3D
	if placeholder != null:
		placeholder.visible = sprite.sprite_frames == null


func _unhandled_input(event: InputEvent) -> void:
	if not click_to_move_enabled or GardenEditMode.active or UIState.menus_open > 0 or UIState.placing_unit \
			or UIState.targeting_skill:
		return  # In Garden Edit Mode, left click places things instead of walking.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_click_held = mb.pressed
			if mb.pressed:
				manual_command.emit()
				# The raycast runs in _physics_process, where the physics space is safe to query.
				_pending_click = true
				_pending_click_pos = mb.position
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _rooted:
		_stay_rooted()
	# 1) Gravity.
	if not is_on_floor():
		velocity += get_gravity() * gravity_multiplier * delta

	# 2) Clicks.
	_update_click(delta)
	_update_auto_attack(delta)
	_update_attack(delta)

	# 3) Desired direction.
	var wish_dir: Vector3 = Vector3.ZERO
	if UIState.menus_open == 0 and PlayerProgress.hp > 0.0:
		wish_dir = _get_wish_direction()  # No walking while a menu is open or knocked down.

	# 4) Horizontal acceleration (gravity owns velocity.y).
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if wish_dir != Vector3.ZERO:
		horizontal = horizontal.move_toward(wish_dir * move_speed, acceleration * delta)
		_facing = wish_dir.normalized()
	else:
		horizontal = horizontal.move_toward(Vector3.ZERO, deceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()

	_is_moving = wish_dir != Vector3.ZERO
	_update_stuck(delta)


func _process(_delta: float) -> void:
	# Every rendered frame: the camera may be orbiting even while we stand still.
	_update_animation()


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Walk to a world position (also used by NPC clicks, skills, cutscenes later).
func move_to(world_position: Vector3) -> void:
	_plate_path = PackedVector3Array()
	if PlateRoom.instance != null:
		var c: Vector2 = PlateRoom.instance.closest_walkable(Vector2(world_position.x, world_position.z))
		world_position = Vector3(c.x, world_position.y, c.y)   # off-floor clicks: nearest floor
	_destination = world_position
	_has_destination = true
	_stuck_time = 0.0
	_using_nav = _nav_ready()
	if _using_nav:
		nav_agent.target_position = world_position
	if click_marker != null:
		click_marker.global_position = world_position
	_set_marker_visible(true)


## Cancels click-walk completely (including a held mouse button).
func stop() -> void:
	_click_held = false
	_clear_destination()


func _clear_destination() -> void:
	_has_destination = false
	_plate_path = PackedVector3Array()
	_set_marker_visible(false)


## Walk to a vermin and keep hitting it (RO-style basic attack).
func attack(target: Vermin) -> void:
	_auto_acquired = false
	_attack_target = target
	_attack_timer = 0.0


func _update_attack(delta: float) -> void:
	_attack_timer = maxf(0.0, _attack_timer - delta)
	if _attack_target == null:
		return
	if not is_instance_valid(_attack_target) or _attack_target.is_dead() or PlayerProgress.hp <= 0.0 \
			or (_rooted and not _albie_alive()):
		_attack_target = null
		_clear_destination()
		return
	var to_target: Vector3 = _attack_target.global_position - global_position
	to_target.y = 0.0
	if to_target.length() > attack_range and _rooted:
		_attack_target = null   # Albie can't chase: let it go.
		return
	if to_target.length() > attack_range:
		# Chase: re-target the destination every frame without moving the marker.
		_destination = _attack_target.global_position
		_has_destination = true
		_using_nav = false   # Short chases go straight; vermin come to us anyway.
		return
	_has_destination = false
	face_direction(to_target)
	if _attack_timer <= 0.0:
		_attack_timer = attack_interval
		_shoot_seed(_attack_target)


## Seed Shot: a seed projectile; damage lands when it hits.
func _shoot_seed(target: Vermin) -> void:
	var dmg: float = PlayerProgress.attack_damage()
	play_cast(target.global_position)
	var from: Vector3 = global_position + Vector3.UP * (ALBIE_MOUTH_HEIGHT if _rooted else 1.0)
	var aim: Vector3 = target.global_position + Vector3.UP * 0.4
	Fx.projectile(get_tree(), "seed", from, aim, 18.0, func() -> void:
		if is_instance_valid(target) and not target.is_dead():
			target.take_damage(dmg, "will"))


var _auto_timer: float = 0.0
var _plate_path: PackedVector3Array = PackedVector3Array()
var _plate_i: int = 0
var _plate_goal: Vector3 = Vector3.INF
var _auto_acquired: bool = false


## Idle Will shoots the nearest vermin within range (doesn't chase it).
func _update_auto_attack(delta: float) -> void:
	if _auto_acquired and _attack_target != null and is_instance_valid(_attack_target):
		var d: Vector3 = _attack_target.global_position - global_position
		if Vector2(d.x, d.z).length() > attack_range:
			_attack_target = null   # walked out of range: let it go
			_auto_acquired = false
	if not auto_attack or _attack_target != null or _has_destination or _is_moving:
		return
	if PlayerProgress.hp <= 0.0 or GardenEditMode.active or UIState.menus_open > 0 \
			or UIState.placing_unit or UIState.targeting_skill or (_rooted and not _albie_alive()):
		return
	_auto_timer -= delta
	if _auto_timer > 0.0:
		return
	_auto_timer = 0.25
	var best: Vermin = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := n as Vermin
		if v == null or v.is_dead():
			continue
		var d: Vector3 = v.global_position - global_position
		var dist: float = Vector2(d.x, d.z).length()
		if dist > attack_range:
			continue
		# Albie's seed spit goes for the small fry first; the boss is Big Bite's job.
		var score: float = dist + (100.0 if _rooted and v.is_boss() else 0.0)
		if score < best_d:
			best_d = score
			best = v
	if best != null:
		attack(best)
		_auto_acquired = true


func _on_knocked_out() -> void:
	stop()
	_attack_target = null


func _on_revived() -> void:
	# Get back up beside the nearest living Heart.
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world == null:
		return
	var best: Vector3 = global_position
	var best_d: float = INF
	for h: int in GardenNetwork.get_heart_uids():
		if not GardenNetwork.is_heart_alive(h):
			continue
		var p: Vector3 = world.get_node_position(h)
		var d: float = p.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = p + Vector3(1.5, 0.0, 1.5)
	global_position = Vector3(best.x, global_position.y, best.z)
	velocity = Vector3.ZERO


## Albie mode: stay planted on the Grove Heart (the Heart's spot is Albie's spot).
func _stay_rooted() -> void:
	var world: GardenWorld = GardenWorld.find(get_tree())
	var hearts: Array = GardenNetwork.get_heart_uids()
	if world == null or hearts.is_empty():
		return
	var p: Vector3 = world.get_node_position(int(hearts[0]))
	global_position = Vector3(p.x, global_position.y, p.z)
	velocity = Vector3(0.0, velocity.y, 0.0)
	_check_albie_hurt(int(hearts[0]))


## Albie mode: the Heart is hidden, so its hits show on Albie (recoil pose + red number).
func _check_albie_hurt(heart_uid: int) -> void:
	var hp: float = GardenNetwork.get_heart_hp(heart_uid)
	if _last_heart_hp >= 0.0 and hp < _last_heart_hp - 0.01:
		Fx.damage_number(get_tree(), global_position + Vector3.UP * ALBIE_MOUTH_HEIGHT,
				_last_heart_hp - hp, Color(1.0, 0.55, 0.55))
		_play_pose("hurt")
	_last_heart_hp = hp


## Plays a one-shot clip (e.g. "hurt") in the current facing; idle resumes after it.
func _play_pose(clip: String) -> void:
	var anim := StringName(clip + "_" + DIRECTION_SUFFIXES[_dir_index])
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	sprite.play(anim)
	var frames: int = sprite.sprite_frames.get_frame_count(anim)
	_cast_time = maxf(0.35, float(frames) / maxf(1.0, sprite.sprite_frames.get_animation_speed(anim)))


## Albie mode: Albie's life is the Heart's. Down = no seed spit (regrow comes later).
func _albie_alive() -> bool:
	for h: int in GardenNetwork.get_heart_uids():
		if GardenNetwork.is_heart_alive(int(h)):
			return true
	return false


## True while the hero is rooted Albie (not walking Will).
func is_rooted() -> bool:
	return _rooted


func get_facing() -> Vector3:
	return _facing


func face_direction(world_dir: Vector3) -> void:
	var flat := Vector3(world_dir.x, 0.0, world_dir.z)
	if flat.length_squared() > 0.0001:
		_facing = flat.normalized()


# ---------------------------------------------------------------------------
# Movement
# ---------------------------------------------------------------------------

func _update_click(delta: float) -> void:
	if not click_to_move_enabled:
		return
	# The release may have been eaten by UI; trust the real button state.
	if _click_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_click_held = false

	_repath_timer -= delta
	var screen_pos: Vector2
	if _pending_click:
		screen_pos = _pending_click_pos
		_pending_click = false
	elif _click_held and _repath_timer <= 0.0:
		screen_pos = get_viewport().get_mouse_position()
	else:
		return

	_repath_timer = hold_repath_interval
	if PlayerProgress.hp <= 0.0:
		return
	# Clicking a vermin starts a basic attack; clicking ground walks (and cancels it).
	var monster_hit: Dictionary = _raycast_from_screen(screen_pos, monster_click_mask)
	if monster_hit.get("collider") is Vermin:
		attack(monster_hit["collider"] as Vermin)
		return
	var hit: Dictionary = _raycast_from_screen(screen_pos)
	if hit.has("position"):
		_attack_target = null
		move_to(hit["position"])


func _get_wish_direction() -> Vector3:
	if keyboard_movement_enabled:
		var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		if input != Vector2.ZERO:
			if _has_destination:
				stop()  # Keyboard cancels click-walk.
				manual_command.emit()
			_attack_target = null
			return (_cam_right() * input.x + _cam_forward() * -input.y).limit_length(1.0)

	if not _has_destination:
		return Vector3.ZERO

	var to_dest: Vector3 = _destination - global_position
	to_dest.y = 0.0
	if to_dest.length() <= arrive_distance:
		_clear_destination()  # Holding the button keeps re-targeting the cursor.
		return Vector3.ZERO

	var next_point: Vector3 = _destination
	var room: PlateRoom = PlateRoom.instance
	if not _using_nav and room != null:
		# Plate floors: walk the route round holes (stairwell) instead of a straight line.
		if _plate_path.is_empty() or Vector2(_plate_goal.x - _destination.x, _plate_goal.z - _destination.z).length() > 0.75:
			_plate_path = room.find_path(global_position, _destination)
			_plate_i = 0
			_plate_goal = _destination
		while _plate_i < _plate_path.size() - 1 \
				and Vector2(_plate_path[_plate_i].x - global_position.x, _plate_path[_plate_i].z - global_position.z).length() < 0.3:
			_plate_i += 1
		if _plate_i < _plate_path.size():
			next_point = _plate_path[_plate_i]
	# Clicked a spot the navmesh can't quite reach (edge of the walkway): the path
	# ends short of it. Stop at the path's end instead of pacing back and forth.
	if _using_nav and nav_agent.is_navigation_finished():
		_clear_destination()
		return Vector3.ZERO
	if _using_nav:
		# Refresh the path, then steer at the first path point that isn't right
		# under Will's feet (the first point is often his own position).
		nav_agent.get_next_path_position()
		var path: PackedVector3Array = nav_agent.get_current_navigation_path()
		if path.is_empty():
			_warn_nav_fallback()  # Truly no route: walk straight instead of freezing.
			_using_nav = false
		else:
			for k: int in range(nav_agent.get_current_navigation_path_index(), path.size()):
				var p: Vector3 = path[k]
				if Vector2(p.x - global_position.x, p.z - global_position.z).length() > 0.3:
					next_point = p
					break

	var to_next: Vector3 = next_point - global_position
	to_next.y = 0.0
	if to_next.length_squared() < 0.0001:
		return Vector3.ZERO
	return to_next.normalized()


var _nav_fallback_warned: bool = false


func _warn_nav_fallback() -> void:
	# Diagnostic: explains why pathfinding gave no usable route (shown in Output).
	var map: RID = nav_agent.get_navigation_map()
	var server_path: PackedVector3Array = NavigationServer3D.map_get_path(map, global_position, _destination, true)
	print("Nav fallback: agent path %d pts, server path %d pts, map iteration %d, from %s to %s" % [
		nav_agent.get_current_navigation_path().size(), server_path.size(),
		NavigationServer3D.map_get_iteration_id(map), global_position, _destination])
	if _nav_fallback_warned:
		return
	_nav_fallback_warned = true
	push_warning("Player: no navigation path to the clicked point; walking in a straight line. "
		+ "If this happens everywhere, the NavigationMesh is empty (see the 'NavMesh baked' line in Output).")


func _nav_ready() -> bool:
	if nav_agent == null:
		return false
	# The navigation map has no data until its first sync (first physics frame).
	return NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0


func _raycast_from_screen(screen_pos: Vector2, mask: int = -1) -> Dictionary:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var from: Vector3 = cam.project_ray_origin(screen_pos)
	var to: Vector3 = from + cam.project_ray_normal(screen_pos) * 1000.0
	var use_mask: int = click_collision_mask if mask < 0 else mask
	var query := PhysicsRayQueryParameters3D.create(from, to, use_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_stuck(delta: float) -> void:
	if not _has_destination or _click_held:
		_stuck_time = 0.0
		return
	var real_velocity: Vector3 = get_real_velocity()
	real_velocity.y = 0.0
	if real_velocity.length() < move_speed * 0.2:
		_stuck_time += delta
		if _stuck_time >= stuck_timeout:
			_clear_destination()
	else:
		_stuck_time = 0.0


func _set_marker_visible(value: bool) -> void:
	if click_marker != null:
		click_marker.visible = value


# ---------------------------------------------------------------------------
# Camera axes (read from whatever Camera3D is active)
# ---------------------------------------------------------------------------

func _cam_forward() -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		var f: Vector3 = -cam.global_basis.z
		f.y = 0.0
		if f.length_squared() > 0.0001:
			return f.normalized()
	return Vector3.FORWARD


func _cam_right() -> Vector3:
	return _cam_forward().cross(Vector3.UP)


# ---------------------------------------------------------------------------
# 8-directional animation
# ---------------------------------------------------------------------------

## 0..7 (N, NE, E, SE, S, SW, W, NW) for a world direction, as seen from the camera.
## local_z = facing "into the screen" (N), local_x = facing screen-right (E).
## atan2(local_x, local_z): 0 = N, +90° = E, ±180° = S, -90° = W.
func _compute_direction_index(world_dir: Vector3, current: int) -> int:
	var flat := Vector3(world_dir.x, 0.0, world_dir.z)
	if flat.length_squared() < 0.0001:
		return current
	flat = flat.normalized()
	if _side_only:
		# Face right (e = 2) or left (w = 6); walking straight up/down keeps the last.
		var sx: float = flat.dot(_cam_right())
		if sx > 0.2:
			return 2
		if sx < -0.2:
			return 6
		return current if current == 2 or current == 6 else 2

	var angle: float = atan2(flat.dot(_cam_right()), flat.dot(_cam_forward()))

	# Hysteresis: stay put until clearly past the sector edge (no flicker while orbiting).
	var limit: float = SECTOR * 0.5 + deg_to_rad(direction_hysteresis_degrees)
	if absf(angle_difference(float(current) * SECTOR, angle)) <= limit:
		return current

	return wrapi(roundi(angle / SECTOR), 0, 8)


## Will's spell cast: faces the target and plays the cast clip once.
func play_cast(target_pos: Vector3) -> void:
	var to := target_pos - global_position
	if to.length_squared() > 0.01:
		_dir_index = _compute_direction_index(to, _dir_index)
	var anim := StringName("cast_" + DIRECTION_SUFFIXES[_dir_index])
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	sprite.play(anim)
	var frames: int = sprite.sprite_frames.get_frame_count(anim)
	_cast_time = float(frames) / maxf(1.0, sprite.sprite_frames.get_animation_speed(anim))


func _update_animation() -> void:
	if _cast_time > 0.0:
		_cast_time -= get_process_delta_time()
		if not _is_moving:
			return
		_cast_time = 0.0   # walking cancels the pose
	_dir_index = _compute_direction_index(_facing, _dir_index)
	var prefix: String = walk_prefix if _is_moving else idle_prefix
	var anim: StringName = StringName(prefix + DIRECTION_SUFFIXES[_dir_index])

	if debug_label != null:
		if PlayerProgress.hp <= 0.0:
			debug_label.text = "KNOCKED DOWN"
		else:
			debug_label.text = "" if sprite.sprite_frames != null else String(anim)

	var frames: SpriteFrames = sprite.sprite_frames
	if frames == null:
		return
	if not frames.has_animation(anim):
		_warn_missing(anim)
		return
	if sprite.animation == anim and sprite.is_playing():
		return

	# Direction-only change keeps the walk cycle's frame; state change restarts.
	var same_state: bool = sprite.is_playing() and String(sprite.animation).begins_with(prefix)
	var old_frame: int = sprite.frame
	var old_progress: float = sprite.frame_progress

	sprite.play(anim)

	if same_state:
		var count: int = frames.get_frame_count(anim)
		if count > 0:
			sprite.set_frame_and_progress(old_frame % count, old_progress)


func _warn_missing(anim: StringName) -> void:
	if _warned_missing.has(anim):
		return
	_warned_missing[anim] = true
	push_warning("Player: SpriteFrames has no animation named '%s'." % anim)


func _load_sprite_sheets() -> void:
	if sprite_dir == "" or sprite.sprite_frames != null:
		return
	var data: Dictionary = SpriteSheetLoader.load_character(sprite_dir)
	if data.is_empty():
		return
	var cell: Vector2i = data["cell"]
	var body_px: int = maxi(1, int(data["body_px"]))
	sprite.sprite_frames = data["frames"]
	_side_only = bool(data.get("side", false))
	if _side_only:
		_dir_index = 2   # "e"
	sprite.pixel_size = sprite_height_m / float(body_px)
	if bool(data.get("side", false)):
		# Side-view pixel art: face the camera fully and draw 1 art pixel = 1 screen
		# pixel at 1080p on plate screens (ortho_size 17.5 → 61.7 px per metre).
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.pixel_size = SIDE_METRES_PER_PIXEL
	# Feet on the ground: the sheet's feet sit `feet_px` above the cell bottom.
	sprite.position = Vector3.ZERO
	sprite.centered = true
	sprite.offset = Vector2(0.0, cell.y * 0.5 - float(data["feet_px"]))
	if debug_label != null:
		debug_label.position.y = sprite_height_m + 0.5
	print("Player: loaded sprites from %s (%d px tall → pixel_size %.4f)" % [sprite_dir, body_px, sprite.pixel_size])


func _configure_sprite() -> void:
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS  # Spec: Nearest + mipmaps (no shimmer).
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.layers = sprite_render_layers


static func _ensure_key_action(action: StringName, keycodes: PackedInt32Array) -> void:
	# PackedInt32Array instead of Array[Key]: avoids a typed-array mismatch at runtime
	# that silently stopped the input actions from being created.
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for code: int in keycodes:
		var ev := InputEventKey.new()
		ev.set("physical_keycode", code)
		InputMap.action_add_event(action, ev)