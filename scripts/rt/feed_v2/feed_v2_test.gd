extends Node2D
## Isolated playable test, feed runtime v2: the unchanged real-time rules (RtSim, data/rt_balance_v1.json)
## on the approved central sewer junction, with Albi's existing confirmed swallow shown through
## FeedV2Bridge / FeedV2Runtime (five tracks, mouth entry, animated holds, body bite, real-position
## corpses). Copy of the v1 test (junction_feed_test.gd, unchanged) with only the feed presentation
## swapped. Not part of any prototype build.
##
## Art space: 960 x 540 viewport (480 x 270 native x2), drawn at x2 into the 1920 x 1080 canvas.
## Ground -> viewport: Albi's ground heart maps to his anchor (480,332); x is halved, depth is halved
## and squashed by sin(50 deg). Spawns, paths and ranges stay the simulation's own; the art's pipe and
## socket markers are not used as rules. Prey and plant sprites are the existing project sprites at a
## temporary (non-integer) scale; only the junction kit tracks are on the native grid.
##
## Controls: 1 Needle Spitter, 2 Gulper, then click a lit spot; right-click cancels; Space pause.

const J: String = "res://assets/rt/junction_v1/"
const ANCHOR: Vector2 = Vector2(480, 332)
const S50: float = 0.7660

var sim: RtSim
var bridge: FeedV2Bridge
var stage: Node2D
var clip: FeedV2View
var vw: Dictionary = {}
var behind: Node2D
var front: Node2D
var fgl: Sprite2D
var paused: bool = false
var mode: String = ""
var mouse_v: Vector2 = Vector2.ZERO
var tex: Dictionary = {}
var label: Label
var log_label: Label
var float_texts: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var seed: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else 3
	sim = RtSim.new({}, seed)
	bridge = FeedV2Bridge.new(OS.get_environment("FEED_STYLE") if OS.has_environment("FEED_STYLE") else "vine", func(g: Vector2) -> Vector2: return V(g) / 2.0)
	tex = {"rat": load("res://assets/sprites/vermin/rat.png"), "roach": load("res://assets/sprites/vermin/roach.png"),
			"spitter": load("res://assets/hex/unit_spitter.png"), "gulper": load("res://assets/hex/unit_vat.png"),
			"sprout": load("res://assets/hex/unit_blank.png")}
	stage = Node2D.new()
	stage.name = "Stage960"
	stage.scale = Vector2(2, 2)
	add_child(stage)
	var bg := Sprite2D.new()
	bg.texture = load(J + "junction_background_480.png")
	bg.centered = false
	bg.scale = Vector2(2, 2)
	stage.add_child(bg)
	behind = Node2D.new()
	behind.draw.connect(func() -> void: _draw_layer(behind, false))
	stage.add_child(behind)
	clip = FeedV2View.new()
	clip.position = Vector2(358, 256)  # native cell origin (179,128) x2
	clip.scale = Vector2(2, 2)
	stage.add_child(clip)
	front = Node2D.new()
	front.draw.connect(func() -> void: _draw_layer(front, true))
	stage.add_child(front)
	fgl = Sprite2D.new()
	fgl.texture = load(J + "socket_foreground_480.png")
	fgl.centered = false
	fgl.scale = Vector2(2, 2)
	stage.add_child(fgl)
	var ui := CanvasLayer.new()
	add_child(ui)
	label = Label.new()
	label.position = Vector2(16, 12)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.82))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	ui.add_child(label)
	log_label = Label.new()
	log_label.position = Vector2(16, 960)
	log_label.add_theme_font_size_override("font_size", 18)
	log_label.add_theme_color_override("font_color", Color(0.91, 0.72, 0.28))
	log_label.add_theme_color_override("font_outline_color", Color.BLACK)
	log_label.add_theme_constant_override("outline_size", 5)
	ui.add_child(log_label)


# ---------- projection ----------

func V(g: Vector2) -> Vector2:
	var h: Vector2 = sim.fl()["heart"]
	return Vector2(ANCHOR.x + (g.x - h.x) * 0.5, ANCHOR.y + (g.y - h.y) * 0.5 * S50)


func Gv(v: Vector2) -> Vector2:
	var h: Vector2 = sim.fl()["heart"]
	return Vector2(h.x + (v.x - ANCHOR.x) * 2.0, h.y + (v.y - ANCHOR.y) * 2.0 / S50)


# ---------- loop ----------

func _physics_process(_d: float) -> void:
	# fixed 60 Hz: one simulation step and one feed-runtime tick per physics frame (any monitor rate)
	var delta: float = 1.0 / 60.0
	if not paused and sim.phase == "play":
		sim.step(delta)
	vw = bridge.update(sim)
	clip.show_view(vw)
	var rt: FeedV2Runtime = bridge.rt
	var f: int = rt.fi() if rt.meal else (int(rt.tail_f) if rt.tail else -1)
	for e: Dictionary in sim.events:
		if e["fx"] == "swallow":
			float_texts.append({"p": V(e["pos"]), "t": 0.0, "s": "+%.0f food" % float(e["food"])})
		elif e["fx"] == "digested":
			float_texts.append({"p": V(e["pos"]), "t": 0.0, "s": "+%.0f (creep)" % float(e["food"])})
	sim.events.clear()
	for ft: Dictionary in float_texts.duplicate():
		ft["t"] = float(ft["t"]) + delta
		if ft["t"] > 1.4:
			float_texts.erase(ft)
	var fl: Dictionary = sim.fl()
	label.text = "Feed runtime v2 test  |  Food %d  |  %s  |  Albi %d/%d  |  feed clip: %s%s" % [floori(sim.food),
			("Wave %d" % (int(fl["wave_no"]) + 1)) if fl["wave_state"] == "wave" else "Calm", ceili(float(sim.albi["hp"])), int(sim.albi["max_hp"]),
			("idle" if f < 0 else "frame %d%s" % [f, (" hold:" + rt.hold) if rt.hold != "" else ""]), ("   PAUSED" if paused else "")]
	if sim.phase == "dead":
		label.text += "   Albi was eaten (R restarts)"
	log_label.text = "1 Needle Spitter (%d)   2 Gulper (%d)   click a lit spot   Space pause   %s" % [sim.price("spitter"), sim.price("gulper"),
			("Placing " + mode + ": creep is shown") if mode != "" else ""]
	behind.queue_redraw()
	front.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse_v = (get_canvas_transform().affine_inverse() * e.position) / 2.0
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1:
				mode = "spitter"
			KEY_2:
				mode = "gulper"
			KEY_SPACE:
				paused = not paused
			KEY_ESCAPE:
				mode = ""
			KEY_R:
				if sim.phase == "dead":
					get_tree().reload_current_scene()
	elif e is InputEventMouseButton and e.pressed:
		mouse_v = (get_canvas_transform().affine_inverse() * e.position) / 2.0
		if e.button_index == MOUSE_BUTTON_RIGHT:
			mode = ""
		elif e.button_index == MOUSE_BUTTON_LEFT and mode != "":
			if sim.plant(mode, Gv(mouse_v)) == "":
				mode = ""


# ---------- drawing (viewport space, inside the x2 stage) ----------

func _draw_layer(n: Node2D, is_front: bool) -> void:
	var fl: Dictionary = sim.fl()
	var hy: float = fl["heart"].y
	if not is_front:
		if mode != "":
			for d: Array in sim.creep_discs(fl):
				n.draw_set_transform(V(d[0]), 0.0, Vector2(0.5, 0.5 * S50))
				n.draw_circle(Vector2.ZERO, float(d[1]), Color(0.91, 0.72, 0.28, 0.14))
				n.draw_set_transform(Vector2.ZERO)
		for b: Dictionary in fl["bodies"]:
			if int(b["id"]) == bridge.hidden_body():
				continue  # the animated prey track stands in for this reserved body
			_draw_rat(n, b["kind"], V(b["pos"]), 1.0, Color(0.6, 0.55, 0.55, 0.9), true)
	var actors: Array = []
	for c: Dictionary in fl["plants"]:
		for end: Dictionary in sim.plant_ends(c):
			actors.append({"y": end["pos"].y, "c": c, "end": end})
	for e: Dictionary in fl["enemies"]:
		actors.append({"y": e["pos"].y, "e": e})
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
	for a: Dictionary in actors:
		if (float(a["y"]) >= hy) != is_front:
			continue
		if a.has("e"):
			var e: Dictionary = a["e"]
			_draw_rat(n, e["kind"], V(e["pos"]), -float(e["facing"]), Color(1, 1, 1), false)
			if float(e["hp"]) < float(e["max_hp"]):
				var p: Vector2 = V(e["pos"]) + Vector2(-8, -16)
				n.draw_rect(Rect2(p, Vector2(16, 2)), Color(0, 0, 0, 0.7))
				n.draw_rect(Rect2(p, Vector2(16 * float(e["hp"]) / float(e["max_hp"]), 2)), Color(0.95, 0.4, 0.35))
		else:
			_draw_plant(n, a["c"], a["end"])
	if is_front:
		for ft: Dictionary in float_texts:
			n.draw_string_outline(ThemeDB.fallback_font, ft["p"] + Vector2(-30, -20 - 14 * float(ft["t"])), ft["s"], HORIZONTAL_ALIGNMENT_CENTER, 60, 8, 3, Color.BLACK)
			n.draw_string(ThemeDB.fallback_font, ft["p"] + Vector2(-30, -20 - 14 * float(ft["t"])), ft["s"], HORIZONTAL_ALIGNMENT_CENTER, 60, 8, Color(0.6, 0.95, 0.4))
		if mode != "":
			var ok: bool = sim.why_not_spot(fl, Gv(mouse_v)) == ""
			n.draw_set_transform(mouse_v, 0.0, Vector2(1, S50))
			n.draw_circle(Vector2.ZERO, 17.0, Color(0.5, 1, 0.5, 0.5) if ok else Color(1, 0.4, 0.35, 0.5))
			n.draw_set_transform(Vector2.ZERO)


func _draw_rat(n: Node2D, kind: String, p: Vector2, flip: float, mod: Color, dead: bool) -> void:
	var t: Texture2D = tex["rat"] if kind in ["rat", "big_rat", "drain_rat"] else tex["roach"]
	var fw: float = t.get_width() / 4.0
	var i: int = 0 if dead else int(Time.get_ticks_msec() / 140) % 4
	var sc: float = 0.6 * float(sim.cfg["prey"][kind]["scale"])
	var size: Vector2 = Vector2(fw, t.get_height()) * sc
	n.draw_set_transform(p, PI if dead else 0.0, Vector2(flip if not dead else 1.0, 0.8 if dead else 1.0))
	n.draw_texture_rect_region(t, Rect2(Vector2(-size.x / 2.0, -size.y + (size.y / 2.0 if dead else 2.0)), size), Rect2(fw * i, 0, fw, t.get_height()), mod)
	n.draw_set_transform(Vector2.ZERO)


func _draw_plant(n: Node2D, c: Dictionary, end: Dictionary) -> void:
	var p: Vector2 = V(end["pos"])
	var grow: float = float(c["grow"])
	var t: Texture2D = tex[c["species"]] if grow >= 0.35 else tex["sprout"]
	var base: float = 0.16 if c["species"] == "spitter" else 0.18
	var sc: float = base * (0.45 + 0.55 * grow)
	var mod: Color = Color(1, 1, 1)
	if end["end"] == "source":
		mod = Color(1, 1, 1).lerp(Color(0.75, 0.48, 0.22), minf(1.0, float(c["graft"]["p"]) * 1.6))
	var size: Vector2 = t.get_size() * sc
	n.draw_texture_rect(t, Rect2(p - Vector2(size.x / 2.0, size.y - 4), size), false, mod)
