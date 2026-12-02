extends Node
## TEMPORARY test keys until vermin and surges exist.
##   Ctrl+F10  start a minor surge now · Ctrl+F11  skip the surge timer to its 90 s warning
##   F10  a "vermin bite": severs a random healthy root (repair it in Garden Edit, tool 3)
##   Shift+F10  +50 Biomass, +30 Nature, +2 of each surge material
##   F11  damages the first living Heart by 40 · Shift+F11 revives all Hearts
##   Ctrl+N  destroy every nest (opens the boss lair) · Ctrl+U unlock every exit on this floor
##   Ctrl+R  spawn a rat at the mouse (Ctrl+Shift+R: a roach), for testing bites and mutations
##   Ctrl+L  toggle look B's background grade (data/look.json) to compare with the raw plates
##   Tab  Will walks to and attacks the nearest vermin (or nest)
##   Alt+F10  spawn one of each plant with concept art next to the Grove Heart
##   F12  toggles day / night (ivy +2 ↔ +1 per endpoint) · Shift+F12 Will +1 level · Ctrl+F12 finish queues/mutations/cocoons · Alt+F12 +100 XP to every plant

var _label: Label


func _ready() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(16, 16)
	_label.text = "F1–F6: plant (click the glowing zone) · click a plant: upgrade/move/uproot · Albie spits seeds by himself (click / Tab to pick a target) · Q Big Bite · E Tongue Grab (aim with the mouse) · level-ups offer mutations (click or 1/2/3) · A/D pan the view (Space: back to Albie) · parked systems: data/scope.json   ·   Debug: Ctrl+N nests (Shift: Borrowed Tongue + nests at 15%, core test) · Ctrl+R rat at the mouse (Shift: roach) · Ctrl+L look B grade on/off · Ctrl+U stairs · Ctrl+F10 surge now (Ctrl+F11 skip to warning) · F10 bite a root (Shift: +50 Biomass +30 Nature +2 surge materials) · F11 hurt Albie (Shift: heal) · F12 day/night (Shift: +1 level · Ctrl: finish growing, mutations, cocoons · Alt: +100 plant XP)"
	if not OS.is_debug_build():
		_label.text = _label.text.get_slice("   ·   Debug:", 0)   # release builds: controls only
	_label.visible = false   # Ctrl+H shows the controls / debug keys.
	canvas.add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_H and key.ctrl_pressed:
		_label.visible = not _label.visible
		get_viewport().set_input_as_handled()
		return
	if not OS.is_debug_build():
		return   # test keys only in the editor / debug exports, never in builds for players
	if key.keycode == KEY_U and key.ctrl_pressed:
		if PlateRoom.instance != null:
			PlateRoom.instance.debug_unlock_exits()   # stairs open without the boss
		get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_N and key.ctrl_pressed and key.shift_pressed:
		# Nest-core test: Borrowed Tongue + every nest at 15% HP.
		if not Mutations.has("borrowed_tongue"):
			Mutations.pick("borrowed_tongue")
		for node: Node in get_tree().get_nodes_in_group(&"vermin"):
			var v := node as Vermin
			if v != null and v.type_id == "nest" and not v.is_dead() and v.hp > v.max_hp * 0.15:
				v.take_damage((v.hp - v.max_hp * 0.15) / 0.75, "debug")   # nest armor 0.25
		GardenNetwork.log_event("[debug] Borrowed Tongue + nests at 15%", Color(0.7, 0.7, 1.0))
		get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_N and key.ctrl_pressed:
		if PlateRoom.instance != null:
			PlateRoom.instance.debug_destroy_nests()   # opens the boss lair
		get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_R and key.ctrl_pressed:
		_spawn_at_mouse("roach" if key.shift_pressed else "rat")   # test prey for bites / mutations
		get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_L and key.ctrl_pressed:
		Look.graded = not Look.graded   # compare look B's background grade with the raw plates
		for r: Variant in PlateRoom.floors.values():
			if is_instance_valid(r):
				(r as PlateRoom).apply_look()
		GardenNetwork.log_event("Look B background grade: %s" % ("on" if Look.graded else "off"), Color(0.8, 0.85, 0.9))
		get_viewport().set_input_as_handled()
		return
	match key.keycode:
		KEY_TAB:
			_attack_nearest_vermin()   # Tab: Will attacks the nearest vermin / nest
		KEY_F10:
			if key.alt_pressed:
				_spawn_test_plants()
				get_viewport().set_input_as_handled()
				return
			if key.ctrl_pressed:
				if SurgeDirector.instance != null:
					SurgeDirector.instance.start_surge()
				get_viewport().set_input_as_handled()
				return
			if key.shift_pressed:
				GardenNetwork.add_biomass(50)
				GardenNetwork.add_energy(30.0)
				for mid: String in ["rat_tail", "chitin_shard", "gnat_wing"]:
					PlantLab.add_material(mid, 2)   # Surge materials, for testing Mutate
				get_viewport().set_input_as_handled()
				return
			var healthy: Array = []
			for edge_uid: int in GardenNetwork.get_edge_uids():
				if not GardenNetwork.is_root_severed(edge_uid):
					healthy.append(edge_uid)
			if not healthy.is_empty():
				GardenNetwork.sever_root(int(healthy.pick_random()))
		KEY_F11:
			if key.ctrl_pressed:
				if SurgeDirector.instance != null:
					SurgeDirector.instance.skip_to_warning()
			elif key.shift_pressed:
				for h: int in GardenNetwork.get_heart_uids():
					GardenNetwork.heal_heart(h, 9999.0)
			else:
				for h: int in GardenNetwork.get_heart_uids():
					if GardenNetwork.is_heart_alive(h):
						GardenNetwork.damage_heart(h, 40.0)
						break
		KEY_F12:
			if key.alt_pressed:
				for plant: Dictionary in PlantLab.all_plants():
					PlantLab.add_plant_xp(plant, 100)   # Test Evolve
				PlantLab.lab_changed.emit()
			elif key.ctrl_pressed:
				PlantLab.debug_finish_all()
			elif key.shift_pressed:
				PlayerProgress.add_xp(PlayerProgress.xp_to_next(PlayerProgress.level))  # +1 level
			else:
				GardenNetwork.is_day = not GardenNetwork.is_day
		_:
			return
	get_viewport().set_input_as_handled()


## Alt+F10: one of each plant that has concept art, around the first Grove Heart.
func _spawn_test_plants() -> void:
	var hearts: Array = get_tree().get_nodes_in_group(GardenHeart.GROUP)
	if hearts.is_empty():
		return
	var c: Vector3 = (hearts[0] as Node3D).global_position
	var offsets: Array[Vector3] = [Vector3(-3.0, 0, 0.8), Vector3(2.8, 0, 1.2), Vector3(-1.2, 0, 2.2), Vector3(1.0, 0, 2.6), Vector3(-5.0, 0, 2.0)]
	var forms: Array[String] = ["cactus_brute", "needle_spitter", "flesh_eater", "blood_drinker", "acid_vat"]
	for i: int in forms.size():
		var plant: Dictionary = PlantLab._make_plant({"form_id": forms[i], "template_name": "Test", "traits": PackedStringArray()})
		PlantLab.spawn_plant(plant, c + offsets[i])


## Tab: same as clicking the nearest vermin (nests included).
func _attack_nearest_vermin() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var best: Vermin = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := n as Vermin
		if v == null or v.is_dead():
			continue
		var d: float = player.global_position.distance_squared_to(v.global_position)
		if d < best_d:
			best_d = d
			best = v
	if best != null:
		player.attack(best)


## Debug: a vermin at the mouse, on the walkable floor (it then does its job).
func _spawn_at_mouse(kind: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var room: PlateRoom = PlateRoom.home()
	if cam == null or room == null:
		return
	var hero := get_tree().get_first_node_in_group(&"player") as Node3D
	var floor_y: float = hero.global_position.y if hero != null else 0.0
	var m: Vector2 = get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, floor_y).intersects_ray(cam.project_ray_origin(m), cam.project_ray_normal(m))
	if hit == null:
		return
	var p: Vector3 = hit
	var c: Vector2 = room.closest_walkable(Vector2(p.x, p.z))
	var v := Vermin.new()
	v.setup(kind)
	v.room = room
	var world: Node = GardenWorld.find(get_tree())
	(world if world != null else get_tree().current_scene).add_child(v)
	v.global_position = Vector3(c.x, floor_y, c.y)
