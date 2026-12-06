extends "res://scripts/rt/integration/integration_game.gd"
## Albi Must Eat redesign v2 (branch redesign-continuous-v1). Rules: RtSim2 (scripts/rt/v2/rt_sim2.gd,
## data/rt_balance_v2.json). Presentation keeps the approved integration layer (B1F v6, Palette C, 50 degree
## view, 480 x 270 native at exact x2, feed runtime v2, botanical HUD, Jersey 15) and adds:
##   - the real common sprout: seedling stages -> wake -> combat set driven by its own plant_bite /
##     hit_plant / plant_dead events (no Gulper stand-in);
##   - Suncabbage clip set (idle / absorb on each sunlight transfer / hurt / death);
##   - labelled procedural stand-ins for Tank forms, Needle, Dew Cup, Mana Wick, Nursery Bulb, Heartbud;
##   - branching supply vines (VineNet), gold pulses on real transfers, a visible gap at a severed link;
##   - threat cue: a red tether and "!" on any plant an enemy has chosen over the heart;
##   - pipe drops / puddle level on B1F, the dungeon-energy deposit on B2F;
##   - F8 save / F9 load (test save), F10 reset the test hive.

const SC := "res://art/suncabbage_v1/"
const APPROVED_ART: Array = ["sprout", "suncabbage"]  # species drawn with approved / review-candidate kits
const VINE := Color("587a3a")
const VINE_LIGHT := Color("8eae56")
const VINE_WITHER := Color("7a5a3a")
const THREAT := Color("d0604a")

var vines: Dictionary = {}  # floor id -> VineNet
var links_mem: Dictionary = {}  # floor id -> {child id: parent id} last seen connected
var pulses: Array = []  # {floor, path: PackedVector2Array (native), t0, kind}
var drips: Array = []  # {t0, to: Vector2 ground, caught}
var sc_state: Dictionary = {}  # suncabbage id -> {clip, t0}
var plant_deaths: Array = []  # {floor, pos, species, t0}
var hb_tex: ImageTexture
var floor_tex: Dictionary = {}
var v2log: Array = []  # {t, what, ...} for headless checks


func _ready() -> void:
	clips["sc_idle"] = {"path": SC + "idle.png", "frames": 16, "fps": 10.0, "loop": true}
	clips["sc_absorb"] = {"path": SC + "absorb.png", "frames": 17, "fps": 12.5, "loop": false}
	clips["sc_hurt"] = {"path": SC + "hurt.png", "frames": 17, "fps": 40.0, "loop": false}
	clips["sc_death"] = {"path": SC + "death.png", "frames": 17, "fps": 20.0, "loop": false}
	floor_tex = {"b1f": load("res://art/env_b1f_v6/floors/b1/01_floor.png"), "b2f": load("res://art/env_three_floors_v1/floors/b2/01_floor.png"),
			"b3f": load("res://art/env_three_floors_v1/floors/b3/01_floor.png")}
	hb_tex = _make_heartbud()
	super._ready()


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = RedesignHud.new(self, ui)
	overlay = PanelContainer.new()
	overlay.visible = false
	overlay_box = VBoxContainer.new()
	overlay.add_child(overlay_box)


func _cfg_v2() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RtSim2.DATA_V2))


func _load_hive() -> Dictionary:
	var p: String = String(_cfg_v2()["persist_path"])
	if not FileAccess.file_exists(p):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


func new_run(_inherited: Dictionary) -> void:
	super.new_run({})
	var sd: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else int(Time.get_ticks_usec() % 100000)
	sim = RtSim2.new({}, sd, _load_hive())
	bridge = FeedV2Bridge.new("vine", native)
	vw = bridge.rt.view()
	vines.clear()
	links_mem.clear()
	pulses.clear()
	drips.clear()
	sc_state.clear()
	plant_deaths.clear()
	sprout_state.clear()
	woke_at.clear()
	walked.clear()
	last_pos.clear()
	lost_shown = false
	_refresh_ui()


func shown_floor() -> Dictionary:
	return sim.garden() if viewing_garden else sim.fl()


# ---------------- loop: every floor keeps simulating (also while the garden is on screen) ----------------

func _process(delta: float) -> void:
	if sim == null:
		return
	_selftest(delta)
	if not paused and sim.phase == "play":
		acc += minf(delta, 0.1) * speed
		var n: int = 0
		while acc >= 1.0 / 60.0 and n < 16:  # 77.61: room for x4 at 30 fps
			acc -= 1.0 / 60.0
			n += 1
			sim_tick()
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


## One fixed 1/60 s step with all presentation bookkeeping (also used by the headless checks).
func sim_tick() -> void:
	var before: int = sim.events.size()
	sim.step(1.0 / 60.0)
	var fresh: Array = sim.events.slice(before)
	var cur_id: String = sim.fl()["id"]
	var here: Array = fresh.filter(func(e: Dictionary) -> bool: return String(e.get("floor", cur_id)) == cur_id)
	vw = bridge.update(sim, here)
	for e: Dictionary in fresh:
		if e["fx"] == "grown":
			woke_at[int(e["id"])] = sim.t
	_sprout_events(fresh)
	_v2_events(fresh)
	_walk_track()
	env.step(1.0 / 60.0)
	_env_impacts(here)


func _walk_track() -> void:
	var f: Dictionary = shown_floor()
	for e: Dictionary in f["enemies"]:
		var id: int = int(e["id"])
		var p: Vector2 = native(e["pos"])
		if last_pos.has(id):
			walked[id] = float(walked.get(id, 0.0)) + p.distance_to(last_pos[id])
		last_pos[id] = p


func _toggle_garden() -> void:
	super._toggle_garden()
	walked.clear()
	last_pos.clear()


func _consume_events() -> void:
	var sid: String = shown_floor()["id"]
	var keep: Array = []
	for e: Dictionary in sim.events:
		match String(e["fx"]):
			"heartbud_dead":
				hud.flash_note("%s HEARTBUD LOST  /  SUPPLY CUT" % String(e["floor"]).to_upper())
			"stability_done":
				hud.flash_note("STABILITY HELD" if e["ok"] else "STABILITY FAILED")
			"evolved":
				if String(e.get("floor", sid)) == sid:
					_float(e["pos"] + Vector2(0, -90), "becomes %s" % String(sim.cfg["plants"][e["species"]]["label"]), GOLD)
			"plant_bite":
				if String(e.get("floor", sid)) == sid:
					fx.append({"kind": "bite", "pos": e["pos"], "t": 0.0, "life": 0.25})
			"threat":
				if String(e.get("floor", sid)) == sid:
					v2log.append({"t": sim.t, "what": "threat", "id": e["id"], "floor": e["floor"]})
		if String(e.get("floor", sid)) == sid:
			keep.append(e)
	sim.events = keep
	var vg: bool = viewing_garden
	viewing_garden = false  # the base class drops every event while a garden is shown; ours are already filtered
	super._consume_events()
	viewing_garden = vg


func _v2_events(evs: Array) -> void:
	for e: Dictionary in evs:
		match String(e["fx"]):
			"transfer":
				var f: Dictionary = _floor_by_id(String(e["floor"]))
				var path: PackedVector2Array = _supply_path(f, int(e["id"]))
				if path.size() >= 2:
					pulses.append({"floor": e["floor"], "path": path, "t0": sim.t, "kind": e["kind"]})
				v2log.append({"t": sim.t, "what": "pulse", "id": e["id"], "kind": e["kind"], "drawn": path.size() >= 2})
				var c: Dictionary = sim.plant_by_id(f, int(e["id"]))
				if not c.is_empty() and c["species"] == "suncabbage":
					_sc_play(int(e["id"]), "sc_absorb")
			"drip_fall":
				drips.append({"t0": sim.t, "to": Vector2(sim.cfg["water"]["puddle"][0], sim.cfg["water"]["puddle"][1]), "caught": false})
			"drip_caught":
				var c2: Dictionary = sim.plant_by_id(_floor_by_id("b1f"), int(e["id"]))
				drips.append({"t0": sim.t, "to": c2.get("pos", Vector2.ZERO), "caught": true})
	pulses = pulses.filter(func(p: Dictionary) -> bool: return sim.t - float(p["t0"]) < 1.0)
	drips = drips.filter(func(d: Dictionary) -> bool: return sim.t - float(d["t0"]) < 0.7)


func _floor_by_id(id: String) -> Dictionary:
	for f: Dictionary in sim.floors:
		if f["id"] == id:
			return f
	return {}


# ---------------- plants: the real sprout and its lineage ----------------

func _is_sprout_host(c: Dictionary) -> bool:
	return float(c["grow"]) >= 1.0 and not c["species"] in ["suncabbage", "bulb"]


func _sprout_events(evs: Array) -> void:
	for e: Dictionary in evs:
		match String(e["fx"]):
			"plant_bite":
				_sprout_play(int(e["id"]), attack_clip)
			"spit":
				if e.has("id"):
					_sprout_play(int(e["id"]), attack_clip)
			"hit_plant":
				var c: Dictionary = sim.plant_by_id(_floor_by_id(String(e.get("floor", sim.fl()["id"]))), int(e["id"]))
				if c.is_empty():
					continue  # the killing hit: plant_dead handles it
				if c["species"] == "suncabbage":
					_sc_play(int(c["id"]), "sc_hurt")
				elif float(c["grow"]) >= 1.0:
					_sprout_play(int(c["id"]), "hurt")
			"plant_dead":
				plant_deaths.append({"floor": e["floor"], "pos": e["pos"], "species": e.get("species", "sprout"), "t0": sim.t, "id": e["id"]})
				sprout_log.append({"t": sim.t, "id": e["id"], "what": "death"})
				sprout_state.erase(int(e["id"]))
				sc_state.erase(int(e["id"]))
	plant_deaths = plant_deaths.filter(func(d: Dictionary) -> bool: return sim.t - float(d["t0"]) < 8.0)


func _sc_play(id: int, clip: String) -> void:
	var st: Dictionary = sc_state.get(id, {"clip": "sc_idle", "t0": 0.0})
	var cur: String = _sc_current(st)
	if clip == "sc_absorb" and cur != "sc_idle":
		return  # absorb never interrupts a hurt or a running absorb
	sc_state[id] = {"clip": clip, "t0": sim.t}
	sprout_log.append({"t": sim.t, "id": id, "what": clip})


func _sc_current(st: Dictionary) -> String:
	var clip: String = st["clip"]
	if clip == "sc_idle":
		return clip
	var c: Dictionary = clips[clip]
	return clip if sim.t - float(st["t0"]) < float(c["frames"]) / float(c["fps"]) else "sc_idle"


func sc_view(id: int) -> Array:
	var st: Dictionary = sc_state.get(id, {"clip": "sc_idle", "t0": 0.0})
	var cur: String = _sc_current(st)
	if cur == "sc_idle":
		return ["sc_idle", _clip_frame("sc_idle", sim.t + id * 0.37)]
	return [cur, _clip_frame(cur, sim.t - float(st["t0"]))]


const TINT: Dictionary = {
	"tank": Color(0.86, 1.0, 0.8), "tank_pads": Color(0.75, 1.08, 0.62), "tank_hook": Color(1.0, 0.92, 0.78), "tank_jaws": Color(1.12, 0.95, 0.85),
	"needle": Color(1.0, 1.0, 0.82), "dewcup": Color(0.75, 0.95, 1.2), "manawick": Color(1.0, 0.8, 1.25), "bulb": Color(1.2, 0.9, 1.0),
}
const SCALE: Dictionary = {"tank": 1.15, "tank_pads": 1.3, "tank_hook": 1.25, "tank_jaws": 1.25, "bulb": 0.9}


func _plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	if legacy_view:
		return super._plant_sprite(c, end)
	var grow: float = float(c["grow"])
	var id: int = int(c["id"])
	var sp: String = c["species"]
	var t2: Texture2D
	if grow < 1.0:
		var stage: int = clampi(int(grow * 4.0), 0, 3) + 1
		t2 = _atlas(SPROUT + "stage%d_sleep/atlas.png" % stage, posmod(int((sim.t + id * 0.37) / 0.1), 16))
	elif sp == "sprout" and woke_at.has(id) and sim.t - float(woke_at[id]) < WAKE_LEN:
		t2 = _atlas(SPROUT + "wake/atlas.png", mini(16, int((sim.t - float(woke_at[id])) / 0.05)))
	elif sp == "suncabbage":
		var v: Array = sc_view(id)
		t2 = _sprout_tex(v[0], v[1])
	elif sp == "bulb":
		t2 = _atlas(SPROUT + "stage4_sleep/atlas.png", posmod(int((sim.t + id * 0.37) / 0.1), 16))
	else:
		var v2: Array = sprout_view(id)
		t2 = _sprout_tex(v2[0], v2[1])
	var sc: float = float(SCALE.get(sp, 1.0)) if grow >= 1.0 else 1.0
	var mod: Color = TINT.get(sp, Color(1, 1, 1)) if grow >= 1.0 or sp == "bulb" else Color(1, 1, 1)
	if end["end"] == "source":
		var p2: float = float(c["graft"]["p"])
		mod = mod.lerp(Color(0.75, 0.48, 0.22), minf(1.0, p2 * 1.6))
		sc *= 1.0 - 0.3 * p2
	elif end["end"] == "dest":
		sc *= 0.3 + 0.7 * float(c["graft"]["p"])
	return {"tex": t2, "rect": Rect2(-SPROUT_ANCHOR * S, Vector2(80, 56) * S), "mod": mod,
			"xf": Transform2D(0.0, Vector2(sc, sc), 0.0, P(end["pos"]))}


## Captions: stand-in forms are always labelled; approved art (sprout, Suncabbage) only when selected or
## while placing, so a busy garden stays readable.
func _plant_caption(c: Dictionary) -> String:
	var sp: String = c["species"]
	if (sp in APPROVED_ART or float(c["grow"]) < 1.0) and selected != int(c["id"]) and mode == "":
		return ""
	if float(c["grow"]) < 1.0:
		return "seedling" if sp != "bulb" else "bulb (stand-in)"
	var l: String = String(sim.cfg["plants"][sp]["label"])
	return l if sp in APPROVED_ART else l + " (stand-in)"


func _draw_plant_end(c: Dictionary, end: Dictionary) -> void:
	super._draw_plant_end(c, end)
	if legacy_view or float(c["grow"]) < 1.0:
		return
	# stand-in marks so a placeholder form reads at a glance (labelled; no new art)
	var p: Vector2 = P(end["pos"])
	_standin_marks(c, p)
	if c["absorb_kind"] != "" and float(c["absorbed"]) > 0.0:
		var need: float = float(sim.cfg["branches"][c["absorb_kind"]]["cost"])
		var col: Color = Color(1.0, 0.85, 0.35) if c["absorb_kind"] == "suncabbage" else Color(0.75, 0.5, 1.0)
		draw_arc(p + Vector2(0, -30), 30, -PI / 2, -PI / 2 + TAU * float(c["absorbed"]) / need, 20, col, 3)


func _standin_marks(c: Dictionary, p: Vector2) -> void:
	match String(c["species"]):
		"tank", "tank_pads", "tank_hook", "tank_jaws":
			draw_arc(p + Vector2(0, -26), 34, PI * 1.1, PI * 1.9, 12, Color("a8c76b"), 5)
			if c["species"] == "tank_pads":
				for k in 3:
					draw_circle(p + Vector2(-30 + k * 30, -64), 9, Color("7fa04c"))
			elif c["species"] == "tank_hook":
				draw_arc(p + Vector2(26, -60), 12, -PI * 0.5, PI * 0.8, 8, Color("e5ddae"), 4)
			elif c["species"] == "tank_jaws":
				for k in 4:
					draw_line(p + Vector2(-18 + k * 12, -70), p + Vector2(-12 + k * 12, -56), Color("e5ddae"), 3)
		"needle":
			for k in 3:
				draw_line(p + Vector2(-10 + k * 10, -70), p + Vector2(-14 + k * 14, -96), Color("e5ddae"), 3)
		"dewcup":
			draw_arc(p + Vector2(0, -78), 16, 0, PI, 10, Color("7fb8c8"), 5)
		"manawick":
			draw_circle(p + Vector2(0, -88), 7 + 2 * sin(sim.t * 4.0), Color(0.75, 0.5, 1.0, 0.8))
		"bulb":
			draw_circle(p + Vector2(0, -40), 14, Color(0.9, 0.6, 0.75, 0.55))


func _draw_sprout_deaths() -> void:
	var sid: String = shown_floor()["id"]
	for d: Dictionary in plant_deaths:
		if String(d["floor"]) != sid:
			continue
		var clip: String = "sc_death" if d["species"] == "suncabbage" else "death"
		var age: float = sim.t - float(d["t0"])
		var p: Vector2 = P(d["pos"])
		draw_set_transform(p, 0.0, Vector2.ONE)
		draw_texture_rect(_sprout_tex(clip, _clip_frame(clip, age)), Rect2(-SPROUT_ANCHOR * S, Vector2(80, 56) * S), false, Color(1, 1, 1, clampf(8.0 - age, 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO)


# ---------------- Heartbud (procedural stand-in, 77.31 concept: a cute flower at Albi's seam) ----------------

func _make_heartbud() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var stem := Color("587a3a")
	var leaf := Color("8eae56")
	var petal := Color("e79aa8")
	var petal_d := Color("b86a7e")
	var core := Color("e5c86a")
	for y in range(18, 30):
		img.set_pixel(16, y, stem)
	for p: Vector2i in [Vector2i(13, 24), Vector2i(14, 24), Vector2i(14, 23), Vector2i(15, 23), Vector2i(18, 22), Vector2i(19, 22), Vector2i(19, 21), Vector2i(20, 21)]:
		img.set_pixelv(p, leaf)
	for k in 5:
		var c: Vector2 = Vector2(16, 12) + Vector2.from_angle(-PI / 2 + TAU * k / 5.0) * 5.0
		for y in range(-3, 4):
			for x in range(-3, 4):
				if x * x + y * y <= 8:
					img.set_pixel(int(c.x) + x, int(c.y) + y, petal if y < 1 else petal_d)
	for p2: Vector2i in [Vector2i(15, 11), Vector2i(17, 11), Vector2i(14, 12), Vector2i(15, 12), Vector2i(16, 12), Vector2i(17, 12), Vector2i(18, 12), Vector2i(15, 13), Vector2i(16, 13), Vector2i(17, 13), Vector2i(16, 14)]:
		img.set_pixelv(p2, core)  # a little heart in the middle
	return ImageTexture.create_from_image(img)


func _heart_sprite(f: Dictionary) -> Dictionary:
	if legacy_view or not f["garden"]:
		return super._heart_sprite(f)
	var alive: bool = not f["heartbud"].is_empty() and float(f["heartbud"]["hp"]) > 0.0
	var mod: Color = Color(1, 1, 1) if alive else Color(0.55, 0.45, 0.35, 0.8)
	return {"tex": hb_tex, "rect": Rect2(P(f["heart"]) - Vector2(16, 30) * S, Vector2(32, 32) * S), "mod": mod, "xf": Transform2D.IDENTITY}


func _draw_heart(f: Dictionary) -> void:
	if legacy_view or not f["garden"]:
		super._draw_heart(f)
		return
	var hs: Dictionary = _heart_sprite(f)
	_shadow(f["heart"], 30)
	draw_texture_rect(hs["tex"], hs["rect"], false, hs["mod"])
	var hb: Dictionary = f["heartbud"]
	var p: Vector2 = P(f["heart"])
	var fr: float = float(hb["hp"]) / float(hb["max_hp"])
	draw_rect(Rect2(p + Vector2(-30, 14), Vector2(60, 6)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(p + Vector2(-30, 14), Vector2(60 * fr, 6)), FRESH if fr > 0.5 else Color(1, 0.4, 0.3))
	var cap: String = "Heartbud (stand-in)" if fr > 0.0 else "Heartbud lost"
	draw_string_outline(font, p + Vector2(-110, 50), cap, HORIZONTAL_ALIGNMENT_CENTER, 220, WORLD_LABEL, 6, Color(0, 0, 0, 0.8))
	draw_string(font, p + Vector2(-110, 50), cap, HORIZONTAL_ALIGNMENT_CENTER, 220, WORLD_LABEL, GOLD)


# ---------------- vines ----------------

func _vine_net(f: Dictionary) -> VineNet:
	if not vines.has(f["id"]):
		vines[f["id"]] = VineNet.new(floor_tex.get(f["id"]))
	return vines[f["id"]]


## native endpoint of a supply node (0 = the heart's seam)
func _node_native(f: Dictionary, id: int) -> Vector2:
	if id == 0:
		return native(f["heart"]) + Vector2(0, -2)
	var c: Dictionary = sim.plant_by_id(f, id)
	if c.is_empty():
		return Vector2(-1, -1)
	var pos: Vector2 = c["pos"] if c["graft"].is_empty() or float(c["graft"]["p"]) < 0.5 else c["graft"]["to"]
	return native(pos)


func _route(f: Dictionary, child: int, parent: int) -> Dictionary:
	return _vine_net(f).route("%d>%d" % [child, parent], _node_native(f, child), _node_native(f, parent), sim.t)


func _supply_path(f: Dictionary, id: int) -> PackedVector2Array:
	var tree: Dictionary = v2().supply_tree(f)
	var out := PackedVector2Array()
	var cur_id: int = id
	var guard: int = 0
	while tree.has(cur_id) and guard < 32:
		guard += 1
		out.append_array(_route(f, cur_id, int(tree[cur_id]))["pts"])
		cur_id = int(tree[cur_id])
	return out


func _draw_roots(f: Dictionary) -> void:
	if legacy_view:
		super._draw_roots(f)
		return
	var tree: Dictionary = v2().supply_tree(f)
	var mem: Dictionary = links_mem.get(f["id"], {})
	var alive: Dictionary = {}
	for c: Dictionary in f["plants"]:
		alive[int(c["id"])] = true
	for k in mem.keys():
		if not alive.has(int(k)):
			mem.erase(k)
			_vine_net(f).forget("%d>%d" % [int(k), int(mem.get(k, 0))])
	for k in tree.keys():
		mem[int(k)] = int(tree[k])
	links_mem[f["id"]] = mem
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	for child in mem.keys():
		var parent: int = int(mem[child])
		if parent != 0 and not alive.has(parent):
			continue
		var r: Dictionary = _route(f, int(child), parent)
		var severed: bool = not tree.has(child)
		_draw_vine(r, severed)
	# gold pulses on actual transfers
	for pu: Dictionary in pulses:
		if pu["floor"] != f["id"]:
			continue
		var path: PackedVector2Array = pu["path"]
		var u: float = clampf((sim.t - float(pu["t0"])) / 0.9, 0.0, 1.0)
		var idx: int = clampi(int(u * (path.size() - 1)), 0, path.size() - 1)
		var col: Color = Color("e5c86a") if pu["kind"] == "sun" else (Color(0.75, 0.55, 1.0) if pu["kind"] == "mana" else Color("9fd0dc"))
		draw_rect(Rect2(path[idx] - Vector2(1, 1), Vector2(2, 2)), col)
		if idx > 1:
			draw_rect(Rect2(path[idx - 2] - Vector2(0.5, 0.5), Vector2(1, 1)), Color(col.r, col.g, col.b, 0.6))
	draw_set_transform(Vector2.ZERO)


func _draw_vine(r: Dictionary, severed: bool) -> void:
	var pts: PackedVector2Array = r["pts"]
	if pts.size() < 2:
		return
	var grow: float = clampf((sim.t - float(r["born"])) / 0.8, 0.0, 1.0)
	var n: int = maxi(2, int(pts.size() * grow))
	var col: Color = VINE_WITHER if severed else VINE
	var gap0: int = pts.size() / 2 - 3
	var gap1: int = pts.size() / 2 + 3
	for i in range(1, n):
		if severed and i >= gap0 and i <= gap1:
			continue  # the visible break in a cut link
		var w: float = 1.0 if i < 3 or i > n - 3 else 2.0  # 2 px stem, 1 px tips
		draw_rect(Rect2(pts[i] - Vector2(w * 0.5, w * 0.5), Vector2(w, w)), col)
	if not severed:
		for lf: Dictionary in r["leaves"]:
			var i2: int = int(lf["i"])
			if i2 >= n:
				continue
			var d: Vector2 = lf["dir"]
			var side: Vector2 = Vector2(-d.y, d.x) * float(lf["side"])
			draw_rect(Rect2((pts[i2] + side * 1.5).floor(), Vector2(1, 1)), VINE_LIGHT)
			draw_rect(Rect2((pts[i2] + side * 2.5 + d).floor(), Vector2(1, 1)), VINE_LIGHT)


# ---------------- floor overlays: lit patches, water, deposit, threats ----------------

func _draw_creep(f: Dictionary, reveal: bool) -> void:
	super._draw_creep(f, reveal)
	if legacy_view:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	if f["id"] == "b1f" and (reveal or selected >= 0):
		for poly: Array in sim.cfg["sun"]["patches_native"]:
			var pts := PackedVector2Array()
			for q: Array in poly:
				pts.append(Vector2(q[0], q[1]))
			pts.append(pts[0])
			draw_polyline(pts, Color(1.0, 0.85, 0.35, 0.8), 1.0)
	if f["id"] == "b1f":
		var w: Dictionary = sim.cfg["water"]
		var pipe: Vector2 = native(Vector2(w["pipe"][0], w["pipe"][1]))
		draw_rect(Rect2(pipe + Vector2(-4, -3), Vector2(8, 3)), Color("3c4f4c"))
		draw_rect(Rect2(pipe + Vector2(-3, 0), Vector2(6, 1)), Color("9fd0dc"))
		for d: Dictionary in drips:
			var u: float = clampf((sim.t - float(d["t0"])) / 0.6, 0.0, 1.0)
			var to: Vector2 = native(d["to"]) if not d["caught"] else native(d["to"]) + Vector2(0, -20)
			var at: Vector2 = pipe.lerp(to, u) if not d["caught"] else pipe.lerp(to, u)
			draw_rect(Rect2(at.floor(), Vector2(1, 2)), Color("9fd0dc"))
	if f["id"] == "b2f":
		for dep: Array in sim.cfg["mana"]["deposits"].get("b2f", []):
			var c: Vector2 = native(Vector2(dep[0], dep[1]))
			var r: float = float(dep[2]) / 4.0
			for k in 3:
				draw_circle(c, r * (1.0 - k * 0.3), Color(0.6, 0.4, 0.9, 0.10 + 0.05 * sin(sim.t * 2.0 + k)))
	draw_set_transform(Vector2.ZERO)
	if f["id"] == "b1f":
		var w2: Dictionary = sim.cfg["water"]
		var pz: Vector2 = P(Vector2(w2["puddle"][0], w2["puddle"][1]))
		var txt: String = "puddle %d/%d" % [int(f["puddle"]), int(w2["puddle_cap"])]
		draw_string_outline(font, pz + Vector2(-80, 44), txt, HORIZONTAL_ALIGNMENT_CENTER, 160, WORLD_LABEL - 4, 5, Color(0, 0, 0, 0.7))
		draw_string(font, pz + Vector2(-80, 44), txt, HORIZONTAL_ALIGNMENT_CENTER, 160, WORLD_LABEL - 4, Color("9fd0dc"))
	if f["id"] == "b2f":
		for dep2: Array in sim.cfg["mana"]["deposits"].get("b2f", []):
			var pd: Vector2 = P(Vector2(dep2[0], dep2[1]))
			draw_string_outline(font, pd + Vector2(-110, 60), "dungeon energy", HORIZONTAL_ALIGNMENT_CENTER, 220, WORLD_LABEL - 4, 5, Color(0, 0, 0, 0.7))
			draw_string(font, pd + Vector2(-110, 60), "dungeon energy", HORIZONTAL_ALIGNMENT_CENTER, 220, WORLD_LABEL - 4, Color(0.8, 0.65, 1.0))


func _draw() -> void:
	super._draw()
	if sim == null or legacy_view:
		return
	var f: Dictionary = shown_floor()
	# threat cue: every enemy that chose a plant over the heart gets a tether and a "!"
	for e: Dictionary in f["enemies"]:
		var tg: Dictionary = e.get("tgt", {})
		if tg.get("kind", "") != "plant":
			continue
		var c: Dictionary = sim.plant_by_id(f, int(tg["id"]))
		if c.is_empty():
			continue
		var a: Vector2 = P(e["pos"]) + Vector2(0, -20)
		var b: Vector2 = P(tg["pos"]) + Vector2(0, -40)
		draw_dashed_line(a, b, Color(THREAT.r, THREAT.g, THREAT.b, 0.75), 3.0, 12.0)
		draw_string_outline(font, b + Vector2(-20, -70), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 44, 8, Color.BLACK)
		draw_string(font, b + Vector2(-20, -70), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 44, THREAT)


func _draw_ghost(f: Dictionary) -> void:
	if mode != "plant" or legacy_view:
		if mode == "graft":
			super._draw_ghost(f)
		return
	var why: String = sim.why_not_spot(f, mouse)
	if why == "":
		why = (sim as RtSim2).why_not_plant(plant_species)
	var ok: bool = why == ""
	var col: Color = Color(0.5, 1.0, 0.5, 0.55) if ok else Color(1.0, 0.4, 0.35, 0.55)
	_ground_circle(mouse, float(sim.cfg["creep"]["footprint"]), col)
	draw_set_transform(P(mouse), 0.0, Vector2.ONE)
	draw_texture_rect(_atlas(SPROUT + "stage1_sleep/atlas.png", 0), Rect2(-SPROUT_ANCHOR * S, Vector2(80, 56) * S), false, Color(1, 1, 1, 0.6))
	draw_set_transform(Vector2.ZERO)
	if plant_species == "sprout":
		_ground_arc(mouse, float(sim.cfg["plants"]["sprout"]["reach"]), Color(col.r, col.g, col.b, 0.4), 2)
	var hint: String = why
	if ok and (sim as RtSim2).is_lit(f, mouse):
		hint = "sunlit: can become a Suncabbage"
	elif ok and (sim as RtSim2).on_deposit(f, mouse):
		hint = "deposit: can become a Mana Wick"
	elif ok and (sim as RtSim2).near_water(f, mouse) != "":
		hint = "near water: Dew Cup spot"
	if hint != "":
		var pm: Vector2 = P(mouse)
		draw_string_outline(font, pm + Vector2(-170, 64), hint, HORIZONTAL_ALIGNMENT_CENTER, 340, WORLD_LABEL - 2, 6, Color.BLACK)
		draw_string(font, pm + Vector2(-170, 64), hint, HORIZONTAL_ALIGNMENT_CENTER, 340, WORLD_LABEL - 2, Color(1, 0.7, 0.6) if not ok else Color(1.0, 0.88, 0.5))


# ---------------- garden panel, wipe, save / load ----------------

func _show_garden_panel(_g: Dictionary, _sel: Dictionary) -> void:
	hud.overlay.visible = false  # the floor island and inspector cover the garden view in v2


func _show_lost() -> void:
	lost_shown = true
	var s2: RtSim2 = sim as RtSim2
	var h: Dictionary = s2.hive_snapshot()
	hud.clear_overlay()
	var w: float = 300.0
	hud.olabel("EVERY UNDERGROUND LINK IS DOWN", 10, BotanicalHud.HEALTH_LOW, w)
	hud.olabel("True Albi is safe upstairs. The Mage carries a cutting below and replants him.", 8, BotanicalHud.CREAM, w)
	hud.olabel("Hive kept: bite %d, rind %d, aggro %d, sunlight %.1f, dungeon energy %.1f, water %d." % [int(h["bite"]), int(h["rind"]), int(h["aggro"]), float(h["sun"]), float(h["mana"]), int(h["water"])], 8, BotanicalHud.GREEN, w)
	hud.olabel("Run mutations reset: food, plants, grafts, floors. (Cuttings and golden knots are not part of v2.)", 8, BotanicalHud.MUTED, w)
	hud.obutton("THE MAGE REPLANTS ALBI", func() -> void: _replant(h), w)
	hud.show_overlay(Rect2(83, 60, w + 14, 0))


func _replant(h: Dictionary) -> void:
	var p: String = String(sim.cfg["persist_path"])
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var fa := FileAccess.open(p, FileAccess.WRITE)
	fa.store_string(JSON.stringify(h))
	fa.close()
	hud.overlay.visible = false
	new_run({})


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var s2: RtSim2 = sim as RtSim2
		match event.keycode:
			KEY_F8:
				s2.save_to(String(sim.cfg["save_path"]))
				hud.flash_note("SAVED  /  TEST SAVE")
				return
			KEY_F9:
				if s2.load_from(String(sim.cfg["save_path"])):
					_after_load()
					hud.flash_note("LOADED  /  TEST SAVE")
				else:
					hud.flash_note("NO TEST SAVE YET")
				return
			KEY_F10:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(String(sim.cfg["persist_path"])))
				hud.flash_note("TEST HIVE RESET  /  NEXT RUN")
				return
	super._unhandled_input(event)


func _after_load() -> void:
	bridge = FeedV2Bridge.new("vine", native)
	vw = bridge.rt.view()
	sprout_state.clear()
	sc_state.clear()
	plant_deaths.clear()
	pulses.clear()
	drips.clear()
	vines.clear()
	links_mem.clear()
	walked.clear()
	last_pos.clear()
	fx.clear()
	mode = ""
	selected = -1
	viewing_garden = false
	lost_shown = sim.phase != "play"
	acc = 0.0
	_refresh_ui()


func v2() -> RtSim2:
	return sim as RtSim2
