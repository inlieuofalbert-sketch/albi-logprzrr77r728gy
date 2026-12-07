extends "res://scripts/rt/v6/anim_game6.gd"
## B1F eco v1 (catalog 77.46, branch b1f-eco-v1): Anim v6a / Feed A/B v2 presentation on RtSim7.
##   - B1F hidden-grate environment (EnvB1FV6 from the pack), no stand-in rubble walls
##   - extra feeding vines: each fetch draws its own runtime rootvine and carries its corpse to its socket
##   - dormant sprouts are dimmed with "Zz"; Graft / Move previews every legal destination and its price
##   - F3: boundary overlay (walkable floor, spawn spots free/busy, Albi's attraction radius, mob footprints)
## Keys added: K compost (twice to confirm), F3 overlay. V cycles Snatch Range through all ranks (test),
## X releases every claim (test). F7 / F6 as in Feed A/B v2 and v6a.

const DATA_V7 := "res://data/rt_balance_v7.json"

var show_bounds: bool = false
var paper_ui: bool = not OS.has_environment("RT_LEGACY_HUD")  # 77.54 Sewer Field Notes paper HUD (RT_LEGACY_HUD=1: old dock)
var _spots_cache: Array = []
var _spots_sig: String = ""



## 77.49: normalized Rat 8D (same body size in all 8 directions) + drain_rat / drain_beetle on the 8D packs.
func anim_path() -> String:
	return "res://data/anim_v7.json"

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	# 77.56: the Selected Reference HUD + Field Notebook is the default; RT_PAPER_HUD=1 keeps the 77.54/55 paper HUD
	if not paper_ui:
		hud = EcoHud7.new(self, ui)
	elif OS.has_environment("RT_PAPER_HUD"):
		hud = PaperHud.new(self, ui)
	else:
		hud = FieldHud.new(self, ui)
	overlay = PanelContainer.new()
	overlay.visible = false
	overlay_box = VBoxContainer.new()
	overlay.add_child(overlay_box)


func _cfg_v2() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_V7))


func new_run(inherited: Dictionary) -> void:
	super.new_run(inherited)
	var keep: String = s5().feed_variant
	var sd: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else int(Time.get_ticks_usec() % 100000)
	# 77.67: the progression pilot is isolated: only RT_PILOT=1 or the pilot build's project setting switches it on
	if pilot_on():
		sim = RtSimPilot.new(_cfg_v2(), sd, _load_hive())
	else:
		sim = RtSim7.new(_cfg_v2(), sd, _load_hive())
	s5().feed_variant = keep
	if OS.has_environment("RT_OVERLAY"):
		show_bounds = true
	_refresh_ui()


## 77.61: game speed cycles x1 -> x2 -> x4 -> x1 (speed button and S).
const SPEEDS: Array = [1.0, 2.0, 4.0]


func cycle_speed() -> void:
	var i: int = SPEEDS.find(speed)
	speed = SPEEDS[(i + 1) % SPEEDS.size()] if i >= 0 else 1.0


func s7() -> RtSim7:
	return sim as RtSim7


func sim_tick() -> void:
	var n0: int = sim.events.size()
	super.sim_tick()
	_step_fight(sim.events.slice(n0))
	_p8_events()
	if vermin != null and s7() != null:
		for fe: Dictionary in s7().fetches:
			if String(fe["phase"]) in ["grip", "drag", "wait"]:
				vermin.end_death(int(fe["id"]))
	if s7() != null:
		_track_digest()
		_track_dormancy()


## Cue events are read here (not only in sim_tick) so commands outside the tick (Compost, Graft, release keys)
## are seen too; each event is handled once (events can survive a frame on other floors).
static func pilot_on() -> bool:
	return OS.get_environment("RT_PILOT") == "1" or bool(ProjectSettings.get_setting("albi/progression_pilot", false))


func _consume_events() -> void:
	_p8_events()
	if sim != null and s7() != null:
		for ev: Dictionary in sim.events:
			if not ev.has("_cued"):
				ev["_cued"] = true
				_on_cue_event(ev)
				if String(ev["fx"]) == "dodged" and String(ev.get("floor", shown_floor()["id"])) == String(shown_floor()["id"]):
					_float(ev["pos"] + Vector2(0, -56), "Dodged", Color(0.82, 0.9, 1.0))
	super._consume_events()


# ---------------- extra vines ----------------

func _draw_body(f: Dictionary, b: Dictionary) -> void:
	var s: RtSim7 = s7()
	var fe: Dictionary = s.fetch_of(int(b["id"])) if s != null and not legacy_view and not viewing_garden else {}
	if fe.is_empty():
		super._draw_body(f, b)
		return
	var sp: String = FeedV2Bridge.species_of(String(b["kind"]))
	var sock: String = fe["sock"]
	_native_xf = Transform2D(0.0, Vector2(S, S), 0.0, P(f["heart"]) - Vector2(240, 166) * S)
	draw_set_transform_matrix(_native_xf)
	draw_leafy_vine(s.fetch_vine(fe), s._travel(fe), fe)
	var n: Vector2 = s.native_of(b["pos"])
	draw_corpse_ground(rv_tex(RV + "%s/%s/ground.png" % [sp, sock]), ROUTE_ORIGIN + n.round() - s.stage_native(sock).round(), n.round(), b)
	draw_set_transform(Vector2.ZERO)


# ---------------- leafy rootvine (77.48; review pack renderer, Albi_Three_Vine_Readability) ----------------
## Presentation only. The sim's route (RootvineTravel over the A* grid) stays authoritative: the tip is the route's
## tip, so it meets the corpse exactly and stays on it through the drag. On top of that:
##   - the socket -> staging-grip stretch is underground: the vine surfaces at its staging grip (a small soil
##     hole) and only the stretch out to the corpse is drawn;
##   - stable bends: offsets come from the distance along the route, so a curve stays put as the tip moves;
##     the bend fades to zero over the last 9 px, and a bent point that would leave walkable floor is dropped;
##   - leaves sit at fixed distances from the surfacing point and unfurl with their distance behind the tip;
##   - the tip opens into a two-hook curl while reaching, closes on the corpse at the grab (grip_time) and holds
##     through the drag, with distance-driven dust; a parked corpse keeps the closed curl at its staging grip.

const LEAF_LIGHT := Color("71974b")
const LEAF_DARK := Color("51763c")
const LEAF_EDGE := Color("233a2b")
const LEAF_VEIN := Color("99ad55")
var vine_draw_log: Array = []  # tests: {id, phase, tip, corpse} per drawn vine (when log_vines)
var log_vines: bool = false


func draw_vine(points: PackedVector2Array) -> void:
	var s: RtSim7 = s7()
	if s == null or s.meal.is_empty():
		PixelVine.stem(self, points, VINE_DARK, VINE_MID, VINE_HI)
		return
	draw_leafy_vine(points, s.meal_travel(), s.meal)


func draw_leafy_vine(points: PackedVector2Array, route: RootvineTravel, state: Dictionary) -> void:
	if points.size() < 2:
		return
	var phase: String = String(state.get("phase", ""))
	var hole: Vector2 = route.points[1]
	_draw_soil_hole(hole)
	var tip: Vector2 = points[-1]
	if log_vines:
		vine_draw_log.append({"id": int(state.get("id", -1)), "phase": phase, "tip": tip})
	var path := surface_path(points, route, int(state.get("id", 0)))
	if path.is_empty() and phase == "extend":
		return  # still underground
	if path.size() >= 2:
		_draw_leaves(path)
		PixelVine.stem(self, path, VINE_DARK, VINE_MID, VINE_HI)
		_vine_cache[int(state.get("id", -1))] = {"path": path, "hole": hole, "t": sim.t}
	var forward: Vector2 = (points[-1] - points[-2]).normalized() if points[-1] != points[-2] else Vector2.LEFT
	if path.size() >= 2 and path[-1] != path[-2]:
		forward = (path[-1] - path[-2]).normalized()
	var across := Vector2(-forward.y, forward.x)
	var curl: float = 0.0
	match phase:
		"extend":
			curl = 0.18 + 0.12 * sin(float(state.get("ext", 0.0)) * 0.16)
		"grip":
			curl = smoothstep(0.0, float(s7().rv().get("grip_time", 0.25)), float(state.get("grip_t", 0.0)))
		"drag", "wait":
			curl = 1.0
		_:
			return
	var side_reach: float = lerpf(3.4, 5.6, curl)
	var pinch: float = lerpf(0.9, 3.0, curl)
	var extension: float = lerpf(5.5, 4.0, curl)
	for side: float in [-1.0, 1.0]:
		var hook := PackedVector2Array([
			(tip - forward * 3.0).round(),
			(tip + across * side * side_reach + forward * 1.5).round(),
			(tip + across * side * side_reach + forward * extension).round(),
			(tip + across * side * (side_reach - pinch) + forward * (extension + 1.6)).round(),
		])
		PixelVine.thin(self, hook, VINE_DARK, VINE_HI if side < 0.0 else VINE_MID)
	if phase == "drag":
		for i: int in range(3):
			var age: float = fposmod(float(state.get("drag", 0.0)) + i * 2.3, 7.0) / 7.0
			var sd: float = -1.0 if i % 2 == 0 else 1.0
			var dust: Vector2 = tip + forward * (8.0 + 6.0 * age) + across * sd * (3.0 + 2.0 * age)
			draw_rect(Rect2(dust.round(), Vector2.ONE), Color(0.75, 0.67, 0.47, (1.0 - age) * 0.55))


func _draw_soil_hole(at: Vector2) -> void:
	var c: Vector2 = at.round()
	draw_rect(Rect2(c + Vector2(-3, -1), Vector2(7, 3)), Color(0.07, 0.08, 0.07, 0.75))
	draw_rect(Rect2(c + Vector2(-2, -2), Vector2(5, 1)), Color(0.2, 0.18, 0.13, 0.6))
	for k in 3:
		draw_rect(Rect2(c + Vector2(-4 + k * 4, 1 + k % 2), Vector2.ONE), Color(0.55, 0.47, 0.32, 0.7))


## The visible path, surfacing at the staging grip (route point 1) and ending exactly on the sim's tip.
## The A* route is a staircase of grid corners; the drawn vine follows a smoothed copy of the WHOLE route (so it
## doesn't change as the tip moves) plus stable sine bends keyed to the distance along the route. Both fade out
## over the last few px so the tip lands exactly on the authoritative route point (the corpse).
func surface_path(visible: PackedVector2Array, route: RootvineTravel, seed_value: int) -> PackedVector2Array:
	if visible.size() < 3:
		return PackedVector2Array()  # the tip is still underground (socket -> surfacing point), or parked at it
	var tip_d: float = route.offsets[1]
	for i in range(2, visible.size()):
		tip_d += visible[i - 1].distance_to(visible[i])
	var start_d: float = route.offsets[1]
	var ph: float = float(posmod(seed_value * 37, 101)) * 0.063
	var poly: PackedVector2Array = s7().boundary(sim.fl())
	var path := PackedVector2Array([route.points[1]])
	var d: float = start_d + 4.0
	while d < tip_d - 0.5:
		var on_route: Vector2 = _route_at(route, d)
		var smooth: Vector2 = _smoothed_at(route, d)
		var settle: float = smoothstep(0.0, 12.0, tip_d - d) * smoothstep(0.0, 6.0, d - start_d)
		var base: Vector2 = on_route.lerp(smooth, settle)
		var ahead: Vector2 = _smoothed_at(route, minf(d + 3.0, route.reach_distance()))
		var behind: Vector2 = _smoothed_at(route, maxf(d - 3.0, 0.0))
		var heading: Vector2 = (ahead - behind).normalized() if ahead != behind else Vector2.RIGHT
		var normal := Vector2(-heading.y, heading.x)
		var wobble: float = (sin(d * 0.128 + ph) * 5.6 + sin(d * 0.053 + 1.7 + ph) * 3.2)
		wobble *= smoothstep(0.0, 8.0, d - start_d) * smoothstep(0.0, 9.0, tip_d - d)
		wobble *= clampf((_edge_dist(poly, base) - 2.0) / 9.0, 0.0, 1.0)
		path.append(base + normal * wobble)
		d += 4.0
	path.append(visible[-1])
	return path


func _route_at(route: RootvineTravel, d: float) -> Vector2:
	var dd: float = clampf(d, 0.0, route.reach_distance())
	for i in range(1, route.points.size()):
		if route.offsets[i] >= dd:
			var seg: float = route.offsets[i] - route.offsets[i - 1]
			return route.points[i - 1] if seg <= 0.0 else route.points[i - 1].lerp(route.points[i], (dd - route.offsets[i - 1]) / seg)
	return route.points[-1]


## Moving average of the route over +-12 px of route distance (window shrinks at the ends; ends stay put).
func _smoothed_at(route: RootvineTravel, d: float) -> Vector2:
	var w: float = minf(12.0, minf(d, route.reach_distance() - d))
	if w <= 0.5:
		return _route_at(route, d)
	var acc := Vector2.ZERO
	for k in 7:
		acc += _route_at(route, d - w + w * k / 3.0)
	return acc / 7.0


func _edge_dist(poly: PackedVector2Array, p: Vector2) -> float:
	if poly.size() < 3:
		return 99.0
	var best: float = INF
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best if Geometry2D.is_point_in_polygon(p, poly) else 0.0


func _draw_leaves(path: PackedVector2Array) -> void:
	var surface := RootvineTravel.new(path)
	var marker: float = 8.0
	var leaf_index: int = 0
	for i: int in range(1, path.size()):
		var seg: Vector2 = path[i] - path[i - 1]
		if seg == Vector2.ZERO:
			continue
		var heading: Vector2 = seg.normalized()
		while marker < surface.offsets[i] and marker + 2.0 < surface.reach_distance():
			var anchor: Vector2 = path[i - 1] + heading * (marker - surface.offsets[i - 1])
			var side: float = 1.0 if leaf_index % 2 == 0 else -1.0
			var spread: Vector2 = Vector2(-heading.y, heading.x) * side
			var size: float = smoothstep(2.0, 13.0, surface.reach_distance() - marker)
			_draw_leaf(anchor, spread, heading, size, leaf_index)
			leaf_index += 1
			marker += 14.0 if leaf_index % 3 == 0 else 19.0


func _draw_leaf(anchor: Vector2, spread: Vector2, heading: Vector2, size: float, index: int) -> void:
	if size < 0.26:
		return
	var base: Vector2 = anchor.round()
	var tip: Vector2 = (base + spread * (6.4 * size) + heading * (2.3 * size)).round()
	var e1: Vector2 = (base + spread * (3.0 * size) - heading * (2.2 * size)).round()
	var e2: Vector2 = (base + spread * (3.4 * size) + heading * (3.0 * size)).round()
	PixelVine.leaf(self, PackedVector2Array([base, e1, tip, e2]), LEAF_LIGHT if index % 3 == 0 else LEAF_DARK, LEAF_EDGE, LEAF_VEIN)


# ---------------- dormant sprouts ----------------

func _plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	if s7() == null or legacy_view or not c.has("graft"):
		return super._plant_sprite(c, end)
	var d: Dictionary = _cue_plant_sprite(c, end)
	_ps_cache[int(c["id"])] = d
	return d


func plant_state_text(c: Dictionary) -> String:
	if s7() != null and s7().is_dormant(c):
		return "DORMANT  /  OWES %d" % int(c.get("owed", 0))
	return super.plant_state_text(c)


# ---------------- Graft / Move preview ----------------

func _draw_ghost_main(f: Dictionary) -> void:
	if mode == "graft" and s7() != null and selected >= 0 and not legacy_view:
		var c: Dictionary = sim.plant_by_id(f, selected)
		var sig: String = "%d|%d|%d" % [selected, f["plants"].size(), int(sim.t * 2.0)]
		if sig != _spots_sig:
			_spots_sig = sig
			_spots_cache = s7().move_spots(c)
		for g: Vector2 in _spots_cache:
			draw_circle(P(g), 5.0, Color(0.55, 0.95, 0.5, 0.55))
		var why: String = s7().why_not_move(c, mouse)
		var pm: Vector2 = P(mouse)
		if paper_ui:
			# paper move preview: shape (check ellipse or X) + short reason with the cost
			draw_set_transform(pm, 0.0, Vector2(S, S))
			draw_texture(_paper_tex("move_legal" if why == "" else "move_blocked"), Vector2(-16, -8))
			draw_set_transform(Vector2.ZERO)
			var txt2: String = "Move  %d Morsels" % sim.price("graft") if why == "" else why.trim_suffix(".")
			draw_string_outline(font, pm + Vector2(-200, -52), txt2, HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_LABEL - 2, 8, Color("29382B"))
			draw_string(font, pm + Vector2(-200, -52), txt2, HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_LABEL - 2, Color("F2E7CB") if why == "" else Color("e8a08a"))
			_draw_move_ghost(f, c, why)
			return
		var txt: String = "MOVE HERE  /  %d MORSELS" % sim.price("graft") if why == "" else why
		draw_string_outline(font, pm + Vector2(-200, -84), txt, HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_LABEL - 2, 6, Color.BLACK)
		draw_string(font, pm + Vector2(-200, -84), txt, HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_LABEL - 2, Color(0.75, 1.0, 0.6) if why == "" else Color(1, 0.6, 0.5))
		_draw_move_ghost(f, c, why)
		return
	super._draw_ghost(f)


## 77.55 fix: the Move ghost for any species. The v1 base ghost looked the plant up in its own sprout-era texture table,
## so moving a Cactus Tank / Needle / Suncabbage / Dew Cup / Mana Wick threw "Invalid access to key 'tank'" every frame
## (halting the game under the debugger). Draw the plant's own current sprite instead.
func _draw_move_ghost(f: Dictionary, c: Dictionary, why: String) -> void:
	if c.is_empty():
		return
	var ok: bool = why == ""
	var col: Color = Color(0.5, 1.0, 0.5, 0.55) if ok else Color(1.0, 0.4, 0.35, 0.55)
	var pm: Vector2 = P(mouse)
	draw_dashed_line(P(c["pos"]), pm, GOLD, 2.0, 10.0)
	_ground_circle(mouse, float(sim.cfg["creep"]["footprint"]), col)
	var ps: Dictionary = _ps_cache.get(int(c["id"]), {})
	if ps.has("tex") and ps["tex"] != null and ps.has("rect"):
		draw_set_transform(pm, 0.0, (ps["xf"] as Transform2D).get_scale() if ps.has("xf") else Vector2.ONE)
		draw_texture_rect(ps["tex"], ps["rect"], false, Color(1, 1, 1, 0.55))
		draw_set_transform(Vector2.ZERO)


# ---------------- overlays ----------------

func _draw() -> void:
	super._draw()
	var s: RtSim7 = s7()
	if s == null or legacy_view:
		return
	var f: Dictionary = shown_floor()
	if not viewing_garden:
		_draw_cues(f)
	for c: Dictionary in f["plants"]:
		if s.is_dormant(c) and paper_ui:
			draw_set_transform(P(c["pos"]) + Vector2(0, -104), 0.0, Vector2(S, S))
			draw_texture(_paper_tex("dormant"), Vector2(-8, -8))
			draw_set_transform(Vector2.ZERO)
		elif s.is_dormant(c):
			var q: Vector2 = P(c["pos"]) + Vector2(0, -120)
			draw_string_outline(font, q + Vector2(-60, 0), "Zz", HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, 6, Color.BLACK)
			draw_string(font, q + Vector2(-60, 0), "Zz", HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, Color(0.7, 0.8, 1.0))
	if show_bounds:
		draw_bounds_overlay(f)


func draw_bounds_overlay(f: Dictionary) -> void:
	var s: RtSim7 = s7()
	var poly: PackedVector2Array = s.boundary(f)
	if poly.size() < 3:
		return
	draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	var closed := poly.duplicate()
	closed.append(poly[0])
	draw_colored_polygon(poly, Color(0.3, 0.9, 1.0, 0.07))
	draw_polyline(closed, Color(0.3, 0.95, 1.0, 0.95), 1.0)
	# Albi's attraction radius (ground circle -> native ellipse)
	var ar: float = s.attraction_radius()
	var ell := PackedVector2Array()
	for k in 65:
		var a: float = k * TAU / 64.0
		ell.append(Vector2(240, 166) + Vector2(cos(a) * ar / 4.0, sin(a) * ar * 0.766 / 4.0))
	draw_polyline(ell, Color(1.0, 0.85, 0.3, 0.8), 1.0)
	for g: Vector2 in s.spawn_spots(f):
		var n: Vector2 = s.native_of(g)
		var free: bool = true
		for e: Dictionary in f["enemies"]:
			if g.distance_to(e["pos"]) < (24.0 + float(e["radius"])) * float(s.cfg["boundary"]["spawn_clearance"]):
				free = false
		draw_rect(Rect2(n - Vector2(2, 2), Vector2(5, 5)), Color(0.4, 1.0, 0.45, 0.9) if free else Color(1.0, 0.35, 0.3, 0.9), false, 1.0)
	for e: Dictionary in f["enemies"]:
		var n2: Vector2 = s.native_of(e["pos"])
		var fp: Vector2 = s.footprint(float(e["radius"]))
		var ring := PackedVector2Array()
		for k in 17:
			var a2: float = k * TAU / 16.0
			ring.append(n2 + Vector2(cos(a2) * fp.x, sin(a2) * fp.y))
		var aware: bool = bool(e.get("aware", true))
		draw_polyline(ring, Color(1.0, 0.45, 0.35) if aware else Color(0.95, 0.95, 0.5), 1.0)
		if not aware and e.has("wto"):
			draw_line(n2, s.native_of(e["wto"]), Color(0.95, 0.95, 0.5, 0.45), 1.0)
	draw_set_transform(Vector2.ZERO)
	var lines: Array = ["F3 BOUNDARY  /  lure %d px  /  spawn x%.2f  /  deferred %d  /  clips %d" % [roundi(ar / 4.0), s.spawn_mult(), int(s.stats["deferred_spawns"]), int(s.stats["boundary_clips"])]]
	draw_string_outline(font, Vector2(1040, 925), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, WORLD_LABEL - 6, 6, Color.BLACK)
	draw_string(font, Vector2(1040, 925), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, WORLD_LABEL - 6, Color(0.6, 0.95, 1.0))


# ---------------- keys ----------------

func _unhandled_input(event: InputEvent) -> void:
	var old: int = _enter_shown()
	_unhandled_main(event)
	_leave_shown(old)


func _unhandled_main(event: InputEvent) -> void:
	# 77.54: the paper HUD routes its keys (Esc, E, U, H, 1, G, K, shelf navigation) before anything in the world
	if event is InputEventKey and event.pressed and not event.echo and hud is PaperHud and (hud as PaperHud).paper_key(event):
		return
	if event is InputEventKey and event.pressed and not event.echo and sim != null and sim.phase == "play" and not viewing_garden:
		var s: RtSim7 = s7()
		if event.shift_pressed and event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
			goto_floor(["b1f", "b2f", "b3f", "b4f"][event.keycode - KEY_1])
			return
		match event.keycode:
			KEY_F3:
				show_bounds = not show_bounds
				hud.flash_note("BOUNDARY OVERLAY %s" % ("ON" if show_bounds else "OFF"))
				return
			KEY_V:
				var mx: int = int(s.upg["long_vine"]["max"])
				s.ranks["long_vine"] = (s.rank("long_vine") + 1) % (mx + 1)
				s._apply_upgrades(false)
				s._flag_bodies(s.fl())
				hud.flash_note("TEST  /  SNATCH RANGE %d  /  %s" % [s.rank("long_vine"), s.effect_text("long_vine").to_upper()])
				return
			KEY_X:
				var n: int = s.release_fetches("test key")
				if not s.meal.is_empty():
					s.release_meal("test key")
					n += 1
				if not s.meal.is_empty() and n > 0 and s.meal.has("id"):
					n -= 1  # the mouth meal was past the swallow and stays
				hud.flash_note("TEST  /  %d CLAIM%s RELEASED" % [n, "" if n == 1 else "S"] if n > 0 else "TEST  /  NOTHING CLAIMED")
				return
	super._unhandled_input(event)


## Debug floor selector (Shift+1/2/3): review any floor; B3F has no progression rule yet.
func goto_floor(id: String) -> void:
	var why: String = s7().debug_goto_floor(id)
	if why != "":
		hud.flash_note(why.to_upper())
		return
	viewing_garden = false
	selected = -1
	mode = ""
	fx.clear()
	if vermin != null:
		vermin = Vermin8D.new(anim)
	hud.flash_note("REVIEW  /  %s  /  DEBUG FLOOR SELECTOR" % String(sim.fl()["label"]).to_upper())
	_refresh_ui()


## Self-test (-- --rt-selftest): B1F vermin now wander in from the ends, so the smoke test also drops one hunting
## rat beside Albi at 2 s to keep its "at least one kill in 15 s" bar meaningful.
func _selftest(delta: float) -> void:
	if "--rt-selftest" in OS.get_cmdline_user_args() and sim != null and sim.t >= 2.0 and not has_meta("eco_rat"):
		set_meta("eco_rat", true)
		var r: Dictionary = sim.spawn_at("rat", sim.fl()["heart"] + Vector2(-140, 10))
		r["aware"] = true
	super._selftest(delta)


# ======================= 77.50 animation cues on live gameplay events =======================
## Review packs (Drive, Dec 5 2026): Rootvine_Release_Regrab, Digestion_Idle, Sprout_Graft_Move, Sprout_Dormancy,
## Sprout_Compost, Rat_Attraction_Cue, Rat_Roach_Entry. Their staged timings are reused; every cue starts from a
## real simulation event or state and never changes it:
##   release  -> "meal_release" (mouth meal or fetch): the last drawn leafy path recoils into its soil hole
##   digest   -> meal finished (chew + gulp + settle done) while RtSim digest_left still runs
##   graft    -> c["graft"] (from / to / p): fold at the origin, ripple along the A* route, unfold at the destination
##   dormancy -> RtSim7.is_dormant(c), diffed per plant (a loaded dormant sprout starts asleep, no droop)
##   compost  -> "composted" (the sim already removed the plant and paid): crumble + nutrient pulse to Albi
##   detect   -> e["cue"] (RtSim7: pause / sniff / pivot hold) ; entrance -> e["entry"] (peek / first step)

const RECOIL_LEN := 0.64
const DIG_ROOTS := [
	[Vector2(-2, 1), Vector2(-7, 4), Vector2(-12, 5), Vector2(-17, 8)],
	[Vector2(2, 2), Vector2(7, 4), Vector2(11, 8), Vector2(16, 9)],
	[Vector2(0, 3), Vector2(-2, 7), Vector2(1, 11), Vector2(-1, 14)],
]
const FOLD_LEN := 0.55
const UNFOLD_LEN := 0.86
const DROOP_LEN := 0.73
const WAKE_CUE_LEN := 0.85
const ASLEEP_TINT := Color(0.66, 0.74, 0.69)
const CRUMBLE_LEN := 1.02
const RETURN_LEN := 1.23

var _vine_cache: Dictionary = {}  # vine (body) id -> {path, hole} as last drawn (native)
var recoils: Array = []  # {id, path, hole, tip, t0}
var digest_from: float = 0.0  # digest_left when the post-swallow idle began (0 = not digesting)
var dorm_view: Dictionary = {}  # plant id -> {state: droop|sleep|wake, t0}
var _seen_awake: Dictionary = {}
var _ps_cache: Dictionary = {}  # plant id -> last plant sprite (for the compost crumble)
var compost_fx: Array = []  # {id, pos, food, t0, sprite}
var _routes: Dictionary = {}
var _bounds_cache: Dictionary = {}
var cue_log: Array = []  # tests / captures: {t, what, id, ...}
var heal_fx: Array = []  # 77.52 Nature Heal on a plant: {pos, t0}


func _after_load() -> void:
	super._after_load()
	p8 = Plant8DView.new()  # clips restart from the loaded sim state (idle in the saved facing)
	_compost8_clear()
	react = {}
	recoils.clear()
	_vine_cache.clear()
	dorm_view.clear()
	_seen_awake.clear()
	compost_fx.clear()
	digest_from = 0.0


func _nat_to_screen(n: Vector2) -> Vector2:
	return P(sim.fl()["heart"]) - Vector2(240, 166) * S + n * S


func _on_cue_event(ev: Dictionary) -> void:
	match String(ev["fx"]):
		"meal_release":
			var id: int = int(ev["id"])
			if _vine_cache.has(id) and sim.t - float(_vine_cache[id]["t"]) < 0.25:
				var vc: Dictionary = _vine_cache[id]
				recoils.append({"id": id, "path": vc["path"], "hole": vc["hole"], "tip": (vc["path"] as PackedVector2Array)[-1], "t0": sim.t})
				cue_log.append({"t": sim.t, "what": "recoil", "id": id, "len": RootvineTravel.new(vc["path"]).reach_distance()})
			_vine_cache.erase(id)
		"composted":
			var cid: int = int(ev["id"])
			if _compost8_start(cid, ev):
				return
			_react_start({"kind": "compost", "id": cid, "t0": sim.t, "receipt_at": sim.t + CRUMBLE_LEN + 0.55 * RETURN_LEN, "side": _side_of(ev["pos"])})
			compost_fx.append({"id": cid, "pos": ev["pos"], "food": int(ev["food"]), "t0": sim.t, "sprite": _ps_cache.get(cid, {})})
			cue_log.append({"t": sim.t, "what": "compost", "id": cid, "food": int(ev["food"])})
		"notice":
			if bool(ev.get("cue", false)):
				cue_log.append({"t": sim.t, "what": "detect", "id": int(ev["id"])})
		"entry":
			cue_log.append({"t": sim.t, "what": "entry", "id": int(ev["id"]), "kind": ev["kind"]})
		"graft_start":
			cue_log.append({"t": sim.t, "what": "graft", "id": int(ev["id"])})
			_react_start({"kind": "graft", "id": int(ev["id"]), "t0": sim.t})
		"plant_healed":
			heal_fx.append({"pos": ev["pos"], "t0": sim.t})
			_float(Vector2(ev["pos"]) + Vector2(0, -110), "+%d HP" % roundi(float(ev["hp"])), FRESH)
			cue_log.append({"t": sim.t, "what": "plant_heal", "id": int(ev["id"]), "hp": float(ev["hp"])})


# ---------------- digestion idle ----------------

func _swallow_done() -> bool:
	var s: RtSim7 = s7()
	return s.meal.is_empty() and settle_t < 0 and String(rv_state().get("mode", "")) == ""


func _track_digest() -> void:
	var s: RtSim7 = s7()
	if _swallow_done() and s.digest_left > 0.0:
		if digest_from <= 0.0:
			digest_from = s.digest_left
			cue_log.append({"t": sim.t, "what": "digest_start", "left": s.digest_left, "rank": s.rank("digestion_speed")})
	elif digest_from > 0.0:
		cue_log.append({"t": sim.t, "what": "digest_end", "left": s.digest_left})
		digest_from = 0.0


func digest_pose() -> bool:
	if s7() == null or legacy_view or viewing_garden or sim.phase != "play":
		return false
	return digest_from > 0.0 and s7().digest_left > 0.0 and _swallow_done() and not (bridge as FeedV5Bridge).biting()


## Breath / root pulse amount now: {pulse, fade, beats}.
func digest_amount() -> Dictionary:
	var left: float = s7().digest_left
	var progress: float = clampf(1.0 - left / digest_from, 0.0, 1.0)
	var beats: float = progress * 2.0
	return {"pulse": pow(sin(PI * fposmod(beats, 1.0)), 2.0), "fade": smoothstep(0.0, 0.19, left), "beats": beats}


func albi_neutral() -> bool:
	return false if digest_pose() else super.albi_neutral()


## 77.59 Albi is never a still frame. An idle owns his body whenever no other clip does: no feed close-up /
## chew / gulp / settle, no bite (feed runtime or defensive), alive. That covers the vine reaching and dragging,
## waiting between bites, the moment after a hit and digestion (root glow over the idle), which used to hold the
## bare feed_body frame. Paused / notebook open: idles keep stepping on real time (presentation only).
func idle_free() -> bool:
	if sim == null or sim.phase != "play" or viewing_garden or legacy_view:
		return false
	if float(sim.albi["hp"]) <= 0.0:
		return false
	if rv_state()["mode"] != "" or defensive_frame() >= 0:
		return false
	if (bridge as FeedV5Bridge).biting() or vw.get("body", ["feed_body", 0]) != ["feed_body", 0]:
		return false
	return true


func idle_busy() -> bool:
	var s: RtSim5 = s5()
	return s != null and (not s.meal.is_empty() or int(s.albi["target"]) >= 0 or sim.t - last_hit_albi < 0.6)


## 77.59 fight pose. When an enemy is in reach during a meal the sim holds the meal ("a bite holds the meal"),
## and Albi's bites are not drawn over a feed clip, so he used to stand on one close-up / chew / gulp frame for the
## whole fight. Presentation only (sim, timing and payout unchanged): every albi_bite during the hold plays the
## 24-frame defensive bite on his body (its first and last frames are the held pose), and between bites he keeps
## chewing (chew / gulp holds) or fidgets on the defensive clip's opening frames (close-up holds). The vine, prey
## and roots stay on their held frame; the mouth track is hidden like the sim's own defensive bite.
const FIGHT_FIDGET: Array = [0, 1, 2, 3, 4, 5, 4, 3, 2, 1]
var fight_bite: int = -1
var fight_ticks: int = 0


func fight_hold() -> bool:
	if sim == null or sim.phase != "play" or viewing_garden or legacy_view:
		return false
	var m: Dictionary = s5().meal
	if m.is_empty() or not bool(m.get("held", false)) or int(m.get("bite_hold", 0)) > 0:
		return false
	return rv_state()["mode"] != ""


## [atlas path, frame] of Albi's body during a fight hold, or [].
func fight_body() -> Array:
	if not fight_hold():
		return []
	if fight_bite >= 0:
		return [RV + "shared/defensive_bite.png", clampi(fight_bite, 0, 23)]
	var ph: String = String(s5().meal["phase"])
	if ph in ["chew", "gulp"]:
		return [RV + "shared/normal_chew.png", fight_ticks % 64]
	return [RV + "shared/defensive_bite.png", int(FIGHT_FIDGET[(fight_ticks / 6) % FIGHT_FIDGET.size()])]


func _step_fight(fresh: Array) -> void:
	if fight_hold():
		fight_ticks += 1
		if fight_bite >= 0:
			fight_bite += 1
			if fight_bite >= 24:
				fight_bite = -1
		for e: Dictionary in fresh:
			if e["fx"] == "albi_bite":
				fight_bite = 0
	else:
		fight_bite = -1
		fight_ticks = 0


func _process(delta: float) -> void:
	super._process(delta)
	_compost8_step()
	_react_step()
	if idles != null and sim != null and (paused or sim.phase != "play"):
		idles.busy = idle_busy()
		idles.step(idle_free(), minf(delta, 0.1), sim.t)


func _heart_sprite(f: Dictionary) -> Dictionary:
	var fb: Array = fight_body() if not f["garden"] else []
	if not fb.is_empty():
		return {"tex": _atlas(fb[0], fb[1]), "rect": Rect2(P(f["heart"]) + (CELL_ORIGIN - Vector2(240, 166)) * S, BODY_CELL * S),
				"mod": Color(1, 1, 1), "xf": Transform2D.IDENTITY}
	var hs: Dictionary = super._heart_sprite(f)
	if f["garden"] or not digest_pose():
		return hs
	var a: Dictionary = digest_amount()
	var r: Rect2 = hs["rect"]
	var center: Vector2 = P(f["heart"])
	# whole native pixels: up to ~4 px taller and ~2 px narrower, stretched from the root crown
	var grow_n := Vector2(-roundf(0.029 * r.size.x / S * a["pulse"] * a["fade"]), roundf(0.065 * r.size.y / S * a["pulse"] * a["fade"]))
	var size: Vector2 = r.size + grow_n * S
	var sc: Vector2 = size / r.size
	var pos: Vector2 = center + (r.position - center) * sc
	hs["rect"] = Rect2((pos / S).round() * S, size)
	return hs


func _draw_heart(f: Dictionary) -> void:
	var fb: Array = fight_body() if not f["garden"] else []
	if not fb.is_empty():
		var st: Dictionary = rv_state()
		draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
		_cell(rv_tex(fb[0]), int(fb[1]), CELL_ORIGIN, BODY_CELL)
		if st.has("sock") and (st["mode"] == "local" or String(st["mode"]).begins_with("pld")):
			var vine: int = int(st.get("vine", st.get("frame", 0)))
			var pre: String = RV + "%s/%s/" % [st["sp"], st["sock"]]
			var pm: Color = look_fx(meal_look())[0]
			for layer: String in ["rear", "prey", "front"]:
				_cell(rv_tex(pre + layer + ".png"), vine, ROUTE_ORIGIN, ROUTE_CELL, pm if layer == "prey" else Color.WHITE)
		draw_set_transform(Vector2.ZERO)
		return
	if not f["garden"] and _react_draw(f):
		return
	if not f["garden"] and digest_pose():
		var a: Dictionary = digest_amount()
		draw_set_transform(P(f["heart"]).round(), 0.0, Vector2(S, S))
		for i in DIG_ROOTS.size():
			var wire := PackedVector2Array(DIG_ROOTS[i])
			draw_polyline(wire, Color(0.14, 0.19, 0.12, a["fade"] * 0.8), 1.0)
			var rp: float = fposmod(float(a["beats"]) - i * 0.09, 1.0)
			var light: float = sin(rp * PI) * float(a["fade"])
			var tr := RootvineTravel.new(wire)
			var glow: Vector2 = tr.visible_root(rp * tr.reach_distance())[-1].round()
			draw_rect(Rect2(glow - Vector2.ONE, Vector2(3, 3)), Color(0.53, 0.72, 0.2, light * 0.45))
			draw_rect(Rect2(glow, Vector2.ONE), Color(0.85, 0.95, 0.4, light))
		draw_set_transform(Vector2.ZERO)
	super._draw_heart(f)


# ---------------- plants: graft / dormancy ----------------

func _track_dormancy() -> void:
	var s: RtSim7 = s7()
	var live: Dictionary = {}
	for f: Dictionary in s.floors:
		for c: Dictionary in f["plants"]:
			var id: int = int(c["id"])
			live[id] = true
			var rec: Dictionary = dorm_view.get(id, {})
			if s.is_dormant(c):
				if rec.is_empty():
					# seen awake this session: droop now; otherwise (fresh load) it is already asleep
					dorm_view[id] = {"state": "droop" if _seen_awake.has(id) else "sleep", "t0": sim.t}
					cue_log.append({"t": sim.t, "what": dorm_view[id]["state"], "id": id})
				elif rec["state"] == "wake":
					dorm_view[id] = {"state": "droop", "t0": sim.t}
					cue_log.append({"t": sim.t, "what": "droop", "id": id})
				elif rec["state"] == "droop" and sim.t - float(rec["t0"]) >= DROOP_LEN:
					dorm_view[id] = {"state": "sleep", "t0": sim.t}
			else:
				_seen_awake[id] = true
				if not rec.is_empty() and rec["state"] in ["droop", "sleep"]:
					dorm_view[id] = {"state": "wake", "t0": sim.t}
					cue_log.append({"t": sim.t, "what": "wake", "id": id})
				elif not rec.is_empty() and rec["state"] == "wake" and sim.t - float(rec["t0"]) >= WAKE_CUE_LEN:
					dorm_view.erase(id)
					cue_log.append({"t": sim.t, "what": "active", "id": id})
	for id: int in dorm_view.keys():
		if not live.has(id):
			dorm_view.erase(id)


func _scaled(d: Dictionary, sc: Vector2) -> Dictionary:
	var xf: Transform2D = d["xf"]
	var base: Vector2 = xf.get_scale()
	d["xf"] = Transform2D(0.0, base * sc, 0.0, xf.origin)
	return d


func _cue_plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	if not c["graft"].is_empty() and String(end.get("end", "only")) in ["source", "dest"] and Plant8DView.handles(String(c["species"])) and float(c["grow"]) >= 1.0:
		return _graft8d_sprite(c, end)
	var s: RtSim7 = s7()
	var id: int = int(c["id"])
	if not c["graft"].is_empty() and String(end.get("end", "only")) in ["source", "dest"]:
		var only: Dictionary = end.duplicate()
		only["end"] = "only"
		var d: Dictionary = _base_plant_sprite(c, only)
		var dur: float = float(s.cfg["graft"]["duration"])
		var el: float = float(c["graft"]["p"]) * dur
		var mod: Color = d["mod"]
		if String(end["end"]) == "source":
			if el < FOLD_LEN:
				var tuck: float = smoothstep(0.0, FOLD_LEN, el)
				mod.a *= 1.0 - pow(tuck, 3.0)
				d = _scaled(d, Vector2(1.0 - tuck * 0.15, 1.0 - tuck * 0.85))
			else:
				mod.a = 0.0
		else:
			if el < dur - UNFOLD_LEN:
				mod.a = 0.0
			else:
				var wake: float = smoothstep(dur - UNFOLD_LEN, dur, el)
				mod.a *= smoothstep(0.0, 0.25, wake)
				d = _scaled(d, Vector2(0.83 + wake * 0.17, 0.30 + wake * 0.70 + sin(wake * TAU) * 0.08))
		d["mod"] = mod
		return d
	var d2: Dictionary = _base_plant_sprite(c, end)
	var rec: Dictionary = dorm_view.get(id, {})
	if rec.is_empty() or float(c["grow"]) < 1.0:
		return d2
	var age: float = sim.t - float(rec["t0"])
	var sprout: bool = String(c["species"]) == "sprout"
	var base_mod: Color = d2["mod"]
	match String(rec["state"]):
		"droop":
			var droop: float = smoothstep(0.0, DROOP_LEN, age)
			if droop < 0.78 or not sprout:
				d2["mod"] = base_mod * Color.WHITE.lerp(ASLEEP_TINT, droop)
				d2 = _scaled(d2, Vector2(1.0 + droop * 0.07, 1.0 - droop * 0.32))
			else:
				d2["tex"] = _atlas(SPROUT + "stage4_sleep/atlas.png", posmod(int(age * 5.0), 16))
				d2["mod"] = base_mod * ASLEEP_TINT
				d2 = _scaled(d2, Vector2(1.07, lerpf(0.79, 1.0, smoothstep(0.78, 1.0, droop))))
		"sleep":
			if sprout:
				d2["tex"] = _atlas(SPROUT + "stage4_sleep/atlas.png", posmod(int((sim.t + id * 0.37) * 5.0), 16))
			else:
				d2 = _scaled(d2, Vector2(1.07, 0.68))
			d2["mod"] = base_mod * ASLEEP_TINT
		"wake":
			var w: float = clampf(age / WAKE_CUE_LEN, 0.0, 1.0)
			if sprout:
				d2["tex"] = _atlas(SPROUT + "wake/atlas.png", mini(16, floori(w * 17.0)))
			d2["mod"] = base_mod * ASLEEP_TINT.lerp(Color.WHITE, smoothstep(0.0, 0.65, w))
	return d2


## Native polyline between two native points along the walkable A* grid (straight line if no route).
func floor_route(key: String, a: Vector2, b: Vector2) -> PackedVector2Array:
	if _routes.has(key):
		return _routes[key]
	var s: RtSim7 = s7()
	var out := PackedVector2Array([a])
	var nav: AStarGrid2D = s.nav_for(s.fl())
	var gs: float = float(s.rv()["grid"])
	var ca := Vector2i((a / gs).round())
	var cb := Vector2i((b / gs).round())
	if nav.is_in_boundsv(ca) and nav.is_in_boundsv(cb) and not nav.is_point_solid(ca) and not nav.is_point_solid(cb):
		var pts: PackedVector2Array = nav.get_point_path(ca, cb)
		for i in range(1, pts.size() - 1):
			out.append(pts[i])
	out.append(b)
	# soften the grid staircase: one pass of corner cutting
	if out.size() > 3:
		var sm := PackedVector2Array([out[0]])
		for i in range(1, out.size() - 1):
			sm.append(out[i - 1].lerp(out[i], 0.75))
			sm.append(out[i].lerp(out[i + 1], 0.25))
		sm.append(out[-1])
		out = sm
	_routes[key] = out
	return out


# ---------------- vermin: entrance and attraction cue ----------------

func _cell_bounds(tex: Texture2D, region: Rect2) -> Rect2:
	var k: String = "%s|%s" % [tex.resource_path if tex.resource_path != "" else str(tex.get_rid()), region]
	if not _bounds_cache.has(k):
		var img: Image = tex.get_image()
		var r: Rect2i = img.get_region(Rect2i(region)).get_used_rect()
		_bounds_cache[k] = Rect2(r)
	return _bounds_cache[k]


## 77.65: every living-prey sprite (walk, stand, attack, hurt, entrance, attraction cue) gets its variant's stretch
## around the floor pivot, in the direction it faces on screen; the tint is applied in _enemy_mod.
func _enemy_sprite(e: Dictionary) -> Dictionary:
	var sp: Dictionary = _enemy_sprite_v7(e)
	if legacy_view or ((not e.has("look") or int(e["look"]) == 0) and not VerminLooks.is_standin(String(e["kind"]))):
		return sp  # 77.69: B3F/B4F stand-ins always get their stretch
	var facing: Vector2 = Vector2.ZERO
	if vermin != null and vermin.st.has(int(e["id"])):
		var vs: Dictionary = vermin.st[int(e["id"])]
		facing = (vs["v"] as Vector2) if (vs["v"] as Vector2).length() > 0.05 else VerminLooks.row_vec(int(vs["dir"]))
	var sc: Vector2 = look_fx(e, facing)[1]
	if sc != Vector2.ONE:
		sp["xf"] = (sp["xf"] as Transform2D) * Transform2D(0.0, sc, 0.0, Vector2.ZERO)
	return sp


func _enemy_sprite_v7(e: Dictionary) -> Dictionary:
	var V: Vermin8D = vermin
	var id: int = int(e["id"])
	if V == null or legacy_view or not V.handles(String(e["kind"])) or not V.st.has(id) or not (e.has("entry") or e.has("cue")):
		return super._enemy_sprite(e)
	var st: Dictionary = V.st[id]
	var v: Dictionary = V.data[String(e["kind"])]
	var cell := Vector2(v["cell"][0], v["cell"][1])
	var pivot := Vector2(v["pivot"][0], v["pivot"][1])
	if e.has("entry"):
		var en: Dictionary = e["entry"]
		var inward: float = float(en["dir"])
		if float(en["t"]) < float(en["peek"]):
			st["dir"] = 6 if inward > 0.0 else 2  # E / W
			st["v"] = Vector2(inward, 0.0)
			var ftex: Texture2D = FeedV2View.tex(v["facing"])
			var region := Rect2(Vector2(int(st["dir"]), 0) * cell, cell)
			var b: Rect2 = _cell_bounds(ftex, region)
			var frac: float = smoothstep(0.0, float(en["peek"]), float(en["t"]))
			var w: float = maxf(1.0, ceilf(b.size.x * frac))
			var x0: float = b.end.x - w if inward > 0.0 else b.position.x
			var src := Rect2(region.position + Vector2(x0, 0), Vector2(w, cell.y))
			return {"tex": ftex, "src": src, "rect": Rect2((Vector2(x0, 0) - pivot) * S, Vector2(w, cell.y) * S), "xf": Transform2D(0.0, P(e["pos"]))}
		var sp: Dictionary = super._enemy_sprite(e)
		if String(en["kind"]) == "roach":
			sp["xf"] = Transform2D(0.0, P(e["pos"]) + Vector2(0, S))  # the roach scuttles in 1 px lower
		return sp
	# attraction cue: pause, two sniffs, pivot toward Albi through the in-between directions
	var c: Dictionary = e["cue"]
	var t: float = float(c["t"])
	if not c.has("from_dir"):
		c["from_dir"] = int(st["dir"])
		c["to_dir"] = Vermin8D.dir_row(P(sim.fl()["heart"]) - P(e["pos"]))
	var dir: int = int(c["from_dir"])
	var bob: float = 0.0
	var t_sniff: float = float(c["pause"])
	var t_pivot: float = t_sniff + float(c["sniff"])
	if t >= t_sniff and t < t_pivot:
		var sn: float = (t - t_sniff) / float(c["sniff"])
		bob = -1.0 if pow(sin(sn * TAU), 2.0) > 0.5 else 0.0
	elif t >= t_pivot:
		var steps: int = posmod(int(c["to_dir"]) - dir + 4, 8) - 4  # shortest way round, -4..3
		var k: float = clampf((t - t_pivot) / float(c["pivot"]), 0.0, 1.0)
		dir = posmod(dir + int(round(steps * k)), 8)
		st["dir"] = dir
		st["v"] = Vector2.ZERO
	var ftex2: Texture2D = FeedV2View.tex(v["facing"])
	return {"tex": ftex2, "src": Rect2(Vector2(dir, 0) * cell, cell), "rect": Rect2(-pivot * S, cell * S), "xf": Transform2D(0.0, P(e["pos"]) + Vector2(0, bob * S))}


# ---------------- one-shot overlays (native space) ----------------

func _draw_cues(f: Dictionary) -> void:
	var s: RtSim7 = s7()
	draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	# release: the vine lets go where it is and recoils along its own visible leafy path into the soil hole
	for r: Dictionary in recoils.duplicate():
		var age: float = sim.t - float(r["t0"])
		if age >= RECOIL_LEN:
			recoils.erase(r)
			continue
		var m: float = clampf((age - 0.05) / (RECOIL_LEN - 0.05), 0.0, 1.0)
		var tr := RootvineTravel.new(r["path"])
		var path: PackedVector2Array = tr.visible_root(tr.reach_distance() * (1.0 - pow(m, 0.76)))
		_draw_soil_hole(r["hole"])
		if path.size() >= 2:
			_draw_leaves(path)
			PixelVine.stem(self, path, VINE_DARK, VINE_MID, VINE_HI)
		if age < 0.22:
			for sd: float in [-1.0, 1.0]:
				var q: Vector2 = (Vector2(r["tip"]) + Vector2(sd * (3.0 + age * 20.0), 2.0 + age * 11.0)).round()
				draw_rect(Rect2(q, Vector2.ONE), Color(0.72, 0.64, 0.48, 0.65 * (1.0 - age / 0.22)))
	# graft / move: dirt at the origin while it folds, a soil mound travelling the underground route, dirt at the end
	for c: Dictionary in f["plants"]:
		if c["graft"].is_empty():
			continue
		if Plant8DView.handles(String(c["species"])) and float(c["grow"]) >= 1.0:
			var a8: Vector2 = s.native_of(c["pos"])
			var b8: Vector2 = s.native_of(c["graft"]["to"])
			_graft8d_ground(floor_route("g%d|%s|%s" % [int(c["id"]), a8.round(), b8.round()], a8, b8), float(c["graft"]["p"]))
			continue
		var dur: float = float(s.cfg["graft"]["duration"])
		var el: float = float(c["graft"]["p"]) * dur
		var a: Vector2 = s.native_of(c["pos"])
		var b: Vector2 = s.native_of(c["graft"]["to"])
		if el < FOLD_LEN:
			_cue_dirt(a, smoothstep(0.0, FOLD_LEN, el), 2.0)
		elif el < dur - UNFOLD_LEN:
			var route: PackedVector2Array = floor_route("g%d|%s|%s" % [int(c["id"]), a.round(), b.round()], a, b)
			var trv := RootvineTravel.new(route)
			var g: float = smoothstep(FOLD_LEN, dur - UNFOLD_LEN, el)
			_cue_soil_rise(trv.visible_root(maxf(1.0, g * trv.reach_distance())), g)
		else:
			_cue_dirt(b, minf(1.0, (el - (dur - UNFOLD_LEN)) * 2.4), 5.0)
	# dormancy wake: root flare under the sprout
	for c2: Dictionary in f["plants"]:
		var rec: Dictionary = dorm_view.get(int(c2["id"]), {})
		if not rec.is_empty() and rec["state"] == "wake":
			var pr: float = clampf((sim.t - float(rec["t0"])) / WAKE_CUE_LEN, 0.0, 1.0)
			var at: Vector2 = s.native_of(c2["pos"])
			var al: float = sin(pr * PI) * 0.92
			for sd2: float in [-1.0, 1.0]:
				var st0: Vector2 = at + Vector2(sd2 * 13.0, 7.0)
				var en0: Vector2 = at + Vector2(sd2 * 3.0, 2.0)
				draw_line(st0, en0, Color(0.28, 0.42, 0.19, al * 0.75), 1.0)
				draw_rect(Rect2(st0.lerp(en0, smoothstep(0.0, 0.85, pr)).round(), Vector2(2, 1)), Color(0.75, 0.91, 0.42, al))
	# compost: crumble into mulch, then a nutrient pulse back to Albi (payout already done by the sim)
	for fx2: Dictionary in compost_fx.duplicate():
		var age2: float = sim.t - float(fx2["t0"])
		if age2 >= CRUMBLE_LEN + RETURN_LEN:
			compost_fx.erase(fx2)
			continue
		var spot: Vector2 = s.native_of(fx2["pos"])
		if age2 < CRUMBLE_LEN:
			var mix: float = smoothstep(0.0, CRUMBLE_LEN, age2)
			_cue_mulch(spot, smoothstep(0.24, 0.82, mix))
			for i in 7:
				var sc2: float = clampf((mix - i * 0.055) * 1.5, 0.0, 1.0)
				if sc2 <= 0.0 or sc2 >= 1.0:
					continue
				var side: float = -1.0 if i % 2 == 0 else 1.0
				var col: Color = Color("8e9d57").lerp(Color("5e5138"), sc2)
				col.a = sin(sc2 * PI) * 0.85
				draw_rect(Rect2((spot + Vector2(side * (2.0 + i * 0.43) * sc2, -12.0 * (1.0 - sc2) - 4.5 * sin(sc2 * PI))).round(), Vector2(2, 1)), col)
		else:
			var tt: float = (age2 - CRUMBLE_LEN) / RETURN_LEN
			_cue_mulch(spot, 1.0 - smoothstep(0.25, 0.95, tt))
			var heart_n := Vector2(240, 170)
			var route2: PackedVector2Array = floor_route("c%d" % int(fx2["id"]), spot, heart_n)
			var tr2 := RootvineTravel.new(route2)
			for i2 in 4:
				var pulse: float = (tt - i2 * 0.09) * 1.4
				if pulse <= 0.0 or pulse >= 1.0:
					continue
				var end: Vector2 = tr2.visible_root(maxf(0.5, pulse * tr2.reach_distance()))[-1].round()
				var al2: float = sin(pulse * PI)
				draw_rect(Rect2(end - Vector2.ONE, Vector2(3, 2)), Color(0.4, 0.57, 0.23, al2 * 0.43))
				draw_rect(Rect2(end, Vector2.ONE), Color(0.78, 0.92, 0.45, al2))
	# Nature Heal on plants: green motes rising around each healed plant
	for hf: Dictionary in heal_fx.duplicate():
		var ah: float = sim.t - float(hf["t0"])
		if ah >= 0.9:
			heal_fx.erase(hf)
			continue
		var hn: Vector2 = s.native_of(hf["pos"])
		for i3 in 6:
			var ang: float = i3 * TAU / 6.0 + ah * 2.0
			var q5: Vector2 = (hn + Vector2(cos(ang) * (6.0 + ah * 4.0), -4.0 - ah * 16.0 - (i3 % 2) * 3.0)).round()
			var al3: float = sin(clampf(ah / 0.9, 0.0, 1.0) * PI)
			draw_rect(Rect2(q5, Vector2.ONE), Color(0.6, 0.95, 0.45, al3))
			if i3 % 3 == 0:
				draw_rect(Rect2(q5 + Vector2(0, -1), Vector2.ONE), Color(0.9, 1.0, 0.7, al3 * 0.8))
	# vermin: sniff ticks during the attraction cue, dust on the entrance's first step
	for e: Dictionary in f["enemies"]:
		var n: Vector2 = s.native_of(e["pos"])
		if e.has("cue"):
			var cc: Dictionary = e["cue"]
			var sn2: float = (float(cc["t"]) - float(cc["pause"])) / float(cc["sniff"])
			for k2 in 2:
				var beat: float = (sn2 - 0.40 * k2) * 2.6
				if beat > 0.0 and beat < 1.0:
					var fx3: float = -1.0 if int(cc.get("from_dir", 0)) in [1, 2, 3] else 1.0
					var q2: Vector2 = (n + Vector2(fx3 * (9.0 + beat * 3.0), -7.0 - beat * 4.0)).round()
					draw_line(q2, q2 + Vector2(2.0 * fx3, -1.0), Color(0.84, 0.81, 0.58, sin(beat * PI) * 0.85), 1.0)
		if e.has("entry"):
			var en2: Dictionary = e["entry"]
			var wt: float = float(en2["t"]) - float(en2["peek"])
			if wt >= 0.0 and wt < 0.18:
				for mote in 3:
					var q3: Vector2 = (n + Vector2(-float(en2["dir"]) * (3.0 + mote * 2.5 + wt * 20.0), 2.0 + mote % 2)).round()
					draw_rect(Rect2(q3, Vector2.ONE), Color(0.63, 0.58, 0.42, (1.0 - wt / 0.18) * 0.54))
	draw_set_transform(Vector2.ZERO)
	# graft / move: the reserved destination stays marked until the sprout unfolds there
	for c3: Dictionary in f["plants"]:
		if not c3["graft"].is_empty():
			var pulse2: float = 0.5 + 0.5 * sin(sim.t * 6.0)
			_ground_arc(c3["graft"]["to"], 40.0, Color(0.6, 0.95, 0.5, 0.35 + 0.3 * pulse2), 3)
	# compost: the crumbling sprite itself (screen space, from the plant's last drawn sprite)
	for fx4: Dictionary in compost_fx:
		var age3: float = sim.t - float(fx4["t0"])
		var sp4: Dictionary = fx4["sprite"]
		if age3 >= CRUMBLE_LEN or sp4.is_empty():
			continue
		var mix2: float = smoothstep(0.0, CRUMBLE_LEN, age3)
		var xf: Transform2D = sp4["xf"]
		var sc3: Vector2 = xf.get_scale() * Vector2(1.0 - mix2 * 0.25, 1.0 - mix2 * 0.86)
		draw_set_transform(xf.origin, 0.0, sc3)
		var tint: Color = Color(sp4["mod"]) * Color.WHITE.lerp(Color("798349"), mix2)
		tint.a = 1.0 - smoothstep(0.6, 1.0, mix2)
		draw_texture_rect(sp4["tex"], sp4["rect"], false, tint)
	draw_set_transform(Vector2.ZERO)
	for fx5: Dictionary in compost_fx:
		var tt2: float = (sim.t - float(fx5["t0"]) - CRUMBLE_LEN) / RETURN_LEN
		if tt2 > 0.55 and tt2 < 1.0:
			var q4: Vector2 = P(f["heart"]) + Vector2(0, -230 - 40 * tt2)
			var txt: String = "+%d" % int(fx5["food"])
			var col2 := Color(0.75, 1.0, 0.55, 1.0 - smoothstep(0.8, 1.0, tt2))
			draw_string_outline(font, q4 + Vector2(-60, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, 6, Color(0, 0, 0, col2.a))
			draw_string(font, q4 + Vector2(-60, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, col2)


func _cue_dirt(anchor: Vector2, age: float, radius: float) -> void:
	for i: int in 5:
		var ang: float = i * TAU / 5.0
		var spread := Vector2(cos(ang), sin(ang) * 0.53) * (2.0 + age * radius)
		draw_rect(Rect2((anchor + spread).round(), Vector2.ONE), Color(0.66, 0.61, 0.4, (1.0 - age) * 0.7))


func _cue_soil_rise(path: PackedVector2Array, g: float) -> void:
	if path.size() < 2:
		return
	var tip: Vector2 = path[-1]
	var heading: Vector2 = (path[-1] - path[-2]).normalized() if path[-1] != path[-2] else Vector2.RIGHT
	var side := Vector2(-heading.y, heading.x)
	# settled trail behind the mound: a dark seam with loose soil specks, so the route reads on the stone floor
	for i in range(1, path.size()):
		draw_line(path[i - 1].round(), path[i].round(), Color(0.1, 0.12, 0.09, 0.55), 1.0)
		if i % 2 == 0:
			draw_rect(Rect2((path[i] + Vector2(0, 1)).round(), Vector2.ONE), Color(0.55, 0.47, 0.32, 0.6))
	var dirt := PackedVector2Array([
		(tip - heading * 12.0).round(), (tip - heading * 4.0 - side * 5.0).round(),
		(tip + heading * 3.0 - side * 4.0).round(), (tip + heading * 6.0).round(),
		(tip + heading * 1.0 + side * 4.0).round(), (tip - heading * 6.0 + side * 4.0).round(),
	])
	draw_colored_polygon(dirt, Color("4a3d2b"))
	draw_polyline(dirt + PackedVector2Array([dirt[0]]), Color("2a2219"), 1.0)
	draw_line((tip - heading * 7.0 - side * 1.0).round(), (tip + heading * 3.0 - side * 1.0).round(), Color("8a7150"), 1.0)
	# the travelling shoot tip peeks out of the mound
	var bob: float = 1.0 if fposmod(g * 9.0, 1.0) < 0.5 else 0.0
	draw_rect(Rect2((tip + heading * 2.0 - Vector2(0, 2.0 + bob)).round(), Vector2(2, 2)), Color("9aa654"))
	draw_rect(Rect2((tip + heading * 3.0 - Vector2(0, 3.0 + bob)).round(), Vector2(1, 1)), Color("c8d17a"))


func _cue_mulch(spot: Vector2, amount: float) -> void:
	for i in 10:
		var off := Vector2((i * 5) % 13 - 6, (i * 7) % 5 - 2)
		var col: Color = Color("625039") if i % 3 else Color("8a7150")
		col.a = amount * (0.7 + i % 3 * 0.12)
		draw_rect(Rect2(spot + off, Vector2(2 if i % 2 else 1, 1)), col)


## 77.50 graft ends: only the visible end draws (sprite + its shadow, caption and HP bar); the old
## "withering" / "growing" double-stem labels are gone, since the sprout now folds away and unfolds at the target.
func _draw_plant_end(c: Dictionary, end: Dictionary) -> void:
	# 77.54 paper UI: a floor-anchored selection ellipse replaces the gold ground arc
	if paper_ui and not legacy_view and selected == int(c["id"]):
		if String(end.get("end", "only")) != "source" or c["graft"].is_empty():
			draw_set_transform(P(end["pos"]) + Vector2(0, 4), 0.0, Vector2(S, S))
			draw_texture(_paper_tex("selection_ring"), Vector2(-16, -8))
			draw_set_transform(Vector2.ZERO)
		var keep: int = selected
		selected = -1
		_draw_plant_end_inner(c, end)
		selected = keep
		return
	_draw_plant_end_inner(c, end)


var _ptex: Dictionary = {}


func _paper_tex(n: String) -> Texture2D:
	if not _ptex.has(n):
		_ptex[n] = load("res://albie_paper_ui/art/%s.png" % n)
	return _ptex[n]


func _draw_plant_end_inner(c: Dictionary, end: Dictionary) -> void:
	if legacy_view or s7() == null or c["graft"].is_empty() or not String(end.get("end", "")) in ["source", "dest"]:
		super._draw_plant_end(c, end)
		return
	var ps: Dictionary = _plant_sprite(c, end)
	var a: float = (ps["mod"] as Color).a
	if a <= 0.0:
		return
	var p: Vector2 = P(end["pos"])
	var sy: float = (ps["xf"] as Transform2D).get_scale().y / maxf(0.001, Transform2D(ps["xf"]).get_scale().x)
	draw_set_transform(p, 0.0, Vector2(1.0, 0.35 * clampf(sy, 0.2, 1.2)))
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.35 * a))
	draw_set_transform_matrix(ps["xf"])
	draw_texture_rect(ps["tex"], ps["rect"], false, ps["mod"])
	draw_set_transform(Vector2.ZERO)
	if a > 0.6:
		if selected == int(c["id"]):
			_ground_arc(end["pos"], 48, GOLD, 3)
		if float(c["hp"]) < float(c["max_hp"]):
			var fr: float = float(c["hp"]) / float(c["max_hp"])
			draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48, 5)), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48 * fr, 5)), FRESH if fr > 0.5 else Color(1, 0.4, 0.3))


## Supply line endpoint follows the sprout: origin until the ripple arrives, then the destination.
func _node_native(f: Dictionary, id: int) -> Vector2:
	if id != 0 and s7() != null and not legacy_view:
		var c: Dictionary = sim.plant_by_id(f, id)
		if not c.is_empty() and not c["graft"].is_empty():
			var dur: float = float(s7().cfg["graft"]["duration"])
			var el: float = float(c["graft"]["p"]) * dur
			return native(c["graft"]["to"] if el >= dur - UNFOLD_LEN else c["pos"])
	return super._node_native(f, id)


# ---------------- 77.60 Needle Cactus + Wide Maw (8-direction packs) ----------------
var p8: Plant8DView = Plant8DView.new()


## Feed fresh sim events to the 8D plant view once each (ticks and commands outside the tick); shown floor only.
func _p8_events() -> void:
	if sim == null or s7() == null:
		return
	var f: Dictionary = shown_floor()
	var fresh: Array = []
	for ev: Dictionary in sim.events:
		if ev.has("_p8"):
			continue
		ev["_p8"] = true
		if String(ev.get("floor", f["id"])) != String(f["id"]):
			continue
		fresh.append(ev)
		if String(ev["fx"]) == "plant_bite" and ev.has("contact"):
			var c: Dictionary = sim.plant_by_id(f, int(ev["id"]))
			if not c.is_empty():
				# the bite cue sits on the pack's contact point for the locked facing (native -> ground)
				var n: Vector2 = p8.point("wide_maw", "contact", int(ev["facing"]))
				var gp: Vector2 = Vector2(c["pos"]) + Vector2(n.x * S, n.y * S / cam_s()) + Vector2(0, 20.0 / cam_s())
				fx.append({"kind": "bite", "pos": gp, "t": 0.0, "life": 0.3})
				p8.log.append({"t": sim.t, "id": int(ev["id"]), "what": "contact", "facing": int(ev["facing"]), "pos": gp})
		if String(ev["fx"]) == "spit" and ev.has("muzzle"):
			p8.log.append({"t": sim.t, "id": int(ev["id"]), "what": "release", "facing": int(ev["facing"]), "pos": ev["pos"]})
	if fresh.is_empty():
		return
	react_on_events(fresh)
	var by_id: Dictionary = {}
	for c2: Dictionary in f["plants"]:
		by_id[int(c2["id"])] = c2
	p8.on_events(fresh, by_id, sim.t)


func _base_plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	if not legacy_view and p8 != null and Plant8DView.handles(String(c["species"])) and float(c["grow"]) >= 1.0:
		var sp: Dictionary = p8.sprite(c, sim.t)
		var t2: Texture2D = sp["tex"]
		return {"tex": t2, "rect": Rect2((sp["offset"] as Vector2) * S, t2.get_size() * S), "mod": Color(1, 1, 1),
				"xf": Transform2D(0.0, P(end["pos"])), "p8": sp}
	return super._plant_sprite(c, end)


func _standin_marks(c: Dictionary, p: Vector2) -> void:
	if Plant8DView.handles(String(c["species"])) and not legacy_view:
		return  # real art now
	super._standin_marks(c, p)


func _plant_caption(c: Dictionary) -> String:
	if Plant8DView.handles(String(c["species"])) and float(c["grow"]) >= 1.0 and not legacy_view:
		return String(sim.cfg["plants"][c["species"]]["label"]) if selected == int(c["id"]) or mode != "" else ""
	return super._plant_caption(c)


## Defeat: the 8D plants play defeat_<facing> once and hold the final pose until the existing cleanup (8 s, the
## last second fading) drops the record; every other species keeps its own death drawing.
func _draw_sprout_deaths() -> void:
	if legacy_view or p8 == null:
		super._draw_sprout_deaths()
		return
	var sid: String = shown_floor()["id"]
	var mine: Array = []
	var rest: Array = []
	for d: Dictionary in plant_deaths:
		(mine if Plant8DView.handles(String(d["species"])) else rest).append(d)
	for d: Dictionary in mine:
		if String(d["floor"]) != sid:
			continue
		var ds: Dictionary = p8.defeat_sprite(d, sim.t)
		var t2: Texture2D = ds["tex"]
		var age: float = sim.t - float(d["t0"])
		draw_set_transform(P(d["pos"]), 0.0, Vector2.ONE)
		draw_texture_rect(t2, Rect2((ds["offset"] as Vector2) * S, t2.get_size() * S), false, Color(1, 1, 1, clampf(8.0 - age, 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO)
	if mine.is_empty():
		super._draw_sprout_deaths()
		return
	var keep: Array = plant_deaths
	plant_deaths = rest
	super._draw_sprout_deaths()
	plant_deaths = keep


# ---------------- 77.60 commands on the garden you're looking at ----------------
## Viewing a garden (the Heartbud floor Albi left behind) used to block Plant, Move and Compost: the input and the
## HUD refused while a garden was on screen, and the sim's commands only act on Albi's floor. Now, while a garden is
## shown, input handling, the HUD refresh and the Move preview run with the sim's command floor pointed at that
## garden (restored right after; the sim's own ticking always runs on Albi's floor). Same rules, costs and checks
## as on Albi's floor: the garden's Heartbud is its heart, so creep, capacity and connection are the garden's own.

func garden_idx() -> int:
	if sim == null or not viewing_garden:
		return -1
	var g2: Dictionary = sim.garden()
	return sim.floors.find(g2) if not g2.is_empty() else -1


func _enter_shown() -> int:
	var gi: int = garden_idx()
	if gi < 0:
		return -1
	var old: int = sim.cur
	sim.cur = gi
	return old


func _leave_shown(old: int) -> void:
	if old >= 0 and sim != null:
		sim.cur = old


## Run fn with the command floor = the floor on screen.
func on_shown(fn: Callable) -> Variant:
	var old: int = _enter_shown()
	var r: Variant = fn.call()
	_leave_shown(old)
	return r


func _input(event: InputEvent) -> void:
	var old: int = _enter_shown()  # HUD buttons fire inside this (pushed into the HUD viewport synchronously)
	super._input(event)
	_leave_shown(old)


func _refresh_ui() -> void:
	var old: int = _enter_shown()
	super._refresh_ui()
	_leave_shown(old)


func _aim_plant(species: String, source: String) -> void:
	if sim.phase != "play":
		return
	mode = "plant"
	plant_species = species
	plant_source = source
	_refresh_ui()


func _aim_graft() -> void:
	if selected < 0 or sim.phase != "play":
		return
	mode = "graft"
	_refresh_ui()


func _draw_ghost(f: Dictionary) -> void:
	var old: int = _enter_shown()
	_draw_ghost_main(f)
	_leave_shown(old)

# ---------------- 77.63 graft handoff, compost receipt and Albi's reactions (Drive packs) ----------------
const GRAFT_VIS := preload("res://art/evolved_sprout_graft_v1/graft_transfer_visual.gd")
const COMPOST_VIS := preload("res://art/evolved_sprout_compost_v1/compost_visual.gd")
const REACT := preload("res://art/albi_sprout_reactions_v1/albi_sprout_reaction_visual.gd")
## Compost (pack timing): the visual runs COMPOST8_LEN s; the refund was paid by the sim when the event fired, and
## the receipt (amber flash, "+N", Albi's grin) shows once the nutrients reach Albi.
const COMPOST8_LEN := 1.90
const COMPOST8_RECEIPT := 1.92
const COMPOST8_FLASH := 0.50
var compost8: Array = []  # {id, node, t0, food, receipt}
var react: Dictionary = {}  # Albi's current sprout reaction: {kind, id, t0, ...}
var react_log: Array = []  # tests: {t, what, ...}
var react_drawn_t: float = -99.0


## Needle / Wide Maw during a Move (graft_transfer_visual timing): the destination grows in while the origin is still
## there, then the origin withers. Each end shows its own clip (both ends can strike under the graft rules).
func _graft8d_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	var p: float = float(c["graft"]["p"])
	var src: bool = String(end["end"]) == "source"
	var sp: Dictionary = p8.sprite(c, sim.t, "source" if src else "only")
	var stretch: Vector2
	var tint := Color(1, 1, 1)
	if src:
		var w: float = smoothstep(GRAFT_VIS.START_WITHER, GRAFT_VIS.FINISH_WITHER, p)
		stretch = Vector2(1.0 - 0.24 * w, 1.0 - 0.72 * w)
		tint = Color.WHITE.lerp(Color("a69159"), w)
		tint.a = 1.0 - smoothstep(0.58, GRAFT_VIS.FINISH_WITHER, p)
	else:
		var gr: float = smoothstep(GRAFT_VIS.START_GROW, GRAFT_VIS.FINISH_GROW, p)
		stretch = Vector2(0.67 + gr * 0.33, 0.35 + gr * 0.65)
		tint.a = smoothstep(GRAFT_VIS.START_GROW, GRAFT_VIS.START_GROW + 0.13, p)
	var t2: Texture2D = sp["tex"]
	var off: Vector2 = ((sp["offset"] as Vector2) * stretch).round()
	return {"tex": t2, "rect": Rect2(off * S, (t2.get_size() * stretch).round() * S), "mod": tint, "xf": Transform2D(0.0, P(end["pos"])), "p8": sp, "stretch": stretch}


## Native-space ground cue of the handoff: the root pulse along the accepted route, then dirt at each end.
func _graft8d_ground(route: PackedVector2Array, p: float) -> void:
	if route.size() < 2:
		return
	if p > 0.04 and p < 0.63:
		var curve := Curve2D.new()
		for q: Vector2 in route:
			curve.add_point(q)
		var length: float = curve.get_baked_length()
		var dist: float = smoothstep(0.04, 0.36, p) * length
		var strength: float = 1.0 - smoothstep(0.40, 0.63, p)
		for i in 7:
			var o: float = dist - i * 3.4
			if o <= 0.0:
				continue
			var pt: Vector2 = curve.sample_baked(o).round()
			var al: float = strength * (1.0 - float(i) / 8.0)
			draw_rect(Rect2(pt + Vector2(-2, 0), Vector2(5, 2)), Color(0.12, 0.18, 0.14, al))
			draw_rect(Rect2(pt, Vector2(2, 1)), Color(0.70, 0.69, 0.35, al))
	for e2: Array in [[route[-1], (p - GRAFT_VIS.START_GROW) * 3.0, false], [route[0], (p - 0.62) * 4.3, true]]:
		var age: float = e2[1]
		if age < 0.0 or age >= 1.0:
			continue
		var spread: float = 1.0 - age if bool(e2[2]) else age
		for i2 in 5:
			var dv := Vector2.from_angle(float(i2) * TAU / 5.0) * Vector2(3.0 + 8.0 * spread, 2.0 + 4.0 * spread)
			draw_rect(Rect2((Vector2(e2[0]) + dv).round(), Vector2(2, 1)), Color(0.63, 0.55, 0.33, (1.0 - age) * 0.72))


func _side_of(gp: Vector2) -> float:
	var h: Vector2 = sim.fl()["heart"]
	return 1.0 if gp.x >= h.x else -1.0


## Compost of a Needle / Wide Maw: the pack visual (a Node2D in native floor space) from the plant's last sprite.
func _compost8_start(cid: int, ev: Dictionary) -> bool:
	var ps: Dictionary = _ps_cache.get(cid, {})
	if not ps.has("p8") or legacy_view:
		return false
	var spot: Vector2 = s7().native_of(ev["pos"])
	var node: Node2D = COMPOST_VIS.new()
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.position = P(sim.fl()["heart"]) - Vector2(240, 166) * S
	node.scale = Vector2(S, S)
	add_child(node)
	var sp: Dictionary = ps["p8"]
	node.configure(floor_route("c8%d" % cid, spot, Vector2(240, 170)), sp["tex"], -(sp["offset"] as Vector2))
	compost8.append({"id": cid, "node": node, "t0": sim.t, "food": int(ev["food"]), "receipt": false})
	cue_log.append({"t": sim.t, "what": "compost", "id": cid, "food": int(ev["food"]), "kind": "8d"})
	_react_start({"kind": "compost", "id": cid, "t0": sim.t, "receipt_at": sim.t + COMPOST8_RECEIPT, "side": _side_of(ev["pos"]), "len": COMPOST8_LEN})
	return true


func _compost8_step() -> void:
	if sim == null:
		return
	for cf: Dictionary in compost8.duplicate():
		var age: float = sim.t - float(cf["t0"])
		var flash: float = 0.0
		if age >= COMPOST8_RECEIPT:
			if not bool(cf["receipt"]):
				cf["receipt"] = true  # the sim paid at the event; this is the receipt arriving
				_float(Vector2(sim.fl()["heart"]) + Vector2(0, -230), "+%d" % int(cf["food"]), Color(0.85, 0.75, 0.4))
				cue_log.append({"t": sim.t, "what": "compost_receipt", "id": int(cf["id"]), "food": int(cf["food"])})
			flash = 1.0 - smoothstep(COMPOST8_RECEIPT, COMPOST8_RECEIPT + COMPOST8_FLASH, age)
		(cf["node"] as Node2D).call("present", age / COMPOST8_LEN, flash)
		if age >= COMPOST8_RECEIPT + COMPOST8_FLASH:
			(cf["node"] as Node2D).queue_free()
			compost8.erase(cf)


func _compost8_clear() -> void:
	for cf: Dictionary in compost8:
		(cf["node"] as Node2D).queue_free()
	compost8.clear()


## Albi's reactions (albi_sprout_reaction_visual.gd): the latest sprout event wins. They only show while his body is
## free (no bite, feed clip, fight pose or fresh hit); his own combat and feeding always take priority.
func _react_start(r: Dictionary) -> void:
	react = r
	react_log.append({"t": sim.t, "what": "start_" + String(r["kind"]), "id": int(r["id"])})


func _react_step() -> void:
	if react.is_empty() or sim == null:
		return
	var age: float = sim.t - float(react["t0"])
	match String(react["kind"]):
		"evolution":
			var hit_t: float = float(react.get("hit_t", -1.0))
			if (hit_t >= 0.0 and sim.t - hit_t > 1.0) or (hit_t < 0.0 and age > float(react["len"]) + 6.0):
				_react_end()
		"graft":
			var c: Dictionary = sim.plant_by_id(shown_floor(), int(react["id"]))
			if c.is_empty() or c["graft"].is_empty():
				_react_end()
		"compost":
			if sim.t - float(react["receipt_at"]) > 0.8:
				_react_end()


func _react_end() -> void:
	react_log.append({"t": sim.t, "what": "end_" + String(react["kind"]), "id": int(react["id"])})
	react = {}


func react_on_events(evs: Array) -> void:
	for ev: Dictionary in evs:
		match String(ev["fx"]):
			"evolved":
				var sp: String = String(ev.get("species", ""))
				var sc: Dictionary = s7().strike_cfg(sp)
				_react_start({"kind": "evolution", "id": int(ev["id"]), "t0": sim.t, "len": float(sc.get("evolve", 0.8)), "side": _side_of(ev["pos"]), "hit_t": -1.0})
			"strike_hit", "plant_bite":
				if not react.is_empty() and String(react["kind"]) == "evolution" and int(ev.get("id", -1)) == int(react["id"]) and float(react["hit_t"]) < 0.0:
					if String(ev["fx"]) == "strike_hit" or not Plant8DView.handles(String(ev.get("species", ""))):
						react["hit_t"] = sim.t
						react_log.append({"t": sim.t, "what": "first_hit", "id": int(react["id"])})


## Whether a reaction may own Albi's body right now (his own bite / meal / hurt come first).
func react_ok() -> bool:
	return not react.is_empty() and idle_free() and sim.t - last_hit_albi > 0.35


func _react_draw(f: Dictionary) -> bool:
	if react.is_empty():
		return false
	if not react_ok():
		if react_log.is_empty() or react_log[-1]["what"] != "yield":
			react_log.append({"t": sim.t, "what": "yield", "id": int(react["id"]), "biting": (bridge as FeedV5Bridge).biting(), "meal": not s5().meal.is_empty()})
		return false
	var base: Texture2D = _atlas(FeedV2View.atlas_paths(String(vw.get("species", "rat")))["feed_body"], 0)
	var root: Vector2 = P(f["heart"])
	var age: float = sim.t - float(react["t0"])
	match String(react["kind"]):
		"evolution":
			var hit_t: float = float(react["hit_t"])
			REACT.draw_evolution(self, base, root, S, float(react["side"]), clampf(age / maxf(0.1, float(react["len"])), 0.0, 1.0), sim.t - hit_t if hit_t >= 0.0 else -1.0, sim.t)
		"graft":
			var c: Dictionary = sim.plant_by_id(f, int(react["id"]))
			var gp: float = float(c["graft"]["p"]) if not c.is_empty() and not c["graft"].is_empty() else 1.0
			REACT.draw_graft(self, base, root, S, gp, sim.t)
		"compost":
			var ra: float = sim.t - float(react["receipt_at"])
			REACT.draw_compost(self, base, root, S, float(react["side"]), clampf(age / float(react.get("len", CRUMBLE_LEN + RETURN_LEN)), 0.0, 1.0), ra if ra >= 0.0 else -1.0, sim.t)
	react_drawn_t = sim.t
	return true
