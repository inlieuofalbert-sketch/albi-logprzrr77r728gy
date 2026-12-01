class_name AlbieAbilities
extends Node3D
## Albie's two active abilities (Locked Decision 15). Seed spit stays automatic.
##   Q  Big Bite:    a stalk lunge at a vermin in reach; huge damage (ignores
##                   armour), bonus Biomass on a kill.
##   E  Tongue Grab: yanks a vermin in range to just in front of Albie and stuns
##                   it briefly (set-up for a Big Bite). Bosses are too heavy.
## Aim with the mouse: the vermin nearest the cursor that's in reach; if none is
## near the cursor, the nearest one in reach. Cooldowns only. Numbers live in
## data/abilities.json. Created by the player script in Albie mode.

const DATA_PATH := "res://data/abilities.json"

var albie: Player

var _cfg: Dictionary = {}
var _cooldown: Dictionary = {"bite": 0.0, "tongue": 0.0}
var _tongue: MeshInstance3D
var _tongue_target: Vermin = null
var _tongue_tip: Vector3 = Vector3.ZERO
var _tongue_time: float = 0.0
var _ring: MeshInstance3D
var _ring_mesh: TorusMesh
var _ring_time: float = 0.0
var _chips: Dictionary = {}   # "bite" / "tongue" -> {"shade": ColorRect, "time": Label, "frame": Control}


func _ready() -> void:
	_cfg = DataFile.load_json(DATA_PATH)
	_build_tongue()
	_build_ring()
	_build_chips()


func _bite_cfg() -> Dictionary:
	return _cfg.get("big_bite", {})


func _tongue_cfg() -> Dictionary:
	return _cfg.get("tongue_grab", {})


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or key.shift_pressed:
		return
	if GardenEditMode.active or not UIState.is_free_play():
		return
	if key.keycode == KEY_Q:
		try_bite()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_E:
		try_tongue()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	for id: String in _cooldown.keys():
		_cooldown[id] = maxf(0.0, float(_cooldown[id]) - delta)
	_update_chips()
	_update_tongue(delta)
	if _ring_time > 0.0:
		_ring_time -= delta
		_ring.global_position = Vector3(albie.global_position.x, albie.global_position.y + 0.05, albie.global_position.z)
		_ring.visible = _ring_time > 0.0


# ---------------------------------------------------------------------------
# Big Bite
# ---------------------------------------------------------------------------

func try_bite() -> void:
	var c: Dictionary = _bite_cfg()
	if not _albie_alive():
		return
	if float(_cooldown["bite"]) > 0.0:
		_say("Big Bite: %.1f s" % float(_cooldown["bite"]), Color(0.8, 0.8, 0.8))
		return
	var reach: float = float(c.get("reach", 3.2))
	var v: Vermin = _pick(reach)
	if v == null:
		_show_reach(reach)
		_say("Nothing in reach", Color(0.85, 0.85, 0.85))
		return
	_cooldown["bite"] = float(c.get("cooldown", 4.0))
	albie.play_cast(v.global_position)
	_lunge(v.global_position, float(c.get("lunge_metres", 0.9)))
	var source: String = "bite" if bool(c.get("ignores_armor", true)) else "will"
	v.take_damage(float(c.get("damage", 70.0)), source)
	Fx.play(get_tree(), "hit_spark", v.global_position + Vector3.UP * 0.5, 22.0)
	var room: PlateRoom = PlateRoom.instance
	if room != null:
		room.add_shake(0.35)
	if v.is_dead():
		var bonus: int = int(c.get("bonus_biomass_on_kill", 3))
		if bonus > 0:
			GardenNetwork.add_biomass(bonus)
		var heal: float = float(c.get("heal_on_kill", 0.0))
		if heal > 0.0:
			for h: int in GardenNetwork.get_heart_uids():
				GardenNetwork.heal_heart(h, heal)
		Fx.damage_number(get_tree(), v.global_position + Vector3.UP * 1.2, 0.0, Color(0.7, 1.0, 0.55),
			"CHOMP! +%d" % bonus if bonus > 0 else "CHOMP!")


## The stalk shoots toward the prey and snaps back.
func _lunge(at: Vector3, metres: float) -> void:
	var s: Node3D = albie.sprite
	if s == null or metres <= 0.0:
		return
	var dir := Vector3(at.x - albie.global_position.x, 0.0, at.z - albie.global_position.z)
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	var t: Tween = s.create_tween()
	t.tween_property(s, "position", dir * metres, 0.06).set_ease(Tween.EASE_OUT)
	t.tween_property(s, "position", Vector3.ZERO, 0.2).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)


# ---------------------------------------------------------------------------
# Tongue Grab
# ---------------------------------------------------------------------------

func try_tongue() -> void:
	var c: Dictionary = _tongue_cfg()
	if not _albie_alive() or _tongue_target != null:
		return
	if float(_cooldown["tongue"]) > 0.0:
		_say("Tongue Grab: %.1f s" % float(_cooldown["tongue"]), Color(0.8, 0.8, 0.8))
		return
	var rng: float = float(c.get("range", 10.0))
	var v: Vermin = _pick(rng)
	if v == null:
		_show_reach(rng)
		_say("Nothing in range", Color(0.85, 0.85, 0.85))
		return
	if v.is_boss() and not bool(c.get("can_grab_bosses", false)):
		_say("Too heavy to pull!", Color(1.0, 0.7, 0.5))
		return
	_cooldown["tongue"] = float(c.get("cooldown", 7.0))
	albie.play_cast(v.global_position)
	_tongue_target = v
	_tongue_tip = _mouth()
	_tongue_time = 0.0


## Tongue flies out (0.12 s), latches, then reels the prey in.
func _update_tongue(delta: float) -> void:
	if _tongue_target == null:
		_tongue.visible = false
		return
	var c: Dictionary = _tongue_cfg()
	var v: Vermin = _tongue_target
	if not is_instance_valid(v) or v.is_dead():
		_tongue_target = null
		_tongue.visible = false
		return
	var out_time: float = 0.12
	var pull: float = float(c.get("pull_seconds", 0.35))
	var prev: float = _tongue_time
	_tongue_time += delta
	var target_pos: Vector3 = v.global_position + Vector3.UP * 0.35
	if _tongue_time < out_time:
		_tongue_tip = _mouth().lerp(target_pos, _tongue_time / out_time)
	else:
		if prev < out_time:
			# Latched: a little damage, then the yank.
			var to := Vector3(v.global_position.x - albie.global_position.x, 0.0, v.global_position.z - albie.global_position.z)
			var land: Vector3 = albie.global_position + to.normalized() * float(c.get("land_distance", 1.7))
			v.take_damage(float(c.get("damage", 5.0)), "will")
			if is_instance_valid(v) and not v.is_dead():
				v.yank_to(land, pull, float(c.get("stun_seconds", 1.2)))
		_tongue_tip = target_pos
		if _tongue_time >= out_time + pull + 0.05:
			_tongue_target = null
			_tongue.visible = false
			return
	_draw_tongue(_mouth(), _tongue_tip)


func _draw_tongue(a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	if length < 0.05:
		_tongue.visible = false
		return
	_tongue.visible = true
	var t := Transform3D(Basis(), (a + b) * 0.5).looking_at(b, Vector3.UP)
	t.basis = t.basis * Basis.from_scale(Vector3(1.0, 1.0, length))
	_tongue.global_transform = t


# ---------------------------------------------------------------------------
# Aiming
# ---------------------------------------------------------------------------

## The vermin nearest the mouse within `reach` of Albie; else the nearest one in reach.
func _pick(reach: float) -> Vermin:
	var aim: Vector3 = _mouse_ground()
	var aim_radius: float = float(_cfg.get("aim_radius", 2.5))
	var best: Vermin = null
	var best_d: float = INF
	var near: Vermin = null
	var near_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := n as Vermin
		if v == null or v.is_dead() or v.is_static():
			continue
		var d_albie: float = _flat(v.global_position, albie.global_position)
		if d_albie > reach:
			continue
		var d_aim: float = _flat(v.global_position, aim)
		if d_aim <= aim_radius and d_aim < best_d:
			best_d = d_aim
			best = v
		if d_albie < near_d:
			near_d = d_albie
			near = v
	return best if best != null else near


## Where the mouse points on the floor (Albie's height).
func _mouse_ground() -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return albie.global_position
	var m: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(m)
	var dir: Vector3 = cam.project_ray_normal(m)
	var hit: Variant = Plane(Vector3.UP, albie.global_position.y).intersects_ray(from, dir)
	return hit if hit != null else albie.global_position


func _mouth() -> Vector3:
	return albie.global_position + Vector3.UP * Player.ALBIE_MOUTH_HEIGHT


func _albie_alive() -> bool:
	for h: int in GardenNetwork.get_heart_uids():
		if GardenNetwork.is_heart_alive(int(h)):
			return true
	return false


func _say(text: String, color: Color) -> void:
	Fx.damage_number(get_tree(), _mouth() + Vector3.UP * 0.4, 0.0, color, text)


func _show_reach(r: float) -> void:
	_ring_mesh.inner_radius = maxf(0.1, r - 0.08)
	_ring_mesh.outer_radius = r
	_ring_time = 0.7
	_ring.visible = true


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---------------------------------------------------------------------------
# Visual pieces
# ---------------------------------------------------------------------------

func _build_tongue() -> void:
	_tongue = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.13, 0.13, 1.0)
	_tongue.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.32, 0.45)
	mat.no_depth_test = true
	mat.render_priority = 4
	_tongue.material_override = mat
	_tongue.layers = 2
	_tongue.top_level = true
	_tongue.visible = false
	add_child(_tongue)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	_ring_mesh = TorusMesh.new()
	_ring_mesh.rings = 48
	_ring.mesh = _ring_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.75, 0.75, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	_ring.material_override = mat
	_ring.layers = 2
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)


## Two ability slots left of the hotbar: key, name, cooldown shade and seconds.
func _build_chips() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root: Control = HudKit.root(layer)
	var defs: Array = [["bite", String(_bite_cfg().get("key", "Q")), "Big Bite"],
		["tongue", String(_tongue_cfg().get("key", "E")), "Tongue Grab"]]
	for i: int in defs.size():
		var id: String = defs[i][0]
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(holder)
		holder.anchor_left = 0.0
		holder.anchor_right = 0.0
		holder.anchor_top = 1.0
		holder.anchor_bottom = 1.0
		holder.offset_left = 300 + i * 104
		holder.offset_right = holder.offset_left + 96
		holder.offset_top = -142
		holder.offset_bottom = -46
		var frame: TextureRect = HudKit.frame(holder, "slot", Vector2.ZERO, Vector2(96, 96))
		var name_label: Label = HudKit.label(String(defs[i][2]).replace(" ", "\n"), 17)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var r: Rect2 = HudKit.inner(frame, 0.1, 0.1, 0.9, 0.9)
		name_label.position = r.position
		name_label.size = r.size
		holder.add_child(name_label)
		var shade := ColorRect.new()
		shade.color = Color(0.0, 0.0, 0.0, 0.6)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.position = r.position
		shade.size = Vector2(r.size.x, 0.0)
		holder.add_child(shade)
		var time := HudKit.label("", 22, Color(1.0, 0.9, 0.6))
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		time.position = r.position
		time.size = r.size
		holder.add_child(time)
		var key_label: Label = HudKit.label(String(defs[i][1]), 22, Color(1.0, 0.85, 0.4))
		key_label.position = Vector2(4, -26)
		key_label.size = Vector2(88, 26)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		holder.add_child(key_label)
		holder.tooltip_text = "%s (%s)" % [defs[i][2], defs[i][1]]
		_chips[id] = {"shade": shade, "time": time, "rect": r}


func _update_chips() -> void:
	var totals: Dictionary = {
		"bite": float(_bite_cfg().get("cooldown", 4.0)),
		"tongue": float(_tongue_cfg().get("cooldown", 7.0)),
	}
	for id: String in _chips.keys():
		var chip: Dictionary = _chips[id]
		var left: float = float(_cooldown[id])
		var r: Rect2 = chip["rect"]
		var frac: float = clampf(left / maxf(0.01, float(totals[id])), 0.0, 1.0)
		var shade: ColorRect = chip["shade"]
		shade.size = Vector2(r.size.x, r.size.y * frac)
		shade.position = Vector2(r.position.x, r.position.y + r.size.y * (1.0 - frac))
		(chip["time"] as Label).text = ("%.1f" % left) if left > 0.0 else ""
