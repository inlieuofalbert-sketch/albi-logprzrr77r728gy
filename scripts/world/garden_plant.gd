class_name GardenPlant
extends Node3D
## A grown plant unit standing in the garden. Joins the root network as a PLANT
## node (linked to the nearest connected root): uses nature-energy upkeep and
## shows connected / backup (weakened) / inactive status.
## Combat (placeholder numbers in PlantCatalog, [DEFAULT]):
##   - attacks the nearest vermin in range; flying vermin only if can_hit_flying
##   - BACKUP = greatly weakened (half damage); INACTIVE = doesn't fight
##   - Acid Vat splashes; Blood-Drinker absorbs blood (biomass per hit) and heals
##     nearby plants; Flesh-Eater absorbs more flesh per kill; Cactus Brute taunts
##   - Stage multiplier: Seedling ×1, Mature ×1.5, Evolved ×2.2 (evolution = stats only)
##   - Trait abilities [DEFAULT numbers]: Barbed Surface retaliates 3 dmg (× stage)
##     on melee hits · Needle Volley: every 3rd shot hits 2 extra vermin · Blood
##     Scent targets the most wounded · Siphon Roots heals the most wounded plant
##     within 5 m by 2 per hit · Lingering Acid leaves a 3 s acid pool · Clinging
##     Vines fights (weakened) even when cut off · Quick Digestion / Deep Vessel
##     ×1.5 flesh / blood biomass · Corrosive Blend ×1.5 damage to armored vermin ·
##     Rooted Jaw takes 15% less damage · Biomass Reserve +5 Biomass after a surge.
##   - Stats come from PlantLab.effective_stats() (form × stage × traits × graft),
##     the same numbers the Graft/Evolve previews show. Earns battle XP per kill.
## Placeholder look: coloured stalk + name/HP label, until PixelLab sprites exist.

const STAGE_MULT: Dictionary = {"Seedling": 1.0, "Mature": 1.5, "Evolved": 2.2}
const WEAKENED_MULT: float = 0.5   ## [DEFAULT] "greatly weakened" on backup connection

var plant: Dictionary = {}   # Set by PlantLab before adding to the tree.
var uid: int = 0
var hp: float = 1.0
var max_hp: float = 1.0

var _body: MeshInstance3D
var _body_mat: StandardMaterial3D
var _label: Label3D
var _form: UnitFormData
var _attack_timer: float = 0.0
var _dead: bool = false
var _flash: float = 0.0
var _shield: float = 0.0
var _shield_timer: float = 0.0
var _haste_mult: float = 1.0
var _haste_timer: float = 0.0
var _stats: Dictionary = {}
var _mods: Dictionary = {}
var _abilities: PackedStringArray = PackedStringArray()
var _tags: PackedStringArray = PackedStringArray()
var _volley_count: int = 0
var _blood_acc: float = 0.0
var _regen_acc: float = 0.0
var _sprout_left: float = 0.0
var _stun_left: float = 0.0   # dazed (the Rat King's roar): no attacks, no taunting


## Planted from the hotbar: pops out of the ground and starts fighting after `seconds`.
func start_sprout(seconds: float) -> void:
	_sprout_left = seconds
	var target: Node3D = _sprite if _sprite != null else _body
	if target != null:
		target.scale = Vector3(0.6, 0.15, 1.0)
		var t: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(target, "scale", Vector3.ONE, seconds)
	_update_label()


func is_sprouting() -> bool:
	return _sprout_left > 0.0


## Attack range in metres (for the range ring when placing / selecting).
func attack_range() -> float:
	return _range()


## Height of the drawn plant (metres), for menus and effects.
func visual_height() -> float:
	if _sprite != null:
		return _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0).get_height() * SideSprite.METRES_PER_PIXEL
	return 1.2


func _ready() -> void:
	add_to_group(&"garden_plant")
	_form = PlantLab.catalog.forms.get(String(plant.get("form_id", "")))
	_stats = PlantLab.effective_stats(plant)
	_read_traits()
	max_hp = float(_stats.get("max_hp", 100.0))
	hp = float(plant.get("hp", max_hp))
	hp = clampf(hp, 1.0, max_hp)
	uid = GardenNetwork.add_node(GardenNetwork.NodeKind.PLANT, float(_stats.get("upkeep", 1.0)))
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		world.register_node(uid, global_position, 0.0, false)
		var link: int = world.find_link_target(global_position, uid)
		if link != 0:
			GardenNetwork.connect_nodes(link, uid)
	_build_visual()
	GardenNetwork.network_changed.connect(_update_status_look)
	_update_status_look()


func _exit_tree() -> void:
	if GardenNetwork.network_changed.is_connected(_update_status_look):
		GardenNetwork.network_changed.disconnect(_update_status_look)


func _physics_process(delta: float) -> void:
	if _dead or _form == null:
		return
	if _sprout_left > 0.0:
		_sprout_left -= delta   # still sprouting: doesn't fight yet
		if _sprout_left <= 0.0:
			_update_label()
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_update_status_look()
	if _shield_timer > 0.0:
		_shield_timer -= delta
		if _shield_timer <= 0.0:
			_shield = 0.0
			_update_label()
	if _haste_timer > 0.0:
		_haste_timer -= delta
		if _haste_timer <= 0.0:
			_haste_mult = 1.0
			_update_label()
	if _stun_left > 0.0:
		_stun_left -= delta
		if _stun_left <= 0.0:
			_update_status_look()
		return
	var status: int = GardenNetwork.get_status(uid)
	if status == GardenNetwork.Status.INACTIVE:
		if not _tags.has("backup_cling"):
			return
		status = GardenNetwork.Status.BACKUP   # Clinging Vines: hangs on, weakened.
	var regen: float = float(_stats.get("regen", 0.0))
	if regen > 0.0 and hp < max_hp:
		_regen_acc += delta
		if _regen_acc >= 1.0:
			heal(regen * _regen_acc)
			_regen_acc = 0.0
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return
	var target: Vermin = _find_target()
	if target == null:
		return
	_attack_timer = float(_stats["interval"]) / _haste_mult
	_attack(target, status)


# ---------------------------------------------------------------------------
# Combat
# ---------------------------------------------------------------------------

## Re-reads stats after a graft, evolution or graft removal (keeps the HP ratio,
## or full HP after evolving), updates upkeep and the label.
## Shared Reflex (mutation): strike `target` once, wherever it is. A reflex, not
## a normal attack: it doesn't wait for the attack timer.
## Dazed for `seconds`: doesn't attack or taunt (the Rat King's entrance roar).
func stun(seconds: float) -> void:
	if _dead or seconds <= 0.0:
		return
	_stun_left = maxf(_stun_left, seconds)
	Fx.damage_number(get_tree(), global_position + Vector3.UP * (visual_height() + 0.2), 0.0, Color(0.7, 0.75, 1.0), "dazed")
	_update_status_look()


func is_stunned() -> bool:
	return _stun_left > 0.0


func reflex_strike(target: Vermin) -> void:
	if _dead or _form == null or is_sprouting() or target == null or target.is_dead() or _stun_left > 0.0:
		return
	var status: int = GardenNetwork.get_status(uid)
	if status == GardenNetwork.Status.INACTIVE:
		return
	Fx.damage_number(get_tree(), global_position + Vector3.UP * (visual_height() + 0.2), 0.0, Color(0.9, 0.6, 1.0), "!")
	_attack(target, status)


func refresh_stats() -> void:
	var ratio: float = hp / maxf(1.0, max_hp)
	_stats = PlantLab.effective_stats(plant)
	_read_traits()
	max_hp = float(_stats["max_hp"])
	hp = clampf(max_hp * ratio if plant.has("hp") else max_hp, 1.0, max_hp)
	plant["hp"] = hp
	GardenNetwork.set_upkeep(uid, float(_stats["upkeep"]))
	_update_status_look()


func is_dead() -> bool:
	return _dead


func taunts() -> bool:
	return _form != null and _form.taunts and _stun_left <= 0.0 and GardenNetwork.get_status(uid) != GardenNetwork.Status.INACTIVE


func take_damage(amount: float, attacker: Node3D = null) -> void:
	if _dead:
		return
	amount *= float(_mods.get("damage_taken_mult", 1.0))
	# Barbed Surface: hooked spines bite back at melee attackers.
	if _abilities.has("retaliate") and attacker is Vermin and not (attacker as Vermin).is_dead():
		(attacker as Vermin).take_damage(3.0 * float(STAGE_MULT.get(String(plant.get("stage", "Seedling")), 1.0)), "plant")
	if _shield > 0.0:
		var soaked: float = minf(_shield, amount)
		_shield -= soaked
		amount -= soaked
		if _shield <= 0.0:
			_shield_timer = 0.0
		_update_label()
		if amount <= 0.0:
			return
	hp -= amount
	plant["hp"] = hp
	_flash = 0.12
	ThreatAlerts.report(global_position, "bud%d" % uid, _form.display_name if _form != null else "bud")
	var top: float = 1.0
	if _sprite != null:
		top = _sprite.sprite_frames.get_frame_texture(&"idle", 0).get_height() * SideSprite.METRES_PER_PIXEL
		_sprite.modulate = Color(1.0, 0.55, 0.55)   # brief hurt flash (status look resets it)
		get_tree().create_timer(0.12).timeout.connect(_update_status_look)
	Fx.damage_number(get_tree(), global_position + Vector3.UP * (top + 0.1), amount, Fx.PLANT_DAMAGE_COLOR)
	if _body_mat != null:
		_body_mat.albedo_color = Color(1.0, 0.3, 0.3)
	_update_label()
	if hp <= 0.0:
		_dead = true
		PlantLab.plant_died(uid)


## Will's Root Ward. A new ward replaces a weaker one.
func add_shield(amount: float, seconds: float) -> void:
	if _dead:
		return
	_shield = maxf(_shield, amount)
	_shield_timer = seconds
	_update_label()


## Will's Rapid Growth.
func add_haste(mult: float, seconds: float) -> void:
	if _dead:
		return
	_haste_mult = maxf(_haste_mult, mult)
	_haste_timer = maxf(_haste_timer, seconds)
	_update_label()


func is_wounded() -> bool:
	return not _dead and hp < max_hp


func heal(amount: float) -> void:
	if _dead:
		return
	var before: float = hp
	hp = minf(max_hp, hp + amount)
	plant["hp"] = hp
	_update_label()
	if hp - before >= 1.0:
		Fx.damage_number(get_tree(), global_position + Vector3.UP * 1.2, 0.0, Fx.HEAL_COLOR, "+%d" % roundi(hp - before))


func _find_target() -> Vermin:
	var in_range: Array = _vermin_in_range()
	if in_range.is_empty():
		return null
	var best: Vermin = null
	var best_score: float = INF
	# Nest-first buds (Acid Vat): a nest in range wins, so a vat planted by a nest
	# keeps melting it through the surge. Self-defence: vermin within
	# nest_first_guard metres (chewing it, or filing past it) are shot first.
	if _form != null and _form.nest_first:
		var threat: Vermin = null
		var threat_d: float = INF
		for v: Vermin in in_range:
			var d: float = _flat(v.global_position)
			if v.type_id == "nest":
				if d < best_score:
					best_score = d
					best = v
			elif d <= _form.nest_first_guard and d < threat_d:
				threat_d = d
				threat = v
		if threat != null:
			return threat
		if best != null:
			return best
		best_score = INF
	for v: Vermin in in_range:
		# Blood Scent: most wounded first; otherwise nearest.
		var score: float = v.hp / maxf(1.0, v.max_hp) if _abilities.has("target_wounded") else _flat(v.global_position)
		if score < best_score:
			best_score = score
			best = v
	return best


func _vermin_in_range() -> Array:
	var list: Array = []
	var r: float = _range()
	for node: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := node as Vermin
		if v == null or v.is_dead() or (v.flying and not bool(_stats["hits_flying"])):
			continue
		if _flat(v.global_position) <= r:
			list.append(v)
	return list


func _flat(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _read_traits() -> void:
	_mods = PlantLab.plant_mods(plant)
	_abilities = PackedStringArray()
	_tags = PackedStringArray()
	for t: String in plant.get("traits", PackedStringArray()):
		var data: TraitData = PlantLab.catalog.traits.get(t)
		if data == null:
			continue
		if data.ability_id != "" and PlantLab.catalog.trait_applies(t, String(plant.get("form_id", ""))):
			_abilities.append(data.ability_id)
		_tags.append_array(data.network_tags)


func _attack(target: Vermin, status: int) -> void:
	if _sprite != null:
		SideSprite.face(_sprite, target.global_position.x - global_position.x)
		if _sprite.sprite_frames.has_animation(&"attack"):
			_sprite.play(&"attack")
	var dmg: float = float(_stats["damage"])
	if status == GardenNetwork.Status.BACKUP:
		dmg *= WEAKENED_MULT
	# Armor: acid halves it, Acid Gland / Chitin Melt ignore it (Vermin.take_damage).
	var source: String = "plant"
	if bool(_stats["armor_pierce"]):
		source = "pierce"
	elif bool(_stats.get("acid", false)):
		source = "acid"

	var victims: Array = [target]
	# Needle Volley: every 3rd attack also hits 2 more vermin in range.
	if _abilities.has("needle_volley"):
		_volley_count += 1
		if _volley_count >= 3:
			_volley_count = 0
			for v: Vermin in _vermin_in_range():
				if victims.size() >= 3:
					break
				if v != target:
					victims.append(v)
	var radius: float = float(_stats["area"])
	if radius > 0.0:
		victims.clear()
		for node: Node in get_tree().get_nodes_in_group(&"vermin"):
			var v := node as Vermin
			if v != null and not v.is_dead() and v.global_position.distance_to(target.global_position) <= radius:
				victims.append(v)

	var kills: int = 0
	var armor_mult: float = float(_mods.get("armor_damage_mult", 1.0))
	for v: Vermin in victims:
		var hit: float = dmg * (armor_mult if v.is_armored() else 1.0)
		v.take_damage(hit, source)
		if v.is_dead():
			kills += 1
	if kills > 0:
		PlantLab.add_plant_xp(plant, PlantLab.PLANT_XP_PER_KILL * kills)
	if _abilities.has("acid_pool"):
		var pool := AcidPool.new()
		get_tree().current_scene.add_child(pool)
		pool.global_position = Vector3(target.global_position.x, 0.0, target.global_position.z)
	if kills > 0 and _form.biomass_on_kill > 0:
		var gained: int = ceili(_form.biomass_on_kill * kills * float(_mods.get("digest_mult", 1.0)))
		GardenNetwork.add_biomass(gained)
		GardenNetwork.log_event("%s absorbed flesh: +%d Biomass" % [_form.display_name, gained], Color(0.85, 0.7, 0.5))
	if _form.biomass_per_hit > 0:
		# Deep Vessel: ×1.5 blood, banked as fractions until a whole Biomass.
		_blood_acc += _form.biomass_per_hit * float(_mods.get("blood_process_mult", 1.0))
		if _blood_acc >= 1.0:
			GardenNetwork.add_biomass(floori(_blood_acc))
			_blood_acc -= floorf(_blood_acc)
	if _abilities.has("siphon_heal"):
		var weakest: GardenPlant = null
		var lowest: float = 1.0
		for node: Node in get_tree().get_nodes_in_group(&"garden_plant"):
			var ally := node as GardenPlant
			if ally == null or ally == self or ally.is_dead() or _flat(ally.global_position) > 5.0:
				continue
			var ratio: float = ally.hp / maxf(1.0, ally.max_hp)
			if ratio < lowest:
				lowest = ratio
				weakest = ally
		if weakest != null:
			weakest.heal(2.0)
	if _form.heal_allies_per_hit > 0.0:
		for node: Node in get_tree().get_nodes_in_group(&"garden_plant"):
			var ally := node as GardenPlant
			if ally != null and ally != self and ally.global_position.distance_to(global_position) <= 4.0:
				ally.heal(_form.heal_allies_per_hit)


func _range() -> float:
	return float(_stats["range"])


func _has_trait(trait_id: String) -> bool:
	return (plant.get("traits", PackedStringArray()) as PackedStringArray).has(trait_id)


# ---------------------------------------------------------------------------
# Visuals
# ---------------------------------------------------------------------------

## Concept-art sprites per unit form (side view, 4-frame strips in assets/sprites/plants/).
const PLANT_SPRITES: Dictionary = {
	"cactus_brute": {"strip": "cactus", "clips": {"idle": {"frames": [0, 1, 2, 3], "fps": 4}}},
	"needle_spitter": {"strip": "seed_bulb", "clips": {"idle": {"frames": [0, 1], "fps": 3}, "attack": {"frames": [2, 3, 1], "fps": 10, "loop": false}}},
	"flesh_eater": {"strip": "thorn_vine", "clips": {"idle": {"frames": [0, 1], "fps": 3}, "attack": {"frames": [2, 3, 2, 1], "fps": 12, "loop": false}}},
	"blood_drinker": {"strip": "blood_drinker", "clips": {"idle": {"frames": [0, 1], "fps": 3}, "attack": {"frames": [2, 3, 3, 2], "fps": 10, "loop": false}}},
	"acid_vat": {"strip": "acid_vat", "clips": {"idle": {"frames": [0, 1], "fps": 3}, "attack": {"frames": [2, 3, 3, 1], "fps": 10, "loop": false}}},
}
var _sprite: AnimatedSprite3D


func _build_visual() -> void:
	var big: bool = _form != null and _form.sprite_size >= 256
	_body = MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.18 if not big else 0.28
	mesh.bottom_radius = 0.32 if not big else 0.45
	mesh.height = 1.0 if not big else 1.5
	_body.mesh = mesh
	_body.position.y = mesh.height * 0.5
	_body.layers = 2  # Characters layer: decals never paint onto units.
	_body_mat = StandardMaterial3D.new()
	_body.material_override = _body_mat
	add_child(_body)
	var info: Dictionary = PLANT_SPRITES.get(String(plant.get("form_id", "")), {})
	if not info.is_empty():
		_sprite = SideSprite.make_clips("res://assets/sprites/plants/%s.png" % info["strip"], 4, info["clips"], &"idle")
		if _sprite != null:
			_body.visible = false
			add_child(_sprite)
			_sprite.animation_finished.connect(func() -> void: _sprite.play(&"idle"))

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 26
	_label.pixel_size = 0.004
	_label.outline_size = 6
	_label.position.y = mesh.height + 0.45
	_label.layers = 2
	add_child(_label)
	if _sprite != null:
		var h: float = _sprite.sprite_frames.get_frame_texture(&"idle", 0).get_height() * SideSprite.METRES_PER_PIXEL
		_label.position.y = h + 0.3
		_label.font_size = 15
		_label.pixel_size = SideSprite.METRES_PER_PIXEL
		_label.font = HudKit.font()


func _update_status_look() -> void:
	if _body_mat == null:
		return
	var base: Color = _form.placeholder_color if _form != null else Color.WHITE
	if plant.has("variant_color"):
		base = plant["variant_color"]
	if bool(plant.get("evolve_pending", false)):
		base = base.lerp(Color(0.85, 0.8, 0.55), 0.6)   # Wrapped in a vine cocoon.
	if _sprite != null:
		match GardenNetwork.get_status(uid):
			GardenNetwork.Status.CONNECTED:
				_sprite.modulate = Color.WHITE if not bool(plant.get("evolve_pending", false)) else Color(1.0, 0.95, 0.75)
			GardenNetwork.Status.BACKUP:
				_sprite.modulate = Color(1.0, 0.8, 0.5)
			_:
				_sprite.modulate = Color(0.55, 0.55, 0.55)
	match GardenNetwork.get_status(uid):
		GardenNetwork.Status.CONNECTED:
			_body_mat.albedo_color = base
		GardenNetwork.Status.BACKUP:
			_body_mat.albedo_color = base.lerp(Color(1.0, 0.7, 0.2), 0.45)
		_:
			_body_mat.albedo_color = base.lerp(Color(0.5, 0.5, 0.5), 0.8)
	if _stun_left > 0.0 and _sprite != null:
		_sprite.modulate = Color(0.55, 0.6, 0.85)   # dazed: dim and bluish
	_update_label()


func _update_label() -> void:
	if _label == null:
		return
	var suffix: String = ""
	match GardenNetwork.get_status(uid):
		GardenNetwork.Status.BACKUP:
			suffix = " (weakened)"
		GardenNetwork.Status.INACTIVE:
			suffix = " (inactive)"
	if _stun_left > 0.0:
		suffix += " (dazed)"
	if _shield > 0.0:
		suffix += "  🛡%d" % ceili(_shield)
	if _haste_timer > 0.0:
		suffix += "  ⚡fast"
	if bool(plant.get("evolve_pending", false)):
		suffix += "  (cocoon)"
	if _sprout_left > 0.0:
		suffix += "  (sprouting)"
	if String(plant.get("graft", "")) != "":
		suffix += "  +%s" % (PlantLab.catalog.parts[String(plant["graft"])] as GraftPartData).display_name
	var name_text: String = _form.display_name if _form != null else "Plant"
	_label.text = "%s · %s%s\nHP %d/%d" % [name_text, String(plant.get("stage", "Seedling")), suffix,
		ceili(maxf(hp, 0.0)), int(max_hp)]
	if _sprite != null:
		# Concept look: no name tags on art; show them only when hurt or something's up.
		_label.visible = hp < max_hp or suffix != ""
