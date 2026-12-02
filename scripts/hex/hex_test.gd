extends Node2D
## Hex test scene (fight + feeding prototype, 12/2). Flat shapes only: this tests the rules, not the art.
## Open scenes/hex/HexTest.tscn and press F6. The old tower-defense build (Main.tscn, F5) is untouched.

const HEX: float = 66.0
const BOARD_CENTER := Vector2(680, 540)
const PANEL_X: float = 1280.0
const ACTIONS: Array[Dictionary] = [
	{"id": "grow", "key": KEY_1, "label": "1  Grow root"},
	{"id": "bite", "key": KEY_2, "label": "2  Bite"},
	{"id": "tongue", "key": KEY_3, "label": "3  Tongue pull"},
	{"id": "swallow", "key": KEY_4, "label": "4  Swallow whole"},
	{"id": "bud", "key": KEY_5, "label": "5  Bud a blank"},
	{"id": "feed_rat", "key": KEY_6, "label": "6  Feed rat meal"},
	{"id": "feed_roach", "key": KEY_7, "label": "7  Feed roach meal"},
]
const HELP: String = """HOW TO PLAY: pick an action (keys 1-7), click a glowing hex. Space ends the turn. R restarts.
Albie cannot move. 3 action points a turn.
- Grow root: from any root that reaches Albie.
- Bite: 3 damage to a pack beside Albie. Killing a pack this way is messy: 1 meal.
- Tongue pull: drags a pack 2-3 hexes away, in a straight line, to Albie's side.
- Swallow whole: a pack of 3 or fewer beside Albie. Clean: 2 meals, Albie heals 1.
- Bud a blank (2 points): a weak clone on a root. Feeding is free; two meals decide it:
   rat + rat = BRUTE (tough; vermin beside it must fight it)
   roach + roach = VAT (acid hits everything beside it, even through shells)
   rat + roach = SPITTER (hits from 3 hexes away)
Clones act after your turn, only while their roots reach Albie.
Red arrows show each pack's next move. A pack that sits on a root for a turn chews through it.
Roaches have shells (1 less damage) and go for clones. Rats go for Albie. Then THE WAVE comes."""

var game: HexRules
var action: String = "bite"
var hover: Vector2i = Vector2i(99, 99)
var font: Font
var buttons: Dictionary = {}
var status: Label
var feed_box: RichTextLabel
var note: Label
var logged: bool = false
var tiles: Dictionary = {}  # optional art: res://assets/hex/<name>.png (floor_a, floor_b, pipe, wall)


func _ready() -> void:
	font = ThemeDB.fallback_font
	game = HexRules.new()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for n: String in ["floor_a", "floor_b", "pipe", "wall"]:
		var path: String = "res://assets/hex/%s.png" % n
		if ResourceLoader.exists(path):
			tiles[n] = load(path)
	_build_panel()
	_refresh()


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(PANEL_X, 30)
	box.custom_minimum_size = Vector2(600, 0)
	box.add_theme_constant_override("separation", 4)
	layer.add_child(box)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 26)
	box.add_child(status)
	for a: Dictionary in ACTIONS:
		var b := Button.new()
		b.text = a["label"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(_pick.bind(a["id"]))
		box.add_child(b)
		buttons[a["id"]] = b
	var end := Button.new()
	end.text = "Space  End turn"
	end.focus_mode = Control.FOCUS_NONE
	end.add_theme_font_size_override("font_size", 19)
	end.pressed.connect(_end_turn)
	box.add_child(end)
	note = Label.new()
	note.add_theme_font_size_override("font_size", 20)
	note.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(600, 30)
	box.add_child(note)
	feed_box = RichTextLabel.new()
	feed_box.custom_minimum_size = Vector2(600, 150)
	feed_box.scroll_following = true
	feed_box.add_theme_font_size_override("normal_font_size", 18)
	box.add_child(feed_box)
	var help := Label.new()
	help.text = HELP
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color(0.75, 0.8, 0.78))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(600, 0)
	box.add_child(help)


func _pick(id: String) -> void:
	action = id
	_refresh()


func _end_turn() -> void:
	game.end_turn()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h: Vector2i = _pixel_to_hex(get_global_mouse_position())
		if h != hover:
			hover = h
			_refresh()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var h2: Vector2i = _pixel_to_hex(get_global_mouse_position())
		if game.in_board(h2) and game.playing():
			var why: String = game.act(action, h2)
			note.text = why
			_refresh()
	elif event is InputEventKey and event.pressed and not event.echo:
		for a: Dictionary in ACTIONS:
			if event.keycode == a["key"]:
				_pick(a["id"])
				return
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_end_turn()
		elif event.keycode == KEY_R:
			game.reset()
			logged = false
			note.text = ""
			_refresh()


func _refresh() -> void:
	var wave: String = "THE WAVE IS HERE" if game.phase == "wave" else "Wave in %d turns" % game.turns_to_wave()
	if game.phase == "won":
		wave = "FLOOR HELD"
	elif game.phase == "lost":
		wave = "ALBIE WILTED"
	status.text = "Turn %d   |   %s\nAlbie %d/%d HP   |   Action points: %d\nMeals:  rat %d   roach %d   |   Clones %d/%d" % [
		game.turn, wave, game.albie_hp, game.albie_max, game.ap,
		int(game.meals["rat"]), int(game.meals["roach"]), game.clones.size(), int(game.data.get("max_clones", 4))]
	for id: String in buttons:
		var b: Button = buttons[id]
		b.disabled = game.targets(id).is_empty()
		b.modulate = Color(1.0, 0.9, 0.3) if id == action else Color.WHITE
	if game.playing() and game.in_board(hover):
		var why: String = game.why_not(action, hover)
		if why != "":
			note.text = why
		elif note.text != "":
			note.text = ""
	feed_box.text = "\n".join(PackedStringArray(game.lines.slice(maxi(0, game.lines.size() - 40))))
	if not game.playing() and not logged:
		logged = true
		_save_result()
	queue_redraw()


func _save_result() -> void:
	var line: String = JSON.stringify(game.summary())
	print("HEX TEST RESULT ", line)
	var path: String = "user://hex_test_log.jsonl"
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) \
			else FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)


# ---------- drawing ----------

func _hex_to_pixel(h: Vector2i) -> Vector2:
	return BOARD_CENTER + Vector2(HEX * sqrt(3.0) * (h.x + h.y / 2.0), HEX * 1.5 * h.y)


func _pixel_to_hex(p: Vector2) -> Vector2i:
	var v: Vector2 = (p - BOARD_CENTER) / HEX
	var q: float = sqrt(3.0) / 3.0 * v.x - v.y / 3.0
	var r: float = 2.0 / 3.0 * v.y
	var s: float = -q - r
	var rq: float = roundf(q)
	var rr: float = roundf(r)
	var rs: float = roundf(s)
	if absf(rq - q) > absf(rr - r) and absf(rq - q) > absf(rs - s):
		rq = -rr - rs
	elif absf(rr - r) > absf(rs - s):
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


func _corners(c: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in 6:
		var ang: float = deg_to_rad(60.0 * i - 30.0)
		pts.append(c + Vector2(cos(ang), sin(ang)) * size)
	return pts


func _text(pos: Vector2, text: String, size: int, color: Color, w: float = 260.0) -> void:
	draw_string_outline(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 6, Color(0, 0, 0, 0.9))
	draw_string(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2(-4000, -4000), Vector2(8000, 8000)), Color(0.07, 0.08, 0.09))
	var live: Dictionary = game.connected()
	var pipes: Dictionary = {}
	for s: Variant in game.data.get("spawns", []):
		pipes[Vector2i(int(s["at"][0]), int(s["at"][1]))] = true
	var glow: Array[Vector2i] = game.targets(action)
	for h: Vector2i in game.cells():
		var c: Vector2 = _hex_to_pixel(h)
		var fill := Color(0.17, 0.2, 0.21)
		if game.walls.has(h):
			fill = Color(0.03, 0.03, 0.04)
		elif game.roots.has(h):
			fill = Color(0.16, 0.3, 0.16) if live.has(h) else Color(0.22, 0.22, 0.14)
		var art: String = "wall" if game.walls.has(h) else ("pipe" if pipes.has(h) else ("floor_b" if posmod(h.x * 7 + h.y * 13, 3) == 0 else "floor_a"))
		if tiles.has(art):
			var sz2 := Vector2(sqrt(3.0) * HEX, 2.0 * HEX)
			draw_texture_rect(tiles[art], Rect2(c - sz2 / 2.0, sz2), false)
			if game.roots.has(h):
				draw_colored_polygon(_corners(c, HEX - 3.0), Color(0.2, 0.8, 0.2, 0.42) if live.has(h) else Color(0.6, 0.5, 0.1, 0.3))
		else:
			draw_colored_polygon(_corners(c, HEX - 3.0), fill)
			if pipes.has(h):
				draw_arc(c, HEX * 0.5, 0, TAU, 24, Color(0.4, 0.45, 0.5, 0.6), 3.0)
		if pipes.has(h):
			_text(c + Vector2(0, HEX * 0.8), "pipe", 13, Color(0.6, 0.65, 0.7))
		if game.gnawed.has(h):
			var ring: PackedVector2Array = _corners(c, HEX - 6.0)
			ring.append(ring[0])
			draw_polyline(ring, Color(1.0, 0.25, 0.2), 5.0)
	# root lines
	for h: Vector2i in game.roots:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
			if game.roots.has(h + d):
				var col := Color(0.35, 0.75, 0.3) if live.has(h) and live.has(h + d) else Color(0.5, 0.45, 0.25)
				draw_line(_hex_to_pixel(h), _hex_to_pixel(h + d), col, 9.0)
	# what the chosen action can reach
	for h: Vector2i in glow:
		var ring2: PackedVector2Array = _corners(_hex_to_pixel(h), HEX - 5.0)
		ring2.append(ring2[0])
		draw_polyline(ring2, Color(1.0, 0.9, 0.3), 4.0)
	if game.in_board(hover):
		var ring3: PackedVector2Array = _corners(_hex_to_pixel(hover), HEX - 9.0)
		ring3.append(ring3[0])
		draw_polyline(ring3, Color(1, 1, 1, 0.7), 2.0)
	# Albie
	var ac: Vector2 = _hex_to_pixel(game.albie_pos)
	draw_circle(ac, HEX * 0.62, Color(0.85, 0.2, 0.6))
	draw_circle(ac, HEX * 0.5, Color(0.6, 0.8, 0.2))
	_text(ac + Vector2(0, -4), "ALBIE", 18, Color.WHITE)
	_text(ac + Vector2(0, 18), "%d/%d" % [game.albie_hp, game.albie_max], 18, Color(1, 0.9, 0.9))
	# clones
	for cl: Dictionary in game.clones:
		var cc: Vector2 = _hex_to_pixel(cl["pos"])
		var on: bool = live.has(cl["pos"])
		var col2: Color = {"blank": Color(0.75, 0.9, 0.7), "brute": Color(0.2, 0.55, 0.25),
				"spitter": Color(0.3, 0.7, 0.75), "vat": Color(0.65, 0.4, 0.8)}[cl["type"]]
		if not on:
			col2 = col2.darkened(0.6)
		var sz: float = HEX * (0.3 if cl["type"] == "blank" else 0.46)
		draw_rect(Rect2(cc - Vector2(sz, sz), Vector2(sz, sz) * 2.0), col2)
		var tag: String = "blank" if cl["type"] == "blank" else String(cl["type"]).to_upper()
		if cl["type"] == "blank" and not cl["fed"].is_empty():
			tag = "blank (%s)" % cl["fed"][0]
		_text(cc + Vector2(0, -2), tag, 15, Color.WHITE)
		_text(cc + Vector2(0, 16), ("%d/%d" % [int(cl["hp"]), int(cl["max"])]) if on else "cut off", 15, Color(1, 0.95, 0.8))
	# packs and what they will do next
	for p: Dictionary in game.packs:
		var pc: Vector2 = _hex_to_pixel(p["pos"])
		var body := Color(0.55, 0.42, 0.35) if p["kind"] == "rat" else Color(0.75, 0.45, 0.15)
		draw_circle(pc, HEX * 0.5, Color(0, 0, 0, 0.6))
		draw_circle(pc, HEX * 0.45, body)
		_text(pc + Vector2(0, -2), HexRules.plural(String(p["kind"])), 16, Color.WHITE)
		_text(pc + Vector2(0, 18), "x%d" % int(p["count"]), 20, Color(1, 1, 0.7))
		if not game.playing():
			continue
		var todo: Dictionary = game.plan(p)
		var to: Vector2 = _hex_to_pixel(todo["at"])
		match String(todo["do"]):
			"move":
				_arrow(pc, to, Color(1.0, 0.5, 0.4, 0.8))
			"attack_albie", "attack_clone":
				_arrow(pc, to, Color(1.0, 0.15, 0.15))
				_text((pc + to) / 2.0 + Vector2(0, -8), "-%d" % int(todo["damage"]), 20, Color(1.0, 0.4, 0.4))
			"cut":
				_text(pc + Vector2(0, -HEX * 0.6), "CHEWING ROOT", 15, Color(1.0, 0.3, 0.2))
	if not game.playing():
		var won: bool = game.phase == "won"
		draw_rect(Rect2(BOARD_CENTER - Vector2(430, 70), Vector2(860, 140)), Color(0, 0, 0, 0.8))
		_text(BOARD_CENTER + Vector2(0, -8), "THE FLOOR IS YOURS" if won else "ALBIE WILTED", 44,
				Color(0.6, 1.0, 0.5) if won else Color(1.0, 0.4, 0.4), 840.0)
		_text(BOARD_CENTER + Vector2(0, 38), "Press R to play again", 22, Color.WHITE)


func _arrow(from: Vector2, to: Vector2, color: Color) -> void:
	var dir: Vector2 = (to - from).normalized()
	var a: Vector2 = from + dir * HEX * 0.5
	var b: Vector2 = to - dir * HEX * 0.55
	draw_line(a, b, color, 5.0)
	var side: Vector2 = dir.orthogonal() * 10.0
	draw_colored_polygon(PackedVector2Array([b + dir * 14.0, b + side, b - side]), color)
