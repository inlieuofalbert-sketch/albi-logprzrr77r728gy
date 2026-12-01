class_name GardenHeart
extends Node3D
## A Heart placed in the level. Registers itself with GardenNetwork (data) and
## GardenWorld (position + creep). Place as a child of the GardenWorld node.
## The red sphere is a placeholder until Heart art exists; it beats faster when
## hurt and turns grey when dead.

@export var max_hp: float = 300.0   ## [DEFAULT] (100 died in ~15 s to the first wave)
@export var creep_radius: float = 5.5   ## [DEFAULT] the starting garden zone (was 4)

var uid: int = 0
## Heart art (transparent PNG). Missing file = red sphere placeholder.
const HEART_TEXTURE: String = "res://assets/sprites/garden/grove_heart.png"
const GLOW_SHADER: Shader = preload("res://shaders/soft_glow.gdshader")
@export var sprite_height_m: float = 2.9   ## 64 art px at ~2 screen px each at 1080p (concept scale)

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _sprite: Sprite3D
var _glow: MeshInstance3D
var _beat_time: float = 0.0


const GROUP: StringName = &"grove_heart"
const BEAT_STRENGTH: float = 0.3   ## pulse size / flash / glow swing (1.0 = original)


func _ready() -> void:
	add_to_group(GROUP)
	uid = GardenNetwork.add_heart(max_hp)
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		world.register_node(uid, global_position, creep_radius, false)
	else:
		push_warning("GardenHeart: no GardenWorld in the scene; put Hearts under a GardenWorld node.")
	_build_visual()
	if Scope.on("albie"):
		visible = false   # Albie (the rooted hero) stands on this spot and IS the Heart now.


func _process(delta: float) -> void:
	if _sprite != null:
		_process_sprite(delta)
		return
	if not GardenNetwork.is_heart_alive(uid):
		_mat.albedo_color = Color(0.4, 0.4, 0.4)
		_mat.emission_enabled = false
		_mesh.scale = Vector3.ONE * 0.8
		return
	var hp_frac: float = GardenNetwork.get_heart_hp(uid) / maxf(1.0, GardenNetwork.get_heart_max_hp(uid))
	var beats_per_sec: float = lerpf(2.5, 0.8, hp_frac)  # Faster when hurt.
	_beat_time += delta * beats_per_sec * TAU
	_mesh.scale = Vector3.ONE * (1.0 + 0.08 * maxf(0.0, sin(_beat_time)))
	_mat.albedo_color = Color(0.85, 0.12, 0.18)
	_mat.emission_enabled = true


func _process_sprite(delta: float) -> void:
	if not GardenNetwork.is_heart_alive(uid):
		if _glow != null:
			_glow.visible = false
		_sprite.modulate = Color(0.45, 0.42, 0.42)
		_sprite.scale = Vector3.ONE * 0.85
		return
	var hp_frac: float = GardenNetwork.get_heart_hp(uid) / maxf(1.0, GardenNetwork.get_heart_max_hp(uid))
	var beats_per_sec: float = lerpf(2.5, 0.8, hp_frac)  # Faster when hurt.
	_beat_time += delta * beats_per_sec * TAU
	# Calm heartbeat: 30% of the original pulse (asked for 70% less).
	var beat: float = maxf(0.0, sin(_beat_time)) * BEAT_STRENGTH
	_sprite.scale = Vector3(1.0 + 0.04 * beat, 1.0 + 0.06 * beat, 1.0)
	# Flash redder when badly hurt.
	var hurt: float = clampf(1.0 - hp_frac * 2.0, 0.0, 1.0)
	_sprite.modulate = Color(1.0 + 0.3 * beat, 1.0 - 0.3 * hurt, 1.0 - 0.3 * hurt)
	if _glow != null:
		_glow.visible = true
		(_glow.material_override as ShaderMaterial).set_shader_parameter("strength", 0.35 + 0.25 * beat)


## Soft pink glow behind the Heart (additive), like the concept's glowing cores.
func _make_glow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(sprite_height_m * 1.6, sprite_height_m * 1.6)
	mi.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	mi.material_override = mat
	mi.position = Vector3(0.0, sprite_height_m * 0.5, -0.05)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_visual() -> void:
	var tex: Texture2D = Art.texture(HEART_TEXTURE)
	if tex != null:
		_sprite = Sprite3D.new()
		_sprite.texture = tex
		_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.shaded = false
		_sprite.pixel_size = sprite_height_m / float(tex.get_height())
		_sprite.centered = true
		# Feet on the ground: bottom of the image at y = 0.
		_sprite.offset = Vector2(0.0, tex.get_height() * 0.5)
		_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sprite)
		_glow = _make_glow()
		add_child(_glow)
		return
	_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.6
	sphere.height = 1.2
	_mesh.mesh = sphere
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.85, 0.12, 0.18)
	_mat.emission_enabled = true
	_mat.emission = Color(0.6, 0.05, 0.1)
	_mesh.material_override = _mat
	_mesh.position.y = 0.6
	add_child(_mesh)
