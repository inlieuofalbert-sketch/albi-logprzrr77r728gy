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
	draw_vine(s.fetch_vine(fe))
	var n: Vector2 = s.native_of(b["pos"])
	draw_texture(rv_tex(RV + "%s/%s/ground.png" % [sp, sock]), ROUTE_ORIGIN + n.round() - s.stage_native(sock).round())
	draw_set_transform(Vector2.ZERO)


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
