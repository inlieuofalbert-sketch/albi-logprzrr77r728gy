class_name Vermin
extends CharacterBody3D
## A mutated sewer creature that climbs up during a surge (placeholder art).
## Types and numbers live in data/vermin.json:
##   rat:   fast ground swarmer
##   roach: armored ground unit (takes half damage except from acid / Corrosive Blend)
##   gnat:  flying; only plants that can hit flying (Needle Spitter) and the hero can hurt it
##   nest:  a breach in the tunnel wall; never moves; surges climb out of it
##   rat_king: the B1F boss, waits in its lair until every nest is gone
## Albie mode ("job" in the data): rats rush Albie (only blockers stop them),
## roaches hunt buds, gnats fly to Creep Blooms; the Rat King marches on Albie.
## Classic mode: attack a nearby plant or Will (Cactus Brutes taunt), otherwise head
## for the nearest living Heart and attack it.

signal died(vermin: Vermin, killer_kind: String)

const DATA_PATH := "res://data/vermin.json"
const ROOT_BITE_SECONDS: float = 2.5   ## [DEFAULT] time on a root before it's severed (parked system)
const FLY_HEIGHT: float = 1.6

## Loaded from data/vermin.json on first use (values here are fallbacks).
static var TYPES: Dictionary = {}
static var AGGRO_RANGE: float = 3.0
static var TAUNT_RANGE: float = 4.5
static var ATTACK_REACH: float = 1.3
static var HEART_REACH: float = 1.6
static var BLOOM_REACH: float = 1.3
static var HEART_DAMAGE_MULT: float = 0.5   ## Hearts / Albie are tough: vermin deal half damage
static var NEST_ACID_MULT: float = 2.0      ## "acid vats melt nests"
static var NEST_BOUNTY_BIOMASS: int = 40
static var NEST_BOUNTY_XP: int = 60
static var BOSS_AGGRO: float = 11.0         ## classic: notices Will this close
static var BOSS_LEASH: float = 26.0         ## classic: won't chase further than this from its lair
static var BOSS_REACH: float = 2.1
static var BOSS_SUMMON_EVERY: float = 16.0  ## calls rats while fighting / marching
static var BOSS_SUMMON_COUNT: int = 2
static var BOSS_ENRAGE_AT: float = 0.5      ## berserk below this HP fraction
static var BOSS_ENRAGE_MULT: float = 1.4
static var BOSS_HUNT_SPEED: float = 1.4     ## Albie mode: speed multiplier while marching on Albie
static var BOSS_HEART_MULT: float = 1.0     ## the boss bites Albie at full strength
static var GUARD_AGGRO: float = 6.0
static var GUARD_LEASH: float = 14.0
static var _config_loaded: bool = false


## Reads data/vermin.json once.
## A number from the "boss" block of data/vermin.json (for one-off boss rules).
static func boss_num(key: String, default: float) -> float:
	var boss: Dictionary = DataFile.load_json(DATA_PATH).get("boss", {})
	return float(boss.get(key, default))


static func load_config() -> void:
	if _config_loaded:
		return
	_config_loaded = true
	var d: Dictionary = DataFile.load_json(DATA_PATH)
	TYPES = {}
	var types: Dictionary = d.get("types", {})
	for id: String in types.keys():
		var t: Dictionary = (types[id] as Dictionary).duplicate()
		var c: Variant = t.get("color", [0.5, 0.5, 0.5])
		if c is Array and (c as Array).size() >= 3:
			t["color"] = Color(float(c[0]), float(c[1]), float(c[2]))
		elif not (c is Color):
			t["color"] = Color(0.5, 0.5, 0.5)
		TYPES[id] = t
	AGGRO_RANGE = float(d.get("aggro_range", AGGRO_RANGE))
	TAUNT_RANGE = float(d.get("taunt_range", TAUNT_RANGE))
	ATTACK_REACH = float(d.get("attack_reach", ATTACK_REACH))
	HEART_REACH = float(d.get("heart_reach", HEART_REACH))
	BLOOM_REACH = float(d.get("bloom_reach", BLOOM_REACH))
	HEART_DAMAGE_MULT = float(d.get("heart_damage_mult", HEART_DAMAGE_MULT))
	var nest: Dictionary = d.get("nest", {})
	NEST_ACID_MULT = float(nest.get("acid_mult", NEST_ACID_MULT))
	NEST_BOUNTY_BIOMASS = int(nest.get("bounty_biomass", NEST_BOUNTY_BIOMASS))
	NEST_BOUNTY_XP = int(nest.get("bounty_xp", NEST_BOUNTY_XP))
	var boss: Dictionary = d.get("boss", {})
	BOSS_AGGRO = float(boss.get("aggro", BOSS_AGGRO))
	BOSS_LEASH = float(boss.get("leash", BOSS_LEASH))
	BOSS_REACH = float(boss.get("reach", BOSS_REACH))
	BOSS_SUMMON_EVERY = float(boss.get("summon_every", BOSS_SUMMON_EVERY))
	BOSS_SUMMON_COUNT = int(boss.get("summon_count", BOSS_SUMMON_COUNT))
	BOSS_ENRAGE_AT = float(boss.get("enrage_at", BOSS_ENRAGE_AT))
	BOSS_ENRAGE_MULT = float(boss.get("enrage_mult", BOSS_ENRAGE_MULT))
	BOSS_HUNT_SPEED = float(boss.get("hunt_speed_mult", BOSS_HUNT_SPEED))
	BOSS_HEART_MULT = float(boss.get("heart_damage_mult", BOSS_HEART_MULT))
	var guard: Dictionary = d.get("guard", {})
	GUARD_AGGRO = float(guard.get("aggro", GUARD_AGGRO))
	GUARD_LEASH = float(guard.get("leash", GUARD_LEASH))


## The data for one vermin type (name, hp, speed...), or {} if unknown.
static func type_data(kind: String) -> Dictionary:
	load_config()
	return TYPES.get(kind, {})


var type_id: String = "rat"
var data: Dictionary = {}
var hp: float = 1.0
var max_hp: float = 1.0
var flying: bool = false

var _target: Node3D = null       # GardenPlant or Player
var _target_heart: int = 0
var _target_bloom: int = 0       # Albie mode: a Creep Bloom (gnats)
var _speed_bonus: float = 1.0    # the Rat King marches faster
var _retarget_timer: float = 0.0
var _attack_timer: float = 0.0
var _bite_timer: float = 0.0
var _bite_edge: int = 0
var _agent: NavigationAgent3D
var _label: Label3D
var _sprite: AnimatedSprite3D
var _base_modulate: Color = Color.WHITE   # sprite tint (data "tint"); hit flashes return to it
var _dead: bool = false
var _slow_mult: float = 1.0
var _slow_timer: float = 0.0
var _stun_timer: float = 0.0
var room: PlateRoom                   # floor this one lives on (keeps it on that floor)
var _home: Vector3 = Vector3.INF      # boss / guard: the spot it holds
var _guard: bool = false
var _path: PackedVector3Array = PackedVector3Array()   # route on the floor's walk grid
var _path_i: int = 0
var _path_goal: Vector3 = Vector3.INF
var _path_timer: float = 0.0
var _summon_timer: float = 0.0
var _enraged: bool = false
var _boss_clock: float = 0.0       # boss: seconds since it started hunting (pauses with the game)
var _boss_reached: float = -1.0    # boss: when it first got its teeth into Albie
var _boss_tally: Dictionary = {}   # boss: damage taken by source, printed when it dies
var _rage_mult: float = 1.0


func setup(kind: String) -> void:
	type_id = kind
	data = type_data(kind)
	max_hp = float(data["hp"])
	hp = max_hp
	flying = bool(data["flying"])


func _ready() -> void:
	collision_layer = 8   # Physics layer 4 "Monsters"
	collision_mask = 1    # World
	add_to_group(&"vermin")
	var size: float = float(data["size"])
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = size
	shape.shape = sphere
	shape.position.y = size
	add_child(shape)

	var mesh := MeshInstance3D.new()
	if flying:
		var sphere_mesh := SphereMesh.new()
		sphere_mesh.radius = size
		sphere_mesh.height = size * 2.0
		mesh.mesh = sphere_mesh
	else:
		var capsule_mesh := CapsuleMesh.new()
		capsule_mesh.radius = size
		capsule_mesh.height = size * 2.6
		mesh.mesh = capsule_mesh
	mesh.rotation_degrees.x = 0.0 if flying else 90.0  # Ground vermin lie flat.
	mesh.position.y = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = data["color"]
	mesh.material_override = mat
	mesh.layers = 2
	add_child(mesh)
	# Concept art: animated side-view strip (assets/sprites/vermin/<type>.png).
	if is_static():
		mesh.visible = false   # the nest is painted into the tunnel plate
	elif is_boss():
		add_to_group(&"boss")
		_sprite = SideSprite.make_clips("res://assets/sprites/vermin/%s.png" % type_id, int(data.get("frames", 8)), {
			"walk": {"frames": [0, 1, 2, 3], "fps": 7.0, "loop": true},
			"attack": {"frames": [4, 5, 6, 7], "fps": 9.0, "loop": false},
		}, &"walk")
		if _sprite != null:
			mesh.visible = false
			add_child(_sprite)
			_sprite.animation_finished.connect(func() -> void: _sprite.play(&"walk"))
		else:
			mesh.scale = Vector3.ONE * 1.6
	else:
		# "sprite": reuse another type's strip (runner rats wear the rat's), "tint" recolours it.
		_sprite = SideSprite.make("res://assets/sprites/vermin/%s.png" % String(data.get("sprite", type_id)), 4, float(data.get("anim_fps", 10.0)))
		if _sprite != null:
			mesh.visible = false
			add_child(_sprite)
			var tint: Variant = data.get("tint", null)
			if tint is Array and (tint as Array).size() >= 3:
				_base_modulate = Color(float(tint[0]), float(tint[1]), float(tint[2]))
				_sprite.modulate = _base_modulate
			var scale_mult: float = float(data.get("sprite_scale", 1.0))
			if scale_mult != 1.0:
				_sprite.pixel_size *= scale_mult

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 24
	_label.pixel_size = 0.004
	_label.outline_size = 6
	_label.position.y = size * 2.0 + 0.4
	if _sprite != null:
		_label.position.y = _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0).get_height() * SideSprite.METRES_PER_PIXEL + 0.3
		_label.font_size = 15
		_label.pixel_size = SideSprite.METRES_PER_PIXEL
		_label.font = HudKit.font()
	_label.modulate = Color(1.0, 0.6, 0.6)
	add_child(_label)
	_update_label()

	if is_static():
		_label.position.y = 3.2
		_label.font_size = 20
		_label.pixel_size = SideSprite.METRES_PER_PIXEL
		_label.font = HudKit.font()
		_label.modulate = Color(0.85, 0.6, 1.0)
		_update_label()
	elif not flying:
		_agent = NavigationAgent3D.new()
		_agent.path_desired_distance = 0.5
		_agent.target_desired_distance = 0.5
		add_child(_agent)
	else:
		global_position.y = FLY_HEIGHT


func is_static() -> bool:
	return bool(data.get("static", false))


func is_boss() -> bool:
	return bool(data.get("boss", false))


## Boss: where it waits and walks back to (its lair).
func set_home(p: Vector3) -> void:
	_home = p


## Floor pack: holds this spot, chases Will when he comes near, then goes back.
func set_guard(p: Vector3) -> void:
	_home = p
	_guard = true


func _physics_process(delta: float) -> void:
	if _dead or is_static():
		return
	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_mult = 1.0
			_update_label()
	if _stun_timer > 0.0:
		_stun_timer -= delta
		velocity = Vector3.ZERO
		if _stun_timer <= 0.0:
			_update_label()
		return
	if is_boss() and _job() == "albie":
		_boss_hunt(delta)
		return
	if is_boss() or _guard:
		_guard_process(delta)
		return
	_retarget_timer -= delta
	if _retarget_timer <= 0.0 or not _goal_valid():
		_retarget_timer = 0.5
		_pick_target()

	var goal: Vector3 = global_position
	var reach: float = ATTACK_REACH
	if _target_valid():
		goal = _target.global_position
	elif _target_bloom != 0 and _bloom_alive():
		goal = GardenWorld.find(get_tree()).get_node_position(_target_bloom)
		reach = BLOOM_REACH
	elif _target_heart != 0:
		goal = GardenWorld.find(get_tree()).get_node_position(_target_heart)
		reach = HEART_REACH

	var to_goal := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	if to_goal.length() > reach:
		_move_toward(goal, delta)
		_attack_timer = 0.0
	else:
		velocity = Vector3.ZERO
		_attack_timer += delta
		if _attack_timer >= float(data["interval"]):
			_attack_timer = 0.0
			_hit_current_target()
	_chew_roots(delta)


# ---------------------------------------------------------------------------

func take_damage(amount: float, source: String = "") -> void:
	if _dead:
		return
	var armor: float = float(data["armor"])
	if is_static() and source == "acid":
		amount *= NEST_ACID_MULT
	if source == "pierce" or source == "bite":
		armor = 0.0            # Acid Gland graft, Chitin Melt mutation, Albie's Big Bite
	elif source == "acid":
		armor *= 0.5           # Acid Vat attacks and acid pools [DEFAULT]
	var dealt: float = amount * (1.0 - armor)
	hp -= dealt
	if is_boss():
		_boss_tally[source] = float(_boss_tally.get(source, 0.0)) + minf(dealt, dealt + hp)
	_update_label()
	if is_boss() and not _enraged and hp > 0.0 and hp <= max_hp * BOSS_ENRAGE_AT:
		_enraged = true
		_rage_mult = BOSS_ENRAGE_MULT
		_summon_timer = BOSS_SUMMON_EVERY   # calls rats right away
		if _sprite != null:
			_sprite.modulate = Color(1.0, 0.75, 0.75)
		GardenNetwork.log_event("%s screeches and goes berserk!" % data["name"], Color(1.0, 0.45, 0.4))
	var top: float = _sprite_height()
	Fx.damage_number(get_tree(), global_position + Vector3.UP * (top + 0.1), dealt)
	if _sprite != null and hp > 0.0:
		# Brief hit flash, back to its normal tint (bosses stay pink when berserk).
		var base: Color = Color(1.0, 0.75, 0.75) if _enraged else _base_modulate
		_sprite.modulate = Color(1.0, 0.45, 0.45)
		var ft: Tween = _sprite.create_tween()
		ft.tween_property(_sprite, "modulate", base, 0.15)
	Fx.play(get_tree(), "hit_spark", global_position + Vector3.UP * top * 0.5, 18.0)
	if hp <= 0.0:
		_dead = true
		if is_boss():
			print(_boss_report())
		died.emit(self, source)
		queue_free()


## Will's Root Lash / Spore Cloud. The strongest active slow wins.
func apply_slow(mult: float, seconds: float) -> void:
	if _dead:
		return
	if mult <= _slow_mult or _slow_timer <= 0.0:
		_slow_mult = mult
	_slow_timer = maxf(_slow_timer, seconds)
	_update_label()


## Tongue Grab: dragged to `pos` over `seconds`, then stunned for `stun` more.
func yank_to(pos: Vector3, seconds: float, stun: float) -> void:
	if _dead or is_static():
		return
	apply_stun(seconds + stun)
	_path = PackedVector3Array()   # plan a fresh route after landing
	var dest := Vector3(pos.x, FLY_HEIGHT if flying else global_position.y, pos.z)
	var t: Tween = create_tween()
	t.tween_property(self, "global_position", dest, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Big Bite: shoved `dist` metres along `dir` and dazed briefly. Bosses and nests
## don't budge.
func knock_back(dir: Vector3, dist: float, daze: float) -> void:
	if _dead or is_static() or is_boss():
		return
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.0001:
		return
	apply_stun(daze)
	_path = PackedVector3Array()
	var dest: Vector3 = global_position + d.normalized() * dist
	var r: PlateRoom = _floor_room()
	if r != null and not flying:
		var c: Vector2 = r.closest_walkable(Vector2(dest.x, dest.z))
		dest = Vector3(c.x, global_position.y, c.y)
	var t: Tween = create_tween()
	t.tween_property(self, "global_position", dest, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Sunflash: stops moving and attacking for a moment.
func apply_stun(seconds: float) -> void:
	if _dead:
		return
	_stun_timer = maxf(_stun_timer, seconds)
	_attack_timer = 0.0
	_update_label()


func is_armored() -> bool:
	return float(data.get("armor", 0.0)) > 0.0


func is_dead() -> bool:
	return _dead


## What this vermin goes for: "albie", "buds", "blooms" (Albie mode, from the data),
## or "any" (classic: whatever is close, then the Heart).
func _job() -> String:
	if not Scope.on("albie"):
		return "any"
	return String(data.get("job", "albie"))


func _pick_target() -> void:
	_target_bloom = 0
	var job: String = _job()
	if job == "any":
		_pick_target_classic()
		return
	_target = null
	_target_heart = 0
	# Blockers: a taunting bud (Cactus Brute) close by stops ground vermin. Gnats fly
	# over; runner rats (ignores_blockers) dodge past.
	if not flying and not bool(data.get("ignores_blockers", false)):
		_target = _nearest_plant(TAUNT_RANGE, true)
		if _target != null:
			return
	match job:
		"buds":
			_target = _nearest_plant(INF, false)
		"blooms":
			var world: GardenWorld = GardenWorld.find(get_tree())
			if world != null:
				_target_bloom = world.nearest_bloom(global_position)
			if _target_bloom == 0:
				_target = _nearest_plant(INF, false)
	if _target == null and _target_bloom == 0:
		_target_heart = _nearest_heart()


## Nearest living bud within `limit` (only taunting ones if `taunters_only`), or null.
func _nearest_plant(limit: float, taunters_only: bool) -> GardenPlant:
	var best: GardenPlant = null
	var best_d: float = limit
	for node: Node in get_tree().get_nodes_in_group(&"garden_plant"):
		var plant := node as GardenPlant
		if plant == null or plant.is_dead() or (taunters_only and not plant.taunts()):
			continue
		var d: float = _flat_dist(plant.global_position)
		if d <= best_d:
			best_d = d
			best = plant
	return best


## Nearest living Heart (= Albie in Albie mode), or 0.
func _nearest_heart() -> int:
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world == null:
		return 0
	var best: int = 0
	var best_d: float = INF
	for h: int in GardenNetwork.get_heart_uids():
		if not GardenNetwork.is_heart_alive(h):
			continue
		var d: float = _flat_dist(world.get_node_position(h))
		if d < best_d:
			best_d = d
			best = h
	return best


func _bloom_alive() -> bool:
	var world: GardenWorld = GardenWorld.find(get_tree())
	return world != null and world.is_creep_bloom(_target_bloom)


## True while the current target (bud, hero, bloom or Heart) still exists.
func _goal_valid() -> bool:
	if _target_valid():
		return true
	if _target_bloom != 0:
		return _bloom_alive()
	return _target_heart != 0 and GardenNetwork.is_heart_alive(_target_heart)


func _pick_target_classic() -> void:
	_target = null
	var best_d: float = AGGRO_RANGE
	# Cactus Brutes taunt from a bit further away.
	for node: Node in get_tree().get_nodes_in_group(&"garden_plant"):
		var plant := node as GardenPlant
		if plant == null or plant.is_dead():
			continue
		var d: float = _flat_dist(plant.global_position)
		var limit: float = TAUNT_RANGE if plant.taunts() else AGGRO_RANGE
		if d <= limit and (d < best_d or plant.taunts()):
			best_d = d
			_target = plant
			if plant.taunts():
				break
	if _target == null:
		var will: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
		if will != null and _flat_dist(will.global_position) <= AGGRO_RANGE and PlayerProgress.hp > 0.0 \
				and not Scope.on("albie"):   # Albie mode: hurt him through the Heart instead
			_target = will
	_target_heart = 0
	if _target == null:
		var world: GardenWorld = GardenWorld.find(get_tree())
		var best_h: float = INF
		for h: int in GardenNetwork.get_heart_uids():
			if not GardenNetwork.is_heart_alive(h):
				continue
			var d: float = _flat_dist(world.get_node_position(h))
			if d < best_h:
				best_h = d
				_target_heart = h


func _target_valid() -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	if _target is GardenPlant:
		return not (_target as GardenPlant).is_dead()
	return PlayerProgress.hp > 0.0


func _hit_current_target() -> void:
	var dmg: float = float(data["damage"])
	if _target_valid():
		if _target is GardenPlant:
			(_target as GardenPlant).take_damage(dmg, self)
		else:
			PlayerProgress.take_damage(dmg)
			Fx.damage_number(get_tree(), _target.global_position + Vector3.UP * 1.7, dmg, Color(1.0, 0.85, 0.85))
	elif _target_bloom != 0 and _bloom_alive():
		GardenWorld.find(get_tree()).damage_bloom(_target_bloom, dmg)
	elif _target_heart != 0 and GardenNetwork.is_heart_alive(_target_heart):
		GardenNetwork.damage_heart(_target_heart, dmg * (BOSS_HEART_MULT if is_boss() else HEART_DAMAGE_MULT))


func _move_toward(goal: Vector3, delta: float) -> void:
	var speed: float = float(data["speed"]) * _slow_mult * _rage_mult * _speed_bonus
	var next: Vector3 = goal
	var floor_room: PlateRoom = _floor_room()
	if floor_room != null and not flying:
		# Plate floors: follow a route on the walk grid (goes round the stairwell etc.).
		_path_timer -= delta
		if _path.is_empty() or _path_timer <= 0.0 or Vector2(_path_goal.x - goal.x, _path_goal.z - goal.z).length() > 1.0:
			_path = floor_room.find_path(global_position, goal)
			_path_i = 0
			_path_timer = 0.6
			_path_goal = goal
		while _path_i < _path.size() - 1 and _flat_dist(_path[_path_i]) < 0.35:
			_path_i += 1
		if _path_i < _path.size():
			next = _path[_path_i]
	elif _agent != null and NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) > 0:
		if _agent.target_position.distance_to(goal) > 0.5:
			_agent.target_position = goal
		_agent.get_next_path_position()
		var path: PackedVector3Array = _agent.get_current_navigation_path()
		# Same stepping as Will: skip path points right under our feet.
		for k: int in range(_agent.get_current_navigation_path_index(), path.size()):
			var p: Vector3 = path[k]
			if Vector2(p.x - global_position.x, p.z - global_position.z).length() > 0.3:
				next = p
				break
	var dir := Vector3(next.x - global_position.x, 0.0, next.z - global_position.z)
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	velocity = Vector3(dir.x * speed, 0.0, dir.z * speed)
	SideSprite.face(_sprite, velocity.x)
	if flying:
		global_position += velocity * delta
		global_position.y = FLY_HEIGHT
	else:
		if not is_on_floor():
			velocity += get_gravity() * delta * 10.0
		move_and_slide()
		if floor_room != null:
			_stay_on_floor()


func _chew_roots(delta: float) -> void:
	if flying or not Scope.on("root_severing"):
		return
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world == null:
		return
	var edge: int = world.pick_edge(global_position)
	if edge == 0 or GardenNetwork.is_root_severed(edge):
		_bite_timer = 0.0
		_bite_edge = 0
		return
	if edge != _bite_edge:
		_bite_edge = edge
		_bite_timer = 0.0
	var hardness: float = world.root_hardness(edge)
	_bite_timer += delta / hardness
	if _bite_timer >= ROOT_BITE_SECONDS:
		_bite_timer = 0.0
		GardenNetwork.sever_root(edge)
		GardenNetwork.log_event("A %s severed a root!" % String(data["name"]).to_lower(), Color(1.0, 0.45, 0.45))


## Height of the drawn creature (metres), for effects and tags.
func _sprite_height() -> float:
	if _sprite != null:
		return _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0).get_height() * SideSprite.METRES_PER_PIXEL
	return float(data.get("size", 0.4)) * 2.0


func _update_label() -> void:
	var status: String = ""
	if _stun_timer > 0.0:
		status = " ✶stunned"
	elif _slow_timer > 0.0:
		status = " ~slowed"
	elif type_id == "nest" and Mutations.has("borrowed_tongue") \
			and hp <= max_hp * float(DataFile.load_json("res://data/abilities.json").get("nest_core", {}).get("hp_frac", 0.2)):
		status = " ✦ core loose (E)"
	_label.text = "%s %d/%d%s" % [data["name"], ceili(maxf(hp, 0.0)), int(max_hp), status]
	# Concept look: no name tags; show HP only once hurt (or stunned / slowed).
	_label.visible = (hp < max_hp or status != "" or is_static()) and not is_boss()   # boss: HUD bar


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


# ---------------------------------------------------------------------------
# Floor boss
# ---------------------------------------------------------------------------

func _guard_process(delta: float) -> void:
	if _home == Vector3.INF:
		_home = global_position
	var boss: bool = is_boss()
	var aggro: float = BOSS_AGGRO if boss else GUARD_AGGRO
	var leash: float = BOSS_LEASH if boss else GUARD_LEASH
	var reach: float = BOSS_REACH if boss else ATTACK_REACH
	var will := get_tree().get_first_node_in_group(&"player") as Node3D
	var will_ok: bool = will != null and PlayerProgress.hp > 0.0 and not Scope.on("albie")
	_target = null
	if will_ok and _flat_dist(will.global_position) <= aggro \
			and Vector2(will.global_position.x - _home.x, will.global_position.z - _home.z).length() <= leash:
		_target = will
	else:
		# A taunting Cactus Brute in reach pulls it off course.
		for node: Node in get_tree().get_nodes_in_group(&"garden_plant"):
			var plant := node as GardenPlant
			if plant != null and not plant.is_dead() and _flat_dist(plant.global_position) <= TAUNT_RANGE:
				_target = plant
				break
	if _target == null:
		_summon_timer = 0.0
		if _flat_dist(_home) > 0.8:
			_move_toward(_home, delta)
			_stay_on_floor()
		else:
			velocity = Vector3.ZERO
		return
	# Fighting: the boss calls rats now and then.
	if boss:
		_summon_timer += delta
		if _summon_timer >= BOSS_SUMMON_EVERY / _rage_mult:
			_summon_timer = 0.0
			_summon_rats()
	var goal: Vector3 = _target.global_position
	if _flat_dist(goal) > reach:
		_move_toward(goal, delta)
		_stay_on_floor()
		_attack_timer = 0.0
	else:
		velocity = Vector3.ZERO
		SideSprite.face(_sprite, goal.x - global_position.x)
		_attack_timer += delta
		if _attack_timer >= float(data["interval"]) / _rage_mult:
			_attack_timer = 0.0
			if _sprite != null and _sprite.sprite_frames.has_animation(&"attack"):
				_sprite.play(&"attack")
			_hit_current_target()


## Albie mode: the boss leaves its lair and marches on Albie, calling its brood as it
## comes. A taunting bud (Cactus Brute) in its way gets bitten first.
func _boss_hunt(delta: float) -> void:
	_speed_bonus = BOSS_HUNT_SPEED
	_boss_clock += delta
	_target = _nearest_plant(TAUNT_RANGE, true)
	_target_bloom = 0
	_target_heart = 0 if _target != null else _nearest_heart()
	var goal: Vector3
	var reach: float = BOSS_REACH
	if _target != null:
		goal = _target.global_position
	elif _target_heart != 0:
		goal = GardenWorld.find(get_tree()).get_node_position(_target_heart)
		reach = BOSS_REACH + 0.4   # Albie is big
	else:
		velocity = Vector3.ZERO
		return
	_summon_timer += delta
	if _summon_timer >= BOSS_SUMMON_EVERY / _rage_mult:
		_summon_timer = 0.0
		_summon_rats()
	if _flat_dist(goal) > reach:
		_move_toward(goal, delta)
		_stay_on_floor()
		_attack_timer = 0.0
	else:
		velocity = Vector3.ZERO
		if _target == null and _boss_reached < 0.0:
			_boss_reached = _boss_clock
		SideSprite.face(_sprite, goal.x - global_position.x)
		_attack_timer += delta
		if _attack_timer >= float(data["interval"]) / _rage_mult:
			_attack_timer = 0.0
			if _sprite != null and _sprite.sprite_frames.has_animation(&"attack"):
				_sprite.play(&"attack")
			_hit_current_target()


## Playtest note printed to the Output panel when the boss dies: how long the
## fight took, when it reached Albie, and who did the damage.
func _boss_report() -> String:
	var parts: PackedStringArray = PackedStringArray()
	var keys: Array = _boss_tally.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return float(_boss_tally[a]) > float(_boss_tally[b]))
	for k: String in keys:
		parts.append("%s %d" % [k if k != "" else "?", roundi(float(_boss_tally[k]))])
	var reached: String = "never reached Albie" if _boss_reached < 0.0 else "reached Albie at %.1f s" % _boss_reached
	return "[boss] %s died after %.1f s (%s). Damage by source: %s" % [data["name"], _boss_clock, reached, ", ".join(parts)]


func _summon_rats() -> void:
	var parent: Node = get_parent()
	for i: int in BOSS_SUMMON_COUNT:
		var rat := Vermin.new()
		rat.setup("rat")
		rat.room = room
		parent.add_child(rat)
		rat.global_position = global_position + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(0.3, 1.2))
	Fx.play(get_tree(), "hit_spark", global_position + Vector3.UP * _sprite_height() * 0.8, 14.0)
	GardenNetwork.log_event("%s calls its brood!" % data["name"], Color(1.0, 0.6, 0.5))


## Plates have no walls: keep the boss on the traced floor (same as Will).
func _floor_room() -> PlateRoom:
	if room != null and is_instance_valid(room):
		return room
	return PlateRoom.home()   # surge vermin live on the Grove Heart's floor


func _stay_on_floor() -> void:
	var r: PlateRoom = _floor_room()
	if r == null:
		return
	var p := Vector2(global_position.x, global_position.z)
	var c: Vector2 = r.closest_walkable(p)
	if c.distance_to(p) > 0.001:
		global_position = Vector3(c.x, global_position.y, c.y)
