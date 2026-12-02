extends Node2D
## Hex test scene (fight + feeding prototype, 12/2). Flat shapes only: this tests the rules, not the art.
## Open scenes/hex/HexTest.tscn and press F6. The old tower-defense build (Main.tscn, F5) is untouched.

const HEX: float = 74.0
const SQUASH: float = 0.62  # 2.5D camera: the board is seen from above and in front, so rows are squashed
const SLAB: float = 22.0  # visible thickness of a floor tile
const WALL_UP: float = 38.0  # how far a wall block rises above the floor
const STAND: float = 26.0  # units stand up off the floor by this much
const BOARD_CENTER := Vector2(660, 560)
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
	return BOARD_CENTER + Vector2(HEX * sqrt(3.0) * (h.x + h.y / 2.0), HEX * 1.5 * h.y * SQUASH)


func _pixel_to_hex(p: Vector2) -> Vector2i:
	var v: Vector2 = (p - BOARD_CENTER) / HEX
	v.y /= SQUASH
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


## The six corners of a hex top face as the camera sees it (squashed). Index 1 is the lower right
## corner, 2 the bottom point, 3 the lower left: the two faces between them are the ones we see.
func _corners(c: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in 6:
		var ang: float = deg_to_rad(60.0 * i - 30.0)
		pts.append(c + Vector2(cos(ang), sin(ang) * SQUASH) * size)
	return pts


func _ring(c: Vector2, size: float, color: Color, width: float) -> void:
	var pts: PackedVector2Array = _corners(c, size)
	pts.append(pts[0])
	draw_polyline(pts, color, width)


func _text(pos: Vector2, text: String, size: int, color: Color, w: float = 260.0) -> void:
	draw_string_outline(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 6, Color(0, 0, 0, 0.9))
	draw_string(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)


## A flat disc lying on the floor (shadows, bases).
func _disc(c: Vector2, radius: float, color: Color) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, SQUASH))
	draw_circle(Vector2.ZERO, radius, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One tile as a block: two visible side faces, then the top face. `up` raises it (walls).
func _block(h: Vector2i, art: String, up: float, fill: Color) -> void:
	var c: Vector2 = _hex_to_pixel(h) - Vector2(0, up)
	var top: PackedVector2Array = _corners(c, HEX)
	var drop := Vector2(0, SLAB + up)
	var wall: bool = up > 0.0
	var right := Color(0.13, 0.16, 0.17) if not wall else Color(0.11, 0.13, 0.14)
	var left := Color(0.08, 0.1, 0.11) if not wall else Color(0.06, 0.07, 0.08)
	draw_colored_polygon(PackedVector2Array([top[1], top[2], top[2] + drop, top[1] + drop]), right)
	draw_colored_polygon(PackedVector2Array([top[2], top[3], top[3] + drop, top[2] + drop]), left)
	# brick courses on the side faces, so the thickness reads as masonry
	var courses: int = int((SLAB + up) / 11.0)
	for k: int in range(1, courses + 1):
		var off := Vector2(0, 11.0 * k)
		draw_line(top[1] + off, top[2] + off, Color(0, 0, 0, 0.45), 2.0)
		draw_line(top[2] + off, top[3] + off, Color(0, 0, 0, 0.45), 2.0)
	draw_line(top[2], top[2] + drop, Color(0, 0, 0, 0.6), 2.0)
	if tiles.has(art):
		var sz := Vector2(sqrt(3.0) * HEX, 2.0 * HEX * SQUASH)
		draw_texture_rect(tiles[art], Rect2(c - sz / 2.0, sz), false)
	else:
		draw_colored_polygon(top, fill)
	top.append(top[0])
	draw_polyline(top, Color(0, 0, 0, 0.55), 2.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2(-4000, -4000), Vector2(8000, 8000)), Color(0.05, 0.06, 0.07))
	var live: Dictionary = game.connected()
	var pipes: Dictionary = {}
	for s: Variant in game.data.get("spawns", []):
		pipes[Vector2i(int(s["at"][0]), int(s["at"][1]))] = true
	var glow: Array[Vector2i] = game.targets(action)
	# back rows first, so nearer tiles overlap the ones behind them
	var order: Array[Vector2i] = game.cells()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x))
	for h: Vector2i in order:
		var c: Vector2 = _hex_to_pixel(h)
		if game.walls.has(h):
			_block(h, "wall", WALL_UP, Color(0.1, 0.11, 0.12))
			continue
		var art: String = "pipe" if pipes.has(h) else ("floor_b" if posmod(h.x * 7 + h.y * 13, 3) == 0 else "floor_a")
		_block(h, art, 0.0, Color(0.17, 0.2, 0.21))
		if game.roots.has(h):
			draw_colored_polygon(_corners(c, HEX - 3.0), Color(0.2, 0.8, 0.2, 0.42) if live.has(h) else Color(0.6, 0.5, 0.1, 0.3))
		if pipes.has(h) and not tiles.has("pipe"):
			_disc(c, HEX * 0.5, Color(0, 0, 0, 0.7))
		if game.gnawed.has(h):
			_ring(c, HEX - 6.0, Color(1.0, 0.25, 0.2), 5.0)
	# root lines
	for h: Vector2i in game.roots:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
			if game.roots.has(h + d):
				var col := Color(0.35, 0.75, 0.3) if live.has(h) and live.has(h + d) else Color(0.5, 0.45, 0.25)
				draw_line(_hex_to_pixel(h), _hex_to_pixel(h + d), col, 9.0)
	# what the chosen action can reach
	for h: Vector2i in glow:
		_ring(_hex_to_pixel(h), HEX - 5.0, Color(1.0, 0.9, 0.3), 4.0)
	if game.in_board(hover):
		_ring(_hex_to_pixel(hover), HEX - 9.0, Color(1, 1, 1, 0.7), 2.0)
	# everything that stands on the board, back to front
	var standing: Array[Dictionary] = [{"pos": game.albie_pos, "what": "albie"}]
	for cl: Dictionary in game.clones:
		standing.append({"pos": cl["pos"], "what": "clone", "ref": cl})
	for p: Dictionary in game.packs:
		standing.append({"pos": p["pos"], "what": "pack", "ref": p})
	standing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["pos"].y < b["pos"].y)
	for s2: Dictionary in standing:
		var foot: Vector2 = _hex_to_pixel(s2["pos"])
		var body: Vector2 = foot - Vector2(0, STAND)
		_disc(foot, HEX * 0.5, Color(0, 0, 0, 0.45))
		match String(s2["what"]):
			"albie":
				draw_rect(Rect2(foot - Vector2(7, STAND + 6), Vector2(14, STAND + 6)), Color(0.3, 0.5, 0.15))
				draw_circle(body - Vector2(0, 22), HEX * 0.5, Color(0.85, 0.2, 0.6))
				draw_circle(body - Vector2(0, 22), HEX * 0.4, Color(0.6, 0.8, 0.2))
				_text(body + Vector2(0, -24), "ALBIE", 18, Color.WHITE)
				_text(body + Vector2(0, -4), "%d/%d" % [game.albie_hp, game.albie_max], 18, Color(1, 0.9, 0.9))
			"clone":
				var cl2: Dictionary = s2["ref"]
				var on: bool = live.has(cl2["pos"])
				var col2: Color = {"blank": Color(0.75, 0.9, 0.7), "brute": Color(0.2, 0.55, 0.25),
						"spitter": Color(0.3, 0.7, 0.75), "vat": Color(0.65, 0.4, 0.8)}[cl2["type"]]
				if not on:
					col2 = col2.darkened(0.6)
				var half: float = HEX * (0.26 if cl2["type"] == "blank" else 0.4)
				var tall: float = HEX * (0.5 if cl2["type"] == "blank" else 0.85)
				draw_rect(Rect2(foot - Vector2(half, tall), Vector2(half * 2.0, tall)), col2.darkened(0.25))
				draw_rect(Rect2(foot - Vector2(half, tall), Vector2(half * 2.0, tall * 0.3)), col2)
				var tag: String = "blank" if cl2["type"] == "blank" else String(cl2["type"]).to_upper()
				if cl2["type"] == "blank" and not cl2["fed"].is_empty():
					tag = "blank (%s)" % cl2["fed"][0]
				_text(foot + Vector2(0, -tall * 0.5 - 2), tag, 15, Color.WHITE)
				_text(foot + Vector2(0, -tall * 0.5 + 16), ("%d/%d" % [int(cl2["hp"]), int(cl2["max"])]) if on else "cut off", 15, Color(1, 0.95, 0.8))
			"pack":
				var p2: Dictionary = s2["ref"]
				var fur := Color(0.55, 0.42, 0.35) if p2["kind"] == "rat" else Color(0.75, 0.45, 0.15)
				draw_circle(body, HEX * 0.44, Color(0, 0, 0, 0.7))
				draw_circle(body, HEX * 0.4, fur)
				_text(body + Vector2(0, -4), HexRules.plural(String(p2["kind"])), 16, Color.WHITE)
				_text(body + Vector2(0, 16), "x%d" % int(p2["count"]), 20, Color(1, 1, 0.7))
	# what each pack will do next
	if game.playing():
		for p3: Dictionary in game.packs:
			var from: Vector2 = _hex_to_pixel(p3["pos"]) - Vector2(0, STAND)
			var todo: Dictionary = game.plan(p3)
			var to: Vector2 = _hex_to_pixel(todo["at"]) - Vector2(0, STAND)
			match String(todo["do"]):
				"move":
					_arrow(from, to, Color(1.0, 0.5, 0.4, 0.8))
				"attack_albie", "attack_clone":
					_arrow(from, to, Color(1.0, 0.15, 0.15))
					_text((from + to) / 2.0 + Vector2(0, -8), "-%d" % int(todo["damage"]), 20, Color(1.0, 0.4, 0.4))
				"cut":
					_text(from + Vector2(0, -HEX * 0.6), "CHEWING ROOT", 15, Color(1.0, 0.3, 0.2))
	else:
		var won: bool = game.phase == "won"
		draw_rect(Rect2(BOARD_CENTER - Vector2(430, 70), Vector2(860, 140)), Color(0, 0, 0, 0.8))
		_text(BOARD_CENTER + Vector2(0, -8), "THE FLOOR IS YOURS" if won else "ALBIE WILTED", 44,
				Color(0.6, 1.0, 0.5) if won else Color(1.0, 0.4, 0.4), 840.0)
		_text(BOARD_CENTER + Vector2(0, 38), "Press R to play again", 22, Color.WHITE)


func _arrow(from: Vector2, to: Vector2, color: Color) -> void:
	var dir: Vector2 = (to - from).normalized()
	var a: Vector2 = from + dir * HEX * 0.45
	var b: Vector2 = to - dir * HEX * 0.5
	draw_line(a, b, color, 5.0)
	var side: Vector2 = dir.orthogonal() * 10.0
	draw_colored_polygon(PackedVector2Array([b + dir * 14.0, b + side, b - side]), color)
