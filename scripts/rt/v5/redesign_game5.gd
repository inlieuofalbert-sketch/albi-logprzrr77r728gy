extends "res://scripts/rt/v4/redesign_game4.gd"
## Rootvine retrieval v5 (branch rootvine-retrieval-v1): v4 (dock, Bulb, upgrade grid) with the rootvine
## corpse-retrieval prototype. RtSim5 owns routing, range, claim, drag, interruption and the single payout;
## this view only draws what the simulation says:
##   extend / grip / drag  - the long rootvine is a runtime polyline along the sim's route (same art at every
##                           range); the claimed corpse is the route's ground.png at the grip point; Albi stays
##                           on feed runtime v2 (idle + the original bite).
##   local                 - the six close-up routes (rear / prey / front 128 x 96 atlases at native 176,122) with
##                           the shared body and mouth (80 x 56 at 179,128), from the sim's clip tick.
##   chew / gulp           - shared closed-mouth chew (normal 64 or Quick Chew 32) and the 9 gulp poses.
##   settle                - 17 settle poses after the meal (presentation only; a bite cuts it short).

const RV := "res://art/rootvine_v1/"
const ROUTE_ORIGIN := Vector2(176, 122)
const ROUTE_CELL := Vector2(128, 96)
const BODY_CELL := Vector2(80, 56)
const VINE_DARK := Color("25301b")
const VINE_MID := Color("637a33")
const VINE_HI := Color("a0a247")

var settle_t: int = -1
var settle_sp: String = "rat"
var last_sp: String = "rat"
var rv_draw_log: Array = []  # {t, mode, frame} for checks (only when log_draw)
var log_draw: bool = false


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = RedesignHud5.new(self, ui)
	overlay = PanelContainer.new()
	overlay.visible = false
	overlay_box = VBoxContainer.new()
	overlay.add_child(overlay_box)


func _cfg_v2() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RtSim5.DATA_V5))


func new_run(inherited: Dictionary) -> void:
	super.new_run(inherited)
	var sd: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else int(Time.get_ticks_usec() % 100000)
	sim = RtSim5.new({}, sd, _load_hive())
	bridge = FeedV5Bridge.new("vine", native)
	vw = bridge.rt.view()
	settle_t = -1
	_refresh_ui()


func _after_load() -> void:
	super._after_load()
	bridge = FeedV5Bridge.new("vine", native)
	vw = bridge.rt.view()
	settle_t = -1


func s5() -> RtSim5:
	return sim as RtSim5


func _chew_label() -> bool:
	return false  # the closed-mouth chew art is on Albi now


## Settle is presentation only: it starts on the sim's meal_done and runs on sim ticks (60 Hz).
func sim_tick() -> void:
	var before: int = sim.events.size()
	if not s5().meal.is_empty():
		last_sp = FeedV2Bridge.species_of(String(s5().meal["kind"]))
	super.sim_tick()
	if settle_t >= 0:
		settle_t += 1
		if settle_t >= int(s5().rv()["settle_ticks"]) or (bridge as FeedV5Bridge).biting():
			settle_t = -1
	for i in range(before, sim.events.size()):
		if sim.events[i]["fx"] == "meal_done":
			settle_t = 0
			settle_sp = last_sp


# ---------------- what Albi shows ----------------

static func rv_tex(path: String) -> Texture2D:
	return FeedV2View.tex(path)


## {mode, frame, sp, sock}: mode "" = feed runtime v2 (idle / bite), else local | chew | quick_chew | gulp | settle.
func rv_state() -> Dictionary:
	var s: RtSim5 = s5()
	if s == null or sim.phase != "play" or viewing_garden:
		return {"mode": ""}
	if not s.meal.is_empty():
		var sp: String = FeedV2Bridge.species_of(String(s.meal["kind"]))
		last_sp = sp
		var k: int = int(s.meal["tick"])
		match String(s.meal["phase"]):
			"local":
				return {"mode": "local", "frame": clampi(k, 0, int(s.rv()["feed_ticks"]) - 1), "sp": sp, "sock": String(s.meal["sock"])}
			"chew":
				var quick: bool = s.phase_ticks("chew") < 64
				return {"mode": "quick_chew" if quick else "chew", "frame": clampi(k, 0, (32 if quick else 64) - 1), "sp": sp}
			"gulp":
				return {"mode": "gulp", "frame": clampi(k / 3, 0, 8), "sp": sp}
	if settle_t >= 0 and not (bridge as FeedV5Bridge).biting():
		return {"mode": "settle", "frame": clampi(settle_t / 3, 0, 16), "sp": settle_sp}
	return {"mode": ""}


func _body_layer(st: Dictionary) -> Array:
	## [atlas path, frame] for the 80 x 56 Albi layer (body during the clip, else the chew / gulp / settle pose)
	match String(st["mode"]):
		"local":
			return [RV + "shared/%s_body.png" % st["sp"], int(st["frame"])]
		"chew":
			return [RV + "shared/normal_chew.png", int(st["frame"])]
		"quick_chew":
			return [RV + "shared/quick_chew.png", int(st["frame"])]
		"gulp":
			return [RV + "shared/gulp.png", int(st["frame"])]
		"settle":
			return [RV + "shared/settle.png", int(st["frame"])]
	return []


func _heart_sprite(f: Dictionary) -> Dictionary:
	var st: Dictionary = rv_state()
	if st["mode"] == "" or legacy_view or f["garden"]:
		return super._heart_sprite(f)
	var bl: Array = _body_layer(st)
	return {"tex": _atlas(bl[0], bl[1]), "rect": Rect2(P(f["heart"]) + (CELL_ORIGIN - Vector2(240, 166)) * S, BODY_CELL * S),
			"mod": Color(1, 1, 1), "xf": Transform2D.IDENTITY}


func _draw_heart(f: Dictionary) -> void:
	var st: Dictionary = rv_state()
	if st["mode"] == "" or legacy_view or f["garden"]:
		super._draw_heart(f)
		return
	draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	var bl: Array = _body_layer(st)
	_cell(rv_tex(bl[0]), bl[1], CELL_ORIGIN, BODY_CELL)
	if st["mode"] == "local":
		var pre: String = RV + "%s/%s/" % [st["sp"], st["sock"]]
		var pm: Color = look_fx(meal_look())[0]
		for layer: String in ["rear", "prey", "front"]:
			_cell(rv_tex(pre + layer + ".png"), int(st["frame"]), ROUTE_ORIGIN, ROUTE_CELL, pm if layer == "prey" else Color.WHITE)
		_cell(rv_tex(RV + "shared/%s_mouth.png" % st["sp"]), int(st["frame"]), CELL_ORIGIN, BODY_CELL)
	draw_set_transform(Vector2.ZERO)
	if log_draw:
		rv_draw_log.append({"t": sim.t, "mode": st["mode"], "frame": st["frame"]})


func _cell(tx: Texture2D, frame: int, at: Vector2, size: Vector2, mod: Color = Color.WHITE) -> void:
	draw_texture_rect_region(tx, Rect2(at, size), Rect2(Vector2(frame % 8, frame / 8) * size, size), mod)


# ---------------- 77.65 vermin variant looks (presentation only) ----------------

## [tint, stretch] for an enemy / corpse / meal dictionary that carries a variant look; identity otherwise.
func look_fx(d: Dictionary, facing: Vector2 = Vector2.ZERO) -> Array:
	if d.is_empty() or legacy_view:
		return [Color.WHITE, Vector2.ONE]
	var k: String = String(d.get("kind", ""))
	if not d.has("look") and not VerminLooks.is_standin(k):
		return [Color.WHITE, Vector2.ONE]
	return [VerminLooks.tint(k, int(d.get("look", 0))), VerminLooks.stretch(k, int(d.get("look", 0)), facing)]


func _enemy_mod(e: Dictionary) -> Color:
	return super._enemy_mod(e) * (look_fx(e)[0] as Color)


func _body_mod(b: Dictionary) -> Color:
	return look_fx(b)[0]


## The meal's look for the close-up route's prey layer ({} when Albi isn't eating).
func meal_look() -> Dictionary:
	var s: RtSim5 = s5()
	if s == null or s.meal.is_empty():
		return {}
	return {"kind": s.meal["kind"], "look": int(s.meal.get("look", 0))}


## A corpse's ground art (rootvine route sprite); `anchor` = where the corpse lies (native px, as native_of gives), with its look's tint and stretch around it.
func draw_corpse_ground(tx: Texture2D, at: Vector2, anchor: Vector2, b: Dictionary, alpha: float = 1.0) -> void:
	var fx: Array = look_fx(b, Vector2.RIGHT)
	var col: Color = fx[0]
	col.a *= alpha
	var sc: Vector2 = fx[1]
	if sc == Vector2.ONE:
		draw_texture(tx, at, col)
		return
	draw_set_transform_matrix(_native_xf * Transform2D(0.0, sc, 0.0, anchor) * Transform2D(0.0, -anchor))
	draw_texture(tx, at, col)
	draw_set_transform_matrix(_native_xf)


var _native_xf: Transform2D = Transform2D.IDENTITY  # the native-px transform the current corpse draw is under


# ---------------- the long rootvine and the corpse it carries ----------------

func _draw_body(f: Dictionary, b: Dictionary) -> void:
	var s: RtSim5 = s5()
	if s == null or legacy_view or viewing_garden or not b.has("rv_sock"):
		super._draw_body(f, b)  # unflagged / no route / garden: the v2 corpse pose
		if s != null and not legacy_view and not viewing_garden and String(b.get("rv", "")) == "noroute":
			var q: Vector2 = P(b["pos"])
			draw_string_outline(font, q + Vector2(-80, -60), "no route", HORIZONTAL_ALIGNMENT_CENTER, 160, WORLD_LABEL - 4, 5, Color(0, 0, 0, 0.7))
			draw_string(font, q + Vector2(-80, -60), "no route", HORIZONTAL_ALIGNMENT_CENTER, 160, WORLD_LABEL - 4, Color(0.95, 0.7, 0.45))
		return
	var mine: bool = not s.meal.is_empty() and int(b["id"]) == int(s.meal["id"])
	var sock: String = String(s.meal["sock"]) if mine else String(b["rv_sock"])
	var sp: String = FeedV2Bridge.species_of(String(b["kind"]))
	if mine and not String(s.meal["phase"]) in ["extend", "grip", "drag"]:
		return  # the close-up route atlas is drawing this corpse (no duplicate)
	_native_xf = Transform2D(0.0, Vector2(S, S), 0.0, P(f["heart"]) - Vector2(240, 166) * S)
	draw_set_transform_matrix(_native_xf)
	if mine:
		draw_vine(s.vine_points())
	var n: Vector2 = s.native_of(b["pos"])
	var dp: float = float(b["digest_p"])
	draw_corpse_ground(rv_tex(RV + "%s/%s/ground.png" % [sp, sock]), ROUTE_ORIGIN + n.round() - s.stage_native(sock).round(), n.round(), b, 1.0 - 0.6 * dp)
	draw_set_transform(Vector2.ZERO)
	if b["claimed"]:
		return
	var p: Vector2 = P(b["pos"])
	if sim.in_creep(f, b["pos"]):
		draw_arc(p, 22, -PI / 2, -PI / 2 + TAU * dp, 20, Color(0.8, 0.9, 0.4, 0.8), 3)
	var txt: String = {"far": "out of reach", "noroute": "no route"}.get(String(b.get("rv", "")), "")
	if txt != "":
		draw_string_outline(font, p + Vector2(-80, -40), txt, HORIZONTAL_ALIGNMENT_CENTER, 160, WORLD_LABEL - 4, 5, Color(0, 0, 0, 0.7))
		draw_string(font, p + Vector2(-80, -40), txt, HORIZONTAL_ALIGNMENT_CENTER, 160, WORLD_LABEL - 4, Color(0.95, 0.7, 0.45))


## Runtime rootvine: one polyline in native px (outline, body, a 1 px highlight lifted one pixel).
func draw_vine(pts: PackedVector2Array) -> void:
	if pts.size() < 2:
		return
	var a := PackedVector2Array()
	var hi := PackedVector2Array()
	for p: Vector2 in pts:
		a.append(p.round())
		hi.append(p.round() + Vector2.UP)
	draw_polyline(a, VINE_DARK, 5.0)
	draw_polyline(a, VINE_MID, 3.0)
	draw_polyline(hi, VINE_HI, 1.0)


# ---------------- stand-in rubble walls (vine routing obstacles) ----------------

func _draw_creep(f: Dictionary, reveal: bool) -> void:
	super._draw_creep(f, reveal)
	if legacy_view or viewing_garden or s5() == null:
		return
	draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	for w: Array in s5().walls(f):
		var r := Rect2(Vector2(w[0], w[1]), Vector2(float(w[2]) - float(w[0]), float(w[3]) - float(w[1])))
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color("101f24"))
		draw_rect(r, Color("26363b"))
		for y in range(2, int(r.size.y) - 1, 8):
			var wd: int = int(r.size.x) - 3
			draw_rect(Rect2(r.position + Vector2(1, y), Vector2(wd, 1)), Color("43565b"))
			var j0: int = 5 if (y / 8) % 2 == 0 else 11
			for x in range(j0, wd, 13):
				draw_rect(Rect2(r.position + Vector2(x, y + 1), Vector2(1, 6)), Color("1b2a2e"))
	draw_set_transform(Vector2.ZERO)


# ---------------- prototype test keys (review build only) ----------------
## V: cycle the Long Vine rank 0-3 for free (test only; the upgrade grid still buys it normally)
## C: drop a test corpse (rat / roach alternately) at the mouse
## X: release Albi's current claim before the swallow (interruption test)

var _test_kind: String = "roach"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and sim != null and sim.phase == "play" and not viewing_garden:
		var s: RtSim5 = s5()
		match event.keycode:
			KEY_V:
				s.ranks["long_vine"] = (s.rank("long_vine") + 1) % 4
				s._apply_upgrades(false)
				s._flag_bodies(s.fl())
				hud.flash_note("TEST  /  LONG VINE %d  /  %s" % [s.rank("long_vine"), s.effect_text("long_vine").to_upper()])
				return
			KEY_C:
				_test_kind = "rat" if _test_kind == "roach" else "roach"
				var at: Vector2 = G(get_global_mouse_position())
				var e: Dictionary = s.spawn_at(_test_kind, at)
				e["path_to"] = at
				var b: Dictionary = s._kill(s.fl(), e, "test")
				b["pos"] = at
				hud.flash_note("TEST  /  %s CORPSE  /  %s" % [_test_kind.to_upper(), String(b.get("rv", "?")).to_upper()])
				return
			KEY_X:
				if s.meal.is_empty():
					hud.flash_note("TEST  /  NOTHING CLAIMED")
				else:
					s.release_meal("test key")
					hud.flash_note("TEST  /  CLAIM RELEASED")
				return
	super._unhandled_input(event)
