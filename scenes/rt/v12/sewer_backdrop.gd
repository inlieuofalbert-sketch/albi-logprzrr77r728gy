extends "res://scenes/rt/v12/sewer_map.gd"
## 77.106 The big B1 sewer map as a visuals-only backdrop for the B1F game (scenes/rt/v12/sewer_b1f.gd):
## ground, water, walls, grates, lights, dressing, critters and the creep shader. No camera, HUD, mobs, walking or
## input: the B1F scene owns the camera, the simulation and the UI. Creep discs come from the sim each frame.

var creep_discs: Array = []     # Vector4 (sewer world px x, y, radius, phase), set by the host


func _ready() -> void:
	super._ready()
	if cam:
		cam.enabled = false   # kept (not current): the map's culling reads cam.position; the host moves it
	if albi_holder:
		eng.remove_caster(albi_holder)
		albi_holder.visible = false
	set_process_unhandled_input(false)


func _mobs() -> void:
	pass


func _plant(_p: Vector2, _phase: float) -> void:
	pass


func _nursery(_p: Vector2) -> void:
	pass


func _hud() -> void:
	hud = Label.new()
	banner = Label.new()


func _say(_msg: String) -> void:
	pass


func _place_camera(_snap: bool) -> void:
	pass


func _unhandled_input(_e: InputEvent) -> void:
	pass


func _process(dt: float) -> void:
	t += dt
	frames += 1
	var cr: Array = creep_discs.slice(0, 128)
	ground_mat.set_shader_parameter("creep_count", cr.size())
	ground_mat.set_shader_parameter("creep", cr)
	ground_mat.set_shader_parameter("show_tiers", tiers_on)
	_tick_life(dt)
	_tick_fx(dt)
	var fi2 := int(t * 10.0) % 6
	for f: Sprite2D in flames:
		f.texture = (f.get_meta("frames") as Array)[fi2]
	_water_lights()
