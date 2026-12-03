extends "res://scripts/hex/hex_floor.gd"
## V3.4 visual integration test: the same B1F game (HexRules, HUD, controls, saves) drawn on the 35-degree
## environment plate V4 with the 12/3 integration art. Nothing here changes a rule: every effect is
## started by an event the rules already produce, and the board, numbers and actions stay authoritative.
## hex_floor.gd (the V2 playtest board) is untouched; this scene only overrides how things are drawn.
##
## Extra keys: F2 display scaling (fit / integer), F3 world filter (nearest / linear), F7 grid,
## F11 fullscreen. Reduce motion (pause menu) skips every clip and keeps the result on screen.

const V34: String = "res://assets/hex/v3_4/"
const LAYOUT_PATH: String = "res://data/b1f_board_layout_v1.json"
const Z: float = 2.0  # one internal pixel = two 1080p pixels
const CLONE_FOOT := Vector2(0, 6)
const UNIT_FOOT := Vector2(0, 4)
const FEED_MS: Array[float] = [0.06, 0.06, 0.06, 0.06, 0.08, 0.08, 0.09, 0.09]
const SPECIES_ROW: Dictionary = {"brute": 0, "spitter": 1, "vat": 2}
const CREDIT_DELAY_CAP: float = 0.9

var v34: Dictionary = {}
var centre_int: Dictionary = {}  # Vector2i -> internal centre (from the layout JSON)
var corners_int: Dictionary = {}  # Vector2i -> PackedVector2Array internal top-face corners
var plate: Sprite2D
var plate_mat: ShaderMaterial
var water_img: Image
var ripple_spots: Array[Vector2] = []
var t_water: float = 0.0
var glow_v: float = 0.0
var clips: Array[Dictionary] = []  # one-shot effects: {kind, pos(screen), start, dur, ...}
var unit_clips: Dictionary = {}  # Vector2i -> {sheet, row, start, dur, frames, type}
var link_anims: Dictionary = {}  # "a|b" -> {mode, start, dur, col, rev, live}
var dying: Array[Dictionary] = []  # packs just defeated: {pack, start}
var last_packs: Dictionary = {}  # pack pos -> copy of the pack as last drawn
var last_live: Dictionary = {}
var last_waves: int = 0
var last_phase: String = "hunt"
var wave_clear_at: float = -9.0
var show_grid: bool = true
var linear_world: bool = false


func _ready() -> void:
	_load_layout()
	for n: String in ["b1f_environment_plate_v4", "b1f_environment_water_mask_v1", "b1f_lighting_masks_proto_v1",
			"b1f_water_edge_masks_proto_v1", "b1f_root_links_proto_v1", "b1f_root_territory_proto_v1",
			"b1f_root_growth_proto_v1", "b1f_nutrient_pulse_proto_v1", "b1f_root_sever_proto_v1",
			"b1f_gulp_contact_proto_v1", "b1f_brute_guard_fx_proto_v1", "b1f_spitter_needle_fx_proto_v1",
			"b1f_vat_acid_fx_proto_v1", "b1f_enemy_hit_block_fx_proto_v1", "b1f_enemy_defeat_fx_proto_v1",
			"b1f_nutrition_credit_fx_proto_v1", "b1f_tactical_intent_icons_proto_v1", "b1f_tactical_hex_markers_proto_v1",
			"b1f_hud_panel_proto_v1", "b1f_hud_button_states_proto_v1", "b1f_tide_segments_proto_v1",
			"b1f_wave_water_ripple_proto_v1", "b1f_mastery_root_pulse_proto_v1", "b1f_descent_ready_marker_proto_v1",
			"b1f_wave_event_icons_proto_v1", "clone_feed_v34_int", "clone_wilt_v34_int", "clone_rebirth_v34_int",
			"seedling_emerge_v34_int", "seedling_feed_react_v34_int", "offspring_transform_v34_int"]:
		var p: String = V34 + n + ".png"
		if ResourceLoader.exists(p):
			v34[n] = load(p)
	super._ready()
	last_live = game.connected()
	_snapshot()


func _load_layout() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	if not data is Dictionary:
		return
	for h: Dictionary in data["hexes"]:
		var k := Vector2i(int(h["q"]), int(h["r"]))
		centre_int[k] = Vector2(float(h["centre_internal"][0]), float(h["centre_internal"][1]))
		var pts := PackedVector2Array()
		for c: Array in h["top_face_corners_internal"]:
			pts.append(Vector2(float(c[0]), float(c[1])))
		corners_int[k] = pts


# ---------- geometry: the plate's own coordinates ----------

func _hex_base(h: Vector2i) -> Vector2:
	if centre_int.has(h):
		return centre_int[h] * Z
	# off-board (e.g. the held pack's parking spot): same projection as the layout tool
	var r: float = 74.0 / sqrt(3.0)
	return (Vector2(380, 276) + Vector2(74.0 * (h.x + h.y / 2.0), 1.5 * r * h.y * sin(deg_to_rad(35.0)))) * Z


func _hex_to_pixel(h: Vector2i) -> Vector2:
	return _hex_base(h)  # the plate is solid stone: no bobbing tiles


func _pixel_to_hex(p: Vector2) -> Vector2i:
	if p.x > 1510.0 and not immersive and inspector.visible:
		return NONE
	if p.y > 958.0:
		return NONE
	for h: Vector2i in corners_int:
		if game.in_board(h) and Geometry2D.is_point_in_polygon(p / Z, corners_int[h]):
			return h
	return NONE


func _corners(c: Vector2, scale: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: Vector2i in centre_int:
		if (centre_int[k] * Z - c).length() < 2.0:
			for q: Vector2 in corners_int[k]:
				out.append(c + (q * Z - c) * scale)
			return out
	for q2: Vector2 in corners_int[Vector2i(0, 0)]:
		out.append(c + (q2 * Z - centre_int[Vector2i(0, 0)] * Z) * scale)
	return out


# ---------- the plate ----------

func _build_backdrop() -> void:
	if not v34.has("b1f_environment_plate_v4"):
		return
	plate = Sprite2D.new()
	plate.texture = v34["b1f_environment_plate_v4"]
	plate.centered = false
	plate.scale = Vector2(Z, Z)
	plate.z_index = -10
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plate_mat = ShaderMaterial.new()
	plate_mat.shader = load("res://shaders/b1f_plate.gdshader")
	plate_mat.set_shader_parameter("water_mask", v34["b1f_environment_water_mask_v1"])
	plate_mat.set_shader_parameter("edge_mask", v34["b1f_water_edge_masks_proto_v1"])
	plate_mat.set_shader_parameter("light_mask", v34["b1f_lighting_masks_proto_v1"])
	plate.material = plate_mat
	add_child(plate)
	water_img = (v34["b1f_environment_water_mask_v1"] as Texture2D).get_image()
	# a few spots for major-wave ripples: open water, the whole 96x48 ripple clear of the ledge
	for cand: Vector2 in [Vector2(80, 360), Vector2(700, 250), Vector2(690, 400), Vector2(150, 470),
			Vector2(560, 480), Vector2(830, 330), Vector2(330, 500), Vector2(60, 200)]:
		var ok: bool = true
		for d: Vector2 in [Vector2(-48, -24), Vector2(48, -24), Vector2(-48, 24), Vector2(48, 24), Vector2.ZERO]:
			var q: Vector2 = cand + d
			if q.x < 0 or q.y < 0 or q.x >= 960 or q.y >= 540 or water_img.get_pixelv(Vector2i(q)).r < 0.5:
				ok = false
		if ok:
			ripple_spots.append(cand)


func _fit_backdrop() -> void:
	pass


func _process(delta: float) -> void:
	super._process(delta)
	var calm: bool = bool(settings.get("reduce_motion", false))
	if not calm:
		t_water += delta
	glow_v = maxf(0.0, glow_v - delta * 1.2)
	if plate_mat != null:
		var hp: Dictionary = _ticket_pipe()
		plate_mat.set_shader_parameter("t", t_water)
		plate_mat.set_shader_parameter("tide", 1.0 if game.phase == "wave" else float(game.tide) / float(game.tide_max()))
		plate_mat.set_shader_parameter("forecast", -1.0 if hp.is_empty() else float(game.offer_yield(hp)["tide_after"]) / float(game.tide_max()))
		plate_mat.set_shader_parameter("swell", 1.6 if game.phase == "wave" else 1.0)
		plate_mat.set_shader_parameter("glow", glow_v)
		plate_mat.set_shader_parameter("calm", 1.0 if calm else 0.0)
	for c: Dictionary in clips.duplicate():
		if clock > float(c["start"]) + float(c["dur"]):
			clips.erase(c)
	for k: Variant in unit_clips.keys():
		var u: Dictionary = unit_clips[k]
		if clock > float(u["start"]) + float(u["dur"]) and not bool(u.get("hold", false)):
			unit_clips.erase(k)
	for k2: Variant in link_anims.keys():
		if clock > float(link_anims[k2]["start"]) + float(link_anims[k2]["dur"]):
			link_anims.erase(k2)
	for d: Dictionary in dying.duplicate():
		if clock > float(d["start"]) + 0.32:
			dying.erase(d)


# ---------- events -> presentation (nothing here changes the game) ----------

func _show_events() -> void:
	var calm: bool = bool(settings.get("reduce_motion", false))
	var burst_at: Dictionary = {}
	for e0: Dictionary in game.events:
		if String(e0["fx"]) == "burst":
			burst_at[e0["at"]] = true
	for e: Dictionary in game.events:
		var at: Vector2i = e["at"]
		var foot: Vector2 = _hex_base(at)
		match String(e["fx"]):
			"grow":
				for d: Vector2i in HexRules.DIRS:
					if game.roots.has(at + d):
						_link_anim("grow", at + d, at, calm)
			"chew":
				for d2: Vector2i in HexRules.DIRS:
					if game.roots.has(at + d2):
						_link_anim("sever", at + d2, at, calm)
				_marker_clip(foot, 2, 0.4, calm)
			"gulp":
				glow_v = 1.0 if at == game.heart_pos else glow_v
				if at == game.heart_pos:
					_unit_clip(at, "clone_feed_v34_int", 0, 0.58, calm)
					_clip("gulp", foot + (Vector2(3, -25) + CLONE_FOOT / Z) * Z, 0.3, calm)
				else:
					_clip("gulp", foot + Vector2(0, -24), 0.3, calm)
			"burst":
				var c: Dictionary = game.plant_at(at)
				if not c.is_empty() and SPECIES_ROW.has(String(c["type"])):
					_unit_clip(at, "offspring_transform_v34_int", int(SPECIES_ROW[c["type"]]), 0.48, calm, String(c["type"]))
			"bud":
				_unit_clip(at, "seedling_emerge_v34_int", 0, 0.36, calm, "blank")
			"fed":
				if not burst_at.has(at):
					_unit_clip(at, "seedling_feed_react_v34_int", 0, 0.36, calm, "blank")
			"bite", "acid":
				_attack(e, foot, calm)
			"block":
				_clip("block", foot + Vector2(0, -34), 0.22, calm)
			"defeat":
				if last_packs.has(at) and not calm:
					dying.append({"pack": last_packs[at], "start": clock})
				_clip("defeat", foot + Vector2(0, -12), 0.32, calm)
			"hurt":
				_clip("hit", foot + Vector2(0, -50), 0.22, calm)
			"heal":
				glow_v = maxf(glow_v, 0.7)
			"meal":
				if at != game.heart_pos:
					# the credit lands on the pot when the nutrients get there (no route: right away)
					var path: Array[Vector2i] = _root_path(at)
					var delay: float = 0.0 if calm or path.size() < 2 else minf(CREDIT_DELAY_CAP, 0.25 + 0.12 * path.size() + 0.07 * (clampi(int(e["nutrition"]), 2, 8) - 1))
					_clip("credit", _hex_base(game.heart_pos) + Vector2(0, -40), 0.28, calm, delay)
			"wave":
				for i: int in range(mini(4, ripple_spots.size())):
					_clip("ripple", ripple_spots[i] * Z, 0.5, calm, i * 0.08)
			"mastered":
				var live: Dictionary = game.connected()
				for h: Vector2i in live:
					var delay2: float = minf(0.3, float(HexRules.dist(h, game.heart_pos)) * 0.05)
					_clip("mastery", _hex_base(h) + Vector2(0, -8), 0.5, calm, delay2)
	super._show_events()


func _link_anim(mode2: String, from: Vector2i, to: Vector2i, calm: bool) -> void:
	if calm:
		return
	var ab: Array[Vector2i] = _edge(from, to)
	var axis: int = _axis(ab[1] - ab[0])
	if axis < 0:
		return
	var rev: bool = from != ab[0]
	link_anims[_ekey(ab[0], ab[1])] = {"mode": mode2, "start": clock, "dur": 0.28 if mode2 == "grow" else 0.32,
			"col": axis * 2 + (1 if rev else 0) if mode2 == "grow" else axis, "a": ab[0], "b": ab[1],
			"live": last_live.has(from) and last_live.has(to)}


func _unit_clip(at: Vector2i, sheet: String, row: int, dur: float, calm: bool, type: String = "") -> void:
	if calm or not v34.has(sheet):
		return
	unit_clips[at] = {"sheet": sheet, "row": row, "start": clock, "dur": dur, "type": type}


func _clip(kind: String, pos: Vector2, dur: float, calm: bool, delay: float = 0.0, extra: Dictionary = {}) -> void:
	if calm:
		return
	# one of a kind per spot: a rapid repeat restarts it instead of stacking bursts
	for c: Dictionary in clips:
		if c["kind"] == kind and (Vector2(c["pos"]) - pos).length() < 4.0 and kind != "needle":
			clips.erase(c)
			break
	if clips.size() > 48:
		clips.pop_front()
	var c2: Dictionary = {"kind": kind, "pos": pos, "start": clock + delay, "dur": dur}
	c2.merge(extra)
	clips.append(c2)


func _marker_clip(pos: Vector2, idx: int, dur: float, calm: bool) -> void:
	_clip("marker", pos, dur, calm, 0.0, {"idx": idx})


## A plant hits a pack (or a pack bites a plant): the cue follows the attacker the event names.
func _attack(e: Dictionary, foot: Vector2, calm: bool) -> void:
	var by: String = String(e.get("by", ""))
	var contact: Vector2 = foot + Vector2(0, -24)
	if String(e["fx"]) == "acid":
		_clip("acid", foot + Vector2(0, -8), 0.36, calm)
		return
	match by:
		"brute":
			_clip("brute", contact, 0.27, calm)
		"spitter":
			var from: Vector2 = _hex_base(e.get("from", e["at"])) + Vector2(0, -40)
			var travel: float = clampf(0.12 + 0.025 * from.distance_to(contact) / 148.0, 0.12, 0.22)
			_clip("needle", from, travel, calm, 0.0, {"to": contact})
			_clip("hit", contact, 0.22, calm, travel)
		_:
			_clip("hit", contact, 0.22, calm)


# ---------- state the screen remembers between refreshes (only to animate what really changed) ----------

func _refresh() -> void:
	super._refresh()
	if game.waves_beaten > last_waves:
		wave_clear_at = clock
	last_waves = game.waves_beaten
	if game.phase == "lost" and last_phase != "lost":
		var calm: bool = bool(settings.get("reduce_motion", false))
		unit_clips[game.heart_pos] = {"sheet": "clone_wilt_v34_int", "row": 0, "start": clock if not calm else clock - 1.0, "dur": 0.5, "hold": true}
	last_phase = game.phase
	_snapshot()
	_skin_resources()


func _snapshot() -> void:
	last_live = game.connected()
	last_packs.clear()
	for p: Dictionary in game.packs:
		if not bool(p.get("held", false)):
			last_packs[p["pos"]] = p.duplicate()


func _restart() -> void:
	clips.clear()
	unit_clips.clear()
	link_anims.clear()
	dying.clear()
	super._restart()
	last_phase = game.phase
	last_waves = game.waves_beaten
	# a new Sprout grows in the pot; only after the new run exists, and never in the way
	if not bool(settings.get("reduce_motion", false)):
		unit_clips[game.heart_pos] = {"sheet": "clone_rebirth_v34_int", "row": 0, "start": clock, "dur": 0.5}
	_snapshot()


# ---------- drawing ----------

func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	# wider or taller than 16:9: the plate stays put; the extra strip is open water colour
	if view.x > 1920.0:
		draw_rect(Rect2(Vector2(1920, 0), Vector2(view.x - 1920.0, view.y)), Color(0.07, 0.13, 0.12))
	if view.y > 1080.0:
		draw_rect(Rect2(Vector2(0, 1080), Vector2(minf(view.x, 1920.0), view.y - 1080.0)), Color(0.07, 0.13, 0.12))
	var live: Dictionary = game.connected()
	var lost: bool = game.phase == "lost"
	var ticket_pipe: Dictionary = _ticket_pipe()
	# root territory, then links (each edge once), then growth/sever clips
	for h: Vector2i in game.roots:
		if h != game.heart_pos:
			_cell("b1f_root_territory_proto_v1", Vector2(96, 64), 0 if live.has(h) else 1, 0, Vector2(48, 32), _hex_base(h),
					Color(0.55, 0.55, 0.55) if lost else Color.WHITE)
	for h2: Vector2i in game.roots:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
			var n: Vector2i = h2 + d
			if not game.roots.has(n) or link_anims.has(_ekey(h2, n)):
				continue
			var joined: bool = live.has(h2) and live.has(n)
			_cell("b1f_root_links_proto_v1", Vector2(96, 64), _axis(d), 0 if joined else 1, Vector2(48, 32),
					(_hex_base(h2) + _hex_base(n)) / 2.0, Color(0.55, 0.55, 0.55) if lost else Color.WHITE)
	for la: Dictionary in link_anims.values():
		var f: int = clampi(int((clock - float(la["start"])) / float(la["dur"]) * 6.0), 0, 5)
		var mid: Vector2 = (_hex_base(la["a"]) + _hex_base(la["b"])) / 2.0
		if la["mode"] == "grow":
			_cell("b1f_root_growth_proto_v1", Vector2(96, 64), int(la["col"]), f, Vector2(48, 32), mid)
		else:
			_cell("b1f_root_sever_proto_v1", Vector2(96, 64), int(la["col"]), f, Vector2(48, 32), mid,
					Color.WHITE if bool(la["live"]) else Color(0.75, 0.7, 0.6))
	# grid
	if show_grid:
		for h3: Vector2i in corners_int:
			if game.in_board(h3) and not game.walls.has(h3):
				var pts := PackedVector2Array()
				for q: Vector2 in corners_int[h3]:
					pts.append(q * Z)
				pts.append(pts[0])
				draw_polyline(pts, Color(0.85, 0.95, 0.85, 0.13), 2.0)
	# surface markers: one predominant marker per cell
	var marked: Dictionary = {}
	if game.playing():
		for p0: Dictionary in game.packs:
			if bool(p0.get("held", false)):
				continue
			var todo0: Dictionary = game.plan(p0)
			if String(todo0["do"]) in ["attack_plant", "attack_heart", "cut"]:
				marked[todo0["at"]] = 2
		for g: Vector2i in game.gnawed:
			marked[g] = 2
	if mode == "grab":
		for t: Vector2i in game.targets("grab"):
			marked[t] = 1
		if game.in_board(hover) and int(marked.get(hover, -1)) != 1:
			marked[hover] = 5
	elif game.playing():
		for gr: Vector2i in game.targets("grow"):
			if not marked.has(gr):
				marked[gr] = 4
	if game.in_board(sel):
		marked[sel] = 0
	for mh: Vector2i in marked:
		var idx: int = int(marked[mh])
		_cell("b1f_tactical_hex_markers_proto_v1", Vector2(96, 64), idx % 3, idx / 3, Vector2(48, 32), _hex_base(mh),
				Color(1, 1, 1, 0.55) if idx == 4 and mh != hover else Color.WHITE)
	if game.in_board(hover) and mode == "":
		var hp: PackedVector2Array = _corners(_hex_base(hover), 0.92)
		hp.append(hp[0])
		draw_polyline(hp, Color(1, 1, 1, 0.5), 2.0)
	# grow preview under the pointer (live numbers from the rules)
	if game.playing() and mode == "" and game.targets("grow").has(hover):
		var gc: Vector2 = _hex_base(hover)
		var gp: Dictionary = game.grow_preview(hover)
		var line: String = "-%d nutrition   +%d root   %d/%d" % [int(gp["cost"]), int(gp["gain"]), int(gp["roots_after"]), int(gp["roots_needed"])]
		_text(gc + Vector2(0, -40), line, 15, Color(0.75, 1.0, 0.7), 320.0)
		if bool(gp["exit"]):
			_text(gc + Vector2(0, -58), "REACHES THE WAY DOWN", 15, Color(0.6, 1.0, 1.0), 320.0)
		elif int(gp["reconnects"]) > 0:
			_text(gc + Vector2(0, -58), "reconnects %d plant%s" % [int(gp["reconnects"]), "" if int(gp["reconnects"]) == 1 else "s"], 15, Color(1.0, 0.9, 0.5), 320.0)
	# the way down
	var ex: Vector2 = _hex_base(game.exit_pos)
	var ex_ok: bool = live.has(game.exit_pos)
	if game.mastered and ex_ok:
		_cell("b1f_descent_ready_marker_proto_v1", Vector2(96, 64), 0, 0, Vector2(48, 32), ex)
	# pipes: valve (turns only when its pipe is really opened)
	for pipe: Dictionary in game.pipes:
		_valve(_hex_base(pipe["pos"]) + Vector2(0, -6), float(valves.get(pipe["pos"], -9.0)), pipe == ticket_pipe)
	# everything standing, back to front
	var standing: Array[Dictionary] = [{"pos": game.heart_pos, "what": "heart"}]
	for cl: Dictionary in game.plants:
		standing.append({"pos": cl["pos"], "what": "plant", "ref": cl})
	for p: Dictionary in game.packs:
		if not bool(p.get("held", false)):
			standing.append({"pos": p["pos"], "what": "pack", "ref": p})
			if not seen_packs.has(p["id"]):
				seen_packs[p["id"]] = clock
	for dd: Dictionary in dying:
		standing.append({"pos": dd["pack"]["pos"], "what": "dying", "ref": dd})
	standing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _hex_base(a["pos"]).y < _hex_base(b["pos"]).y)
	var labels: Array[Array] = []
	var feeding: bool = game.held_ready() and game.playing()
	for s2: Dictionary in standing:
		var foot: Vector2 = _hex_base(s2["pos"])
		match String(s2["what"]):
			"heart":
				_draw_heart35(foot, labels)
				if feeding:
					labels.append([foot + Vector2(0, -136), "SWALLOW: " + game.feed_preview(game.heart_pos), 15, Color(1.0, 0.85, 0.45)])
			"plant":
				var c2: Dictionary = s2["ref"]
				var on: bool = live.has(c2["pos"])
				var up: bool = on and bool(c2["active"])
				var type: String = c2["type"]
				var tint: Color = Color.WHITE if up else (Color(0.74, 0.76, 0.86) if on else Color(0.42, 0.42, 0.48))
				if not _unit_clip_draw(c2["pos"], foot + UNIT_FOOT, type, tint):
					if not _sheet("plant_%s_proto_v1_int" % type, foot + UNIT_FOOT, -1, 1.0, tint):
						draw_rect(Rect2(foot - Vector2(20, 50), Vector2(40, 50)), Color(0.4, 0.8, 0.4) * tint)
				var tag: String = "Seedling" if type == "blank" else type.capitalize()
				var state: String = " cut off" if not on else (" %d/%d" % [int(c2["hp"]), int(c2["max"])]) + ("" if up else "  zz")
				if int(c2["buff"]) > 0:
					state += "  BOOST"
				labels.append([foot + Vector2(0, 30), tag + state, 14, Color(0.8, 1.0, 0.8) if up else Color(0.7, 0.75, 0.85)])
				if feeding and on:
					labels.append([foot + Vector2(0, -PLANT_TALL_INT.get(type, 30.0) * 2.0 - 20.0), "FEED: " + game.feed_preview(c2["pos"]).split(",")[0], 14, Color(1.0, 0.85, 0.45)])
			"pack":
				var p2: Dictionary = s2["ref"]
				var age: float = clock - float(seen_packs.get(p2["id"], -9.0))
				var pop: float = 1.0 if bool(settings.get("reduce_motion", false)) else clampf(0.35 + age * 3.0, 0.35, 1.0)
				_pack35(p2, foot, pop, Color.WHITE)
				labels.append([foot + Vector2(0, 30), _pack_name(p2), 16, Color(1, 1, 0.7)])
			"dying":
				var dd2: Dictionary = s2["ref"]
				var life: float = 1.0 - (clock - float(dd2["start"])) / 0.32
				_pack35(dd2["pack"], foot, 0.6 + 0.4 * life, Color(1, 1, 1, clampf(life, 0.0, 1.0)))
	# way-down label and pipe labels
	if game.pack_at(game.exit_pos).is_empty() and game.plant_at(game.exit_pos).is_empty():
		var ex_col: Color = Color(0.5, 1.0, 0.6) if ex_ok else Color(0.4, 0.9, 1.0)
		labels.append([ex + Vector2(0, 30), "WAY DOWN" + (": rooted" if ex_ok else ""), 14, ex_col])
	for pipe2: Dictionary in game.pipes:
		var pc: Vector2 = _hex_base(pipe2["pos"])
		if game.phase == "hunt" and game.pack_at(pipe2["pos"]).is_empty() and game.plant_at(pipe2["pos"]).is_empty():
			var o: Dictionary = game.offer_of(pipe2)
			var rc: Color = RISK_COLOR.get(String(o.get("risk", "Low")), Color.WHITE)
			labels.append([pc + Vector2(0, 30), String(o.get("risk", "")).to_upper() + "  tide +%d" % int(o.get("tide", 1)), 13, rc])
	# what each pack will do next: arrow + intent icon + live number
	if game.playing():
		for p3: Dictionary in game.packs:
			if bool(p3.get("held", false)):
				continue
			var from: Vector2 = _hex_base(p3["pos"]) + Vector2(0, -20)
			var todo: Dictionary = game.plan(p3)
			var to: Vector2 = _hex_base(todo["at"]) + Vector2(0, -20)
			match String(todo["do"]):
				"move":
					_arrow(from, to, Color(1.0, 0.55, 0.45, 0.75))
					_icon(3, from + Vector2(0, -62))
				"attack_heart", "attack_plant":
					_arrow(from, to, Color(1.0, 0.2, 0.2, 0.9))
					_icon(0 if todo["do"] == "attack_heart" else 1, from + Vector2(-16, -62))
					_text(from + Vector2(22, -50), "-%d" % int(todo["damage"]), 18, Color(1.0, 0.45, 0.4), 60.0)
				"cut":
					_icon(2, from + Vector2(-16, -62))
					_text(from + Vector2(40, -50), "CHEWING ROOT", 14, Color(1.0, 0.35, 0.25), 160.0)
	for l: Array in labels:
		_text(l[0], l[1], l[2], l[3], 360.0)
	# one-shot effects
	_draw_clips()
	# nutrients running home through the roots (live path from the rules)
	for m: Dictionary in motes:
		var t2: float = (clock - float(m["start"])) / float(m["dur"])
		if t2 < 0.0 or t2 > 1.0:
			continue
		var path: Array = m["path"]
		var fpos: float = t2 * (path.size() - 1)
		var i0: int = mini(int(fpos), path.size() - 2)
		var pos: Vector2 = (path[i0] as Vector2).lerp(path[i0 + 1], fpos - i0)
		_cell("b1f_nutrient_pulse_proto_v1", Vector2(24, 24), int((clock - float(m["start"])) * 12.0) % 8, 0, Vector2(12, 12), pos)
	for fl: Dictionary in floaters:
		var life2: float = float(fl["left"]) / 1.6
		var rise: float = 0.0 if bool(settings.get("reduce_motion", false)) else (1.0 - life2) * 40.0
		_text(Vector2(fl["pos"]) - Vector2(0, rise), fl["text"], 17, Color(fl["color"], minf(1.0, life2 * 2.0)), 360.0)
	# the grabbing root has no new art yet: its legacy cue stays, small. (Heal shows as leyline light.)
	for e: Dictionary in effects:
		var tex: Texture2D = e["tex"]
		if tex != art.get("fx_tongue"):
			continue
		var lf: float = float(e["left"]) / FX_TIME
		var es := Vector2(64.0, 64.0 * tex.get_height() / tex.get_width())
		var at: Vector2 = _hex_base(e["at"]) - Vector2(0, 30 + (1.0 - lf) * 14.0)
		draw_texture_rect(tex, Rect2(at - es / 2.0, es), false, Color(1, 1, 1, minf(1.0, lf * 2.0)))
	_portrait()
	_tide_gauge(ticket_pipe)


func _draw_heart35(foot: Vector2, labels: Array[Array]) -> void:
	var at: Vector2 = foot + CLONE_FOOT
	if not _unit_clip_draw(game.heart_pos, at, "", Color.WHITE):
		var anim: String = CLONE_ANIM.get(_mood(), "idle")
		if _heart_look() == "hurt":
			anim = "alarmed"
		elif _heart_look() == "feeding":
			anim = "fed"
		if game.phase == "lost":
			_cell("clone_wilt_v34_int", Vector2(96, 96), 7, 0, Vector2(48, 84), at)
		else:
			_sheet("clone_sprout_%s_proto_v1_int" % anim, at)
	labels.append([foot + Vector2(0, 34), "Albie %d/%d" % [game.heart_hp, game.heart_max], 16, Color(1, 0.9, 0.9)])
	var held0: Dictionary = game.held()
	if not held0.is_empty():
		_pack35(held0, foot + Vector2(-74, -56), 1.0, Color.WHITE)
		labels.append([foot + Vector2(-74, -40), "HELD %s%s" % [_pack_name(held0), "" if game.held_ready() else " (next turn)"], 14, Color(1.0, 0.75, 0.3)])


## Draws the running clip for the unit on `pos`, if there is one and it still matches the game.
func _unit_clip_draw(pos: Vector2i, foot: Vector2, type: String, tint: Color) -> bool:
	if not unit_clips.has(pos):
		return false
	var u: Dictionary = unit_clips[pos]
	if String(u.get("type", "")) != "" and String(u["type"]) != type:
		unit_clips.erase(pos)  # the plant changed again: show what is really there
		return false
	var k: float = clampf((clock - float(u["start"])) / float(u["dur"]), 0.0, 0.999)
	var f: int = int(k * 8.0)
	if String(u["sheet"]) == "clone_feed_v34_int":
		var acc: float = 0.0
		f = 7
		for i: int in range(8):
			acc += FEED_MS[i]
			if clock - float(u["start"]) < acc:
				f = i
				break
	_cell(String(u["sheet"]), Vector2(96, 96), f, int(u["row"]), Vector2(48, 84), foot, tint)
	return true


func _pack35(p: Dictionary, foot: Vector2, k: float, tint: Color) -> void:
	var g: String = "s" if int(p["count"]) <= 3 else ("m" if int(p["count"]) <= 6 else "l")
	_sheet("pack_%s_%s_proto_v1_int" % [p["kind"], g], foot + UNIT_FOOT, -1, k, tint)


func _draw_clips() -> void:
	for c: Dictionary in clips:
		var el: float = clock - float(c["start"])
		if el < 0.0:
			continue
		var k: float = clampf(el / float(c["dur"]), 0.0, 0.999)
		var pos: Vector2 = c["pos"]
		match String(c["kind"]):
			"gulp":
				_cell("b1f_gulp_contact_proto_v1", Vector2(32, 32), int(k * 6.0), 0, Vector2(16, 16), pos)
			"hit":
				_cell("b1f_enemy_hit_block_fx_proto_v1", Vector2(64, 48), int(k * 6.0), 0, Vector2(32, 28), pos)
			"block":
				_cell("b1f_enemy_hit_block_fx_proto_v1", Vector2(64, 48), int(k * 6.0), 1, Vector2(32, 28), pos)
			"brute":
				_cell("b1f_brute_guard_fx_proto_v1", Vector2(64, 48), int(k * 6.0), 0, Vector2(32, 28), pos)
			"acid":
				_cell("b1f_vat_acid_fx_proto_v1", Vector2(64, 48), int(k * 8.0), 1, Vector2(32, 28), pos)
			"defeat":
				_cell("b1f_enemy_defeat_fx_proto_v1", Vector2(64, 48), int(k * 8.0), 0, Vector2(32, 28), pos)
			"credit":
				_cell("b1f_nutrition_credit_fx_proto_v1", Vector2(64, 48), int(k * 6.0), 0, Vector2(32, 28), pos)
			"ripple":
				_cell("b1f_wave_water_ripple_proto_v1", Vector2(96, 48), int(k * 8.0), 0, Vector2(48, 24), pos)
			"mastery":
				_cell("b1f_mastery_root_pulse_proto_v1", Vector2(64, 48), int(k * 8.0), 0, Vector2(32, 28), pos)
			"marker":
				_cell("b1f_tactical_hex_markers_proto_v1", Vector2(96, 64), int(c["idx"]) % 3, int(c["idx"]) / 3, Vector2(48, 32), pos + Vector2(0, 0), Color(1, 1, 1, 1.0 - k))
			"needle":
				var to: Vector2 = c["to"]
				var dir: Vector2 = to - pos
				var heads: Array[Vector2] = [Vector2(74, 0), Vector2(37, 37), Vector2(-37, 37), Vector2(-74, 0), Vector2(-37, -37), Vector2(37, -37)]
				var row: int = 0
				var best: float = -2.0
				for i: int in range(6):
					var dp: float = heads[i].normalized().dot(dir.normalized())
					if dp > best:
						best = dp
						row = i
				_cell("b1f_spitter_needle_fx_proto_v1", Vector2(64, 48), int(el * 16.0) % 4, row, Vector2(32, 24), pos.lerp(to, k))


## One cell of a v3.4 atlas, anchor on `at`, two screen pixels per internal pixel.
func _cell(sheet: String, cell: Vector2, col: int, row: int, anchor: Vector2, at: Vector2, tint: Color = Color.WHITE) -> void:
	if not v34.has(sheet):
		return
	draw_texture_rect_region(v34[sheet], Rect2((at - anchor * Z).round(), cell * Z), Rect2(Vector2(col, row) * cell, cell), tint)


func _icon(idx: int, at: Vector2) -> void:
	_cell("b1f_tactical_intent_icons_proto_v1", Vector2(24, 24), idx % 4, idx / 4, Vector2(12, 12), at)


func _edge(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var pa: Vector2 = _hex_base(a)
	var pb: Vector2 = _hex_base(b)
	if pa.y < pb.y or (is_equal_approx(pa.y, pb.y) and pa.x < pb.x):
		return [a, b]
	return [b, a]


func _axis(d: Vector2i) -> int:
	match d:
		Vector2i(1, 0):
			return 0
		Vector2i(0, 1):
			return 1
		Vector2i(-1, 1):
			return 2
	return -1


func _ekey(a: Vector2i, b: Vector2i) -> String:
	var ab: Array[Vector2i] = _edge(a, b)
	return "%s|%s" % [ab[0], ab[1]]


# ---------- HUD skin (Stage 4): textures only; every number and label stays live text ----------

func _make_theme() -> Theme:
	var th: Theme = super._make_theme()
	if not v34.has("b1f_hud_button_states_proto_v1"):
		return th
	var names: Array[String] = ["normal", "hover", "pressed", "disabled"]
	for i: int in range(4):
		var st := StyleBoxTexture.new()
		st.texture = v34["b1f_hud_button_states_proto_v1"]
		st.region_rect = Rect2(i * 128, 0, 128, 48)
		st.set_texture_margin_all(12)
		st.set_content_margin_all(10)
		th.set_stylebox(names[i], "Button", st)
	th.set_color("font_color", "Button", Color("#EDE3CD"))
	th.set_color("font_hover_color", "Button", Color("#EDE3CD"))
	th.set_color("font_pressed_color", "Button", Color("#D7B776"))
	th.set_color("font_disabled_color", "Button", Color("#8a9188"))
	var panel := StyleBoxTexture.new()
	panel.texture = v34["b1f_hud_panel_proto_v1"]
	panel.set_texture_margin_all(12)
	panel.set_content_margin_all(18)
	th.set_stylebox("panel", "PanelContainer", panel)
	return th


func _build_hud() -> void:
	super._build_hud()
	(layer.get_child(0) as Control).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var panel := StyleBoxTexture.new()
	panel.texture = v34.get("b1f_hud_panel_proto_v1")
	panel.set_texture_margin_all(12)
	panel.set_content_margin_all(18)
	if panel.texture != null:
		ticket.add_theme_stylebox_override("panel", panel)
	insp_title.add_theme_color_override("font_color", Color("#D7B776"))
	# the result card sits above the pot, so the wilt / the mastered board stay visible under it
	overlay.position = Vector2(330, 104)


func _skin_resources() -> void:
	var cap: int = int(game.data.get("mage", {}).get("max", 4))
	var ic: String = V34 + "icons/"
	res_label.text = "[img=24]%snutrition.png[/img] [b]Nutrition  %d[/b]\n[img=24]%srat.png[/img] rat %d    [img=24]%sroach.png[/img] roach %d   [color=#aab5a4](specialized)[/color]\n[img=24]%shive_mana.png[/img] [color=#92c5ce]Hive mana  %d free[/color]  of %d  [color=#8a96a0](%d on upkeep)[/color]\n[img=24]%smage_mana.png[/img] Mage mana  %d / %d" % [
		ic, game.nutrition, ic, int(game.nutrients["rat"]), ic, int(game.nutrients["roach"]), ic, game.energy, game.turn_income,
		game.upkeep_total(), ic, game.mage_mana, cap]
	if game.mastered and not immersive:
		insp_mastery.text = insp_mastery.text.replace("[b]B1F MASTERY[/b]", "[img=22]%smastered.png[/img] [b]B1F MASTERED[/b]" % ic)


func _tick(ok: bool) -> String:
	return "[img=20]%sicons/mastery_%s.png[/img]" % [V34, "complete" if ok else "incomplete"]


func _ticket_body(pipe: Dictionary) -> String:
	var risk: String = String(game.offer_of(pipe).get("risk", ""))
	var icon: String = {"Low": "risk_low", "Medium": "risk_medium", "High": "risk_high"}.get(risk, "risk_unknown")
	return "[img=24]%sicons/%s.png[/img] " % [V34, icon] + super._ticket_body(pipe)


## Top centre: the tide as segments (live values only); the forecast shows only for the hovered pipe.
func _tide_gauge(ticket_pipe: Dictionary) -> void:
	if not v34.has("b1f_tide_segments_proto_v1"):
		super._tide_gauge(ticket_pipe)
		return
	var n: int = game.tide_max()
	var cell := Vector2(64, 32)
	var gap: float = 4.0
	var start := Vector2(760 - n * (cell.x + gap) / 2.0, 20)
	var fc: int = game.tide
	if not ticket_pipe.is_empty():
		fc = int(game.offer_yield(ticket_pipe)["tide_after"])
	var waving: bool = game.phase == "wave"
	for i: int in range(n):
		var idx: int = 0
		if waving or i < game.tide:
			idx = 4 if (i == n - 1) else 1
		elif i < fc:
			idx = 3 if fc >= n else 2
		draw_texture_rect_region(v34["b1f_tide_segments_proto_v1"], Rect2(start + Vector2(i * (cell.x + gap), 0), cell), Rect2(idx * 64, 0, 64, 32))
	var total: int = 0
	for pk: Variant in game.wave_preview():
		total += int(pk[1])
	var line: String = ""
	var icon: int = -1
	if waving:
		line = "MAJOR WAVE: eat them all"
		icon = 1
	elif game.playing():
		line = "TIDE %d / %d   |   next major wave: %d vermin" % [game.tide, n, total]
		if fc > game.tide:
			line = "TIDE %d -> %d / %d%s" % [game.tide, fc, n, "   |   WILL TRIGGER THE MAJOR WAVE" if fc >= n else ""]
			if fc >= n:
				icon = 0
	if clock - wave_clear_at < 0.8 and not waving:
		icon = 2
	_text(Vector2(760, 76), line, 18, Color(1.0, 0.55, 0.45) if waving or fc >= n else Color(0.85, 0.95, 1.0), 900.0)
	if icon >= 0 and v34.has("b1f_wave_event_icons_proto_v1"):
		draw_texture_rect_region(v34["b1f_wave_event_icons_proto_v1"], Rect2(Vector2(start.x - 40, 20), Vector2(32, 32)), Rect2(icon * 32, 0, 32, 32))


# ---------- test-build keys ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F2:
				var w: Window = get_window()
				w.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if w.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
				_toast_plain("Display scaling: %s" % ("integer (sharp, may letterbox)" if w.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER else "fit to window"))
				return
			KEY_F3:
				linear_world = not linear_world
				var fl: int = CanvasItem.TEXTURE_FILTER_LINEAR if linear_world else CanvasItem.TEXTURE_FILTER_NEAREST
				texture_filter = fl
				if plate != null:
					plate.texture_filter = fl
				_toast_plain("World filter: %s" % ("smooth" if linear_world else "pixel (nearest)"))
				return
			KEY_F7:
				show_grid = not show_grid
				queue_redraw()
				return
			KEY_F11:
				var win: Window = get_window()
				win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
				return
	super._unhandled_input(event)
