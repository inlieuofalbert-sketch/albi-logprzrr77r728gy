extends Node2D
## 77.81 playtest: the grown-sprout evolutions in a small real-time B1F encounter, on RtSimForms (the live RtSim7
## rules + data/rt_forms_v12.json). Three core shooters (Needle, Thorn, Seed), three tanks (Bristle, Shield, Anchor),
## one Mender Bloom. Sprites are Will's concept canvases cut to native size (art/sprout_forms_v1); poses are driven
## by the sim (hand-cannon recoil per shot, healer ready / casting / recharging).
## Script: 0-5 s nobody hurt (the Mender waits) -> wave from the east -> wave from the far west (Seed range) ->
## mixed wave. H = player Nature Heal (unchanged). FORMS_SHOTS=<dir> saves frames; FORMS_LOG=<file> the heal log.

const NAT_CAM := Vector2(240, 135)
const SPR := "res://art/sprout_forms_v1/"
const ENV := "res://art/env_b1f_v6/floors/b1/"
const DT := 1.0 / 30.0
const COLORS := {"needle": Color(0.95, 0.92, 0.75), "thorn": Color(0.95, 0.35, 0.25), "seed": Color(1.0, 0.85, 0.3),
	"fan_needle": Color(0.95, 0.9, 0.5), "sap_lobber": Color(1.0, 0.65, 0.15), "piercing_burr": Color(0.7, 0.2, 0.3)}

var sim: RtSimForms
var tex: Dictionary = {}
var meta: Dictionary = {}
var anim: Dictionary = {}
var albi_tex: Texture2D
var albi_man: Dictionary
var t := 0.0
var frames := 0
var waves: Array = [[5.0, "e", [["rat", 4], ["roach", 3], ["drain_rat", 1]]], [14.0, "w", [["rat", 3], ["roach", 1]]],
	[23.0, "e", [["drain_rat", 2], ["roach", 3], ["rat", 2]]], [31.0, "w", [["rat", 2], ["drain_rat", 1]]]]
var fx: Array = []          # transient effects {kind, t, ...}
var recoil: Dictionary = {} # plant id -> [hand, time]
var heal_text: Array = []
var hud: Label
var log_label: Label
var shots_dir := ""
var end_t := 40.0
var plants_by: Dictionary = {}
var walk_ft: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shots_dir = OS.get_environment("FORMS_SHOTS")
	meta = JSON.parse_string(FileAccess.get_file_as_string(SPR + "forms.json"))
	for k in meta:
		tex[k] = load(SPR + k + ".png")
	for n in ["00_architecture", "01_floor", "02_foreground"]:
		tex[n] = load(ENV + n + ".png")
	anim = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	for vk: String in anim["vermin"]:
		tex["walk_" + vk] = load(String(anim["vermin"][vk]["actions"]["walk"]["atlas"]))
	albi_man = JSON.parse_string(FileAccess.get_file_as_string("res://art/albi_idles_v2/manifest.json"))
	albi_tex = load("res://art/albi_idles_v2/albi_cute_idles_v2_atlas.png")
	sim = RtSimForms.new({}, 21, {})
	var f: Dictionary = sim.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	sim.upkeep_left = 1e9
	sim.food = 999
	f["bulb_slots"] = int(f["bulb_slots"]) + 6   # test floor: room for 7 plants (as if two Nursery Bulbs had opened)
	for p: Array in [["seed", Vector2(186, 166)], ["needle", Vector2(226, 136)], ["thorn", Vector2(226, 198)], ["mender", Vector2(212, 168)],
			["bristle", Vector2(262, 138)], ["shield", Vector2(262, 196)], ["anchor", Vector2(270, 167)]]:
		_put(p[0], p[1])
	var cam := Camera2D.new()
	cam.zoom = Vector2(4, 4)
	cam.position = NAT_CAM
	add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(14, 8)
	_style(hud, 22)
	layer.add_child(hud)
	log_label = Label.new()
	log_label.position = Vector2(14, 860)
	_style(log_label, 19)
	layer.add_child(log_label)


func _style(l: Label, sz: int) -> void:
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)


func _put(species: String, nat: Vector2) -> void:
	var f: Dictionary = sim.fl()
	var why: String = sim.plant("sprout", sim.native_to_ground(nat))
	if why != "":
		push_warning("%s: %s" % [species, why])
		return
	var c: Dictionary = f["plants"][-1]
	c["grow"] = 1.0
	if species in ["thorn", "seed"]:
		sim._become(f, c, "needle")
	if species in ["bristle", "shield", "anchor"]:
		sim._become(f, c, "tank")
	sim._become(f, c, species)
	c["evolve_left"] = 0.0
	plants_by[int(c["id"])] = species


func nat(g: Vector2) -> Vector2:
	return Vector2(240.0 + (g.x - 960.0) / 4.0, 166.0 + (g.y - 650.0) * 0.766 / 4.0)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_H:
		var r: String = sim.nature_heal()
		heal_text.append("%.1f s  player Nature Heal %s" % [t, "cast" if r == "" else "refused: " + r])


func _process(_d: float) -> void:
	# fixed sim step so captures are deterministic
	t += DT
	frames += 1
	for w: Array in waves.duplicate():
		if t >= float(w[0]):
			waves.erase(w)
			_wave(String(w[1]), w[2])
	sim.events.clear()
	sim.step(DT)
	_read_events()
	fx = fx.filter(func(x: Dictionary) -> bool: return t - float(x["t"]) < float(x.get("life", 0.5)))
	queue_redraw()
	_hud()
	if shots_dir != "" and frames % 2 == 0:
		get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [shots_dir, frames / 2])
	if t >= end_t and shots_dir != "":
		var lf := OS.get_environment("FORMS_LOG")
		if lf != "":
			var fh := FileAccess.open(lf, FileAccess.WRITE)
			fh.store_string(JSON.stringify({"heal_log": sim.heal_log, "shots": sim.shot_log.size(), "stats": sim.stats,
				"plants": sim.fl()["plants"].map(func(c): return [c["species"], c["hp"], c["max_hp"]]), "albi": sim.albi["hp"], "ants": sim.get("ants").size() if sim.get("ants") != null else 0, "ant_log": sim.get("ant_log"), "muk_log": sim.get("muk_log")}))
		get_tree().quit()


func _wave(side: String, kinds: Array) -> void:
	var k := 0
	for pair: Array in kinds:
		for i in int(pair[1]):
			var y := 120.0 + float((k * 37) % 120)
			var x := 470.0 if side == "e" else 12.0
			var e: Dictionary = sim.spawn_at(String(pair[0]), sim.native_to_ground(Vector2(x + (k % 3) * (-8.0 if side == "e" else 8.0), y)))
			e["wander"] = false
			e["aware"] = true
			k += 1


func _read_events() -> void:
	for ev: Dictionary in sim.events:
		match String(ev["fx"]):
			"spit":
				if ev.has("hand"):
					recoil[int(ev["id"])] = [int(ev["hand"]), t]
					fx.append({"kind": "muzzle", "t": t, "pos": nat(ev["pos"]), "life": 0.08, "species": ev.get("species", "needle")})
			"pierce":
				recoil[int(ev["id"])] = [int(ev["hand"]), t]
				fx.append({"kind": "lane", "t": t, "a": nat(ev["pos"]), "b": nat(ev["to"]), "life": 0.15})
			"sap_splash":
				fx.append({"kind": "ring", "t": t, "pos": nat(ev["pos"]), "r": float(ev["radius"]) / 4.0, "col": Color(1, 0.65, 0.15), "life": 0.35})
			"thorns":
				fx.append({"kind": "spikes", "t": t, "pos": nat(ev["pos"]), "life": 0.25})
			"guarded":
				fx.append({"kind": "guard", "t": t, "id": int(ev["id"]), "ward": int(ev["ward"]), "life": 0.3})
			"mender_cast":
				fx.append({"kind": "pulse", "t": t, "id": int(ev["id"]), "life": 0.6})
				heal_text.append("%5.1f s  Mender CASTS on %s" % [t, _who(ev)])
			"mender_heal":
				fx.append({"kind": "plus", "t": t, "pos": nat(ev["pos"]), "life": 0.9, "amt": float(ev["amount"])})
				heal_text.append("%5.1f s    heal lands once (+%d) on release" % [t, int(ev["amount"])])
			"mender_ready":
				heal_text.append("%5.1f s  Mender charge back: READY" % t)
	if heal_text.size() > 9:
		heal_text = heal_text.slice(heal_text.size() - 9)


func _who(ev: Dictionary) -> String:
	if String(ev.get("kind", "")) == "albi":
		return "Albi"
	return String(sim.pc_of(String(plants_by.get(int(ev["target"]), "?"))).get("label", "?"))


func _hud() -> void:
	var m: Dictionary = {}
	for c: Dictionary in sim.fl()["plants"]:
		if String(c["species"]) == "mender":
			m = c
	var st := "gone"
	if not m.is_empty():
		st = sim.mender_state(m).to_upper()
		if st == "READY" and bool(m.get("waiting", false)):
			st = "READY - waiting (nobody nearby is hurt)"
		elif st == "RECHARGING":
			st = "RECHARGING %d%%" % int(float(m["charge"]) * 100.0)
	hud.text = "Sprout forms playtest   t %.1f s   Albi HP %d   pests %d   kills %d\nMender Bloom: %s" % [t, int(sim.albi["hp"]), sim.fl()["enemies"].size(), int(sim.stats["kills"]), st]
	log_label.text = "\n".join(heal_text)


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var f: Dictionary = sim.fl()
	draw_texture(tex["00_architecture"], Vector2.ZERO)
	draw_texture(tex["01_floor"], Vector2.ZERO)
	# anchor root zones + shield link (under everything)
	for c: Dictionary in f["plants"]:
		var p := nat(c["pos"])
		if String(c["species"]) == "anchor":
			_ellipse(p, float(sim.pc_of("anchor")["root_radius"]) / 4.0, Color(0.45, 0.7, 0.3, 0.10))
		if String(c["species"]) == "shield" and int(c.get("ward", -1)) >= 0:
			var w: Dictionary = sim.plant_by_id(f, int(c["ward"]))
			if not w.is_empty():
				_dashed(p + Vector2(0, -6), nat(w["pos"]) + Vector2(0, -6), Color(0.6, 0.95, 1.0, 0.55))
	# y-sorted actors
	var items: Array = []
	for c2: Dictionary in f["plants"]:
		items.append([nat(c2["pos"]).y, "plant", c2])
	for e: Dictionary in f["enemies"]:
		items.append([nat(e["pos"]).y, "mob", e])
	for b: Dictionary in f["bodies"]:
		items.append([nat(b["pos"]).y - 0.5, "body", b])
	items.append([166.0, "albi", {}])
	items.sort_custom(func(a: Array, b2: Array) -> bool: return float(a[0]) < float(b2[0]))
	for it: Array in items:
		match String(it[1]):
			"plant":
				_draw_plant(it[2])
			"mob":
				_draw_mob(it[2])
			"body":
				_draw_body(it[2])
			"albi":
				_draw_albi()
	# shots
	for sh: Dictionary in f["shots"]:
		var c3: Dictionary = sim.plant_by_id(f, int(sh["plant"]))
		var sp: String = String(c3.get("species", "needle"))
		var spd: float = float(sim.pc_of(sp).get("shot_speed", 650))
		var a: Vector2 = sh["from"]
		var to: Vector2 = sh["to"]
		if bool(sh.get("hit", true)):
			for e2: Dictionary in f["enemies"]:
				if int(e2["id"]) == int(sh["target"]):
					to = e2["pos"]
		var total: float = maxf(1.0, a.distance_to(to))
		var k: float = clampf(1.0 - float(sh["eta"]) * spd / total, 0.0, 1.0)
		var p2 := nat(a.lerp(to, k))
		if sh.has("splash"):
			p2.y -= sin(k * PI) * 18.0
			draw_circle(p2, 2.2, COLORS.get(sp, Color.WHITE))
		else:
			var dir := (nat(to) - nat(a)).normalized()
			var col: Color = COLORS.get(sp, Color.WHITE)
			var ln := 6.0 if sp == "seed" else 3.0
			draw_line(p2 - dir * ln, p2, col, 2.0 if sp == "seed" else 1.0)
	for x: Dictionary in fx:
		var age: float = (t - float(x["t"])) / float(x.get("life", 0.5))
		match String(x["kind"]):
			"muzzle":
				draw_circle(x["pos"], 2.5 * (1.0 - age), Color(1, 0.95, 0.7, 1.0 - age))
			"lane":
				draw_line(x["a"], x["b"], Color(0.9, 0.4, 0.5, 0.8 * (1.0 - age)), 2.0)
			"ring":
				_ring(x["pos"], float(x["r"]) * (0.5 + age * 0.5), Color(x["col"].r, x["col"].g, x["col"].b, 0.8 * (1.0 - age)))
			"spikes":
				for k2 in 6:
					var d := Vector2.from_angle(k2 * TAU / 6.0)
					draw_line(x["pos"] + d * 2.0, x["pos"] + d * (4.0 + age * 4.0), Color(1, 0.8, 0.4, 1.0 - age), 1.0)
			"guard":
				var s1: Dictionary = sim.plant_by_id(f, int(x["id"]))
				var s2: Dictionary = sim.plant_by_id(f, int(x["ward"]))
				if not s1.is_empty() and not s2.is_empty():
					draw_line(nat(s1["pos"]) + Vector2(0, -8), nat(s2["pos"]) + Vector2(0, -8), Color(0.6, 1.0, 1.0, 1.0 - age), 1.0)
			"pulse":
				var m: Dictionary = sim.plant_by_id(f, int(x["id"]))
				if not m.is_empty():
					_ring(nat(m["pos"]) + Vector2(0, -12), 4.0 + age * 30.0, Color(0.55, 1.0, 0.8, 0.9 * (1.0 - age)))
			"plus":
				var pp: Vector2 = x["pos"] + Vector2(0, -22 - age * 10)
				draw_string(ThemeDB.fallback_font, pp + Vector2(-6, 0), "+%d" % int(x["amt"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.55, 1.0, 0.75, 1.0 - age))
	draw_texture(tex["02_foreground"], Vector2.ZERO)


func _draw_plant(c: Dictionary) -> void:
	var sp: String = String(c["species"])
	var p := nat(c["pos"]).round()
	var key := sp
	var mod := Color.WHITE
	if sp == "mender":
		var st: String = sim.mender_state(c)
		key = "mender_cast" if st == "casting" else ("mender_ready" if st == "ready" else "mender_recharge")
	if not tex.has(key):
		return
	var tx: Texture2D = tex[key]
	var pv: Array = meta[key]["pivot"]
	var off := Vector2(0, 0)
	if recoil.has(int(c["id"])):
		var r: Array = recoil[int(c["id"])]
		var age := t - float(r[1])
		if age < 0.12:
			off.x = 1.0 if int(r[0]) == 0 else -1.0   # the firing hand kicks back
			off.y = 0.0
	_shadow(p, float(meta[key]["size"][0]) * 0.7)
	draw_texture(tx, p - Vector2(pv[0], pv[1]) + off, mod)
	if sp == "mender":
		var st2: String = sim.mender_state(c)
		var ch: float = float(c.get("charge", 1.0))
		if st2 == "recharging" and ch > 0.5:
			# petals reopening: the open-flower pose fades back in over the second half of the recharge
			draw_texture(tex["mender_ready"], p - Vector2(pv[0], pv[1]), Color(1, 1, 1, (ch - 0.5) * 2.0))
		var centre := p + Vector2(0, -12)
		if st2 == "ready":
			var a := 0.55 + 0.25 * sin(t * 3.0)
			draw_circle(centre, 3.2, Color(0.2, 1.0, 0.85, a * 0.5))
			draw_circle(centre, 1.6, Color(0.5, 1.0, 0.92, a))
	_hpbar(p + Vector2(0, -float(meta[key]["size"][1]) + float(pv[1]) - 4.0) * Vector2(1, 1) + Vector2(0, 0), float(c["hp"]) / maxf(1.0, float(c["max_hp"])), 18.0)


func _draw_mob(e: Dictionary) -> void:
	var kind: String = String(e["kind"])
	var vk: String = kind if anim["vermin"].has(kind) else ("rat" if kind.contains("rat") else "roach")
	var d: Dictionary = anim["vermin"][vk]
	var c: int = int(d["cell"][0])
	var p := nat(e["pos"]).round()
	var last: Vector2 = walk_ft.get(int(e["id"]), [p, 0.0, 0])[0]
	var ft: float = walk_ft.get(int(e["id"]), [p, 0.0, 0])[1]
	var row: int = walk_ft.get(int(e["id"]), [p, 0.0, 0])[2]
	var mv := p - last
	if mv.length() > 0.05:
		ft += DT
		row = posmod(int(round((fposmod(atan2(mv.y, mv.x) * 180.0 / PI, 360.0) - 90.0) / 45.0)), 8)
	walk_ft[int(e["id"])] = [p, ft, row]
	var fr := int(ft / 0.065) % int(d["actions"]["walk"]["frames"])
	var tx: Texture2D = tex["walk_" + vk]
	var sc := 1.25 if kind.begins_with("drain") else 1.0
	var mod := Color.WHITE
	if float(e.get("sap", 0.0)) > 0.0:
		mod = Color(1.0, 0.8, 0.45)
	elif bool(e.get("slowed", false)):
		mod = Color(0.75, 1.0, 0.7)
	if kind.begins_with("drain"):
		mod = mod * Color(0.8, 0.85, 0.95)
	_shadow(p, 12.0 * sc)
	var piv := Vector2(d["pivot"][0], d["pivot"][1]) * sc
	draw_texture_rect_region(tx, Rect2(p - piv, Vector2(c, c) * sc), Rect2(fr * c, row * c, c, c), mod)
	_hpbar(p + Vector2(0, -16 * sc), float(e["hp"]) / maxf(0.1, float(e["max_hp"])), 12.0, Color(0.9, 0.3, 0.25))


func _draw_body(b: Dictionary) -> void:
	var p := nat(b["pos"]).round()
	_ellipse(p, 5.0, Color(0.15, 0.1, 0.08, 0.7))


func _draw_albi() -> void:
	var a0: Dictionary = albi_man["animations"][0]
	var cell := Vector2(albi_man["cell"][0], albi_man["cell"][1])
	var fr: int = int(t / float(a0["duration_seconds"]) * int(a0["frames"])) % int(a0["frames"])
	var ac: int = int(a0["first_atlas_cell"]) + fr
	var cols: int = int(albi_man["columns"])
	var p := Vector2(240, 166)
	_shadow(p, 24.0)
	draw_texture_rect_region(albi_tex, Rect2(p - Vector2(albi_man["anchor_local"][0], albi_man["anchor_local"][1]), cell), Rect2(Vector2(ac % cols, ac / cols) * cell, cell))
	_hpbar(p + Vector2(0, -34), float(sim.albi["hp"]) / maxf(1.0, float(sim.albi["max_hp"])), 24.0, Color(0.95, 0.75, 0.3))


func _hpbar(p: Vector2, k: float, w: float, col := Color(0.45, 0.95, 0.45)) -> void:
	if k >= 0.999:
		return
	draw_rect(Rect2(p - Vector2(w / 2.0, 0), Vector2(w, 2)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(p - Vector2(w / 2.0, 0), Vector2(w * clampf(k, 0, 1), 2)), col)


func _shadow(p: Vector2, w: float) -> void:
	_ellipse(p, w * 0.5, Color(0, 0, 0, 0.35), 0.4)


func _ellipse(p: Vector2, r: float, col: Color, sq: float = 0.766) -> void:
	draw_set_transform(p, 0.0, Vector2(1, sq))
	draw_circle(Vector2.ZERO, r, col)
	draw_set_transform(Vector2.ZERO)


func _ring(p: Vector2, r: float, col: Color) -> void:
	draw_set_transform(p, 0.0, Vector2(1, 0.766))
	draw_arc(Vector2.ZERO, r, 0, TAU, 32, col, 1.0)
	draw_set_transform(Vector2.ZERO)


func _dashed(a: Vector2, b: Vector2, col: Color) -> void:
	var n := int(a.distance_to(b) / 4.0)
	for i in n:
		if i % 2 == 0:
			draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), col, 1.0)
