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
	# 77.116 (Will): match the screen exactly. The game sizes itself from the real window (pixel-perfect integer
	# zoom of the 480x270 world + full-window HUD), so the project's 1920x1080 canvas stretch is switched off here.
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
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
	(sim as RtSimSewer).place_lairs()
	if OS.get_environment("SEWER_DEMO") == "1":
		_demo()
	if OS.get_environment("SEWER_EVO") == "1":
		sim.food = maxf(sim.food, 300.0)
		sim.sun = 40.0
		sim.plant("sprout", sim.native_to_ground(Vector2(275, 185)))
		var ce: Dictionary = sim.fl()["plants"][-1]
		ce["grow"] = 1.0
		sel_id = int(ce["id"])
		mode = "evolve"
	if OS.get_environment("SEWER_ALBI") == "1":
		sim.food = maxf(sim.food, 200.0)
		mode = "albi"
	if OS.get_environment("SEWER_MAW") == "1":
		sim.food = max(sim.food, 80.0)
		sim.start_mukbang()
	if OS.get_environment("SEWER_PAN") != "":
		var pp := OS.get_environment("SEWER_PAN").split(",")
		cam += Vector2(float(pp[0]), float(pp[1]))
	if OS.get_environment("SEWER_DEMO") in ["book", "floor"]:
		sim.food = 80.0
		mode = OS.get_environment("SEWER_DEMO")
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
	(sim as RtSimSewer)._start_ants()
	waves_done = {}
	bsim().lairs_on = false        # stage 2 moves the lairs to the map ends
	rsim().fog_on = false          # switched on by _setup_map_fog once the map is known
	if vp != null:
		_attach_roots()
	if bd != null:
		_setup_map()
		_setup_map_fog()
		(sim as RtSimSewer).place_lairs()
	mode = "combat"
	sel_id = -1


## 77.108 fog of war over the whole sewer map: the sim's 3-state grid (RtSimSewer) drawn as one texture whose
## pixels are the fog cells, coloured by a tiny shader (opaque unexplored, dim explored, clear visible).
var fog_spr: Sprite2D
var fog_img: Image
var fog_itex: ImageTexture
## 77.113 (Will): the fog is a soft, drifting mist, not pixel cells: the 3-state grid is blurred and shaped by
## world-anchored animated noise (dense dark mist where undiscovered, a thin haze where explored, clear where seen).
## Every light pierces it: the street-grate pools and the torches, lanterns and glowing fungi of the map, each a
## soft hole sized by its light (native px, so the holes stay put while the camera pans).
const FOG_SHADER := """
shader_type canvas_item;
// 77.116 (Will): StarCraft fog. Unexplored = black. Explored = the map, dim and grey, no units.
// Seen (in sight or in any light) = clear. Soft edges, no pixel cells. Every light pierces it.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec4 holes[192];
uniform int hole_count = 0;
uniform vec2 size_n = vec2(1.0);
uniform vec2 origin_n = vec2(0.0);

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float s = 0.0; float wsum = 0.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			float w = exp(-float(x * x + y * y) / 3.0);
			s += texture(TEXTURE, UV + vec2(float(x), float(y)) * px * 0.9).r * w;
			wsum += w;
		}
	}
	s /= wsum;
	vec2 wp = origin_n + UV * size_n;
	float vis = smoothstep(0.62, 0.96, s);
	for (int i = 0; i < 192; i++) {
		if (i >= hole_count) { break; }
		vec2 d = (wp - holes[i].xy) / holes[i].zw;
		vis = max(vis, 1.0 - smoothstep(0.55, 1.0, length(d)));
	}
	float explored = smoothstep(0.12, 0.42, s);
	vec3 scene = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(scene, vec3(0.299, 0.587, 0.114));
	vec3 memory = vec3(lum) * vec3(0.40, 0.42, 0.46);
	vec3 col = mix(vec3(0.0), memory, explored);
	COLOR = vec4(col, 1.0 - vis);
}
"""


func _setup_map_fog() -> void:
	if fog_layer:
		fog_layer.visible = false
	if bd == null or OS.get_environment("SEWER_FOG") == "0" or not bool((sim as RtSimSewer).SW.get("fog_enabled", true)):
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
	_fog_holes()


## Light holes in native px: the grate pools (sunlight / moonlight) and every map light (torches, lanterns, fungi).
func _fog_holes() -> void:
	var ss := sim as RtSimSewer
	if fog_spr == null:
		return
	var hs: Array = []
	for c: Vector2 in ss.sun_spots:
		hs.append(Vector4(c.x, c.y, ss.sun_radius.x * 1.3, ss.sun_radius.y * 1.3))
	for l in bd.find_children("*", "PointLight2D", true, false):
		var lt := l as PointLight2D
		if lt == null or not lt.enabled or (bd.albi_holder and bd.albi_holder.is_ancestor_of(lt)):
			continue
		if lt.texture == null:
			continue
		var r: float = clampf(float(lt.texture.get_width()) * lt.texture_scale * 0.22, 10.0, 70.0)
		var p: Vector2 = lt.global_position
		hs.append(Vector4(p.x, p.y, r, r * 0.8))
	# 77.115 the sim's light map: skylights + every lamp/torch (Albi has sight wherever there is light)
	var ml: Array = []
	for h: Vector4 in hs:
		ml.append([Vector2(h.x, h.y), h.z])
	ss.map_lights = ml
	static_holes = hs.duplicate()
	_push_holes()


var static_holes: Array = []
var _holes_t := 0.0


## Static lights + live ones (Root Node glow = its creep reach, lantern roaches, lantern trees).
func _push_holes() -> void:
	var ss := sim as RtSimSewer
	var hs: Array = static_holes.duplicate()
	var n_static: int = ss.map_lights.size()
	var live: Array = ss.light_sources()
	for i in range(n_static, live.size()):
		var c: Vector2 = live[i][0]
		var r: float = float(live[i][1])
		hs.append(Vector4(c.x, c.y, r, r * 0.766))
	hs = hs.slice(0, 192)
	var m := fog_spr.material as ShaderMaterial
	m.set_shader_parameter("holes", hs)
	m.set_shader_parameter("hole_count", hs.size())
	m.set_shader_parameter("size_n", Vector2(ss.fog_size) * float(ss.fog_px))
	m.set_shader_parameter("origin_n", ss.fog_origin)


func _update_fog() -> void:
	var ss := sim as RtSimSewer
	if ss == null or fog_spr == null or not ss.fog_on:
		return
	vp.move_child(fog_spr, vp.get_child_count() - 1)
	_holes_t += DT
	if _holes_t >= 0.25 and not static_holes.is_empty():
		_holes_t = 0.0
		_push_holes()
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
		_fog_holes()
	return ""


func walk_ok() -> bool:
	return bd != null


func S(n: Vector2) -> Vector2:
	return view.position + (n - cam) * view.scale.x


func N(sp: Vector2) -> Vector2:
	return (sp - view.position) / view.scale.x + cam


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and bot != null:
		bot.report()


func _process(d: float) -> void:
	if OS.get_environment("SEWER_DEBUG") == "1" and Engine.get_process_frames() % 60 == 0:
		for e: Dictionary in sim.fl()["enemies"]:
			print("dbg t=%.1f %s lantern=%s aware=%s pos=%s tgt=%s cue=%s path=%s pause=%s" % [t, e["kind"], e.get("lantern", false), e.get("aware"), sim.native_of(e["pos"]).round(), (e.get("tgt", {}) as Dictionary).get("kind", "-") if e.get("tgt") is Dictionary else "-", e.has("cue"), e.has("path_to"), e.get("pause", 0)])
	_fit_view()
	fast = false
	super._process(d)
	if not paused:
		for i in SPEEDS[speed_i] - 1:
			_tick()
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
	# touch pinch (two fingers) zooms
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
		else:
			touches.erase(st.index)
		pinch0 = 0.0
	if e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() >= 2:
			var ps: Array = touches.values()
			var dist: float = (ps[0] as Vector2).distance_to(ps[1])
			if pinch0 <= 0.0:
				pinch0 = dist
			elif dist > pinch0 * 1.25 or dist < pinch0 * 0.8:
				_zoom(1 if dist > pinch0 else -1, ((ps[0] as Vector2) + (ps[1] as Vector2)) * 0.5)
				pinch0 = dist
			dragged = true
			return
	if e is InputEventMagnifyGesture:
		var mg := e as InputEventMagnifyGesture
		if absf(mg.factor - 1.0) > 0.08:
			_zoom(1 if mg.factor > 1.0 else -1, mg.position)
		return
	if e is InputEventMouseButton and mode == "combat":
		var mw := e as InputEventMouseButton
		if mw.pressed and (mw.button_index == MOUSE_BUTTON_WHEEL_UP or mw.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_zoom(1 if mw.button_index == MOUSE_BUTTON_WHEEL_UP else -1, mw.position)
			return
	# left button: a drag on the map pans; a click (no drag) acts on release
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var lb := e as InputEventMouseButton
		if lb.pressed:
			press_left = true
			dragged = false
			press_pos = lb.position
			mouse = lb.position
			get_viewport().set_input_as_handled()
			return
		press_left = false
		if not dragged and touches.size() < 2:
			click(lb.position)
		dragged = false
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion and press_left:
		var mm := e as InputEventMouseMotion
		if dragged or mm.position.distance_to(press_pos) > 8.0:
			if not dragged:
				_draw_hits_only()
				for h in hit:
					if (h[0] as Rect2).has_point(press_pos) and String(h[1]) != "":
						return   # the press began on the UI: no panning
			dragged = true
			cam -= mm.relative / view.scale.x
			return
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
	if e is InputEventMouseButton and (mode == "book") and (e as InputEventMouseButton).pressed:
		var bi := (e as InputEventMouseButton).button_index
		if bi == MOUSE_BUTTON_WHEEL_UP or bi == MOUSE_BUTTON_WHEEL_DOWN:
			book_scroll += -1 if bi == MOUSE_BUTTON_WHEEL_UP else 1
			return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_U:
		mode = "combat" if mode == "book" else "book"
		return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_T:
		_do("transform")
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
	_ui_albi_wheel(cv, W)
	_ui_albi_form(cv, W)
	var ss := sim as RtSimSewer
	var r := Rect2(Vector2(W.x - 262, 22), Vector2(250, 40))
	button(cv, r, "Move Albi · %d" % ss.albi_move_price(), "albi_move", "M", albi_placing, true, "evolve")
	if cv != null and albi_placing:
		# sunbeams (where he makes sun energy) and his first spot; he may graft onto any connected surface root
		for c: Vector2 in ss.sun_spots + [ss.home_n]:
			var p := S(c)
			if p.x < -80 or p.y < -80 or p.x > W.x + 80 or p.y > W.y + 80:
				continue
			_ring_n(cv, p, ss.sun_radius.x if c != ss.home_n else 12.0, C_LEAF if c != ss.home_n else C_GOLD)
		txt(cv, Vector2(W.x / 2.0, W.y - 104), "Move Albi: click an above-ground root joined to his network (sunbeams make sun energy)  ·  right-click cancels", 15, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, -1)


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


# ======================= 77.112 menus: Upgrades book (U) and Floor (L) =======================
## Every upgrade track in the game is reachable from the Upgrades book: Albie's pages (Hunt / Hold / Feed, with
## Albi's Sight), the Hive page, and one page per remaining track group (Grow, Tend, Plants, Aim, Forms, Feast).
## Floor holds the stability check, descending and the gardens above.
var book_tab := "Hunt"
var book_pick := ""
var book_scroll := 0


func book_tabs() -> Array:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rt_upgrade_groups_v8.json"))
	var out: Array = []
	var seen_ids: Dictionary = {}
	for nm: String in ["Hunt", "Hold", "Feed", "Hive"]:
		var ids: Array = (g["lists"][nm] as Array).duplicate()
		if nm == "Hunt" and not ids.has("albi_sight"):
			ids.push_front("albi_sight")
		ids = ids.filter(func(i): return sim.upg.has(i))
		for i: String in ids:
			seen_ids[i] = true
		out.append([nm, ids])
	for tab: String in sim.grid.keys():
		var rest: Array = []
		for n: Dictionary in sim.grid[tab]:
			if not seen_ids.has(n["id"]) and sim.upg.has(n["id"]):
				rest.append(n["id"])
				seen_ids[n["id"]] = true
		if not rest.is_empty():
			var merged := false
			for row: Array in out:
				if String(row[0]) == tab:
					(row[1] as Array).append_array(rest)
					merged = true
			if not merged:
				out.append([tab, rest])
	return out


func _layout(cv: Control) -> void:
	var W: Vector2 = Vector2(get_window().size)
	if mode == "book":
		_ui_book(cv, W)
	elif mode == "floor":
		_ui_floor(cv, W)
	super._layout(cv)


func _ui_combat(cv: Control, W: Vector2) -> void:
	_fn_combat(cv, W)


func _ui_book(cv: Control, W: Vector2) -> void:
	if LY.is_empty():
		_fn_setup()
	var k: float = minf(W.x / 480.0, W.y / 270.0)
	var o: Vector2 = (W - Vector2(480, 270) * k) * 0.5
	var B := func(nr: Array) -> Rect2: return Rect2(o + Vector2(nr[0], nr[1]) * k, Vector2(nr[2], nr[3]) * k)
	var fsz := func(n: float) -> int: return maxi(10, int(n * k))
	if cv != null:
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.03, 0.02, 0.6))
		cv.draw_texture_rect(tex["fn_book"], Rect2(o, Vector2(480, 270) * k), false)
	hit.append([Rect2(Vector2.ZERO, W), "ui"])
	# tabs printed on the plate: Evolve (closed here) / Upgrades (this book) / Esc
	_fn_text(cv, B.call([71, 29, 68, 19]), "PLANTS", fsz.call(7) / _fn_k(W), W, F_INK_SOFT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_text(cv, B.call([145, 29, 66, 19]), "UPGRADES", fsz.call(7) / _fn_k(W), W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_text(cv, B.call([391, 39, 25, 14]), "ESC", fsz.call(6) / _fn_k(W), W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	hit.append([B.call([391, 39, 25, 14]).grow(4), "back"])
	var tabs := book_tabs()
	var ids: Array = []
	for tb: Array in tabs:
		if String(tb[0]) == book_tab:
			ids = tb[1]
	if ids.is_empty() and not tabs.is_empty():
		book_tab = tabs[0][0]
		ids = tabs[0][1]
	_fn_text(cv, B.call([89, 63, 118, 19]), "ALBI'S JOURNAL · %d FOOD" % int(sim.food), fsz.call(8) / _fn_k(W), W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	# left page: chapter words, then the tracks
	var lc: Rect2 = B.call([57, 91, 173, 143])
	var x: float = lc.position.x
	var y: float = lc.position.y
	for tb2: Array in tabs:
		var nm: String = tb2[0]
		var tw: float = f700.get_string_size(nm.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz.call(6.5)).x + 0.6 * 6 * k
		if x + tw > lc.end.x:
			x = lc.position.x
			y += 9 * k
		var tr := Rect2(Vector2(x, y), Vector2(tw, 8 * k))
		hit.append([tr, "btab:" + nm])
		if cv != null and nm == book_tab:
			cv.draw_rect(tr.grow(1), Color(0.55, 0.42, 0.2, 0.25))
		_fn_text(cv, tr, nm.to_upper(), fsz.call(6.5) / _fn_k(W), W, F_RED if nm == book_tab else F_INK_SOFT, true)
		x += tw + 2 * k
	y += 12 * k
	if cv != null:
		cv.draw_line(Vector2(lc.position.x, y - 2 * k), Vector2(lc.end.x, y - 2 * k), Color(0.36, 0.29, 0.2, 0.5), 1.0)
	var rh: float = 10.5 * k
	var rows: int = maxi(1, int((lc.end.y - y) / rh))
	book_scroll = clampi(book_scroll, 0, maxi(0, ids.size() - rows))
	if book_pick == "" or not ids.has(book_pick):
		book_pick = String(ids[0]) if not ids.is_empty() else ""
	for n in mini(rows, ids.size() - book_scroll):
		var id: String = ids[n + book_scroll]
		var r := Rect2(Vector2(lc.position.x, y + n * rh), Vector2(lc.size.x, rh - k))
		hit.append([r, "bpick:" + id])
		var st: Dictionary = sim.buy_state(id)
		if cv != null:
			if id == book_pick:
				cv.draw_rect(r, Color(0.55, 0.42, 0.2, 0.22))
			elif r.has_point(mouse):
				cv.draw_rect(r, Color(0.55, 0.42, 0.2, 0.1))
		var col: Color = F_INK
		match String(st["kind"]):
			"locked", "pending":
				col = Color(0.45, 0.4, 0.33)
			"unaffordable":
				col = F_RED
			"owned":
				col = Color("6a5a1a")
		_fn_text(cv, Rect2(r.position + Vector2(2 * k, 0), Vector2(r.size.x * 0.72, r.size.y)), String(sim.tile(id).get("label", id)), fsz.call(7) / _fn_k(W), W, col, true)
		_fn_text(cv, Rect2(r.position + Vector2(r.size.x * 0.72, 0), Vector2(r.size.x * 0.27, r.size.y)), "%d/%d" % [sim.rank(id), int(sim.upg[id]["max"])], fsz.call(6.5) / _fn_k(W), W, col, false, HORIZONTAL_ALIGNMENT_RIGHT)
	if ids.size() > rows:
		_fn_text(cv, Rect2(Vector2(lc.position.x, lc.end.y), Vector2(lc.size.x, 8 * k)), "scroll for more (%d-%d of %d)" % [book_scroll + 1, mini(ids.size(), book_scroll + rows), ids.size()], fsz.call(5.5) / _fn_k(W), W, F_INK_SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
	if book_pick == "":
		return
	# right page: the chosen track
	var tl: Dictionary = sim.tile(book_pick)
	var st2: Dictionary = sim.buy_state(book_pick)
	_fn_text(cv, B.call([279, 63, 115, 19]), String(tl.get("label", book_pick)).to_upper(), fsz.call(8) / _fn_k(W), W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var rc: Rect2 = B.call([253, 91, 167, 142])
	var yy: float = rc.position.y
	_fn_text(cv, Rect2(Vector2(rc.position.x, yy), Vector2(rc.size.x, 9 * k)), "RANK %d / %d" % [sim.rank(book_pick), int(sim.upg[book_pick]["max"])], fsz.call(7) / _fn_k(W), W, F_RED, true)
	yy += 12 * k
	for line: String in _wrap_b(String(tl.get("description", "")), fsz.call(6.5), rc.size.x):
		_fn_text(cv, Rect2(Vector2(rc.position.x, yy), Vector2(rc.size.x, 8 * k)), line, fsz.call(6.5) / _fn_k(W), W, F_INK_SOFT, false)
		yy += 8.5 * k
	yy += 4 * k
	if st2["kind"] != "pending":
		var mx: int = int(sim.upg[book_pick]["max"])
		var nxt: String = ("  →  " + sim.effect_text(book_pick, sim.rank(book_pick) + 1)) if sim.rank(book_pick) < mx else ""
		_fn_text(cv, Rect2(Vector2(rc.position.x, yy), Vector2(rc.size.x, 9 * k)), sim.effect_text(book_pick) + nxt, fsz.call(7) / _fn_k(W), W, F_INK, true)
		yy += 11 * k
	if String(st2["why"]) != "":
		_fn_text(cv, Rect2(Vector2(rc.position.x, yy), Vector2(rc.size.x, 9 * k)), String(st2["why"]), fsz.call(6.5) / _fn_k(W), W, F_RED, true)
	var ok: bool = st2["kind"] == "ok"
	var lab := "BUY · %d FOOD" % sim.upgrade_cost(book_pick)
	match String(st2["kind"]):
		"owned":
			lab = "MAXED"
		"locked":
			lab = "LOCKED"
		"pending":
			lab = "COMING SOON"
	var cr: Rect2 = B.call([255, 193, 163, 32])
	hit.append([cr, "bbuy" if ok else "ui"])
	if cv != null:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("86b843") if ok and cr.has_point(mouse) else (Color("a7c86a") if ok else Color(0.75, 0.68, 0.55))
		sb.border_color = Color("5b4a35")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(3 * k))
		cv.draw_style_box(sb, cr.grow(-3 * k))
	_fn_text(cv, cr.grow(-6 * k), lab, fsz.call(9) / _fn_k(W), W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)


func _wrap_b(s0: String, size: int, w: float) -> Array:
	var out: Array = []
	var line := ""
	for word: String in s0.split(" "):
		var tryl := word if line == "" else line + " " + word
		if fm.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			out.append(line)
			line = word
		else:
			line = tryl
	if line != "":
		out.append(line)
	return out


func _ui_floor(cv: Control, W: Vector2) -> void:
	if cv != null:
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.03, 0.05, 0.04, 0.78))
	button(cv, Rect2(16, 12, 150, 34), "Combat", "back", "ESC")
	txt(cv, Vector2(186, 38), "Floor B1 · Upper Sewer", 24, C_TEXT, true)
	var r := Rect2(W.x / 2.0 - 300, 70, 600, 330)
	hit.append([r, "ui"])
	box(cv, r)
	var y := r.position.y + 34
	txt(cv, Vector2(r.position.x + 16, y), "Stability check", 19, C_LEAF, true)
	y += 24
	for line: String in _wrap_b("Hands-off test: the colony must hold the floor on its own for a while. Passing it lets Albi descend and turns this floor into a garden that keeps producing.", 14, r.size.x - 32):
		txt(cv, Vector2(r.position.x + 16, y), line, 14, C_DIM)
		y += 18
	var f: Dictionary = sim.fl()
	var prog: float = sim.stability_progress(f)
	var why_s: String = sim.can_start_stability()
	if prog > 0.0:
		if cv != null:
			cv.draw_rect(Rect2(r.position.x + 16, y + 6, r.size.x - 32, 8), Color(0.05, 0.08, 0.07))
			cv.draw_rect(Rect2(r.position.x + 17, y + 7, (r.size.x - 34) * clampf(prog, 0.0, 1.0), 6), C_LEAF)
		y += 22
	button(cv, Rect2(r.position.x + 16, y + 6, 250, 36), "Start stability check", "stab_start" if why_s == "" else "ui", "", why_s == "", why_s == "", "shield")
	if why_s != "":
		txt(cv, Vector2(r.position.x + 280, y + 30), why_s, 14, C_BAD, true)
	y += 72
	txt(cv, Vector2(r.position.x + 16, y), "Descend", 19, C_LEAF, true)
	var why_d: String = sim.can_descend()
	button(cv, Rect2(r.position.x + 16, y + 10, 250, 36), "Go down to %s" % sim.next_floor_id(), "descend" if why_d == "" else "ui", "", why_d == "", why_d == "", "evolve")
	if why_d != "":
		txt(cv, Vector2(r.position.x + 280, y + 34), why_d, 14, C_BAD, true)
	y += 76
	txt(cv, Vector2(r.position.x + 16, y), "Gardens above", 19, C_LEAF, true)
	y += 22
	var gs: Array = sim.garden_summary()
	if gs.is_empty():
		txt(cv, Vector2(r.position.x + 16, y), "No gardens yet: pass the stability check and descend to keep B1 as one.", 14, C_DIM)
	for gd in gs:
		txt(cv, Vector2(r.position.x + 16, y), str(gd), 13, C_TEXT)
		y += 18


func _do(a: String) -> void:
	if a.begins_with("evo_opt:"):
		var c: Dictionary = sel()
		var opts: Array = sim.evolve_options(c)
		var i: int = int(a.substr(8))
		if not c.is_empty() and i < opts.size():
			var why: String = sim.evolve_option(int(c["id"]), opts[i])
			_note(why if why != "" else "Evolving into %s." % String(opts[i]["label"]))
			if why == "":
				mode = "combat"
				sel_id = -1
		return
	if a.begins_with("apetal:"):
		var ids: Array = sim.petal_ids((sim as RtSimSewer).albi_unit())
		var i: int = int(a.substr(7))
		pressed[i] = t
		if i < ids.size():
			var why: String = (sim as RtSimSewer).buy_albi_petal(String(ids[i]))
			_note(why if why != "" else "%s rank %d." % [String(sim.tile(String(ids[i]))["label"]), sim.rank(String(ids[i]))])
		return
	match a:
		"book":
			mode = "book"
			return
		"speed":
			speed_i = (speed_i + 1) % SPEEDS.size()
			return
		"albi_journal":
			mode = "book"
			return
		"albi_open":
			mode = "albi"
			sel_id = -1
			return
		"transform":
			var r3: String = sim.start_mukbang()
			if r3 != "":
				_note(r3)
			return
		"bbuy":
			var why: String = sim.buy_upgrade(book_pick)
			_note(why if why != "" else "%s → rank %d" % [String(sim.tile(book_pick).get("label", book_pick)), sim.rank(book_pick)])
			return
		"stab_start":
			var r: String = sim.start_stability()
			_note(r if r != "" else "Stability check started: hands off!")
			return
		"descend":
			var r2: String = sim.descend()
			_note(r2 if r2 != "" else "Albi goes down a floor")
			return
	if a.begins_with("btab:"):
		book_tab = a.substr(5)
		book_scroll = 0
		book_pick = ""
		return
	if a.begins_with("bpick:"):
		book_pick = a.substr(6)
		return
	if a == "albi_move":
		albi_placing = not albi_placing
		return
	super._do(a)


func back() -> void:
	if mode == "book" or mode == "floor":
		mode = "combat"
		return
	super.back()



# ======================= 77.114 screen fit, zoom, drag, speed, no backup mouth =======================
const SPEEDS := [1, 2, 4]
var speed_i := 0
var zoom_add := 0              # integer zoom steps relative to the screen-fit scale
var press_pos := Vector2.ZERO
var press_left := false
var dragged := false
var touches: Dictionary = {}
var pinch0 := 0.0


func zoom_scale() -> int:
	var w := Vector2(get_window().size)
	var fit: int = maxi(1, mini(int(w.x / 480.0), int(w.y / 270.0)))
	return clampi(fit + zoom_add, 1, fit + 4)


func _fit_view() -> void:
	var w := Vector2(get_window().size)
	var s: int = zoom_scale()
	NW = int(ceil(w.x / s))
	NH = int(ceil(w.y / s))
	if vp.size != Vector2i(NW, NH):
		vp.size = Vector2i(NW, NH)


func _zoom(step: int, at_screen: Vector2) -> void:
	var before := N(at_screen)
	zoom_add += step
	var s0 := zoom_scale()
	zoom_add = s0 - maxi(1, mini(int(get_window().size.x / 480.0), int(get_window().size.y / 270.0)))
	_fit_view()
	var s: int = zoom_scale()
	view.scale = Vector2(s, s)
	view.size = Vector2(NW, NH)
	view.position = ((Vector2(get_window().size) - Vector2(NW, NH) * s) / 2.0).floor()
	cam = before - (at_screen - view.position) / float(s)


func _draw_link(_w: Node2D) -> void:
	pass


func _draw_backup(_w: Node2D, _f: Dictionary) -> void:
	pass



# ======================= 77.115 Albi's Split Maw form (toggle; T or the Albi panel) =======================
const MAW := "res://art/albi_split_maw_v4/"
var maw: Dictionary = {}
var maw_meta: Dictionary = {}
var chew_meal := -1
var chew_f := 23.0
var chew_clip := 48


func _draw_albi(w: Node2D, f: Dictionary) -> void:
	if not sim.mukbang_on():
		if sim.meal.is_empty() and react.is_empty() and _draw_albi_alive(w):
			return
		super._draw_albi(w, f)
		return
	if maw.is_empty():
		for n in ["foundation", "inner_mouth", "lower_jaw", "upper_jaw"]:
			maw[n] = load(MAW + "Albi_Split_Maw_v4_%s.png" % n)
		maw_meta = JSON.parse_string(FileAccess.get_file_as_string(MAW + "animation.json"))
	var m: Dictionary = sim.meal
	if not m.is_empty() and String(m["phase"]) in ["local", "chew", "gulp"]:
		if int(m["id"]) != chew_meal:
			chew_meal = int(m["id"])
			chew_f = 0.0
			chew_clip = 120 if String(m.get("sock", "")) == "right" else 48
		chew_f = minf(23.0, chew_f + DT * float(maw_meta["fps"]) * float(sim.mk()["chew_speed"]))
	else:
		chew_f = 23.0
	var idx: int = chew_clip + int(chew_f)
	var cs := Vector2(maw_meta["frame_size"][0], maw_meta["frame_size"][1])
	var cols: int = int(maw_meta["columns"])
	var src := Rect2(Vector2(idx % cols, idx / cols) * cs, cs)
	var at := Vector2(240, 166) - Vector2(maw_meta["root_contact"][0], maw_meta["root_contact"][1])
	_shadow(w, Vector2(240, 168), 60)
	for n in ["foundation", "inner_mouth", "lower_jaw", "upper_jaw"]:
		w.draw_texture_rect_region(maw[n], Rect2(at, cs), src)


func _ui_albi_form(cv: Control, W: Vector2) -> void:
	var ss := sim as RtSimSewer
	var B: Dictionary = ss.SW["big_form"]
	var lab := ("Revert to Albi" if sim.mukbang_on() else "Transform · %d" % int(B["start_cost"]))
	var why := ss.big_form_why()
	button(cv, Rect2(Vector2(W.x - 262, W.y - 116), Vector2(250, 40)), lab, "transform", "T", sim.mukbang_on(), why == "", "maw")
	txt(cv, Vector2(W.x - 137, W.y - 64), "Split Maw upkeep %.1f Morsels/s" % float(B["upkeep_per_s"]), 13, C_DIM, false, HORIZONTAL_ALIGNMENT_CENTER, -1)



# ======================= 77.115 (Will): the right sprites and their animations =======================
## The Sprout is the little cactus seedling (cactus_sprout_v1): it sleeps through four growth stages, wakes once
## when grown, then breathes (awake idle) and body-bumps when it bites. The flowered cactus is the Needle shooter
## (sprout_idle_loops_v1/needle_cactus_idle, 8 directions, idle loop), no longer the Sprout's picture.
const SPR := "res://art/cactus_sprout_v1/"
var spr_tex: Dictionary = {}
var woke_at: Dictionary = {}
var bit_at: Dictionary = {}
var needle_meta: Dictionary = {}
var hurt_at: Dictionary = {}


## 80x56 PixelLab sheets (anchor 61,38, 8 columns): Sprout and Suncabbage.
func _cell80(w: Node2D, tx: Texture2D, p: Vector2, fr: int, col: Color = Color(1, 1, 1)) -> void:
	w.draw_texture_rect_region(tx, Rect2(p - Vector2(61, 38), Vector2(80, 56)), Rect2((fr % 8) * 80, (fr / 8) * 56, 80, 56), col)


func _spr(n: String) -> Texture2D:
	if not spr_tex.has(n):
		spr_tex[n] = load(SPR + ("combat_review_v1/hurt.png" if n == "hurt" else n + "/atlas.png"))
	return spr_tex[n]


var bot: RefCounted = null


func _tick() -> void:
	if OS.get_environment("SEWER_BOT") == "1":
		if bot == null:
			bot = load("res://scenes/rt/v12/sewer_bot.gd").new(self)
		bot.tick()
	super._tick()
	for e: Dictionary in sim.events:
		if String(e["fx"]) == "plant_bite":
			bit_at[int(e["id"])] = t
		elif String(e["fx"]) == "hit_plant" and e.has("id"):
			hurt_at[int(e["id"])] = t
		elif String(e["fx"]) == "albi_bite":
			albi_bite_t = t
		elif String(e["fx"]) == "vine_stab":
			stabs.append({"t0": t, "to": sim.native_of(e["pos"]) + Vector2(0, -3)})


func _draw_plant(w: Node2D, c: Dictionary) -> void:
	var sp: String = c["species"]
	if sp == "sprout":
		_draw_sprout(w, c)
		return
	if sp == "needle":
		_draw_needle(w, c)
		return
	if sp == "suncabbage":
		_draw_cabbage(w, c)
		return
	super._draw_plant(w, c)


func _draw_cabbage(w: Node2D, c: Dictionary) -> void:
	var p: Vector2 = sim.native_of(c["pos"]).round()
	var id: int = int(c["id"])
	var g: float = clampf(float(c["grow"]), 0.0, 1.0)
	var sheet := "idle"
	var fr: int = int((t + id * 0.3) * 10.0) % 16
	if hurt_at.has(id) and t - float(hurt_at[id]) < 0.42:
		sheet = "hurt"
		fr = mini(16, int((t - float(hurt_at[id])) * 40.0))
	elif g >= 1.0 and (sim as RtSimSewer).in_sun(p):
		sheet = "absorb"
		fr = int((t + id * 0.3) * 12.5) % 17
	if not spr_tex.has("cab_" + sheet):
		spr_tex["cab_" + sheet] = load("res://art/suncabbage_v1/%s.png" % sheet)
	_shadow(w, p, 18)
	_cell80(w, spr_tex["cab_" + sheet], p, fr, Color(1, 1, 1) if g >= 1.0 else Color(0.75, 0.85, 0.75))


func _draw_sprout(w: Node2D, c: Dictionary) -> void:
	var p: Vector2 = sim.native_of(c["pos"]).round()
	var id: int = int(c["id"])
	var g: float = clampf(float(c["grow"]), 0.0, 1.0)
	var sheet := "awake_idle"
	var fr: int = int((t + float(id) * 0.37) * 10.0) % 16
	if g < 1.0:
		sheet = "stage%d_sleep" % (1 + mini(3, int(g * 4.0)))
		woke_at.erase(id)
	else:
		if not woke_at.has(id):
			woke_at[id] = t
		var since: float = t - float(woke_at[id])
		if since < 0.85:
			sheet = "wake"
			fr = mini(16, int(since * 20.0))
		elif hurt_at.has(id) and t - float(hurt_at[id]) < 0.42:
			sheet = "hurt"
			fr = mini(16, int((t - float(hurt_at[id])) * 40.0))
		elif bit_at.has(id) and t - float(bit_at[id]) < 0.53:
			sheet = "attack_v2"
			fr = mini(16, int((t - float(bit_at[id])) * 32.0))
	_shadow(w, p, 16)
	w.draw_texture_rect_region(_spr(sheet), Rect2(p - Vector2(61, 38), Vector2(80, 56)), Rect2((fr % 8) * 80, (fr / 8) * 56, 80, 56))


func _draw_needle(w: Node2D, c: Dictionary) -> void:
	if needle_meta.is_empty():
		needle_meta = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_idle_loops_v1/needle_cactus_idle.json"))
		spr_tex["needle_idle"] = load("res://art/sprout_idle_loops_v1/needle_cactus_idle.png")
	var p: Vector2 = sim.native_of(c["pos"]).round()
	var row: int = 6   # south, toward the camera, unless it is aiming
	var tg: Variant = c.get("aim", null)
	if tg is Vector2:
		var a: float = (sim.native_of(tg) - p).angle()
		row = posmod(int(round(-a / (TAU / 8.0))), 8)
	var ticks: Array = needle_meta["frame_ticks"]
	var total := 0
	for k: int in ticks:
		total += k
	var tick: int = int((t + float(c["id"]) * 0.21) * float(needle_meta["ticks_per_second"])) % total
	var fr := 0
	while tick >= int(ticks[fr]):
		tick -= int(ticks[fr])
		fr += 1
	var ra: Array = needle_meta["root_anchors"][row]
	var cs := Vector2(40, 36)
	var g: float = clampf(float(c["grow"]), 0.0, 1.0)
	_shadow(w, p, 14)
	w.draw_texture_rect_region(spr_tex["needle_idle"], Rect2(p - Vector2(ra[0], ra[1]), cs), Rect2(Vector2(fr, row) * cs, cs), Color(1, 1, 1) if g >= 1.0 else Color(0.8, 0.9, 0.8))



# ======================= 77.116 one plant: the infant Sprout (Root Node) =======================
## Plant menu: the infant Sprout (which grows into a Root Node and evolves into anything) and the garden flowers.
func _picker_items() -> Array:
	var out: Array = ["sprout", FLOWERS[flower_i]]
	return out


func _sprout_icon(cv: Control, cell: Rect2) -> void:
	cv.draw_texture_rect_region(_spr("awake_idle"), Rect2(cell.get_center() - Vector2(24, 32) * 1.6 + Vector2(0, 8), Vector2(48, 46) * 1.6), Rect2(38, 4, 48, 46))


## Rootvine stabs: a quick thorn-tipped lash from under Albi to the target.
var stabs: Array = []


func _draw_act_extra(w: Node2D) -> void:
	super._draw_act_extra(w)
	var ss := sim as RtSimSewer
	for st: Dictionary in stabs.duplicate():
		var age: float = t - float(st["t0"])
		if age > 0.22:
			stabs.erase(st)
			continue
		var from: Vector2 = ss.socket_native("front")
		var to: Vector2 = st["to"]
		var k: float = minf(1.0, age / 0.08)
		var tip: Vector2 = from.lerp(to, k)
		var a: float = 1.0 - maxf(0.0, age - 0.08) / 0.14
		var sh: Color = RootNetwork.ROOT_SHADOW
		var fc: Color = RootNetwork.ROOT_FACE
		w.draw_line(from, tip, Color(sh.r, sh.g, sh.b, a), 3.0)
		w.draw_line(from, tip, Color(fc.r, fc.g, fc.b, a), 1.5)



# ======================= 77.116 (Will): no Claude-made art =======================
## Albi's rootvines use the supplied root pack's look (RootNetwork paint + its leaf cells), not a look I made up.
func _draw_vine(w: Node2D, pts: PackedVector2Array) -> void:
	if pts.size() < 2:
		return
	w.draw_polyline(pts, RootNetwork.ROOT_SHADOW, 5.0)
	w.draw_polyline(pts, RootNetwork.ROOT_SIDE, 3.0)
	w.draw_polyline(pts, RootNetwork.ROOT_FACE, 1.6)
	var ridge := PackedVector2Array()
	for q: Vector2 in pts:
		ridge.append(q + Vector2(0, -1))
	w.draw_polyline(ridge, RootNetwork.ROOT_LIGHT, 1.0)
	# one leaf from the pack where the vine leaves Albi
	var dx: Vector2i = RootNetwork.DECOR_XY[0]
	w.draw_texture_rect_region(RootNetwork.ROOT_ATLAS, Rect2(pts[0] - Vector2(12, 16), Vector2(24, 24)), Rect2(Vector2(dx) * 24.0, Vector2(24, 24)))



# ======================= 77.117 (Will): Albi's own pinwheel =======================
## Pressing Albi opens his pinwheel: six petals, each one of his own upgrades (Threat, Sight, Rootvine Pierce,
## Rootvines, Quick Pull, Digestion), drawn with the same pinwheel kit as the plants. The Transform, Move and
## Journal buttons sit beside it.
func _ui_albi_wheel(cv: Control, W: Vector2) -> void:
	var u: Dictionary = (sim as RtSimSewer).albi_unit()
	var ids: Array = sim.petal_ids(u)
	var ring_c: Vector2 = S(Vector2(240, 156)).snapped(Vector2(K(), K()))
	var reach: float = PETAL_R + 66.0
	ring_c.x = clampf(ring_c.x, reach + 8, W.x - 270 - reach * 0.55)
	ring_c.y = clampf(ring_c.y, reach + 52, W.y - reach - 8)
	hover_petal = -1
	var petals: Array = []
	for i in 6:
		var ang: float = -PI / 2.0 + TAU * i / 6.0
		var dir := Vector2(cos(ang), sin(ang))
		var pc: Vector2 = ring_c + dir * PETAL_R
		var hr := Rect2(pc - Vector2(22, 22), Vector2(44, 44))
		petals.append([i, ang, dir, pc, hr])
		hit.append([hr, "apetal:%d" % i])
		if hr.has_point(mouse):
			hover_petal = i
	for p: Array in petals:
		_draw_petal(cv, u, ids, p)
	if cv != null:
		var br: Rect2 = _pw_region(PWJ["badge"])
		var bpos: Vector2 = (ring_c + Vector2(14, 10)).round()
		cv.draw_texture_rect_region(tex["pw"], Rect2(bpos - br.size * K() * 0.5, br.size * K()), br)
		txt(cv, bpos + Vector2(0, 6), str(sim.unit_level(u)), 15, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
	var outer: float = PETAL_R + 44.0
	_round_btn(cv, ring_c + Vector2(cos(deg_to_rad(210)), sin(deg_to_rad(210))) * outer, "evolve", "transform")
	_round_btn(cv, ring_c + Vector2(cos(deg_to_rad(150)), sin(deg_to_rad(150))) * outer, "up", "albi_journal")
	_round_btn(cv, ring_c + Vector2(cos(deg_to_rad(330)), sin(deg_to_rad(330))) * outer, "close", "back")
	if hover_petal >= 0 and hover_petal < ids.size():
		_tooltip(cv, u, String(ids[hover_petal]), ring_c + (petals[hover_petal][2] as Vector2) * (PETAL_R + 96.0), W)



# ======================= 77.117 (Will): all of Albi's animations =======================
## Between meals Albi is never a still frame: he bites back (albi_defensive_bite_v1) when he snaps at a mob,
## and plays his six cute idles (albi_idles_v1 + v2: curious peek, sleepy nod, flower wiggle, shy blush,
## tiny sneeze, proud grin) every few seconds, resting on the neutral pose in between.
var albi_bite_t := -99.0
var idle_anims: Array = []
var idle_now := -1
var idle_t0 := 0.0
var idle_next := 3.0


func _idle_setup() -> void:
	for pk: Array in [["res://art/albi_idles_v1/", "albi_cute_idles_atlas.png"], ["res://art/albi_idles_v2/", "albi_cute_idles_v2_atlas.png"]]:
		var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pk[0] + "manifest.json"))
		var tx: Texture2D = load(pk[0] + pk[1])
		for a: Dictionary in man["animations"]:
			idle_anims.append({"tex": tx, "first": int(a["first_atlas_cell"]), "times": a["per_frame_seconds"], "name": a["name"]})
	spr_tex["albi_bite"] = load("res://art/albi_defensive_bite_v1/body_bite_atlas.png")


func _draw_albi_alive(w: Node2D) -> bool:
	if idle_anims.is_empty():
		_idle_setup()
	var bc := Vector2(80, 56)
	var since_bite: float = t - albi_bite_t
	if since_bite >= 0.0 and since_bite < 0.4:
		_shadow(w, Vector2(240, 168), 40)
		_cell(w, spr_tex["albi_bite"], mini(23, int(since_bite * 60.0)), BODY_ORIGIN, bc)
		return true
	if idle_now < 0 and t >= idle_next:
		idle_now = int(abs(hash([int(t * 10.0), "idle"]))) % idle_anims.size()
		idle_t0 = t
	if idle_now < 0:
		return false
	var a: Dictionary = idle_anims[idle_now]
	var el: float = t - idle_t0
	var acc := 0.0
	var fr := -1
	var times: Array = a["times"]
	for i in times.size():
		acc += float(times[i])
		if el < acc:
			fr = i
			break
	if fr < 0:
		idle_now = -1
		idle_next = t + 3.0 + float(abs(hash([int(t), "gap"])) % 400) / 100.0
		return false
	_shadow(w, Vector2(240, 168), 40)
	_cell(w, a["tex"], int(a["first"]) + fr, BODY_ORIGIN, bc)
	return true



# ======================= 77.118 (Will): the full evolve menu =======================
## A Sprout evolves into anything, so the Evolve screen lists every option the sim offers, in four groups:
## Fighters (tanks and shooters), Helpers (Mage Healer, Wide Maw, Ant Nursery, Suncabbage, Bulb, Albi Clone),
## Towers (Lantern Tower) and Heartblooms. Greyed cards say why they can't be picked yet.
const EVO_ICON := {"tank": "shield", "bristle": "shield", "shield": "shield", "anchor": "armor", "needle": "needle",
		"thorn": "thorn", "seed": "seed", "fan_needle": "needle", "sap_lobber": "seed", "piercing_burr": "thorn",
		"mender": "heal", "suncabbage": "sun", "ant_nursery": "ant", "wide_maw": "maw", "albi_clone": "maw",
		"bulb": "up", "root_node": "sun", "bloom_needle": "needle", "bloom_thorn": "thorn", "bloom_seed": "seed",
		"bloom_bark": "armor", "bloom_ant": "ant"}


func _evo_group(o: Dictionary) -> String:
	var k: String = String(o.get("kind", ""))
	var id: String = String(o["id"])
	if k == "tower" and id.begins_with("bloom_"):
		return "Heartblooms"
	if k == "tower":
		return "Towers"
	if id in ["mender", "suncabbage", "ant_nursery", "wide_maw", "albi_clone", "bulb"]:
		return "Helpers"
	return "Fighters"


func _ui_evolve(cv: Control, W: Vector2) -> void:
	var c: Dictionary = sel()
	if c.is_empty():
		mode = "combat"
		return
	if cv != null:
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.05, 0.08, 0.07, 0.84))
	button(cv, Rect2(16, 12, 112, 34), "Back", "back", "ESC")
	var name: String = String(sim.pc_of(String(c["species"])).get("label", c["species"]))
	if String(c["species"]) == "sprout":
		name = "Sprout"
	txt(cv, Vector2(150, 40), "Evolve " + name, 26, C_TEXT, true)
	txt(cv, Vector2(W.x - 20, 38), "%d Morsels  ·  %.0f energy" % [int(sim.food), sim.sun + sim.mana], 15, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	if cv != null:
		cv.draw_line(Vector2(16, 56), Vector2(W.x - 16, 56), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.5), 2)
	var opts: Array = sim.evolve_options(c)
	if opts.is_empty():
		txt(cv, Vector2(W.x / 2.0, 120), "No evolutions for this plant yet.", 18, C_DIM, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
		return
	var cols: int = clampi(int((W.x - 32) / 178.0), 3, 8)
	var cw: float = (W.x - 32 - (cols - 1) * 6) / cols
	var ch: float = 46.0
	var y: float = 64.0
	var hov_i := -1
	for g: String in ["Fighters", "Helpers", "Towers", "Heartblooms"]:
		var idx: Array = []
		for i in opts.size():
			if _evo_group(opts[i]) == g:
				idx.append(i)
		if idx.is_empty():
			continue
		txt(cv, Vector2(20, y + 14), g.to_upper(), 13, C_LEAF, true)
		y += 20
		for n in idx.size():
			var i: int = idx[n]
			var o: Dictionary = opts[i]
			var r := Rect2(Vector2(16 + (n % cols) * (cw + 6), y + (n / cols) * (ch + 6)), Vector2(cw, ch))
			hit.append([r, "evo_opt:%d" % i])
			var ok: bool = String(o.get("why", "")) == ""
			var hov: bool = r.has_point(mouse)
			if hov:
				hov_i = i
			box(cv, r, C_PANEL_HI if hov else C_PANEL, C_LEAF if hov and ok else C_RIM, 6)
			_icon(cv, String(EVO_ICON.get(String(o["id"]), "evolve")), r.position + Vector2(6, 7), 2.0, Color.WHITE if ok else Color(0.55, 0.55, 0.5))
			txt(cv, r.position + Vector2(46, 20), String(o["label"]), 15, C_TEXT if ok else C_DIM, true, HORIZONTAL_ALIGNMENT_LEFT, cw - 50)
			txt(cv, r.position + Vector2(46, 38), String(o.get("cost", "")).to_lower(), 12, C_GOLD if ok else C_BAD, false, HORIZONTAL_ALIGNMENT_LEFT, cw - 50)
		y += ceilf(float(idx.size()) / cols) * (ch + 6) + 4
	if hov_i >= 0:
		var o2: Dictionary = opts[hov_i]
		var line: String = String(o2.get("sub", ""))
		if String(o2.get("why", "")) != "":
			line = String(o2["why"])
		box(cv, Rect2(16, minf(W.y - 46, y + 4), W.x - 32, 36))
		txt(cv, Vector2(30, minf(W.y - 46, y + 4) + 24), "%s  ·  %s" % [String(o2["label"]), line], 15, C_BAD if String(o2.get("why", "")) != "" else C_TEXT, false, HORIZONTAL_ALIGNMENT_LEFT, W.x - 60)



# ======================= 77.119 (Will): the Field Notes HUD and notebook style are back =======================
## The parchment HUD (albi_photo_hud: Selected_HUD_Art_480 + layout.json regions and label slots) replaces the
## dark panels in combat. Each piece keeps its own corner: Albi top-left, floor banner top-centre, food receipt
## top-right, the dock along the bottom (paper band across the screen, leather ends at the edges). Ink text on
## paper. The Upgrades book sits on the Field Notebook plate.
const HUDP := "res://albi_photo_hud/"
const F_INK := Color("2f2417")
const F_INK_SOFT := Color("5b4a35")
const F_RED := Color("9b3a2a")
var LY: Dictionary = {}
var f700: FontVariation


func _fn_k(W: Vector2) -> float:
	return maxf(1.0, minf(W.x / 960.0, W.y / 540.0))


func _fn_shift(region: String, W: Vector2) -> Vector2:
	var k := _fn_k(W)
	match region:
		"floor_banner", "bottom_dock":
			return Vector2((W.x - 960.0 * k) * 0.5, (W.y - 540.0 * k) if region == "bottom_dock" else 0.0)
		"receipt_and_upkeep":
			return Vector2(W.x - 960.0 * k, 0.0)
		"sprout_care":
			return Vector2(W.x - 960.0 * k, W.y - 540.0 * k)
	return Vector2.ZERO


func _fn_region_of(nr: Array) -> String:
	var c := Vector2(float(nr[0]) + float(nr[2]) * 0.5, float(nr[1]) + float(nr[3]) * 0.5)
	for k: String in ["sprout_care", "bottom_dock", "floor_banner", "receipt_and_upkeep", "health_and_vine"]:
		var r: Array = LY["regions"][k]["native_rect"]
		if Rect2(r[0], r[1], r[2], r[3]).has_point(c):
			return k
	return "health_and_vine"


func _fn_place(nr: Array, W: Vector2, region: String = "") -> Rect2:
	if region == "":
		region = _fn_region_of(nr)
	var k := _fn_k(W)
	return Rect2(Vector2(nr[0], nr[1]) * 2.0 * k + _fn_shift(region, W), Vector2(nr[2], nr[3]) * 2.0 * k)


func _fn_slot(n: String, W: Vector2) -> Rect2:
	return _fn_place(LY["label_slots"][n]["native_rect"], W)


func _fn_region(cv: Control, n: String, W: Vector2) -> void:
	var nr: Array = LY["regions"][n]["native_rect"]
	var src := Rect2(nr[0], nr[1], nr[2], nr[3])
	var dst := _fn_place(nr, W, n)
	hit.append([dst, "ui"])
	if cv == null:
		return
	var k := _fn_k(W)
	if n == "bottom_dock" and W.x > 960.0 * k:
		var cap := 8.0
		var plain := Rect2(src.position + Vector2(230, 0), Vector2(6, src.size.y))
		cv.draw_texture_rect_region(tex["fn_hud"], Rect2(Vector2(cap * 2 * k, dst.position.y), Vector2(W.x - cap * 4 * k, dst.size.y)), plain)
		cv.draw_texture_rect_region(tex["fn_hud"], Rect2(Vector2(0, dst.position.y), Vector2(cap * 2 * k, dst.size.y)), Rect2(src.position, Vector2(cap, src.size.y)))
		cv.draw_texture_rect_region(tex["fn_hud"], Rect2(Vector2(W.x - cap * 2 * k, dst.position.y), Vector2(cap * 2 * k, dst.size.y)), Rect2(Vector2(src.end.x - cap, src.position.y), Vector2(cap, src.size.y)))
		var trim := 14.0
		cv.draw_texture_rect_region(tex["fn_hud"], Rect2(dst.position + Vector2(trim * 2 * k, 0), Vector2(dst.size.x - trim * 4 * k, dst.size.y)), Rect2(src.position + Vector2(trim, 0), Vector2(src.size.x - trim * 2, src.size.y)))
		hit.append([Rect2(0, dst.position.y, W.x, dst.size.y), "ui"])
		return
	cv.draw_texture_rect_region(tex["fn_hud"], dst, src)


func _fn_fill(cv: Control, n: String, W: Vector2, k: float, col: Color) -> void:
	if cv == null:
		return
	var r := _fn_slot(n, W)
	cv.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), col)


func _fn_text(cv: Control, r: Rect2, s0: String, size: int, W: Vector2, col: Color = F_INK, bold: bool = true, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if cv == null:
		return
	var font: Font = f700 if bold else fs
	var sz: int = int(size * _fn_k(W))
	while sz > 9 and font.get_string_size(s0, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > r.size.x:
		sz -= 1
	var asc := font.get_ascent(sz) - font.get_descent(sz)
	cv.draw_string(font, Vector2(r.position.x, r.position.y + (r.size.y + asc) * 0.5), s0, align, r.size.x, sz, col)


func _fn_t(cv: Control, n: String, s0: String, size: int, W: Vector2, col: Color = F_INK, bold: bool = true, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_fn_text(cv, _fn_slot(n, W), s0, size, W, col, bold, align)


func _fn_setup() -> void:
	LY = JSON.parse_string(FileAccess.get_file_as_string(HUDP + "layout.json"))
	tex["fn_hud"] = load(HUDP + "art/Selected_HUD_Art_480.png")
	tex["fn_book"] = load("res://albi_field_notebook/art/Field_Notebook_Plate_480.png")
	f700 = FontVariation.new()
	f700.base_font = fs.base_font
	f700.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}


func _fn_combat(cv: Control, W: Vector2) -> void:
	if LY.is_empty():
		_fn_setup()
	var f: Dictionary = sim.fl()
	var a: Dictionary = sim.albi
	var ss := sim as RtSimSewer
	for n: String in ["health_and_vine", "floor_banner", "receipt_and_upkeep", "bottom_dock"]:
		_fn_region(cv, n, W)
	# Albi (click: his pinwheel)
	var mh: float = maxf(1.0, float(a["max_hp"]))
	_fn_t(cv, "albi_health", "ALBI  %d/%d" % [ceili(float(a["hp"])), int(mh)], 14, W)
	_fn_fill(cv, "health_fill", W, float(a["hp"]) / mh, Color("86b843") if float(a["hp"]) / mh >= 0.5 else Color("c4543a"))
	var dig_cap: float = maxf(0.01, float(sim.cfg["feed"]["digest_time"]) * 0.15)
	var status := "HUNGRY"
	if not sim.meal.is_empty():
		status = "EATING"
	elif sim.digest_left > 0.0:
		status = "DIGEST"
	_fn_t(cv, "digestion", status, 11, W)
	_fn_fill(cv, "digestion_fill", W, 1.0 - sim.digest_left / dig_cap if sim.digest_left > 0.0 else (1.0 if sim.meal.is_empty() else 0.5), Color("8fbf55"))
	var ants_n: int = sim.ants.size() + (asim().medics.size() if asim() != null else 0)
	_fn_t(cv, "vine_status", "%d PLANTS · %d ANTS" % [f["plants"].size(), ants_n], 11, W)
	hit.append([_fn_place(LY["regions"]["health_and_vine"]["native_rect"], W, "health_and_vine"), "albi_open"])
	# floor banner, pause, speed
	_fn_t(cv, "floor_title", "B1 / UPPER SEWER", 15, W)
	_fn_t(cv, "floor_objective", _objective().to_upper(), 10, W, F_INK_SOFT)
	var spd := _fn_slot("speed", W)
	var pz := Rect2(spd.position - Vector2(spd.size.x + 7 * _fn_k(W), 0), spd.size)
	hit.append([pz, "pause"])
	hit.append([spd, "speed"])
	if paused and cv != null:
		cv.draw_rect(pz.grow(-2), Color("e9d3a7"))
		_fn_text(cv, pz, "▶", 12, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_t(cv, "speed", "x%d" % SPEEDS[speed_i], 12, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	# food receipt + the war
	_fn_t(cv, "morsels", "FOOD  %d" % floori(sim.food), 16, W)
	var rat_n := 0
	var roach_n := 0
	for e: Dictionary in f["enemies"]:
		if String(e.get("faction", "")) == "rat" or String(e["kind"]).contains("rat"):
			rat_n += 1
		else:
			roach_n += 1
	_fn_t(cv, "sun", "SUN %d" % int(sim.sun), 10, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_t(cv, "dungeon", "RAT %d" % rat_n, 10, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_t(cv, "plants", "ROACH %d" % roach_n, 10, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var alert := "WAR · %d MOBS" % f["enemies"].size()
	if float(a["hp"]) < mh * 0.5:
		alert = "ALBI HURT!"
	elif sim.mukbang_on():
		alert = "SPLIT MAW"
	elif ss.albi_in_sun():
		alert = "IN SUNLIGHT"
	_fn_t(cv, "upkeep", alert, 11, W, F_RED)
	# dock: mana + heal, selected, plant, evolve, upgrades
	var mm: float = float(sim.cfg["mage"]["mana_max"])
	_fn_t(cv, "mana", "MANA  %d/%d" % [floori(sim.mage_mana), int(mm)], 12, W)
	_fn_fill(cv, "mana_fill", W, sim.mage_mana / mm, Color("8b63c6"))
	_fn_t(cv, "nature_heal_key", "H", 10, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_t(cv, "nature_heal", "HEAL", 11, W, F_INK if sim.why_not_heal() == "" else F_INK_SOFT)
	hit.append([_fn_slot("nature_heal", W).merge(_fn_slot("nature_heal_key", W)).grow(4), "heal"])
	var sl := _fn_slot("selected_sprout", W)
	if cv != null:
		_sprout_icon(cv, Rect2(sl.position, Vector2(sl.size.y, sl.size.y)).grow(4))
	_fn_text(cv, Rect2(sl.position + Vector2(sl.size.y + 6, 0), Vector2(sl.size.x - sl.size.y - 6, sl.size.y)), "SPROUT", 12, W)
	_fn_t(cv, "plant_key", "1", 10, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_t(cv, "plant", "PLANT %d" % sim.price("sprout"), 12, W, F_INK if sim.food >= sim.price("sprout") else F_RED)
	var pr := _fn_slot("plant", W).merge(_fn_slot("plant_key", W)).merge(sl).grow(4)
	hit.append([pr, "plant"])
	if placing != "" and cv != null:
		cv.draw_rect(pr.grow(2), Color("86591a"), false, 2.0)
	_fn_t(cv, "evolve", "F  FEEDING", 12, W)
	hit.append([_fn_slot("evolve", W).grow(4), "feeding"])
	_fn_t(cv, "upgrades_key", "U", 10, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	_fn_t(cv, "upgrades", "UPGRADES", 12, W)
	hit.append([_fn_slot("upgrades", W).merge(_fn_slot("upgrades_key", W)).grow(4), "book"])
	if picker:
		_picker(cv, W)
	if placing != "":
		_fn_hint(cv, W, "Click a spot on Albi's creep to plant  ·  right-click cancels")


func _fn_hint(cv: Control, W: Vector2, s0: String) -> void:
	if cv == null:
		return
	var dock := _fn_place(LY["regions"]["bottom_dock"]["native_rect"], W, "bottom_dock")
	var tw: float = fs.get_string_size(s0, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * _fn_k(W))).x + 28
	var r := Rect2(Vector2((W.x - tw) / 2.0, dock.position.y - 40 * _fn_k(W)), Vector2(tw, 28 * _fn_k(W)))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ead4a8")
	sb.border_color = Color("8a6a3f")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	cv.draw_style_box(sb, r)
	_fn_text(cv, r.grow_individual(-12, 0, -12, 0), s0, 13, W, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)


func _notebook_plate(cv: Control, W: Vector2) -> void:
	if LY.is_empty():
		_fn_setup()
	var k: float = minf(W.x / 480.0, W.y / 270.0)
	var sz := Vector2(480, 270) * k
	cv.draw_texture_rect(tex["fn_book"], Rect2((W - sz) * 0.5, sz), false)



## 77.119 the big map's own objective line (the arena's root-link / backup-mouth lines don't apply here).
func _objective() -> String:
	var f: Dictionary = sim.fl()
	if not sim.meal.is_empty():
		return "Albi is eating"
	if (sim as RtSimSewer).albi_in_sun():
		return "Albi soaks up sun · defend him"
	if f["plants"].is_empty():
		return "Plant a Sprout on Albi's creep"
	return "Hold off the Rat King and Roach Queen"
