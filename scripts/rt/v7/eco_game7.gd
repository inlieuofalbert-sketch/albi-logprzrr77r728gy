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
var _spots_cache: Array = []
var _spots_sig: String = ""



## 77.49: normalized Rat 8D (same body size in all 8 directions) + drain_rat / drain_beetle on the 8D packs.
func anim_path() -> String:
	return "res://data/anim_v7.json"

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = EcoHud7.new(self, ui)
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
	sim = RtSim7.new(_cfg_v2(), sd, _load_hive())
	s5().feed_variant = keep
	if OS.has_environment("RT_OVERLAY"):
		show_bounds = true
	_refresh_ui()


func s7() -> RtSim7:
	return sim as RtSim7


func sim_tick() -> void:
	super.sim_tick()
	if vermin != null and s7() != null:
		for fe: Dictionary in s7().fetches:
			if String(fe["phase"]) in ["grip", "drag", "wait"]:
				vermin.end_death(int(fe["id"]))


# ---------------- extra vines ----------------

func _draw_body(f: Dictionary, b: Dictionary) -> void:
	var s: RtSim7 = s7()
	var fe: Dictionary = s.fetch_of(int(b["id"])) if s != null and not legacy_view and not viewing_garden else {}
	if fe.is_empty():
		super._draw_body(f, b)
		return
	var sp: String = FeedV2Bridge.species_of(String(b["kind"]))
	var sock: String = fe["sock"]
	draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	draw_leafy_vine(s.fetch_vine(fe), s._travel(fe), fe)
	var n: Vector2 = s.native_of(b["pos"])
	draw_texture(rv_tex(RV + "%s/%s/ground.png" % [sp, sock]), ROUTE_ORIGIN + n.round() - s.stage_native(sock).round())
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
		super.draw_vine(points)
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
		super.draw_vine(path)
		_draw_leaves(path)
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
		draw_polyline(hook, VINE_DARK, 2.0)
		draw_polyline(hook, VINE_HI if side < 0.0 else VINE_MID, 1.0)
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
	draw_colored_polygon(PackedVector2Array([base, e1, tip, e2]), LEAF_LIGHT if index % 3 == 0 else LEAF_DARK)
	draw_polyline(PackedVector2Array([base, e1, tip, e2, base]), LEAF_EDGE, 1.0)
	draw_line(base, base.lerp(tip, 0.74).round(), LEAF_VEIN, 1.0)


# ---------------- dormant sprouts ----------------

func _plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	var d: Dictionary = super._plant_sprite(c, end)
	if s7() != null and s7().is_dormant(c) and d.has("mod"):
		d["mod"] = Color(d["mod"]) * Color(0.42, 0.5, 0.55, 1.0)
	return d


func plant_state_text(c: Dictionary) -> String:
	if s7() != null and s7().is_dormant(c):
		return "DORMANT  /  OWES %d" % int(c.get("owed", 0))
	return super.plant_state_text(c)


# ---------------- Graft / Move preview ----------------

func _draw_ghost(f: Dictionary) -> void:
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
		var txt: String = "MOVE HERE  /  %d MORSELS" % sim.price("graft") if why == "" else why
		draw_string_outline(font, pm + Vector2(-200, -84), txt, HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_LABEL - 2, 6, Color.BLACK)
		draw_string(font, pm + Vector2(-200, -84), txt, HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_LABEL - 2, Color(0.75, 1.0, 0.6) if why == "" else Color(1, 0.6, 0.5))
	super._draw_ghost(f)


# ---------------- overlays ----------------

func _draw() -> void:
	super._draw()
	var s: RtSim7 = s7()
	if s == null or legacy_view:
		return
	var f: Dictionary = shown_floor()
	for c: Dictionary in f["plants"]:
		if s.is_dormant(c):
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
	if event is InputEventKey and event.pressed and not event.echo and sim != null and sim.phase == "play" and not viewing_garden:
		var s: RtSim7 = s7()
		if event.shift_pressed and event.keycode in [KEY_1, KEY_2, KEY_3]:
			goto_floor(["b1f", "b2f", "b3f"][event.keycode - KEY_1])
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
