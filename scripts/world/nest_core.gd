class_name NestCore
extends Node3D
## A nest's core, torn out by Tongue Grab through a bud (Borrowed Tongue only, once
## the nest is weak: Locked Decision "nest cores, option b", rules in GAME_DESIGN).
## It rolls along Albie's roots to his mouth and waits there; one Big Bite eats it
## and the nest collapses (normal nest rewards plus a bonus). If Albie doesn't eat
## it in time it rolls back into the nest. Numbers: data/abilities.json "nest_core".

const GROUP := &"nest_core"

enum State { ROLLING, WAITING, RETURNING }

var nest: Vermin
var state: int = State.ROLLING

var _land: Vector3
var _speed: float = 6.0
var _wait_left: float = 15.0
var _ball: MeshInstance3D
var _mat: StandardMaterial3D
var _label: Label3D
var _age: float = 0.0


## `land`: where it stops in front of Albie.
func setup(the_nest: Vermin, land: Vector3, cfg: Dictionary) -> void:
	nest = the_nest
	_land = land
	_speed = float(cfg.get("roll_speed", 6.0))
	_wait_left = float(cfg.get("wait_sec", 15.0))


func _ready() -> void:
	add_to_group(GROUP)
	_ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.38
	sphere.height = 0.76
	_ball.mesh = sphere
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(0.85, 0.35, 1.0)
	_mat.no_depth_test = true
	_mat.render_priority = 3
	_ball.material_override = _mat
	_ball.layers = 2
	_ball.position.y = 0.4
	add_child(_ball)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 15
	_label.pixel_size = SideSprite.METRES_PER_PIXEL
	_label.font = HudKit.font()
	_label.outline_size = 6
	_label.modulate = Color(0.95, 0.75, 1.0)
	_label.position.y = 1.2
	_label.layers = 2
	add_child(_label)
	_update_label()


func _process(delta: float) -> void:
	_age += delta
	# Pulse so it reads as alive and important.
	var pulse: float = 0.5 + 0.5 * sin(_age * 9.0)
	_mat.albedo_color = Color(0.85, 0.35, 1.0).lerp(Color(1.0, 0.85, 1.0), pulse * 0.6)
	_ball.scale = Vector3.ONE * (1.0 + pulse * 0.12)
	if nest == null or not is_instance_valid(nest) or nest.is_dead():
		queue_free()   # the nest died some other way: the core goes with it
		return
	match state:
		State.ROLLING:
			if _roll_toward(_land, _speed, delta):
				state = State.WAITING
		State.WAITING:
			_wait_left -= delta
			if _wait_left <= 0.0:
				state = State.RETURNING
				GardenNetwork.log_event("The nest core rolled back home. Too slow!", Color(0.85, 0.7, 1.0))
		State.RETURNING:
			if _roll_toward(nest.global_position, _speed * 1.5, delta):
				queue_free()
	_update_label()


## Rolls along the floor; true on arrival.
func _roll_toward(goal: Vector3, speed: float, delta: float) -> bool:
	var to := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var step: float = speed * delta
	if to.length() <= step:
		global_position = Vector3(goal.x, global_position.y, goal.z)
		return true
	global_position += to.normalized() * step
	_ball.rotate_z(-signf(to.x) * step / 0.38)
	return false


func is_edible() -> bool:
	return state != State.RETURNING and nest != null and is_instance_valid(nest) and not nest.is_dead()


## Big Bite: swallowed. The nest collapses with its usual rewards, plus a bonus.
func eat(bonus_biomass: int) -> void:
	if not is_edible():
		return
	var the_nest: Vermin = nest
	nest = null
	if bonus_biomass > 0:
		GardenNetwork.add_biomass(bonus_biomass)
	GardenNetwork.log_event("Albie swallows the nest core! The nest collapses. +%d Biomass" % bonus_biomass, Color(0.95, 0.7, 1.0))
	Fx.damage_number(get_tree(), global_position + Vector3.UP * 1.4, 0.0, Color(0.95, 0.75, 1.0), "CORE EATEN! +%d" % bonus_biomass)
	the_nest.take_damage(the_nest.hp * 100.0 + 1000.0, "core")
	queue_free()


func _update_label() -> void:
	match state:
		State.ROLLING:
			_label.text = "Nest core!"
		State.WAITING:
			_label.text = "Nest core: Big Bite it! (Q) %d" % ceili(_wait_left)
		State.RETURNING:
			_label.text = "Nest core (slipping away)"
