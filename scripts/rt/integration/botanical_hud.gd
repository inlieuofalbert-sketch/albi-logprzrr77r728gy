class_name BotanicalHud
extends RefCounted
## Approved botanical UI v1 (catalog 77.21) as real Controls, bound to RtSim state. Everything lives in a
## 480 x 270 SubViewport (the native grid) shown x4 with nearest filtering on the 1920 x 1080 canvas, so it
## is an exact x2 at 960 x 540. Clicks are pushed into the SubViewport first; if a Control takes them they
## never reach the world (no click-through planting or selecting).
## Readouts are only what the simulation has. The mockup's "root link", "sunlight hub", Sunfan and
## Sprout/Evolve/Roots labels were illustrative and are not shown: the four action cells are the existing
## purchases, and floor actions appear only when the simulation allows them.

const THEME_PATH := "res://ui/botanical/botanical_theme_v1.tres"
const INK := Color("112b30")
const EDGE := Color("65764e")
const GOLD := Color("b2a06c")
const CREAM := Color("e5ddae")
const GREEN := Color("a8c76b")
const MUTED := Color("94aaa0")
const DIM := Color("5d7470")
const CELL := Color("18353a")
const CELL_ON := Color("304c3e")
const HEALTH := Color("8eae56")
const HEALTH_LOW := Color("c0674f")
const ACTIONS: Array = [["spitter", "SPITTER"], ["gulper", "GULPER"], ["bite", "BITE"], ["rind", "RIND"]]

var game: Node  # the IntegrationGame
var sv: SubViewport
var view: TextureRect
var root: Control
var face: Font
var show_inspector: bool = true
var note: String = ""
var note_until: int = 0

var hp_text: Label
var hp_bar: ColorRect
var hp_fill: ColorRect
var floor_title: Label
var floor_sub: Label
var pause_btn: Button
var speed_btn: Button
var food_text: Label
var food_sub: Label
var cells: Array = []  # {btn, num, name, cost, key}
var insp: BotanicalPanel
var insp_name: Label
var insp_state: Label
var insp_trait: Label
var insp_text: Label
var insp_stats: Label
var graft_btn: Button
var alert: BotanicalPanel
var alert_title: Label
var alert_text: Label
var floor_panel: BotanicalPanel
var floor_btns: Dictionary = {}
var floor_order: Array = ["seed", "cutting", "trial", "descend", "garden", "knot"]
var floor_keys: Dictionary = {}  # keycode -> id, rebuilt each refresh
var log_label: Label
var overlay: BotanicalPanel
var overlay_box: VBoxContainer


## HUD and world font: Jersey 15 (SIL OFL 1.1, ui/fonts/Jersey15_OFL.txt), a bold pixel-styled vector
## face (chosen over Pixelify Sans, whose B/G and 5/S read alike at HUD sizes) rendered smoothly (MSDF, antialiased) at window resolution, so it reads like pixel art without the
## jagged, cramped look of a raw 1x bitmap font. Shared static instance.
const FONT_SCALE := 1.25  # Jersey 15 runs small; HUD sizes below are written in the mockup's units
static func fs(n: int) -> int:
	return roundi(n * FONT_SCALE)


static var _font: FontFile = null
static func hud_font() -> FontFile:
	if _font == null:
		_font = load("res://ui/fonts/Jersey15-Regular.ttf").duplicate()
		_font.multichannel_signed_distance_field = true
		_font.msdf_pixel_range = 8
		_font.msdf_size = 48
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font.hinting = TextServer.HINTING_LIGHT
	return _font


## Same face for world-space labels: those are drawn by a nearest-filtered node, so they use a normal
## (non-MSDF) dynamic font that Godot rasterizes at window resolution.
static var _world_font: FontFile = null
static func world_font() -> FontFile:
	if _world_font == null:
		_world_font = load("res://ui/fonts/Jersey15-Regular.ttf").duplicate()
		_world_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_world_font.hinting = TextServer.HINTING_LIGHT
	return _world_font


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = fs(8)
	t.set_color("font_color", "Label", CREAM)
	for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = CELL
		s.set_content_margin_all(0)
		s.content_margin_left = 4
		s.content_margin_right = 4
		match st:
			"hover":
				s.bg_color = Color("21443f")
				s.border_color = EDGE
				s.set_border_width_all(1)
			"pressed", "hover_pressed":
				s.bg_color = CELL_ON
				s.border_color = GREEN
				s.set_border_width_all(1)
			"disabled":
				s.bg_color = Color("142d31")
			"focus":
				s.bg_color = Color(0, 0, 0, 0)
				s.draw_center = false
				s.border_color = GOLD
				s.set_border_width_all(1)
		t.set_stylebox(st, "Button", s)
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", GREEN)
	t.set_color("font_pressed_color", "Button", GREEN)
	t.set_color("font_hover_pressed_color", "Button", GREEN)
	t.set_color("font_focus_color", "Button", CREAM)
	t.set_color("font_disabled_color", "Button", DIM)
	t.set_constant("h_separation", "Button", 2)
	return t


func _init(g: Node, layer: CanvasLayer) -> void:
	game = g
	face = hud_font()
	var th: Theme = load(THEME_PATH) if ResourceLoader.exists(THEME_PATH) else make_theme()
	th = th.duplicate()
	th.default_font = face
	sv = SubViewport.new()
	sv.size = Vector2i(960, 540)  # x2 of native: panels keep the 480x270 grid (root.scale 2), text gets full window resolution
	sv.transparent_bg = true
	sv.disable_3d = true
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_embed_subwindows = true
	layer.add_child(sv)
	root = Control.new()
	root.theme = th
	root.size = Vector2(480, 270)
	root.scale = Vector2(2, 2)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # smooth glyph edges for the MSDF font
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(root)
	view = TextureRect.new()
	view.texture = sv.get_texture()
	view.position = Vector2.ZERO
	view.size = Vector2(1920, 1080)
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(view)
	_build()


func _label(parent: Node, text: String, c: Color, size: int, pos: Vector2 = Vector2(-1, -1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", c)
	l.add_theme_font_size_override("font_size", fs(size))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pos.x >= 0:
		l.position = pos
	parent.add_child(l)
	return l


func _panel(r: Rect2) -> BotanicalPanel:
	var p := BotanicalPanel.new()
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	root.add_child(p)
	return p


func _small_btn(parent: Control, r: Rect2, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", fs(7))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)  # parent first, so the theme's small font sets the minimum before sizing
	b.custom_minimum_size = r.size
	b.position = r.position
	b.size = r.size
	return b


func _build() -> void:
	# top islands: health, floor/wave, food
	var a := _panel(Rect2(6, 6, 132, 28))
	a.set_icon(true)
	_label_abs(a, "ALBI", GREEN, 9, Vector2(20, 3))
	hp_text = _label_abs(a, "HEALTH  20/20", CREAM, 8, Vector2(66, 4))
	hp_bar = ColorRect.new()
	hp_bar.color = Color("304747")
	hp_bar.position = Vector2(20, 17)
	hp_bar.size = Vector2(106, 4)
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.add_child(hp_bar)
	hp_fill = ColorRect.new()
	hp_fill.color = HEALTH
	hp_fill.size = Vector2(106, 4)
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.add_child(hp_fill)

	var w := _panel(Rect2(181, 6, 118, 28))
	floor_title = _label_abs(w, "B1F  /  SEWER", CREAM, 8, Vector2(8, 3))
	floor_sub = _label_abs(w, "NEXT WAVE  00:00", MUTED, 8, Vector2(8, 14))
	pause_btn = _small_btn(w, Rect2(88, 4, 12, 10), "II", func() -> void: game.paused = not game.paused)
	speed_btn = _small_btn(w, Rect2(101, 4, 13, 10), "x1", func() -> void: game.speed = 2.0 if game.speed == 1.0 else 1.0)
	pause_btn.tooltip_text = "Pause / resume (Space)"
	speed_btn.tooltip_text = "Speed (S)"

	var fp := _panel(Rect2(356, 6, 118, 28))
	fp.set_icon(true, false, GOLD)
	food_text = _label_abs(fp, "FOOD  0", CREAM, 10, Vector2(21, 2))
	food_sub = _label_abs(fp, "", GREEN, 7, Vector2(8, 16))

	# contextual inspector (selected plant only)
	insp = _panel(Rect2(350, 77, 124, 86))
	insp.set_icon(true)
	insp_name = _label_abs(insp, "", GREEN, 8, Vector2(20, 4))
	insp_state = _label_abs(insp, "", CREAM, 8, Vector2(8, 17))
	insp_trait = _label_abs(insp, "", GOLD, 7, Vector2(8, 29))
	insp_text = _label_abs(insp, "", MUTED, 8, Vector2(8, 38))
	insp_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp_text.size = Vector2(110, 18)
	insp_stats = _label_abs(insp, "", MUTED, 8, Vector2(8, 56))
	graft_btn = _small_btn(insp, Rect2(7, 70, 110, 11), "G  GRAFT", func() -> void: game._aim_graft())
	insp.visible = false

	# temporary alert: only real conditions
	alert = _panel(Rect2(6, 181, 168, 25))
	alert.set_icon(false, true)
	alert_title = _label_abs(alert, "", GOLD, 8, Vector2(20, 3))
	alert_text = _label_abs(alert, "", MUTED, 8, Vector2(20, 12))
	alert.visible = false
	alert.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# floor actions: only those the simulation currently allows
	floor_panel = _panel(Rect2(6, 77, 112, 20))
	var fb := VBoxContainer.new()
	fb.position = Vector2(5, 5)
	fb.add_theme_constant_override("separation", 2)
	floor_panel.add_child(fb)
	var labels: Dictionary = {"seed": "FREE SEED", "cutting": "FREE CUTTING", "trial": "MARKED TRIAL", "descend": "DESCEND", "garden": "VISIT GARDEN", "knot": "GOLDEN KNOT"}
	for id: String in floor_order:
		var b := Button.new()
		b.custom_minimum_size = Vector2(102, 12)
		b.add_theme_font_size_override("font_size", fs(7))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = labels[id]
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: _floor_action(id))
		fb.add_child(b)
		floor_btns[id] = b
	floor_panel.visible = false

	# action strip
	var strip := _panel(Rect2(81, 237, 318, 27))
	for i in 4:
		var b := Button.new()
		b.position = Vector2(6 + i * 77, 4)
		b.size = Vector2(72, 19)
		b.custom_minimum_size = Vector2(72, 19)
		b.focus_mode = Control.FOCUS_NONE
		var id: String = ACTIONS[i][0]
		b.pressed.connect(func() -> void: _action(id))
		strip.add_child(b)
		var num := _label_abs(b, str(i + 1), GOLD, 8, Vector2(4, 4))
		var nm := _label_abs(b, ACTIONS[i][1], CREAM, 8, Vector2(15, 4))
		var cost := _label_abs(b, "", MUTED, 8, Vector2(50, 4))
		cost.size = Vector2(19, 10)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cells.append({"btn": b, "num": num, "name": nm, "cost": cost, "id": id})

	log_label = _label(root, "", MUTED, 8, Vector2(6, 210))
	log_label.size = Vector2(250, 24)
	log_label.clip_text = true

	overlay = _panel(Rect2(110, 50, 260, 120))
	overlay_box = VBoxContainer.new()
	overlay_box.position = Vector2(7, 6)
	overlay_box.add_theme_constant_override("separation", 3)
	overlay.add_child(overlay_box)
	overlay.visible = false


func _label_abs(parent: Control, text: String, c: Color, size: int, pos: Vector2) -> Label:
	return _label(parent, text, c, size, pos)


func _action(id: String) -> void:
	if game.sim == null or game.sim.phase != "play" or game.viewing_garden:
		return
	if id == "spitter" or id == "gulper":
		if game.mode == "plant" and game.plant_species == id:
			game.mode = ""  # pressing the active cell again cancels placement
		else:
			game._aim_plant(id, "buy")
	else:
		game._cmd(game.sim.upgrade_albi(id))


func _floor_action(id: String) -> void:
	var sim: RtSim = game.sim
	match id:
		"seed":
			game._aim_plant(String(sim.lineage.get("species", "spitter")), "inherited")
		"cutting":
			game._aim_plant(String(sim.cuttings[0]["species"]), "cutting:0")
		"trial":
			game._cmd(sim.start_trial())
		"descend":
			game._cmd(sim.descend())
		"garden":
			game._toggle_garden()
		"knot":
			game._cmd(sim.use_material())


## Mouse events: pushed into the native SubViewport. Returns true if the UI consumed it.
func route_mouse(event: InputEvent) -> bool:
	var e: InputEvent = event.duplicate()
	var pos: Vector2 = game.get_canvas_transform().affine_inverse() * event.position / 2.0
	e.position = pos
	e.global_position = pos
	if e is InputEventMouseMotion:
		e.relative = event.relative / 2.0
	sv.push_input(e, true)
	return sv.is_input_handled()


## Keys: 1-4 action cells, 5-0 visible floor actions, G graft, S speed, Tab inspector. Returns true if used.
func route_key(event: InputEventKey) -> bool:
	var k: int = event.keycode
	if k >= KEY_1 and k <= KEY_4:
		_action(ACTIONS[k - KEY_1][0])
		return true
	if floor_keys.has(k):
		_floor_action(floor_keys[k])
		return true
	if k == KEY_G:
		game._aim_graft()
		return true
	if k == KEY_S:
		game.speed = 2.0 if game.speed == 1.0 else 1.0
		return true
	if k == KEY_TAB:
		show_inspector = not show_inspector
		return true
	return false


func refresh() -> void:
	var sim: RtSim = game.sim
	if sim == null:
		return
	var f: Dictionary = sim.fl()
	var a: Dictionary = sim.albi
	var g: Dictionary = sim.garden()
	var playing: bool = sim.phase == "play" and not game.viewing_garden
	# health
	var hp: float = float(a["hp"])
	var mx: float = float(a["max_hp"])
	hp_text.text = "HEALTH  %d/%d" % [ceili(hp), int(mx)]
	hp_fill.size.x = roundf(106.0 * clampf(hp / mx, 0, 1))
	hp_fill.color = HEALTH if hp / mx >= 0.5 else HEALTH_LOW
	# floor / wave
	if game.viewing_garden:
		floor_title.text = "B1F  /  GARDEN"
		floor_sub.text = "BELOW IS PAUSED"
	else:
		floor_title.text = _floor_name(f)
		if f["wave_trial"]:
			floor_sub.text = "MARKED TRIAL"
		elif f["wave_state"] == "wave":
			floor_sub.text = "WAVE %d  /  %d LEFT" % [int(f["wave_no"]) + 1, f["enemies"].size()]
		else:
			var s: int = ceili(float(f["calm_left"]))
			floor_sub.text = "NEXT WAVE  %02d:%02d" % [s / 60, s % 60]
	pause_btn.text = ">" if game.paused else "II"
	speed_btn.text = "x%d" % int(game.speed)
	floor_sub.add_theme_color_override("font_color", GOLD if game.paused else MUTED)
	if game.paused:
		floor_sub.text = "PAUSED"
	if Time.get_ticks_msec() < note_until:
		floor_sub.text = note
		floor_sub.add_theme_color_override("font_color", GREEN)
	# food
	food_text.text = "FOOD  %d" % floori(sim.food)
	food_sub.text = "" if g.is_empty() else "GARDEN  +%.2f/S" % float(g["garden_rate"])
	# action cells
	for c: Dictionary in cells:
		var id: String = c["id"]
		var price: int = sim.price(id)
		var afford: bool = sim.food >= price
		var on: bool = game.mode == "plant" and game.plant_species == id and game.plant_source == "buy"
		var b: Button = c["btn"]
		b.disabled = not playing or (not afford and not on)
		c["cost"].text = str(price)
		c["name"].add_theme_color_override("font_color", GREEN if on else (CREAM if not b.disabled else DIM))
		c["num"].add_theme_color_override("font_color", GOLD if not b.disabled or on else DIM)
		c["cost"].add_theme_color_override("font_color", MUTED if afford else HEALTH_LOW)
		b.tooltip_text = "%s: %d food%s" % [c["name"].text, price, "" if afford else " (not enough food)"]
		var st: StyleBox = b.get_theme_stylebox("pressed") if on else null
		if on:
			b.add_theme_stylebox_override("normal", st)
			b.add_theme_stylebox_override("disabled", st)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("disabled")
	# inspector
	var sel: Dictionary = sim.plant_by_id(g if game.viewing_garden else f, game.selected) if game.selected >= 0 else {}
	insp.visible = show_inspector and not sel.is_empty()
	if not sel.is_empty():
		var tr: Dictionary = sim.cfg["traits"][sel["trait"]]
		insp_name.text = String(sel["name"]).to_upper()
		var grow: float = float(sel["grow"])
		var state: String = "GROWING  %d%%" % roundi(grow * 100) if grow < 1.0 else ("GRAFTING  %d%%" % roundi(float(sel["graft"]["p"]) * 100) if not sel["graft"].is_empty() else "READY")
		insp_state.text = "%s  /  %s" % [String(sim.cfg["plants"][sel["species"]]["label"]).to_upper(), state]
		insp_trait.text = "TRAIT  /  %s" % String(tr["label"]).to_upper()
		insp_text.text = String(tr["text"])
		insp_stats.text = "HP %d/%d  KILLS %d  MEALS %d" % [ceili(float(sel["hp"])), int(sel["max_hp"]), int(sel["kills"]), int(sel["meals"])]
		var can_graft: bool = playing and sim.food >= sim.price("graft") and sel.get("graft", {}).is_empty() and grow >= 1.0
		graft_btn.visible = not game.viewing_garden
		graft_btn.disabled = not can_graft
		var why: String = ""
		if grow < 1.0:
			why = "  (STILL GROWING)"
		elif not sel.get("graft", {}).is_empty():
			why = "  (GRAFTING)"
		elif sim.food < sim.price("graft"):
			why = "  (NEED %d)" % sim.price("graft")
		graft_btn.text = ("G  GRAFT  %d" % sim.price("graft")) + why
		if game.mode == "graft":
			graft_btn.text = "G  GRAFT  /  PICK SPOT"
	# floor actions
	var vis: Dictionary = {
		"seed": sim.inherited_pending and playing,
		"cutting": not sim.cuttings.is_empty() and playing,
		"trial": (sim.can_start_trial() == "" or f["wave_trial"]) and not game.viewing_garden,
		"descend": sim.can_descend() == "" and not game.viewing_garden,
		"garden": not g.is_empty(),
		"knot": sim.materials > 0 and not game.viewing_garden,
	}
	floor_keys.clear()
	var n: int = 0
	for id: String in floor_order:
		var b2: Button = floor_btns[id]
		b2.visible = vis[id]
		if vis[id]:
			var key: int = [KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0][n]
			floor_keys[key] = id
			var label: String = {"seed": "FREE SEED  /  %s" % (String(sim.cfg["plants"][sim.lineage.get("species", "spitter")]["label"]).to_upper() if sim.inherited_pending else ""),
					"cutting": "FREE CUTTING", "trial": "MARKED TRIAL" if not f["wave_trial"] else "TRIAL RUNNING", "descend": "DESCEND  /  LEAVE CLONE",
					"garden": "BACK TO FLOOR" if game.viewing_garden else "VISIT B1F GARDEN", "knot": "GOLDEN KNOT  x%d" % sim.materials}[id]
			b2.text = "%d  %s" % [(n + 5) % 10, label]
			b2.disabled = (id == "trial" and f["wave_trial"]) or (id != "garden" and not playing)
			n += 1
	floor_panel.visible = n > 0
	floor_panel.size = Vector2(112, 10 + n * 14 - 2)
	# alert: real conditions only, most urgent first
	var at: String = ""
	var ax: String = ""
	if game.mode == "plant":
		at = "PLANTING  %s" % String(sim.cfg["plants"][game.plant_species]["label"]).to_upper()
		ax = "Click lit creep. Right-click cancels."
	elif game.mode == "graft":
		at = "GRAFTING"
		ax = "Click the new spot. Right-click cancels."
	elif sim.phase == "play" and hp / mx < 0.5 and not game.viewing_garden:
		at = "ALBI IS HURT"
		ax = "Health %d of %d. Feed or defend him." % [ceili(hp), int(mx)]
	elif f["wave_trial"] and not game.viewing_garden:
		var tc: Dictionary = sim.cfg["trial"]
		at = "MARKED TRIAL  /  HANDS OFF"
		ax = "Albi %d%%+ HP, no plant lost.%s" % [roundi(float(tc["min_albi_hp_frac"]) * 100), " FORFEITED" if f["trial"].get("attended", false) else ""]
	alert.visible = at != ""
	alert_title.text = at
	alert_text.text = ax
	fit_overlay()
	# log: last two lines, quiet
	var lines: Array[String] = sim.log_lines.slice(maxi(0, sim.log_lines.size() - 2))
	log_label.text = "\n".join(PackedStringArray(lines))


func _floor_name(f: Dictionary) -> String:
	var id: String = String(f["id"]).to_upper()
	var label: String = String(f["label"]).to_upper()
	if label.begins_with(id):
		label = label.substr(id.length()).strip_edges()
	return "%s  /  %s" % [id, label]


# ---------------- overlays (garden panel, lost screen) on the native grid ----------------

func clear_overlay() -> void:
	for ch: Node in overlay_box.get_children():
		ch.queue_free()


func olabel(text: String, size: int, color: Color, width: float) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	overlay_box.add_child(l)


func obutton(text: String, cb: Callable, width: float) -> void:
	var b := Button.new()
	b.text = text
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(width, 13)
	b.add_theme_font_size_override("font_size", fs(7))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	overlay_box.add_child(b)


func show_overlay(r: Rect2) -> void:
	overlay.position = r.position
	overlay.custom_minimum_size = Vector2.ZERO
	overlay.size = Vector2(r.size.x, 40)
	overlay.visible = true


## The overlay panel follows its VBox's height (called every refresh).
func fit_overlay() -> void:
	if overlay.visible:
		overlay.size = Vector2(overlay.size.x, overlay_box.size.y + 12)


## Short developer-toggle confirmation in the floor island (e.g. "ATTACK V2"), 1.5 s.
func flash_note(text: String) -> void:
	note = text
	note_until = Time.get_ticks_msec() + 1500
