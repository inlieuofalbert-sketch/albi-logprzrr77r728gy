extends "res://scenes/rt/v12/b1f_proto.gd"
## 77.106 Live map rebuild, stage 1 (docs/rt/LIVE_MAP_REBUILD_PLAN.md): the B1F test game (RtSimLantern rules, the
## revised B1F UI) hosted on the big B1 sewer map. The sim keeps the arena's native frame (Albi at 240,166); the
## sewer backdrop sits under it at `-off` (off = sewer heart - (240,166)), 1 native px = 1 sewer world px.
## The 480x270 viewport becomes a camera window over the map: WASD / arrows / right- or middle-drag pan, Home = Albi.

const BACKDROP := "res://scenes/rt/v12/sewer_backdrop.gd"
const ALBI_N := Vector2(240, 166)

var bd: Node2D
var off := Vector2.ZERO          # sewer world px = native + off
var cam := Vector2.ZERO          # native position of the view's top-left
var drag_pan := false
var _pan_ms := 0


func _ready() -> void:
	super._ready()
	# the arena plates are replaced by the sewer map
	var clear := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for n in ["00_architecture", "01_floor", "02_foreground"]:
		tex[n] = clear
	bd = load(BACKDROP).new()
	vp.add_child(bd)
	vp.move_child(bd, 0)
	off = bd.heart - ALBI_N
	bd.position = -off
	# the sewer light rig owns the ambient: drop B1F's own CanvasModulate
	for ch in vp.get_children():
		if ch is CanvasModulate:
			ch.queue_free()
	(sim as RtSimSewer).walk_n = func(n: Vector2) -> bool: return bd.walkable_at(n + off)
	for ch2 in vp.get_children():
		if ch2 is CanvasLayer and ch2 != fog_layer:
			(ch2 as CanvasLayer).follow_viewport_enabled = true
	cam = ALBI_N - Vector2(NW, NH) * 0.5
	_setup_map()
	_setup_map_fog()
	if OS.get_environment("SEWER_DEMO") == "1":
		_demo()
	if OS.get_environment("SEWER_DEMO") == "move":
		sim.food = 99.0
		mode = "albi"
		albi_placing = true


## SEWER_DEMO=1: a few grown plants around Albi for captures (a Shield tank, a Needle, a Root Node, a Mender, a Sprout).
func _demo() -> void:
	sim.food = 200.0
	sim.sun = 60.0
	sim.mana = 60.0
	var picks := [[Vector2(205, 186), "shield"], [Vector2(278, 186), "needle"], [Vector2(240, 205), "root_node"], [Vector2(200, 150), "mender"], [Vector2(282, 150), "seed"], [Vector2(262, 214), "thorn"]]
	for pk: Array in picks:
		var why: String = sim.plant("sprout", sim.native_to_ground(pk[0]))
		if why != "":
			print("demo plant: ", why)
			continue
		var c: Dictionary = sim.fl()["plants"][-1]
		c["grow"] = 1.0
		if String(pk[1]) != "":
			for o: Dictionary in sim.evolve_options(c):
				if String(o["id"]) == String(pk[1]):
					var r: String = sim.evolve_option(int(c["id"]), o)
					if r != "":
						print("demo evolve %s: %s" % [pk[1], r])
	for k in 4:   # a few rats walking in from the east for the shooters
		sim.spawn_at("rat", sim.native_to_ground(Vector2(380 + k * 22, 170 + (k % 2) * 30)))


func _restart() -> void:
	sim = RtSimSewer.new({}, 7, {})
	var f: Dictionary = sim.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	f["bulb_slots"] = int(f["bulb_slots"]) + 60   # the big map: room for a real colony (cap reviewed in stage 4)
	sim.feed_variant = "v5"
	sc = MealScenario.new()
	sc.fired = {"roach_e": true, "gnawer": true, "needle": true}   # no scripted test arrivals on the big map
	if walk_ok():
		(sim as RtSimSewer).walk_n = func(n: Vector2) -> bool: return bd.walkable_at(n + off)
	t = 0.0
	react = {}
	popups = []
	floaters = []
	log_lines = []
	sim.sun = 12.0
	sim.mage_mana = 8.0
	sim.food = 60.0
	waves_done = {}
	bsim().lairs_on = false        # stage 2 moves the lairs to the map ends
	rsim().fog_on = false          # switched on by _setup_map_fog once the map is known
	if vp != null:
		_attach_roots()
	if bd != null:
		_setup_map()
		_setup_map_fog()
	mode = "combat"
	sel_id = -1


## 77.108 fog of war over the whole sewer map: the sim's 3-state grid (RtSimSewer) drawn as one texture whose
## pixels are the fog cells, coloured by a tiny shader (opaque unexplored, dim explored, clear visible).
var fog_spr: Sprite2D
var fog_img: Image
var fog_itex: ImageTexture
const FOG_SHADER := """
shader_type canvas_item;
void fragment() {
	float s = texture(TEXTURE, UV).r;
	vec3 shade = vec3(0.047, 0.098, 0.102);
	float a = s < 0.25 ? 0.97 : (s < 0.75 ? 0.62 : 0.0);
	COLOR = vec4(shade, a);
}
"""


func _setup_map_fog() -> void:
	if bd == null or OS.get_environment("SEWER_FOG") == "0":
		return
	var ss := sim as RtSimSewer
	ss.set_fog_map(-off, bd.world_size(), 8)
	ss.fog_on = true
	if fog_layer:
		fog_layer.visible = false
	if fog_spr == null:
		fog_spr = Sprite2D.new()
		fog_spr.centered = false
		fog_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = FOG_SHADER
		m.shader = sh
		fog_spr.material = m
		fog_spr.light_mask = 0
		vp.add_child(fog_spr)
	fog_spr.position = ss.fog_origin
	fog_spr.scale = Vector2(ss.fog_px, ss.fog_px)
	fog_img = null


func _update_fog() -> void:
	var ss := sim as RtSimSewer
	if ss == null or fog_spr == null or not ss.fog_on:
		return
	vp.move_child(fog_spr, vp.get_child_count() - 1)
	if not ss.fog_dirty:
		return
	ss.fog_dirty = false
	var data := ss.fog.duplicate()
	for i in data.size():
		data[i] = data[i] * 127
	var img := Image.create_from_data(ss.fog_size.x, ss.fog_size.y, false, Image.FORMAT_L8, data)
	if fog_itex == null or fog_img == null or fog_img.get_size() != img.get_size():
		fog_itex = ImageTexture.create_from_image(img)
		fog_spr.texture = fog_itex
	else:
		fog_itex.update(img)
	fog_img = img


## 77.110 the root network routes over the whole sewer floor; sunlit grate pools are where Albi may move.
func _setup_map() -> void:
	var ss := sim as RtSimSewer
	var gs: int = int(ss.RD["grid_px"])
	var suns: Array = []
	for sk: Dictionary in bd.M.get("skylights", []):
		suns.append(Vector2(sk["pos"][0], sk["pos"][1]) - off)
	ss.configure_map(-off, bd.world_size(), func(cell: Vector2i) -> bool:
		var c := Vector2((cell.x + 0.5) * gs, (cell.y + 0.5) * gs) + off
		return not bd.walkable_at(c), suns)


## Move Albi (his graft): the map, camera and fog shift under him; he stays at native 240,166.
func move_albi(to_n: Vector2) -> String:
	var ss := sim as RtSimSewer
	var why := ss.why_not_move_albi(to_n)
	if why != "":
		return why
	var d := ss.move_albi(to_n)
	off += d
	bd.position = -off
	cam -= d
	if fog_spr:
		fog_spr.position = ss.fog_origin
	return ""


func walk_ok() -> bool:
	return bd != null


func S(n: Vector2) -> Vector2:
	return view.position + (n - cam) * view.scale.x


func N(sp: Vector2) -> Vector2:
	return (sp - view.position) / view.scale.x + cam


func _process(d: float) -> void:
	super._process(d)
	_pan()
	vp.canvas_transform = Transform2D(0.0, (-cam).round())
	if bd != null:
		var cr: Array = []
		for disc: Array in sim.creep_discs(sim.fl()):
			var p: Vector2 = sim.native_of(disc[0]) + off
			cr.append(Vector4(p.x, p.y, float(disc[1]) / 4.0, 0.0))
		bd.creep_discs = cr
		bd.cam.position = cam + Vector2(NW, NH) * 0.5 + off


func _pan() -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _pan_ms) / 1000.0, 0.0, 0.1) if _pan_ms > 0 else 0.016
	_pan_ms = now
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	cam += v.limit_length(1.0) * 220.0 * dt
	if bd != null:
		var ws: Vector2 = bd.world_size()
		cam = cam.clamp(-off, ws - off - Vector2(NW, NH))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			drag_pan = mb.pressed
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				albi_placing = false
			if mb.button_index == MOUSE_BUTTON_MIDDLE:
				return
	if e is InputEventMouseMotion and drag_pan:
		cam -= (e as InputEventMouseMotion).relative / view.scale.x
		return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_M:
		mode = "albi"
		albi_placing = not albi_placing
		return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_HOME:
		cam = ALBI_N - Vector2(NW, NH) * 0.5
		return
	super._unhandled_input(e)


# ======================= 77.110 Albi's graft (Albi view: "Move Albi") =======================
var albi_placing := false


func _ui_albi(cv: Control, W: Vector2) -> void:
	super._ui_albi(cv, W)
	var ss := sim as RtSimSewer
	var r := Rect2(Vector2(W.x - 262, 22), Vector2(250, 40))
	button(cv, r, "Move Albi · %d" % sim.graft_price(), "albi_move", "M", albi_placing, true, "evolve")
	if cv != null and albi_placing:
		# where he may go: every sunlit grate pool on screen, plus his first spot
		for c: Vector2 in ss.sun_spots + [ss.home_n]:
			var p := S(c)
			if p.x < -80 or p.y < -80 or p.x > W.x + 80 or p.y > W.y + 80:
				continue
			_ring_n(cv, p, ss.sun_radius.x if c != ss.home_n else 12.0, C_LEAF if c != ss.home_n else C_GOLD)
		txt(cv, Vector2(W.x / 2.0, W.y - 104), "Move Albi: click a sunlit grate pool or his first spot  ·  right-click cancels", 15, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, -1)


func _do(a: String) -> void:
	if a == "albi_move":
		albi_placing = not albi_placing
		return
	super._do(a)


func click(at: Vector2) -> String:
	if albi_placing and mode == "albi":
		var hit_act: String = ""
		_draw_hits_only()
		for i in range(hit.size() - 1, -1, -1):
			if (hit[i][0] as Rect2).has_point(at):
				hit_act = hit[i][1]
		if hit_act != "" and hit_act != "ui":
			_do(hit_act)
			return hit_act
		var why := move_albi(N(at))
		if why != "":
			_note(why)
			return "albi_move:refused"
		albi_placing = false
		mode = "combat"
		_note("Albi grafts himself to the new spot; his three rootvines come with him")
		return "albi_move:ok"
	return super.click(at)
