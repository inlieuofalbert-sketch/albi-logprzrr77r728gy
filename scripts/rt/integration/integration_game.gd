extends "res://scripts/rt/rt_game.gd"
## Asset integration build v1 (branch integration-assets-v1). The real-time prototype's rules, HUD and
## flow are unchanged (RtSim, data/rt_balance_v1.json, rt_game.gd); this subclass swaps presentation only:
##   - B1F environment candidate v6 (art/env_b1f_v6): floor plates, crack patch, two overhead grate pools
##     with decorative footstep shadows, wall ivy, puddles, dry rubble, crack greens, optional surface roots.
##   - B2F: Three Floors v1 "Old Stone Vault" plates (art/env_three_floors_v1/floors/b2), no overhead sun.
##   - Albi: the approved feed body on the native grid, driven by feed runtime v2 (FeedV2Bridge): five
##     tracks, mouth entry, animated hold at the grip, body-track bite on every albi_bite, real-position
##     corpses. Food is still paid only by RtSim.
##   - Rats and roaches: approach-package walk cycles (rat walk v1, roach walk v1) on the native grid,
##     phase from distance walked; corpses use the feed's corpse pose, so the claim causes no sprite swap.
##   - Offspring while growing: cactus seedling sleep loops, stages 1-4 by the simulation's grow fraction
##     (77.25, review candidates), then the one-shot wake clip when the simulation reports "grown"; after
##     that the species' legacy sprite. Growth, maturity and combat stay owned by RtSim.
## Not swapped (no approved asset): grown plants, projectiles and hit effects, big/drain rats and
## drain beetles (legacy sprites), the garden clone (legacy pot sprite), Albi idle animation.
## HUD: approved botanical UI v1 (catalog 77.21) on the native grid (BotanicalHud). Keys: 1-4 action cells,
## 5-0 floor actions when available, G graft, S speed, Space pause, Tab inspector, Esc / right-click cancel.
## F2 toggles the main-branch look (before/after comparison); F3 toggles the surface-root overlay;
## F4 toggles B1F between environment v6 (default, no stone lip: v6's crack patch has no socket pits) and
## the approved junction background + stone-lip occlusion layer (the feed kit's reference setting).

const FOOT: Vector2 = Vector2(960, 664)  # Albi contact (240,166) native x4: the feed kit anchor
const S: float = 4.0  # native px -> 1080p canvas px (exact x2 of the 960 x 540 viewport)
const CELL_ORIGIN: Vector2 = Vector2(179, 128)
const WALK: Dictionary = {
	"rat": {"atlas": "res://art/albi_rat_approach_v1/walk_atlas.png", "anchor": Vector2(24, 40), "stride": 19.25},
	"roach": {"atlas": "res://art/albi_roach_v1/walk_atlas.png", "anchor": Vector2(37, 41), "stride": 16.0},
}
const GRIP: Vector2 = Vector2(25.5, 32)  # where a feed prey/corpse sits in its cell; matches FeedV2Bridge
const IMPACT_GAP: float = 1.2  # s between environment reactions (heavy blows only)

var env: EnvB1FV6
var bridge: FeedV2Bridge
var vw: Dictionary = {}
var legacy_view: bool = false
var junction_bg: bool = OS.has_environment("INTEG_JUNCTION")
var jtex: Dictionary = {}
var b2: Dictionary = {}  # B2F plates (kept for older callers)
var plates: Dictionary = {}  # floor id -> {00_architecture, 01_floor, 02_foreground} for every floor below B1F
var walked: Dictionary = {}  # enemy id -> native px walked
var last_pos: Dictionary = {}
var acc: float = 0.0
var last_impact: float = -99.0
var _atlas_cache: Dictionary = {}
var hud: BotanicalHud  # approved botanical UI v1 (77.21), bound to RtSim state
var woke_at: Dictionary = {}  # plant id -> sim time the simulation reported it grown (starts the wake clip)
const SPROUT := "res://art/cactus_sprout_v1/"
const SPROUT_ANCHOR := Vector2(61, 38)
const WAKE_LEN := 17 * 0.05
## Sprout combat set test (branch integration-sprout-combat-v1). Review candidates; presentation only.
## The simulation has no grown cactus-sprout unit, so grown GULPERS (the existing short-range offspring)
## stand in: their real gulper_bite, hit_plant and plant_dead events drive attack, hurt and death clips.
## Their reach, damage, cooldown, HP and swallowing are unchanged. F5 toggles the stand-in, F6 attack v1/v2.
const COMBAT := "res://art/cactus_sprout_v1/combat_review_v1/"
const CLIPS: Dictionary = {
	"idle": {"path": COMBAT + "idle.png", "frames": 16, "fps": 10.0, "loop": true},
	"attack_v1": {"path": COMBAT + "attack.png", "frames": 16, "fps": 30.0, "loop": false},
	"attack_v2": {"path": "res://art/cactus_sprout_v1/attack_v2/atlas.png", "frames": 17, "fps": 32.0, "loop": false},
	"hurt": {"path": COMBAT + "hurt.png", "frames": 17, "fps": 40.0, "loop": false},
	"death": {"path": COMBAT + "death.png", "frames": 17, "fps": 20.0, "loop": false},
}
var clips: Dictionary = CLIPS.duplicate(true)  # subclasses add clip sets (e.g. Suncabbage)
const HURT_GAP := 0.15  # s after a hurt clip ends before another hit may start a new one (no permanent blink)
var sprout_set: bool = not OS.has_environment("INTEG_NO_SPROUT_SET")
var attack_clip: String = "attack_v2" if OS.get_environment("INTEG_ATTACK") == "v2" else "attack_v1"
var sprout_state: Dictionary = {}  # gulper id -> {clip, t0, hurt_end}
var sprout_deaths: Array = []  # {pos, t0, wave}: death clip, then held remains (presentation only)
var gulper_pos: Dictionary = {}  # id -> ground pos, to recognise which plant a plant_dead event belongs to
var sprout_log: Array = []  # {t, id, what} for checks


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pixel contract: nearest sampling for every sprite
	env = EnvB1FV6.new()
	jtex = {"bg": load("res://assets/rt/junction_v1/junction_background_480.png"), "lip": load("res://assets/rt/junction_v1/socket_foreground_480.png")}
	# 77.69b: B4F's layers are a recolour of B2F's (tools/art/recolor_floor.py 'foundry') until it gets its own pack
	for fid: String in ["b2f", "b3f", "b4f"]:
		plates[fid] = {}
		var folder: String = fid.substr(0, 2)
		for n: String in ["00_architecture", "01_floor", "02_foreground"]:
			plates[fid][n] = load("res://art/env_three_floors_v1/floors/%s/%s.png" % [folder, n])
	b2 = plates["b2f"]
	super._ready()


func new_run(inherited: Dictionary) -> void:
	super.new_run(inherited)
	bridge = FeedV2Bridge.new("vine", native)
	vw = bridge.rt.view()
	walked.clear()
	last_pos.clear()
	woke_at.clear()
	sprout_state.clear()
	sprout_deaths.clear()
	gulper_pos.clear()
	sprout_log.clear()


## ground -> native 480 x 270 (same mapping as the feed tests)
func native(g: Vector2) -> Vector2:
	var h: Vector2 = sim.fl()["heart"]
	return Vector2(240.0 + (g.x - h.x) / S, 166.0 + (g.y - h.y) * cam_s() / S)


func P(g: Vector2) -> Vector2:
	if legacy_view:
		return super.P(g)
	var h: Vector2 = sim.fl()["heart"] if sim != null else Vector2(960, 650)
	return Vector2(FOOT.x + (g.x - h.x), FOOT.y + (g.y - h.y) * cam_s())


func G(sp: Vector2) -> Vector2:
	if legacy_view:
		return super.G(sp)
	var h: Vector2 = sim.fl()["heart"] if sim != null else Vector2(960, 650)
	return Vector2(h.x + (sp.x - FOOT.x), h.y + (sp.y - FOOT.y) / cam_s())


# ---------------- loop: fixed 60 Hz steps so the feed runtime ticks once per sim step ----------------

func _process(delta: float) -> void:
	if sim == null:
		return
	_selftest(delta)
	if not paused and not viewing_garden and sim.phase == "play":
		acc += minf(delta, 0.1) * speed
		var n: int = 0
		while acc >= 1.0 / 60.0 and n < 8:
			acc -= 1.0 / 60.0
			n += 1
			var before: int = sim.events.size()
			sim.step(1.0 / 60.0)
			var fresh: Array = sim.events.slice(before)
			vw = bridge.update(sim, fresh)
			for e: Dictionary in fresh:
				if e["fx"] == "grown":
					woke_at[int(e["id"])] = sim.t
			_sprout_events(fresh)
			_walk_track()
			env.step(1.0 / 60.0)
			_env_impacts(fresh)
	elif viewing_garden:
		sim._gardens(minf(delta, 0.05) * speed)
		env.step(minf(delta, 0.05))
	elif sim.phase != "play":
		vw = bridge.update(sim, [])
	_consume_events()
	for e: Dictionary in fx.duplicate():
		e["t"] = float(e["t"]) + delta
		if e["t"] >= e["life"]:
			fx.erase(e)
	_refresh_ui()
	queue_redraw()
	_update_occlusion()


func _walk_track() -> void:
	var f: Dictionary = sim.fl()
	var alive: Dictionary = {}
	for e: Dictionary in f["enemies"]:
		var id: int = int(e["id"])
		alive[id] = true
		var p: Vector2 = native(e["pos"])
		if last_pos.has(id):
			walked[id] = float(walked.get(id, 0.0)) + p.distance_to(last_pos[id])
		last_pos[id] = p
	for id in last_pos.keys():
		if not alive.has(id):
			last_pos.erase(id)
			walked.erase(id)


## Heavy blows only (Albi's or a Gulper's killing bite): one local reaction, at most every IMPACT_GAP s.
func _env_impacts(evs: Array) -> void:
	if sim.fl()["id"] != "b1f":
		return
	for e: Dictionary in evs:
		if e["fx"] == "kill" and (e["by"] == "albi" or e["by"] == "gulper") and env.clock - last_impact >= IMPACT_GAP:
			env.major_impact(native(e["pos"]))
			last_impact = env.clock


func _consume_events() -> void:
	if legacy_view:
		super._consume_events()
		return
	# Albi's bite and swallow are now shown on his own body by the feed runtime: drop the legacy
	# bite/gulp overlay sprites for him (the "+food" text and everything else stay).
	var albi_at: Array = []
	for e: Dictionary in sim.events:
		if e["fx"] == "albi_bite" or (e["fx"] == "swallow" and e.get("who", "") == "albi"):
			albi_at.append(e["pos"])
	super._consume_events()
	if not albi_at.is_empty():
		fx = fx.filter(func(x: Dictionary) -> bool: return not ((x["kind"] == "bite" or x["kind"] == "gulp") and albi_at.has(x["pos"]) and float(x["t"]) == 0.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if hud != null and hud.route_key(event):
			return
		if event.keycode == KEY_F2:
			legacy_view = not legacy_view
			queue_redraw()
			return
		if event.keycode == KEY_F3:
			env.surface_roots = not env.surface_roots
			return
		if event.keycode == KEY_F4:
			junction_bg = not junction_bg
			return
		if event.keycode == KEY_F5:
			sprout_set = not sprout_set
			return
		if event.keycode == KEY_F6:
			attack_clip = "attack_v2" if attack_clip == "attack_v1" else "attack_v1"
			hud.flash_note("ATTACK " + attack_clip.substr(7).to_upper())
			return
	super._unhandled_input(event)


# ---------------- drawing ----------------

func _draw() -> void:
	if sim == null:
		return
	if legacy_view:
		super._draw()
		return
	var f: Dictionary = sim.garden() if viewing_garden else sim.fl()
	var on_b1: bool = String(f["id"]) == "b1f"
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	if on_b1 and junction_bg:
		draw_texture(jtex["bg"], Vector2.ZERO)
	elif on_b1:
		env.draw_floor(self)
		env.draw_ground(self, true)  # only B1F has overhead sunlight
		env.draw_albi_contact(self)
		env.draw_ivy(self)
	else:
		var pl: Dictionary = plates.get(String(f["id"]), b2)  # each floor's own three layers; no B1F sun or effects
		draw_texture(pl["00_architecture"], Vector2.ZERO)
		draw_texture(pl["01_floor"], Vector2.ZERO)
		env.draw_albi_contact(self)
	draw_set_transform(Vector2.ZERO)
	_draw_creep(f, mode != "")
	_draw_roots(f)
	for b: Dictionary in f["bodies"]:
		_draw_body(f, b)
	if not viewing_garden:
		_draw_sprout_deaths()
	var actors: Array = [{"y": f["heart"].y, "kind": "heart"}]
	for c: Dictionary in f["plants"]:
		for end: Dictionary in sim.plant_ends(c):
			actors.append({"y": end["pos"].y, "kind": "plant", "c": c, "end": end})
	for e: Dictionary in f["enemies"]:
		actors.append({"y": e["pos"].y, "kind": "enemy", "e": e})
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
	for a: Dictionary in actors:
		match String(a["kind"]):
			"heart":
				_draw_heart(f)
			"plant":
				_draw_plant_end(a["c"], a["end"])
			"enemy":
				_draw_enemy(a["e"])
	if on_b1 and junction_bg and not viewing_garden:
		draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
		draw_texture(jtex["lip"], Vector2.ZERO)  # stone lip over Albi and the prey in his mouth
		draw_set_transform(Vector2.ZERO)
	for e: Dictionary in fx:
		_draw_fx(e)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	if on_b1 and junction_bg:
		pass
	elif on_b1:
		env.draw_foreground(self)
	else:
		draw_texture((plates.get(String(f["id"]), b2) as Dictionary)["02_foreground"], Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	if mode != "" and not viewing_garden:
		_draw_ghost(f)


func _atlas(path: String, frame: int, cols: int = 8) -> AtlasTexture:
	var key: String = "%s#%d" % [path, frame]
	if not _atlas_cache.has(key):
		var a := AtlasTexture.new()
		a.atlas = FeedV2View.tex(path)
		a.region = Rect2((frame % cols) * 80, (frame / cols) * 56, 80, 56)
		_atlas_cache[key] = a
	return _atlas_cache[key]


## Albi for drawing and for the occlusion masks: the current feed body frame (bite clip included).
func _heart_sprite(f: Dictionary) -> Dictionary:
	if legacy_view or f["garden"]:
		return super._heart_sprite(f)
	var body = vw.get("body", ["feed_body", 0])
	var path: String = FeedV2View.atlas_paths(String(vw.get("species", "rat")))[body[0]]
	return {"tex": _atlas(path, int(body[1])), "rect": Rect2(P(f["heart"]) + (CELL_ORIGIN - Vector2(240, 166)) * S, Vector2(80, 56) * S),
			"mod": Color(1, 1, 1), "xf": Transform2D.IDENTITY}


func _draw_heart(f: Dictionary) -> void:
	if legacy_view or f["garden"]:
		super._draw_heart(f)
		return
	var p: Vector2 = P(f["heart"])
	draw_set_transform(p - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	FeedV2View.draw_on(self, vw, CELL_ORIGIN)
	draw_set_transform(Vector2.ZERO)
	# Albi's health now lives in the botanical HUD's health island; no ring under his feet


func _walk_kind(kind: String) -> String:
	if kind == "rat":
		return "rat"
	if kind == "roach":
		return "roach"
	return ""  # big_rat, drain_rat, drain_beetle: no approved walk art yet (legacy sprite)


func _enemy_sprite(e: Dictionary) -> Dictionary:
	var wk: String = _walk_kind(String(e["kind"]))
	if legacy_view or wk == "":
		return super._enemy_sprite(e)
	var w: Dictionary = WALK[wk]
	var ph: int = posmod(int(float(walked.get(int(e["id"]), 0.0)) / float(w["stride"]) * 24.0), 24)
	var sx: float = 1.0 if float(e["facing"]) >= 0.0 else -1.0
	return {"tex": FeedV2View.tex(w["atlas"]), "src": Rect2((ph % 8) * 80, (ph / 8) * 56, 80, 56),
			"rect": Rect2(-w["anchor"] * S, Vector2(80, 56) * S), "xf": Transform2D(0.0, Vector2(sx, 1.0), 0.0, P(e["pos"]))}


func _draw_enemy(e: Dictionary) -> void:
	if legacy_view or _walk_kind(String(e["kind"])) == "":
		super._draw_enemy(e)
		return
	var g: Vector2 = e["pos"]
	var p: Vector2 = P(g)
	var es: Dictionary = _enemy_sprite(e)
	draw_set_transform_matrix(es["xf"])
	draw_texture_rect_region(es["tex"], es["rect"], es["src"], _enemy_mod(e))  # 77.65: variant tint (white otherwise)
	draw_set_transform(Vector2.ZERO)
	if e["trial"]:
		_ground_arc(g, 30, Color(1, 0.8, 0.3, 0.7), 2)
	var hf: float = float(e["hp"]) / float(e["max_hp"])
	if hf < 1.0:
		draw_rect(Rect2(p + Vector2(-20, -72), Vector2(40, 4)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p + Vector2(-20, -72), Vector2(40 * hf, 4)), Color(0.95, 0.4, 0.35))


func _draw_body(f: Dictionary, b: Dictionary) -> void:
	if legacy_view:
		super._draw_body(f, b)
		return
	if int(b["id"]) == bridge.hidden_body():
		return  # the feed's prey track is drawing this body right now
	var sp: String = FeedV2Bridge.species_of(String(b["kind"]))
	var dp: float = float(b["digest_p"])
	var n: Vector2 = native(b["pos"])
	var pose: Texture2D = FeedV2View.tex("res://art/albi_feed_runtime_v2/pose_%s.png" % sp)
	var ph: int = int(FeedV2View.kits()[sp]["corpse_phase"])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	draw_texture_rect_region(pose, Rect2((n - GRIP).round(), Vector2(80, 56)), Rect2((ph % 8) * 80, (ph / 8) * 56, 80, 56), Color(1, 1, 1, 1.0 - 0.6 * dp) * _body_mod(b))
	draw_set_transform(Vector2.ZERO)
	var p: Vector2 = P(b["pos"])
	if sim.in_creep(f, b["pos"]) and not b["claimed"]:
		draw_arc(p, 22, -PI / 2, -PI / 2 + TAU * dp, 20, Color(0.8, 0.9, 0.4, 0.8), 3)
	elif not b["claimed"]:
		draw_string_outline(font, p + Vector2(-60, -18), "rotting", HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, 5, Color(0, 0, 0, 0.6))
		draw_string(font, p + Vector2(-60, -18), "rotting", HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, Color(0.75, 0.75, 0.72, 0.9))


# ---------------- botanical HUD (77.21) ----------------

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = BotanicalHud.new(self, ui)
	overlay = PanelContainer.new()  # the base class's overlay, kept only so shared code has a target
	overlay.visible = false
	overlay_box = VBoxContainer.new()
	overlay.add_child(overlay_box)


func _refresh_ui() -> void:
	if sim == null or hud == null:
		return
	hud.refresh()
	if sim.phase == "dead" and not lost_shown:
		_show_lost()
	if viewing_garden:
		_show_garden_panel(sim.garden(), sim.plant_by_id(sim.garden(), selected) if selected >= 0 else {})
	elif sim.phase == "play":
		hud.overlay.visible = false


func _input(event: InputEvent) -> void:
	if hud != null and (event is InputEventMouseButton or event is InputEventMouseMotion):
		if hud.route_mouse(event):
			get_viewport().set_input_as_handled()


func _show_garden_panel(g: Dictionary, sel: Dictionary) -> void:
	var sig: String = "%d|%d|%d|%s" % [selected, int(g.get("materials_ready", 0)), sim.cuttings.size(), str(sel.get("cut", false))]
	if hud.overlay.visible and sig == _garden_sig:
		return
	_garden_sig = sig
	hud.clear_overlay()
	var w: float = 170.0
	hud.olabel("B1F GARDEN  /  ALBI'S CLONE", 8, BotanicalHud.GREEN, w)
	var names: PackedStringArray = []
	for c: Dictionary in g["plants"]:
		names.append("%s (%s)" % [c["name"], sim.trait_label(c["trait"])])
	hud.olabel("Below is paused while you are here. Plants: %s." % ", ".join(names), 8, BotanicalHud.MUTED, w)
	hud.olabel("Makes %.2f food/s (%.1f so far). Golden root knots ready: %d." % [float(g["garden_rate"]), float(g.get("garden_food", 0.0)), int(g.get("materials_ready", 0))], 8, BotanicalHud.CREAM, w)
	hud.obutton("COLLECT GOLDEN ROOT KNOTS", func() -> void: sim.collect_materials(); _garden_sig = ""; _refresh_ui(), w)
	if not sel.is_empty():
		hud.obutton("TAKE A CUTTING  /  %s" % String(sel["name"]).to_upper(), func() -> void: _cmd(sim.take_cutting(selected)); _garden_sig = "", w)
	hud.show_overlay(Rect2(6, 104, w + 14, 0))
	hud.fit_overlay()


func _show_lost() -> void:
	lost_shown = true
	hud.clear_overlay()
	var w: float = 300.0
	hud.olabel("ALBI HAS BEEN EATEN", 10, BotanicalHud.HEALTH_LOW, w)
	hud.olabel("The run is over and every garden dies with him. Preserve one seed: its trait will sprout for free at the start of your next run.", 8, BotanicalHud.CREAM, w)
	var specs: Array = sim.specimens()
	if specs.is_empty():
		hud.olabel("No plants grew this run, so there is nothing to preserve.", 8, BotanicalHud.MUTED, w)
	for s: Dictionary in specs:
		var tr: Dictionary = sim.cfg["traits"][s["trait"]]
		hud.obutton("PRESERVE %s  /  %s, %s  /  %s, KILLS %d" % [String(s["name"]).to_upper(), sim.cfg["plants"][s["species"]]["label"], tr["label"], String(s["floor"]).get_slice(" ", 0), int(s["kills"])],
				func() -> void: _save_lineage(s), w)
	hud.obutton("START A NEW RUN WITHOUT A SEED", func() -> void: _save_lineage({}), w)
	hud.show_overlay(Rect2(83, 60, w + 14, 0))


# ---------------- cactus seedlings (77.25) ----------------

## Growing offspring sleep as cactus seedlings (stage by grow fraction); right after the simulation reports
## a plant grown, its wake clip plays once (0.85 s), then the species sprite takes over.
func _plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	if legacy_view or end["end"] != "only":
		return super._plant_sprite(c, end)
	var grow: float = float(c["grow"])
	var id: int = int(c["id"])
	var path: String
	var frame: int
	if grow < 1.0:
		var stage: int = clampi(int(grow * 4.0), 0, 3) + 1
		path = SPROUT + "stage%d_sleep/atlas.png" % stage
		frame = posmod(int((sim.t + id * 0.37) / 0.1), 16)  # staggered so neighbours don't breathe in sync
	elif woke_at.has(id) and sim.t - float(woke_at[id]) < WAKE_LEN:
		path = SPROUT + "wake/atlas.png"
		frame = mini(16, int((sim.t - float(woke_at[id])) / 0.05))
	elif _is_sprout_host(c):
		var v: Array = sprout_view(id)
		return {"tex": _sprout_tex(v[0], v[1]), "rect": Rect2(-SPROUT_ANCHOR * S, Vector2(80, 56) * S), "mod": Color(1, 1, 1),
				"xf": Transform2D(0.0, P(end["pos"]))}
	else:
		return super._plant_sprite(c, end)
	return {"tex": _atlas(path, frame), "rect": Rect2(-SPROUT_ANCHOR * S, Vector2(80, 56) * S), "mod": Color(1, 1, 1),
			"xf": Transform2D(0.0, P(end["pos"]))}


# ---------------- sprout combat set on grown Gulpers (test) ----------------

func _is_sprout_host(c: Dictionary) -> bool:
	return sprout_set and not legacy_view and c["species"] == "gulper" and float(c["grow"]) >= 1.0 and c["graft"].is_empty()


## Presentation policy (priority death > hurt > attack > idle):
##  - attack: starts on each gulper_bite attributed to that Gulper; ignored while a hurt clip plays.
##  - hurt: starts on hit_plant; cancels an attack; a hit during a running hurt does NOT restart it, and a new
##    hurt can only start HURT_GAP s after the last one ended (damage still lands every time in the sim).
##  - death: on plant_dead; plays once at the plant's last position, then the remains frame is held until the
##    current wave ends (the sim has no remains entity; this lifetime is a presentation placeholder).
##  - one-shot clips return to idle at idle frame 0 (= the ready pose every clip ends on), so the return is
##    seamless; each plant's idle clock restarts there. Starting a clip interrupts idle at whatever frame it is
##    on (never delayed); idle frames 4-13 differ from the ready pose by up to 70 of 355 pixels (see
##    docs/rt/integration_v1/sprout_transition_snap_analysis.txt).
func _sprout_events(evs: Array) -> void:
	var f: Dictionary = sim.fl()
	var now: Dictionary = {}
	for c: Dictionary in f["plants"]:
		if c["species"] == "gulper" and float(c["grow"]) >= 1.0 and c["graft"].is_empty():
			now[int(c["id"])] = c["pos"]  # grown, single-ended Gulpers only: seedlings don't use the combat set
	for e: Dictionary in evs:
		match String(e["fx"]):
			"gulper_bite":
				var best: int = -1
				var bd: float = 1e9
				for c: Dictionary in f["plants"]:
					if c["species"] == "gulper" and float(c["grow"]) >= 1.0:
						var d: float = c["pos"].distance_to(e["pos"])
						if d <= sim.plant_stat(c, "reach") + 1.0 and d < bd:
							bd = d
							best = int(c["id"])
				if best >= 0:
					_sprout_play(best, attack_clip)
			"hit_plant":
				if now.has(int(e["id"])):
					_sprout_play(int(e["id"]), "hurt")
				elif gulper_pos.has(int(e["id"])):
					pass  # the killing hit: plant_dead in the same step handles it
			"plant_dead":
				for id in gulper_pos.keys():
					if not now.has(id) and gulper_pos[id].distance_to(e["pos"]) < 1.0:
						if sprout_set:
							sprout_deaths.append({"pos": gulper_pos[id], "t0": sim.t, "wave": int(f["wave_no"]), "id": id})
							sprout_log.append({"t": sim.t, "id": id, "what": "death"})
						sprout_state.erase(id)
	gulper_pos = now
	# remains stay down until the wave they died in is over
	var calm: bool = f["wave_state"] != "wave"
	sprout_deaths = sprout_deaths.filter(func(d: Dictionary) -> bool:
		return not (calm and sim.t - float(d["t0"]) > 17.0 / 20.0 + 0.5))


func _sprout_play(id: int, clip: String) -> void:
	var st: Dictionary = sprout_state.get(id, {"clip": "idle", "t0": 0.0, "hurt_end": -99.0})
	var cur: String = _sprout_current(st)
	if clip == "hurt":
		if cur == "hurt" or sim.t < float(st["hurt_end"]) + HURT_GAP:
			sprout_log.append({"t": sim.t, "id": id, "what": "hurt_suppressed"})
			return
		st["hurt_end"] = sim.t + 17.0 / 40.0
	elif cur == "hurt":
		sprout_log.append({"t": sim.t, "id": id, "what": "attack_suppressed_by_hurt"})
		return
	if cur != "idle":
		sprout_log.append({"t": sim.t, "id": id, "what": "%s_interrupts_%s" % [clip, cur]})
	st["from_idle_frame"] = _idle_frame(id, st)
	st["clip"] = clip
	st["t0"] = sim.t
	sprout_state[id] = st
	sprout_log.append({"t": sim.t, "id": id, "what": clip, "idle_frame": st["from_idle_frame"]})


func _sprout_current(st: Dictionary) -> String:
	var clip: String = st["clip"]
	if clip == "idle":
		return "idle"
	var c: Dictionary = clips[clip]
	return clip if sim.t - float(st["t0"]) < float(c["frames"]) / float(c["fps"]) else "idle"


## idle restarts from frame 0 when a one-shot ends; before any clip, a per-plant stagger
func _idle_frame(id: int, st: Dictionary) -> int:
	var clip: String = st["clip"]
	if clip == "idle":
		return _clip_frame("idle", sim.t + id * 0.37)
	var c: Dictionary = clips[clip]
	return _clip_frame("idle", sim.t - (float(st["t0"]) + float(c["frames"]) / float(c["fps"])))


func _clip_frame(clip: String, t: float) -> int:
	var c: Dictionary = clips[clip]
	var i: int = int(floor(t * float(c["fps"]) + 0.0001))
	return posmod(i, int(c["frames"])) if c["loop"] else clampi(i, 0, int(c["frames"]) - 1)


## clip + frame a sprout host shows right now
func sprout_view(id: int) -> Array:
	var st: Dictionary = sprout_state.get(id, {"clip": "idle", "t0": 0.0, "hurt_end": -99.0})
	var cur: String = _sprout_current(st)
	if cur == "idle":
		return ["idle", _idle_frame(id, st)]
	return [cur, _clip_frame(cur, sim.t - float(st["t0"]))]


func _sprout_tex(clip: String, frame: int) -> AtlasTexture:
	return _atlas(clips[clip]["path"], frame)


func _draw_sprout_deaths() -> void:
	for d: Dictionary in sprout_deaths:
		var fr: int = _clip_frame("death", sim.t - float(d["t0"]))
		var p: Vector2 = P(d["pos"])
		draw_set_transform(p, 0.0, Vector2.ONE)
		draw_texture_rect(_sprout_tex("death", fr), Rect2(-SPROUT_ANCHOR * S, Vector2(80, 56) * S), false)
		draw_set_transform(Vector2.ZERO)


## World labels (plant names, "+food", "rotting", float messages) use the same Jersey 15 face as the HUD.
func _load_textures() -> void:
	super._load_textures()
	font = BotanicalHud.world_font()


# ---------------- readable world labels (Jersey 15) ----------------
## The base game draws plant / "rotting" / floating labels at 13-20 canvas px (about 7-10 window px), too
## small to read. Same text and colours, drawn at WORLD_LABEL / WORLD_FLOAT sizes with an outline.
const WORLD_LABEL := 26
const WORLD_FLOAT := 30


func _draw_plant_end(c: Dictionary, end: Dictionary) -> void:
	if legacy_view:
		super._draw_plant_end(c, end)
		return
	var g: Vector2 = end["pos"]
	var p: Vector2 = P(g)
	var grow: float = float(c["grow"])
	var base: float = 0.38 if c["species"] == "spitter" else 0.40
	var sc: float = base * (0.45 + 0.55 * grow) if grow < 1.0 else base
	if end["end"] == "dest":
		draw_circle(p + Vector2(0, -10), 26 + 10 * sin(Time.get_ticks_msec() / 160.0), Color(FRESH.r, FRESH.g, FRESH.b, 0.18))
	if selected == int(c["id"]):
		_ground_arc(g, 48, GOLD, 3)
		var r: float = sim.plant_stat(c, "range") if c["species"] in ["spitter", "needle"] else sim.plant_stat(c, "reach")
		_ground_arc(g, r, Color(GOLD.r, GOLD.g, GOLD.b, 0.35), 2)
	_shadow(g, 34 * sc / base)
	var ps: Dictionary = _plant_sprite(c, end)
	draw_set_transform_matrix(ps["xf"])
	draw_texture_rect(ps["tex"], ps["rect"], false, ps["mod"])
	draw_set_transform(Vector2.ZERO)
	if end["end"] == "dest" or end["end"] == "source":
		var label: String = "withering" if end["end"] == "source" else "growing"
		var lc: Color = Color(0.85, 0.6, 0.35) if end["end"] == "source" else FRESH
		draw_string_outline(font, p + Vector2(-60, 38), label, HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, 6, Color.BLACK)
		draw_string(font, p + Vector2(-60, 38), label, HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, lc)
	if end["end"] != "source":
		draw_string_outline(font, p + Vector2(-100, 56), _plant_caption(c), HORIZONTAL_ALIGNMENT_CENTER, 200, WORLD_LABEL, 6, Color(0, 0, 0, 0.8))
		draw_string(font, p + Vector2(-100, 56), _plant_caption(c), HORIZONTAL_ALIGNMENT_CENTER, 200, WORLD_LABEL, GOLD)
	if float(c["hp"]) < float(c["max_hp"]):
		var fr: float = float(c["hp"]) / float(c["max_hp"])
		draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48, 5)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48 * fr, 5)), FRESH if fr > 0.5 else Color(1, 0.4, 0.3))


func _draw_fx(e: Dictionary) -> void:
	if legacy_view or String(e["kind"]) != "text":
		super._draw_fx(e)
		return
	var u: float = float(e["t"]) / float(e["life"])
	var p: Vector2 = P(e["pos"])
	var col: Color = e["color"]
	col.a = 1.0 - u
	draw_string_outline(font, p + Vector2(-200, -40 * u), e["text"], HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_FLOAT, 6, Color(0, 0, 0, col.a))
	draw_string(font, p + Vector2(-200, -40 * u), e["text"], HORIZONTAL_ALIGNMENT_CENTER, 400, WORLD_FLOAT, col)



## Caption under a plant (v1: its trait). Subclasses override.
func _plant_caption(c: Dictionary) -> String:
	return sim.trait_label(c["trait"])
