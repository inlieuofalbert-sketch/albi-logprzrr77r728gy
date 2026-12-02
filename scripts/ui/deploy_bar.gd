class_name Planting
extends CanvasLayer
## Tower-defense planting (on the scene's old "DeployBar" node). Replaces the
## Root Nursery queue → storage → loadout → deploy flow with:
##   F1–F6 (or 1–6, or click the hotbar slot) pick a seed. Albie mode: F1–F3 are the
##   starting buds; F4 / F5 unlock as seed offers during the run (RunSeeds). The garden zone (creep)
##   glows; a see-through plant + its attack range ring follow the mouse.
##   Left click on the zone plants it: pay Biomass + Nature, it sprouts in a few
##   seconds and then fights. Right click / Esc cancels.
##   Click a planted plant: Upgrade · Move · Uproot (half refund).
##   Click a Creep Bloom: Uproot.  Click the Grove Heart: Mutate · Breed · Graft.
## Seed 6 is the Creep Bloom: it spreads the garden zone (creep) around itself.

static var instance: Planting

const SEEDS: PackedStringArray = ["cactus_brute", "needle_spitter", "acid_vat", "flesh_eater", "blood_drinker", "creep_bloom"]
const BLOOM_ID: String = "creep_bloom"
const SPROUT_SECONDS: float = 3.0                ## [DEFAULT]
const UPROOT_REFUND: float = 0.5                 ## [DEFAULT]
## Strip art per seed: [file in assets/sprites/plants, frame count].
const STRIPS: Dictionary = {
	"cactus_brute": ["cactus", 4], "needle_spitter": ["seed_bulb", 4], "flesh_eater": ["thorn_vine", 4],
	"blood_drinker": ["blood_drinker", 4], "acid_vat": ["acid_vat", 4], "creep_bloom": ["creep_bloom", 4],
}

signal changed()

var _seed: int = -1                 # selected seed index (-1 = none)
var _moving: Dictionary = {}        # plant data being moved (free to re-plant)
var _moving_from: Vector3 = Vector3.ZERO
var _pending_click: bool = false
var _cursor_pos: Vector3 = Vector3.ZERO
var _cursor_ok: bool = false
var _reason: String = ""

var _ghost_holder: Node3D
var _ghost: AnimatedSprite3D
var _ring: MeshInstance3D
var _ring_mesh: TorusMesh
var _ring_mat: StandardMaterial3D
var _label: Label3D

var _menu: PanelContainer
var _menu_box: VBoxContainer
var _menu_target: Node3D = null      # GardenPlant / GardenHeart / bloom sprite
var _menu_bloom_uid: int = 0


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null
	UIState.placing_unit = false


func _ready() -> void:
	layer = 12
	_build_ghost()
	_build_menu()
	GardenNetwork.resources_changed.connect(func(_b: int, _e: float) -> void: changed.emit())


# ---------------------------------------------------------------------------
# Hotbar API (SkillBar draws the slots)
# ---------------------------------------------------------------------------

## F1–F9 / 1–9 → 1..9, anything else → 0.
static func hotkey_slot(key: InputEventKey) -> int:
	if key.keycode >= KEY_F1 and key.keycode <= KEY_F9:
		return key.keycode - KEY_F1 + 1
	var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
	if code >= KEY_1 and code <= KEY_9:
		return code - KEY_1 + 1
	return 0


func seed_count() -> int:
	return SEEDS.size()


func selected_seed() -> int:
	return _seed


func seed_name(i: int) -> String:
	if SEEDS[i] == BLOOM_ID:
		return "Creep Bloom"
	var form: UnitFormData = PlantLab.catalog.forms.get(SEEDS[i])
	return form.display_name if form != null else SEEDS[i]


func seed_description(i: int) -> String:
	match SEEDS[i]:
		"cactus_brute": return "Tank. Pulls vermin onto itself."
		"needle_spitter": return "Ranged. The only plant that hits flying gnats."
		"flesh_eater": return "Heavy melee. Eating vermin gives Biomass."
		"blood_drinker": return "Drains vermin and heals nearby plants."
		"acid_vat": return "Splash damage that eats through armor. Plant it by a nest: it always shoots the nest first."
		"creep_bloom": return "Spreads the garden zone %.1f m around itself, so you can plant further out." % GardenWorld.bloom_radius()
	return ""


## x = Biomass, y = Nature.
func seed_cost(i: int) -> Vector2i:
	if i < 0:
		return Vector2i.ZERO
	if SEEDS[i] == BLOOM_ID:
		return Vector2i(GardenWorld.bloom_cost(), 0)   # data/creep.json
	var form: UnitFormData = PlantLab.catalog.forms.get(SEEDS[i])
	var c := Vector2i(form.grow_biomass, form.grow_energy) if form != null else Vector2i(25, 10)
	if not Scope.on("nature_energy"):
		c.y = 0   # Biomass-only economy (Locked Decision 22).
	return c


## True if this seed hasn't turned up yet in the run (Albie mode seed offers).
func seed_locked(i: int) -> bool:
	return i >= 0 and i < SEEDS.size() and not RunSeeds.is_unlocked(SEEDS[i])


## "" if it can be planted right now (ignores where), else why not.
func seed_reason(i: int) -> String:
	if seed_locked(i):
		return "Not found yet: this seed turns up as an offer during the run"
	var c: Vector2i = seed_cost(i)
	if GardenNetwork.biomass < c.x:
		return "Need %d more Biomass" % (c.x - GardenNetwork.biomass)
	if GardenNetwork.energy < float(c.y):
		return "Need %d more Nature" % ceili(float(c.y) - GardenNetwork.energy)
	return ""


func seed_icon(i: int) -> Texture2D:
	var info: Array = STRIPS.get(SEEDS[i], [])
	if info.is_empty():
		return null
	var tex: Texture2D = Art.texture("res://assets/sprites/plants/%s.png" % info[0])
	if tex == null:
		return null
	var a := AtlasTexture.new()
	a.atlas = tex
	var fw: float = float(tex.get_width()) / float(info[1])
	a.region = Rect2(0, 0, fw, tex.get_height())
	return a


func select(i: int) -> void:
	if i < 0 or i >= SEEDS.size():
		return
	if _seed == i and _moving.is_empty():
		return   # already in hand (Esc / right click puts it away)
	if seed_locked(i):
		GardenNetwork.log_event("F%d: that seed hasn't turned up yet." % (i + 1), Color(0.8, 0.8, 0.8))
		return
	var why: String = seed_reason(i)
	if why != "":
		GardenNetwork.log_event("%s: %s" % [seed_name(i), why], Color(1.0, 0.7, 0.5))
		return
	_drop_move()
	_close_menu()
	if WillSkills.instance != null:
		WillSkills.instance.disarm()
	_seed = i
	_start_ghost(SEEDS[i])
	changed.emit()


func cancel() -> void:
	_drop_move()
	_seed = -1
	_stop_ghost()
	changed.emit()


# ---------------------------------------------------------------------------
# Input (in _input so clicks on plants / the Heart beat click-to-walk)
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if UIState.menus_open > 0:
		return
	var placing: bool = _seed >= 0 or not _moving.is_empty()
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var slot: int = hotkey_slot(key)
		if slot >= 1 and slot <= SEEDS.size() and not GardenEditMode.active \
				and not key.ctrl_pressed and not key.alt_pressed and not key.shift_pressed:
			select(slot - 1)
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE and (placing or _menu.visible):
			cancel()
			_close_menu()
			get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if placing or _menu.visible:
			cancel()
			_close_menu()
			get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT or GardenEditMode.active:
		return
	if get_viewport().gui_get_hovered_control() != null:
		return   # hotbar buttons, the menu bubble, ...
	if placing:
		_pending_click = true
		get_viewport().set_input_as_handled()
		return
	if UIState.targeting_skill:
		return
	if _try_pick(mb.position):
		get_viewport().set_input_as_handled()
	else:
		_close_menu()


# ---------------------------------------------------------------------------
# Per frame
# ---------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if _menu.visible:
		_place_menu()
	if _seed < 0 and _moving.is_empty():
		return
	if GardenEditMode.active or UIState.menus_open > 0 or UIState.targeting_skill or PlayerProgress.hp <= 0.0:
		cancel()
		return
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world == null:
		cancel()
		return
	_update_cursor()
	var id: String = _placing_id()
	if not _cursor_ok:
		_reason = "Point at the floor"
	elif not world.is_on_connected_creep(_cursor_pos):
		_reason = "Plant inside the glowing garden zone"
	elif id == BLOOM_ID:
		_reason = world.check_root_knot(_cursor_pos, _cursor_pos, true)
	else:
		_reason = world.check_unit_placement(_cursor_pos, _cursor_pos)
	if _reason == "" and _moving.is_empty():
		_reason = seed_reason(_seed)
	var ok: bool = _reason == ""
	_ghost_holder.global_position = _cursor_pos
	if _ghost != null:
		_ghost.modulate = Color(0.75, 1.0, 0.75, 0.75) if ok else Color(1.0, 0.45, 0.45, 0.6)
	_ring_mat.albedo_color = Color(0.5, 1.0, 0.55, 0.55) if ok else Color(1.0, 0.4, 0.4, 0.45)
	_label.text = "" if ok else _reason
	if _pending_click:
		_pending_click = false
		if ok:
			_plant_here(world, id)


func _placing_id() -> String:
	if not _moving.is_empty():
		return String(_moving["form_id"])
	return SEEDS[_seed]


func _plant_here(world: GardenWorld, id: String) -> void:
	var pos: Vector3 = _cursor_pos
	if not _moving.is_empty():
		var moved: Dictionary = _moving
		_moving = {}
		var node: GardenPlant = PlantLab.spawn_plant(moved, pos)
		node.start_sprout(0.5)
		_burst(pos)
		cancel()
		return
	var cost: Vector2i = seed_cost(_seed)
	if not GardenNetwork.try_spend(cost.x, cost.y):
		return
	if id == BLOOM_ID:
		if world.add_creep_bloom(pos) == 0:
			GardenNetwork.add_biomass(cost.x)   # couldn't link: refund
			return
		GardenNetwork.log_event("A Creep Bloom spreads the garden.", Color(0.6, 1.0, 0.55))
		_burst(pos)
		# Blooms are planted in chains: keep the seed in hand while it's affordable.
		if seed_reason(_seed) == "":
			return
		cancel()
		return
	else:
		var node: GardenPlant = PlantLab.spawn_plant(PlantLab.new_seedling(id), pos)
		node.start_sprout(SPROUT_SECONDS)
	_burst(pos)
	cancel()


func _update_cursor() -> void:
	_cursor_ok = false
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(mouse) * 1000.0, 1)
	var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return
	_cursor_pos = hit["position"]
	_cursor_ok = true


# ---------------------------------------------------------------------------
# Clicking things in the garden
# ---------------------------------------------------------------------------

func _try_pick(mouse: Vector2) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return false
	var best: Node3D = null
	var best_d: float = INF
	var best_bloom: int = 0
	var candidates: Array = []   # [node, height_m, bloom uid]
	for n: Node in get_tree().get_nodes_in_group(&"garden_plant"):
		var p := n as GardenPlant
		if p != null and not p.is_dead():
			candidates.append([p, p.visual_height(), 0])
	for n: Node in get_tree().get_nodes_in_group(GardenHeart.GROUP):
		var h := n as GardenHeart
		if h != null:
			candidates.append([h, h.sprite_height_m, 0])
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		for uid: int in world.get_blooms():
			var s: AnimatedSprite3D = world.bloom_sprite(uid)
			if s != null:
				candidates.append([s, _sprite_h(s), uid])
	for c: Array in candidates:
		var node: Node3D = c[0]
		if cam.is_position_behind(node.global_position):
			continue
		var foot: Vector2 = cam.unproject_position(node.global_position)
		var top: Vector2 = cam.unproject_position(node.global_position + Vector3.UP * float(c[1]))
		var h: float = maxf(24.0, foot.y - top.y)
		var rect := Rect2(foot.x - h * 0.45, top.y, h * 0.9, h).grow(6.0)
		if rect.has_point(mouse):
			var d: float = mouse.distance_to(Vector2(foot.x, (foot.y + top.y) * 0.5))
			if d < best_d:
				best_d = d
				best = node
				best_bloom = int(c[2])
	if best == null:
		return false
	_open_menu(best, best_bloom)
	return true


static func _sprite_h(s: AnimatedSprite3D) -> float:
	return s.sprite_frames.get_frame_texture(s.animation, 0).get_height() * s.pixel_size


func _open_menu(target: Node3D, bloom_uid: int) -> void:
	cancel()
	_menu_target = target
	_menu_bloom_uid = bloom_uid
	for c: Node in _menu_box.get_children():
		c.queue_free()
	if target is GardenPlant:
		_fill_plant_menu(target as GardenPlant)
	elif target is GardenHeart:
		_fill_heart_menu(target as GardenHeart)
	else:
		_fill_bloom_menu()
	_menu.visible = true
	_menu.reset_size()
	_place_menu()


func _close_menu() -> void:
	_menu.visible = false
	_menu_target = null
	_menu_bloom_uid = 0
	_ring.visible = _seed >= 0 or not _moving.is_empty()


func _fill_plant_menu(p: GardenPlant) -> void:
	var plant: Dictionary = p.plant
	var form: UnitFormData = PlantLab.catalog.forms.get(String(plant["form_id"]))
	var pname: String = form.display_name if form != null else "Plant"
	_menu_box.add_child(_title("%s  ·  %s" % [pname, String(plant.get("stage", "Seedling"))]))
	_menu_box.add_child(_text("HP %d / %d" % [ceili(p.hp), int(p.max_hp)]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_menu_box.add_child(row)
	var next: String = PlantLab.next_stage(plant)
	if next != "":
		var c: Vector2i = PlantLab.upgrade_cost(plant)
		var price: String = ("%d Biomass · %d Nature" % [c.x, c.y]) if c.y > 0 else ("%d Biomass" % c.x)
		var b: Button = _button("Upgrade → %s\n%s" % [next, price])
		b.disabled = not GardenNetwork.can_afford(c.x, c.y)
		b.pressed.connect(func() -> void:
			if PlantLab.upgrade_plant(p.uid):
				_burst(p.global_position)
				GardenNetwork.log_event("%s grew into a %s plant!" % [pname, next], Color(0.6, 1.0, 0.55))
			_close_menu())
		row.add_child(b)
	else:
		var b: Button = _button("Fully grown")
		b.disabled = true
		row.add_child(b)
	var mv: Button = _button("Move" if RunSeeds.can_move_now() else "Move\n(after the surge)")
	mv.disabled = not RunSeeds.can_move_now()
	mv.tooltip_text = "" if RunSeeds.can_move_now() else "Buds can only be moved between surges."
	mv.pressed.connect(func() -> void:
		var from: Vector3 = p.global_position
		var data: Dictionary = PlantLab.uproot_plant(p.uid)
		_close_menu()
		if not data.is_empty():
			_moving = data
			_moving_from = from
			_seed = -1
			_start_ghost(String(data["form_id"]))
			changed.emit())
	row.add_child(mv)
	var refund: int = int(round(float(seed_cost(SEEDS.find(String(plant["form_id"]))).x) * UPROOT_REFUND))
	var up: Button = _button("Uproot\n+%d Biomass" % refund)
	up.pressed.connect(func() -> void:
		PlantLab.uproot_plant(p.uid)
		GardenNetwork.add_biomass(refund)
		_close_menu())
	row.add_child(up)
	# Show its attack range while the menu is open.
	_ring_mesh.inner_radius = maxf(0.1, p.attack_range() - 0.06)
	_ring_mesh.outer_radius = p.attack_range()
	_ring_mat.albedo_color = Color(0.5, 1.0, 0.55, 0.5)
	_ghost_holder.global_position = p.global_position
	if _ghost != null:
		_ghost.visible = false
	_ring.visible = true


func _fill_bloom_menu() -> void:
	_menu_box.add_child(_title("Creep Bloom"))
	var uid: int = _menu_bloom_uid
	var world_now: GardenWorld = GardenWorld.find(get_tree())
	var hp_text: String = ""
	if world_now != null and world_now.is_creep_bloom(uid):
		hp_text = "HP %d / %d  ·  " % [ceili(world_now.bloom_hp(uid)), int(GardenWorld.bloom_max_hp())]
	_menu_box.add_child(_text(hp_text + "Spreads the garden zone %.1f m around itself. Gnats eat blooms." % GardenWorld.bloom_radius()))
	var refund: int = int(round(float(GardenWorld.bloom_cost()) * UPROOT_REFUND))
	var up: Button = _button("Uproot  +%d Biomass" % refund)
	up.pressed.connect(func() -> void:
		var world: GardenWorld = GardenWorld.find(get_tree())
		if world != null and world.is_creep_bloom(uid):
			world.remove_root_knot(uid)
			GardenNetwork.add_biomass(refund)
		_close_menu())
	_menu_box.add_child(up)


func _fill_heart_menu(h: GardenHeart) -> void:
	_menu_box.add_child(_title("Albie" if Scope.on("albie") else "Grove Heart"))
	if not Scope.on("heart_mutate_graft"):
		# Parked (scope freeze): no Mutate / Breed / Graft, just the Heart's health.
		_menu_box.add_child(_text(("HP %d / %d  ·  rooted here: keep him fed and alive" if Scope.on("albie")
			else "HP %d / %d  ·  the heart of the garden: keep it alive") % [
			ceili(GardenNetwork.get_heart_hp(h.uid)), int(GardenNetwork.get_heart_max_hp(h.uid))]))
		return
	_menu_box.add_child(_text("HP %d / %d  ·  plants here are mutated, bred and grafted" % [
		ceili(GardenNetwork.get_heart_hp(h.uid)), int(GardenNetwork.get_heart_max_hp(h.uid))]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_menu_box.add_child(row)
	var mut: Button = _button("Mutate")
	mut.pressed.connect(func() -> void:
		_close_menu()
		_open_garden_page(5))
	row.add_child(mut)
	var breed: Button = _button("Breed")
	breed.disabled = true
	breed.tooltip_text = "Coming soon: cross two plants to get a new one."
	row.add_child(breed)
	var graft: Button = _button("Graft")
	graft.pressed.connect(func() -> void:
		_close_menu()
		_open_garden_page(3))
	row.add_child(graft)


func _open_garden_page(page: int) -> void:
	var win: Node = get_tree().current_scene.get_node_or_null("RootNurseryWindow")
	if win != null and win.has_method("open_page"):
		win.call("open_page", page)


func _place_menu() -> void:
	if _menu_target == null or not is_instance_valid(_menu_target) \
			or (_menu_target is GardenPlant and (_menu_target as GardenPlant).is_dead()):
		_close_menu()
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var h: float = 2.0
	if _menu_target is GardenPlant:
		h = (_menu_target as GardenPlant).visual_height()
	elif _menu_target is GardenHeart:
		h = (_menu_target as GardenHeart).sprite_height_m
	elif _menu_target is AnimatedSprite3D:
		h = _sprite_h(_menu_target as AnimatedSprite3D)
	var top: Vector2 = cam.unproject_position(_menu_target.global_position + Vector3.UP * (h + 0.2))
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var size: Vector2 = _menu.size
	var pos := Vector2(top.x - size.x * 0.5, top.y - size.y - 6.0)
	pos.x = clampf(pos.x, 8.0, vp.x - size.x - 8.0)
	pos.y = clampf(pos.y, 90.0, vp.y - size.y - 200.0)
	_menu.position = pos


# ---------------------------------------------------------------------------
# Ghost + range ring
# ---------------------------------------------------------------------------

func _start_ghost(id: String) -> void:
	UIState.placing_unit = true
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	var info: Array = STRIPS.get(id, [])
	if not info.is_empty():
		_ghost = SideSprite.make("res://assets/sprites/plants/%s.png" % info[0], int(info[1]), 4.0)
		if _ghost != null:
			_ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			_ghost.no_depth_test = true
			_ghost_holder.add_child(_ghost)
	var r: float = GardenWorld.bloom_radius()
	if id != BLOOM_ID:
		var stats: Dictionary = PlantLab.effective_stats(PlantLab.new_seedling(id))
		r = float(stats.get("range", 2.0))
	_ring_mesh.inner_radius = maxf(0.1, r - 0.06)
	_ring_mesh.outer_radius = r
	_ring.visible = true
	_label.visible = true


func _stop_ghost() -> void:
	UIState.placing_unit = false
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_label.visible = false
	_ring.visible = _menu.visible and _menu_target is GardenPlant


## Cancelled while carrying a plant: put it back where it was.
func _drop_move() -> void:
	if _moving.is_empty():
		return
	var data: Dictionary = _moving
	_moving = {}
	PlantLab.spawn_plant(data, _moving_from)


func _build_ghost() -> void:
	_ghost_holder = Node3D.new()
	_ghost_holder.top_level = true
	add_child(_ghost_holder)
	_ring = MeshInstance3D.new()
	_ring_mesh = TorusMesh.new()
	_ring_mesh.rings = 48
	_ring.mesh = _ring_mesh
	_ring.scale = Vector3(1.0, 0.05, 1.0)   # flat on the floor
	_ring.position.y = 0.05
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.layers = 2
	_ring.visible = false
	_ghost_holder.add_child(_ring)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 18
	_label.pixel_size = SideSprite.METRES_PER_PIXEL
	_label.font = HudKit.font()
	_label.outline_size = 6
	_label.modulate = Color(1.0, 0.6, 0.55)
	_label.position.y = 2.6
	_label.visible = false
	_ghost_holder.add_child(_label)


func _burst(pos: Vector3) -> void:
	var fx: AnimatedSprite3D = Fx.play(get_tree(), "leaf_heal", pos + Vector3.UP * 0.5, 14.0)
	if fx != null:
		fx.scale = Vector3.ONE * 1.2


# ---------------------------------------------------------------------------
# Menu bubble UI
# ---------------------------------------------------------------------------

func _build_menu() -> void:
	_menu = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.10, 0.06, 0.94)
	sb.border_color = Color(0.78, 0.58, 0.28)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	_menu.add_theme_stylebox_override("panel", sb)
	_menu.visible = false
	add_child(_menu)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 6)
	_menu.add_child(_menu_box)


func _title(t: String) -> Label:
	return HudKit.label(t, 22, Color(1.0, 0.88, 0.6))


func _text(t: String) -> Label:
	return HudKit.label(t, 16)


func _button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(118, 54)
	b.add_theme_font_override("font", HudKit.font())
	b.add_theme_font_size_override("font_size", 16)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.30, 0.20, 0.10)
	normal.border_color = Color(0.85, 0.65, 0.3)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.42, 0.30, 0.14)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.2, 0.17, 0.14)
	disabled.border_color = Color(0.45, 0.4, 0.32)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", disabled)
	return b
