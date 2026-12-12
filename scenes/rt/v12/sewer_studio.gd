extends "res://scenes/rt/v12/sewer_map.gd"
## 77.131 Sewer Studio (Al, 2026-12-12): environment only. No vermin, no Albi, no plants, no ants, no critters, no
## combat. Draws a map's grid with the existing sewer renderer (walls, banks, canal, bridges, lanterns, street
## grates, wall dressing, glowing mushrooms, drips, steam) plus the 77.130 look, and lets you walk Will through it to
## judge size and feel. Settings: data/map/b1f_studio.json. The layout: data/map/b1f_blockout.json (built by
## tools/map/build_b1f_blockout.py).
##
## Controls: WASD / arrows walk · mouse wheel or + / - zoom · M whole-map view · N day / night

const STUDIO := "res://data/map/b1f_studio.json"
const MG := "res://art/mage_bonded_v1/"

var S: Dictionary
var MAN: Dictionary
var mage_tex: Dictionary = {}
var steady: Array = []
var will: Node2D
var will_spr: Sprite2D
var will_dir := 0
var will_moving := false
var anim_t := 0.0
var zoom_goal := 2.5
var overview := false
var room_label: Label
var hint: Label
var room_now := ""
var room_t := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color(0.008, 0.01, 0.012))
	rnd.seed = 11
	shot = OS.get_environment("MAP_SHOT")
	S = JSON.parse_string(FileAccess.get_file_as_string(STUDIO))
	M = JSON.parse_string(FileAccess.get_file_as_string(String(S["map"])))
	ART = String(S["art"])
	grid = M["grid"]
	cols = int(M["cols"])
	rows = int(M["rows"])
	CW = float(M["cell"][0])
	CD = float(M["cell"][1])
	eng = LightEngine.new()
	add_child(eng)
	eng.setup(RIG)
	ys = Node2D.new()
	ys.y_sort_enabled = true
	add_child(ys)
	_ground()
	ground_mat.set_shader_parameter("creep_count", 0)
	ground_mat.set_shader_parameter("show_tiers", 0.0)
	_water()
	_walls_and_banks()
	_gates_and_bridges()
	_lights()
	_dressing()
	_dressing2()
	_fx_setup()
	heart = Vector2(M["start"][0], M["start"][1])
	_spawn_will(heart)
	eng.add_post(self)
	cam = Camera2D.new()
	zoom_goal = float(OS.get_environment("MAP_ZOOM")) if OS.get_environment("MAP_ZOOM") != "" else float(S["zoom_start"])
	cam.zoom = Vector2.ONE * zoom_goal
	add_child(cam)
	cam.make_current()
	cam.position = will.position
	_studio_hud()
	overview = OS.get_environment("STUDIO_OVERVIEW") == "1"
	if OS.get_environment("STUDIO_AT") != "":   # test: start Will somewhere else (world px "x,y")
		var sp := OS.get_environment("STUDIO_AT").split(",")
		will.position = Vector2(float(sp[0]), float(sp[1]))
		cam.position = will.position


## No fauna in the studio: the space only.
func _critter(_kind: String, _p: Vector2) -> void:
	pass


func _spawn_will(at: Vector2) -> void:
	MAN = JSON.parse_string(FileAccess.get_file_as_string(MG + "manifest.json"))
	for a: String in ["idle", "walk"]:
		mage_tex[a] = load(MG + String(MAN["actions"][a]["atlas"]))
	steady = JSON.parse_string(FileAccess.get_file_as_string(MG + "idle_steady.json"))["idle_x"]
	will = Node2D.new()
	will.position = at
	ys.add_child(will)
	will_spr = Sprite2D.new()
	will_spr.centered = false
	will_spr.region_enabled = true
	will_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	will_spr.scale = Vector2.ONE * float(S["will"]["scale"])
	will_spr.light_mask = LightEngine.RAISED_MASK
	will.add_child(will_spr)
	eng.add_caster(will, will_spr, 12)
	var sh := Sprite2D.new()
	sh.texture = eng.falloff("tight")
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sh.modulate = Color(0, 0, 0, 0.55)
	sh.scale = Vector2(22.0 / 256.0 * 1.6, 22.0 * 0.42 / 256.0 * 1.6)
	sh.position = Vector2(0, -1)
	sh.show_behind_parent = true
	sh.light_mask = 0
	will.add_child(sh)
	will.move_child(sh, 0)
	_will_frame()


func _will_fits(p: Vector2) -> bool:
	var r := float(S["will"]["radius"])
	for o: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r * 0.6), Vector2(0, -r * 0.6)]:
		if not walkable_at(p + o):
			return false
	return true


func _will_frame() -> void:
	var act := "walk" if will_moving else "idle"
	var A: Dictionary = MAN["actions"][act]
	var times: Array = A["per_frame_seconds"]
	var total := 0.0
	for x in times:
		total += float(x)
	var el := fmod(anim_t, total)
	var fr := times.size() - 1
	var acc := 0.0
	for i in times.size():
		acc += float(times[i])
		if el < acc:
			fr = i
			break
	var cell := Vector2(MAN["cell"][0], MAN["cell"][1])
	will_spr.texture = mage_tex[act]
	will_spr.region_rect = Rect2(Vector2(fr, will_dir) * cell, cell)
	var dx := float(steady[will_dir][fr]) if act == "idle" and not steady.is_empty() else 0.0
	will_spr.offset = -Vector2(MAN["pivot"][0], MAN["pivot"][1]) + Vector2(dx, 0)


func _studio_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	room_label = Label.new()
	room_label.position = Vector2(28, 22)
	room_label.add_theme_font_size_override("font_size", 30)
	room_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7))
	room_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	room_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(room_label)
	hint = Label.new()
	hint.text = String(S["hint"])
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8, 0.8))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint.add_theme_constant_override("outline_size", 6)
	hint.position = Vector2(28, 1080 - 50)
	layer.add_child(hint)


func _room_at(p: Vector2) -> String:
	var c := int(floor(p.x / CW))
	var r := int(floor(p.y / CD))
	for room: Dictionary in M["rooms"]:
		var bb: Array = room["bbox"]
		if c >= int(bb[0]) and c <= int(bb[2]) and r >= int(bb[1]) and r <= int(bb[3]):
			return "%d  %s" % [int(room["id"]), String(room.get("name", ""))]
	return "Corridor"


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(1.0 / 1.15)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_EQUAL, KEY_KP_ADD:
				_zoom_by(1.25)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom_by(0.8)
			KEY_M:
				overview = not overview
			KEY_N:
				set_time(not is_night)


func _zoom_by(k: float) -> void:
	overview = false
	zoom_goal = clampf(zoom_goal * k, float(S["zoom_min"]), float(S["zoom_max"]))


func _process(dt: float) -> void:
	t += dt
	frames += 1
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): v.x -= 1
	if Input.is_key_pressed(KEY_D): v.x += 1
	if Input.is_key_pressed(KEY_W): v.y -= 1
	if Input.is_key_pressed(KEY_S): v.y += 1
	if OS.get_environment("STUDIO_WALK") != "":   # test: walk a fixed direction ("1,0" = east)
		var wp := OS.get_environment("STUDIO_WALK").split(",")
		v = Vector2(float(wp[0]), float(wp[1]))
	v = v.limit_length(1.0)
	var was := will_moving
	will_moving = v.length() > 0.1
	if will_moving:
		var spd := float(S["will"]["speed"])
		var p := will.position
		var nx := p + Vector2(v.x, 0) * spd * dt
		if _will_fits(nx):
			p = nx
		var ny := p + Vector2(0, v.y) * spd * dt
		if _will_fits(ny):
			p = ny
		will.position = p
		will_dir = posmod(int(round((rad_to_deg(v.angle()) - 90.0) / 45.0)), 8)
	if was != will_moving:
		anim_t = 0.0
	anim_t += dt
	_will_frame()
	# room name: shown on entering, fades after a few seconds
	var rn := _room_at(will.position)
	if rn != room_now:
		room_now = rn
		room_t = 0.0
		room_label.text = "B1F  ·  " + rn
	room_t += dt
	room_label.modulate.a = clampf(1.0 - (room_t - 3.0) / 1.5, 0.35, 1.0)
	_tick_life(dt)
	_tick_fx(dt)
	var fi2 := int(t * 10.0) % 6
	for f: Sprite2D in flames:
		f.texture = (f.get_meta("frames") as Array)[fi2]
	_water_lights()
	_place_camera(false)
	_capture()


func _place_camera(snap: bool) -> void:
	var target := will.position + Vector2(0, -12)
	var zg := zoom_goal
	if overview:
		var ws := world_size()
		var vs := get_viewport().get_visible_rect().size
		zg = minf(vs.x / ws.x, vs.y / ws.y) * 0.95
		target = ws * 0.5
	var ce := OS.get_environment("MAP_CAM")
	if ce != "":
		var parts := ce.split(",")
		target = Vector2(float(parts[0]), float(parts[1]))
	cam.zoom = Vector2.ONE * (zg if snap else lerpf(cam.zoom.x, zg, 0.15))
	cam.position = target if snap else cam.position.lerp(target, 0.15)
	cam.position = cam.position.round()


func _capture() -> void:
	var at := int(OS.get_environment("MAP_SHOT_FRAME")) if OS.get_environment("MAP_SHOT_FRAME") != "" else 45
	if shot != "" and frames == at:
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
