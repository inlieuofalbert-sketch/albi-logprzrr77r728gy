extends Node2D
## Hex test scene (fight + feeding prototype, 12/2). Flat shapes only: this tests the rules, not the art.
## Open scenes/hex/HexTest.tscn and press F6. The old tower-defense build (Main.tscn, F5) is untouched.

const HEX: float = 74.0
# 2.5D camera. The board geometry follows the ChatGPT block art (assets/hex/block_*.png), measured on
# the 495 px wide source tile: slanted edge 104 px tall, straight edge 122 px, visible side face 52 px.
const TILE_W: float = 148.0
const ART_K: float = TILE_W / 495.0
const SLANT: float = 104.0 * ART_K
const STRAIGHT: float = 122.0 * ART_K
const SLAB: float = 52.0 * ART_K  # visible thickness of a floor block
const WALL_UP: float = 40.0  # how far a wall rises above the floor when there is no wall art
const STAND: float = 24.0  # units stand up off the floor by this much
const BOARD_CENTER := Vector2(660, 540)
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
var units: Dictionary = {}  # optional art: res://assets/hex/unit_<name>.png
const UNIT_TALL: Dictionary = {"albie": 128.0, "blank": 54.0, "brute": 94.0, "spitter": 104.0, "vat": 74.0, "rat": 70.0, "roach": 66.0}
var tiles: Dictionary = {}  # optional art: res://assets/hex/block_<name>.png (floor_a, floor_b, pipe, wall)


func _ready() -> void:
	font = ThemeDB.fallback_font
	game = HexRules.new()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for n: String in ["block_floor_a", "block_floor_b", "block_pipe", "block_wall"]:
		var path: String = "res://assets/hex/%s.png" % n
		if ResourceLoader.exists(path):
			tiles[n] = load(path)
	for n2: String in UNIT_TALL:
		var upath: String = "res://assets/hex/unit_%s.png" % n2
		if ResourceLoader.exists(upath):
			units[n2] = load(upath)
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
	return BOARD_CENTER + Vector2(TILE_W * (h.x + h.y / 2.0), (SLANT + STRAIGHT) * h.y)


## The cell whose top face is under the pointer (nearest centre is exact enough for this shape).
func _pixel_to_hex(p: Vector2) -> Vector2i:
	var best := Vector2i(99, 99)
	var best_d: float = TILE_W * 0.62
	for h: Vector2i in game.cells():
		var d: float = (_hex_to_pixel(h) - p).length()
		if d < best_d:
			best_d = d
			best = h
	return best


## The six corners of a top face, clockwise from the upper right. `scale` below 1 pulls them in.
## 1 is the lower right corner, 2 the front point, 3 the lower left: the visible sides hang from those.
func _corners(c: Vector2, scale: float = 1.0) -> PackedVector2Array:
	var hw: float = TILE_W / 2.0 * scale
	var hs: float = STRAIGHT / 2.0 * scale
	var tip: float = (STRAIGHT / 2.0 + SLANT) * scale
	return PackedVector2Array([c + Vector2(hw, -hs), c + Vector2(hw, hs), c + Vector2(0, tip),
			c + Vector2(-hw, hs), c + Vector2(-hw, -hs), c + Vector2(0, -tip)])


func _ring(c: Vector2, scale: float, color: Color, width: float) -> void:
	var pts: PackedVector2Array = _corners(c, scale)
	pts.append(pts[0])
	draw_polyline(pts, color, width)


func _text(pos: Vector2, text: String, size: int, color: Color, w: float = 260.0) -> void:
	draw_string_outline(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, 6, Color(0, 0, 0, 0.9))
	draw_string(font, pos - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)


## A flat disc lying on the floor (shadows, bases).
func _disc(c: Vector2, radius: float, color: Color) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, 0.55))
	draw_circle(Vector2.ZERO, radius, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One tile as a block. With art: the sprite, anchored by the front point of its base.
## Without art: two side faces and a flat top drawn in code. `up` raises the fallback block (walls).
func _block(h: Vector2i, art: String, up: float, fill: Color) -> void:
	var c: Vector2 = _hex_to_pixel(h)
	if tiles.has(art):
		var tex: Texture2D = tiles[art]
		var size := Vector2(tex.get_width(), tex.get_height()) * ART_K
		var base := c + Vector2(0, STRAIGHT / 2.0 + SLANT + SLAB)
		draw_texture_rect(tex, Rect2(base - Vector2(size.x / 2.0, size.y), size), false)
		return
	c -= Vector2(0, up)
	var top: PackedVector2Array = _corners(c)
	var drop := Vector2(0, SLAB + up)
	draw_colored_polygon(PackedVector2Array([top[1], top[2], top[2] + drop, top[1] + drop]), Color(0.13, 0.16, 0.17))
	draw_colored_polygon(PackedVector2Array([top[2], top[3], top[3] + drop, top[2] + drop]), Color(0.08, 0.1, 0.11))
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
			_block(h, "block_wall", WALL_UP, Color(0.1, 0.11, 0.12))
			continue
		var art: String = "block_pipe" if pipes.has(h) else ("block_floor_b" if posmod(h.x * 7 + h.y * 13, 3) == 0 else "block_floor_a")
		_block(h, art, 0.0, Color(0.17, 0.2, 0.21))
		if game.roots.has(h):
			draw_colored_polygon(_corners(c, 0.96), Color(0.2, 0.8, 0.2, 0.42) if live.has(h) else Color(0.6, 0.5, 0.1, 0.3))
		if pipes.has(h) and not tiles.has("block_pipe"):
			_disc(c, HEX * 0.5, Color(0, 0, 0, 0.7))
		if game.gnawed.has(h):
			_ring(c, 0.9, Color(1.0, 0.25, 0.2), 5.0)
	# root lines
	for h: Vector2i in game.roots:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
			if game.roots.has(h + d):
				var col := Color(0.35, 0.75, 0.3) if live.has(h) and live.has(h + d) else Color(0.5, 0.45, 0.25)
				draw_line(_hex_to_pixel(h), _hex_to_pixel(h + d), col, 9.0)
	# what the chosen action can reach
	for h: Vector2i in glow:
		_ring(_hex_to_pixel(h), 0.93, Color(1.0, 0.9, 0.3), 4.0)
	if game.in_board(hover):
		_ring(_hex_to_pixel(hover), 0.86, Color(1, 1, 1, 0.7), 2.0)
	# everything that stands on the board, back to front
	var standing: Array[Dictionary] = [{"pos": game.albie_pos, "what": "albie"}]
	for cl: Dictionary in game.clones:
		standing.append({"pos": cl["pos"], "what": "clone", "ref": cl})
	for p: Dictionary in game.packs:
		standing.append({"pos": p["pos"], "what": "pack", "ref": p})
	standing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["pos"].y < b["pos"].y)
	var labels: Array[Array] = []  # drawn after every sprite, so a nearer unit never hides a label
	for s2: Dictionary in standing:
		var foot: Vector2 = _hex_to_pixel(s2["pos"])
		var body: Vector2 = foot - Vector2(0, STAND)
		_disc(foot, HEX * 0.5, Color(0, 0, 0, 0.45))
		match String(s2["what"]):
			"albie":
				if not _sprite("albie", foot):
					draw_rect(Rect2(foot - Vector2(7, STAND + 6), Vector2(14, STAND + 6)), Color(0.3, 0.5, 0.15))
					draw_circle(body - Vector2(0, 22), HEX * 0.5, Color(0.85, 0.2, 0.6))
					draw_circle(body - Vector2(0, 22), HEX * 0.4, Color(0.6, 0.8, 0.2))
					_text(body + Vector2(0, -24), "ALBIE", 18, Color.WHITE)
				labels.append([foot + Vector2(0, 30), "Albie %d/%d" % [game.albie_hp, game.albie_max], 17, Color(1, 0.9, 0.9)])
			"clone":
				var cl2: Dictionary = s2["ref"]
				var on: bool = live.has(cl2["pos"])
				var type: String = cl2["type"]
				if not _sprite(type, foot, Color.WHITE if on else Color(0.35, 0.35, 0.4)):
					var col2: Color = {"blank": Color(0.75, 0.9, 0.7), "brute": Color(0.2, 0.55, 0.25),
							"spitter": Color(0.3, 0.7, 0.75), "vat": Color(0.65, 0.4, 0.8)}[type]
					if not on:
						col2 = col2.darkened(0.6)
					var half: float = HEX * (0.26 if type == "blank" else 0.4)
					var tall: float = HEX * (0.5 if type == "blank" else 0.85)
					draw_rect(Rect2(foot - Vector2(half, tall), Vector2(half * 2.0, tall)), col2)
				var tag: String = type.capitalize()
				if type == "blank" and not cl2["fed"].is_empty():
					tag = "Blank (ate %s)" % cl2["fed"][0]
				labels.append([foot + Vector2(0, 28), ("%s %d/%d" % [tag, int(cl2["hp"]), int(cl2["max"])]) if on else tag + ": cut off", 15, Color(0.8, 1.0, 0.8)])
			"pack":
				var p2: Dictionary = s2["ref"]
				if not _sprite(String(p2["kind"]), foot):
					var fur := Color(0.55, 0.42, 0.35) if p2["kind"] == "rat" else Color(0.75, 0.45, 0.15)
					draw_circle(body, HEX * 0.44, Color(0, 0, 0, 0.7))
					draw_circle(body, HEX * 0.4, fur)
				labels.append([foot + Vector2(0, 28), "%s x%d" % [HexRules.plural(String(p2["kind"])), int(p2["count"])], 18, Color(1, 1, 0.7)])
	for l: Array in labels:
		_text(l[0], l[1], l[2], l[3])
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


## Draws a unit sprite standing on `foot`. Returns false when there is no art for it.
func _sprite(kind: String, foot: Vector2, tint: Color = Color.WHITE) -> bool:
	if not units.has(kind):
		return false
	var tex: Texture2D = units[kind]
	var tall: float = UNIT_TALL[kind]
	var size := Vector2(tex.get_width() * tall / tex.get_height(), tall)
	draw_texture_rect(tex, Rect2(foot + Vector2(-size.x / 2.0, 10.0 - size.y), size), false, tint)
	return true


func _arrow(from: Vector2, to: Vector2, color: Color) -> void:
	var dir: Vector2 = (to - from).normalized()
	var a: Vector2 = from + dir * HEX * 0.45
	var b: Vector2 = to - dir * HEX * 0.5
	draw_line(a, b, color, 5.0)
	var side: Vector2 = dir.orthogonal() * 10.0
	draw_colored_polygon(PackedVector2Array([b + dir * 14.0, b + side, b - side]), color)
