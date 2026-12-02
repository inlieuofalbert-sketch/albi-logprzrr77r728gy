extends Node2D
## Hex test scene (fight + feeding prototype, 12/2). Flat shapes only: this tests the rules, not the art.
## Open scenes/hex/HexTest.tscn and press F6. The old tower-defense build (Main.tscn, F5) is untouched.

const HEX: float = 74.0
# 2.5D camera. The board geometry follows the ChatGPT floating-block art (assets/hex/block_*.png),
# measured on the 321 px wide source tile: slanted edge 69 px tall, straight edge about 90 px,
# masonry band about 64 px, upper-left corner of the top face at row 75 of every sprite.
const TILE_W: float = 148.0
const ART_K: float = TILE_W / 321.0
const SLANT: float = 69.0 * ART_K
const STRAIGHT: float = 90.0 * ART_K
const SLAB: float = 64.0 * ART_K
const ART_CORNER_ROW: float = 75.0
const GAP: float = 1.05  # tiles drift a little apart
const BOB: float = 2.5  # and bob by this many pixels
const WALL_UP: float = 24.0
const STAND: float = 24.0  # units stand up off the floor by this much
# Albie's poses share one canvas (475 x 414, roots centred at x = 179, idle pose 406 px tall).
const ALBIE_K: float = 128.0 / 406.0
const ALBIE_ANCHOR_X: float = 179.0
const PACK_K: Dictionary = {"rat": 70.0 / 224.0, "roach": 66.0 / 214.0}
const BOARD_CENTER := Vector2(660, 500)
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
var art: Dictionary = {}  # every other optional sprite, by file name without .png
var clock: float = 0.0
var pose: String = "idle"
var pose_left: float = 0.0
var effects: Array[Dictionary] = []  # {"tex": Texture2D, "at": Vector2i, "left": float}
const FX_TIME: float = 0.8
const ART_NAMES: Array[String] = ["backdrop", "block_puddle", "block_grate", "root_hub", "root_lr", "root_diag", "root_stump",
		"unit_albie_idle", "unit_albie_bite", "unit_albie_tongue", "unit_albie_swallow", "unit_albie_hurt",
		"unit_rat_s", "unit_rat_m", "unit_rat_l", "unit_roach_s", "unit_roach_m", "unit_roach_l",
		"fx_bite", "fx_acid", "fx_puddle", "fx_gulp", "fx_grow", "fx_chew", "fx_heal", "fx_burst",
		"icon_grow", "icon_bite", "icon_tongue", "icon_swallow", "icon_bud", "icon_rat", "icon_roach", "icon_end", "icon_hp"]
var units: Dictionary = {}  # optional art: res://assets/hex/unit_<name>.png
const UNIT_TALL: Dictionary = {"blank": 54.0, "brute": 94.0, "spitter": 104.0, "vat": 74.0}
var tiles: Dictionary = {}  # optional art: res://assets/hex/block_<name>.png (floor_a, floor_b, pipe, wall)


func _ready() -> void:
	font = ThemeDB.fallback_font
	game = HexRules.new()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for n: String in ["block_floor_a", "block_floor_b", "block_pipe", "block_wall"]:
		var path: String = "res://assets/hex/%s.png" % n
		if ResourceLoader.exists(path):
			tiles[n] = load(path)
	for n3: String in ART_NAMES:
		var apath: String = "res://assets/hex/%s.png" % n3
		if ResourceLoader.exists(apath):
			art[n3] = load(apath)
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
		_icon(b, String(a["id"]).trim_prefix("feed_"))
		b.pressed.connect(_pick.bind(a["id"]))
		box.add_child(b)
		buttons[a["id"]] = b
	var end := Button.new()
	end.text = "Space  End turn"
	end.focus_mode = Control.FOCUS_NONE
	end.add_theme_font_size_override("font_size", 19)
	_icon(end, "end")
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


func _icon(b: Button, name: String) -> void:
	if art.has("icon_" + name):
		b.icon = art["icon_" + name]
		b.add_theme_constant_override("icon_max_width", 30)


func _process(delta: float) -> void:
	clock += delta
	if pose_left > 0.0:
		pose_left -= delta
		if pose_left <= 0.0:
			pose = "idle"
	for e: Dictionary in effects.duplicate():
		e["left"] -= delta
		if e["left"] <= 0.0:
			effects.erase(e)
	queue_redraw()


## Turns what the rules just reported into poses and effects.
func _show_events() -> void:
	for e: Dictionary in game.events:
		var fx: String = e["fx"]
		if e["at"] == game.albie_pos and fx == "hurt":
			pose = "hurt"
			pose_left = 0.7
		elif fx == "tongue":
			pose = "tongue"
			pose_left = 0.6
		elif fx == "gulp":
			pose = "swallow"
			pose_left = 0.8
		elif fx == "bite" and HexRules.dist(e["at"], game.albie_pos) == 1 and game.clone_at(e["at"]).is_empty() and game.ap < 99:
			pose = "bite"
			pose_left = 0.5
		if art.has("fx_" + fx):
			effects.append({"tex": art["fx_" + fx], "at": e["at"], "left": FX_TIME})
	game.events.clear()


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
	_show_events()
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

func _hex_base(h: Vector2i) -> Vector2:
	return BOARD_CENTER + Vector2(TILE_W * (h.x + h.y / 2.0), (SLANT + STRAIGHT) * h.y) * GAP


## Where a cell is drawn right now: its place on the board plus a slow drift up and down.
func _hex_to_pixel(h: Vector2i) -> Vector2:
	return _hex_base(h) + Vector2(0, sin(clock * 1.3 + h.x * 1.7 + h.y * 2.9) * BOB)


## The cell whose top face is under the pointer (nearest centre is exact enough for this shape).
func _pixel_to_hex(p: Vector2) -> Vector2i:
	var best := Vector2i(99, 99)
	var best_d: float = TILE_W * 0.62
	for h: Vector2i in game.cells():
		var d: float = (_hex_base(h) - p).length()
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


## One tile as a block. With art: the sprite, lined up on the upper-left corner of its top face.
## Without art: two side faces and a flat top drawn in code. `up` raises the fallback block (walls).
func _block(h: Vector2i, name: String, up: float, fill: Color) -> void:
	var c: Vector2 = _hex_to_pixel(h)
	var tex: Texture2D = tiles.get(name, art.get(name))
	if tex != null:
		var size := Vector2(tex.get_width(), tex.get_height()) * ART_K
		draw_texture_rect(tex, Rect2(c + Vector2(-TILE_W / 2.0, -STRAIGHT / 2.0 - ART_CORNER_ROW * ART_K), size), false)
		return
	c -= Vector2(0, up)
	var top: PackedVector2Array = _corners(c)
	var drop := Vector2(0, SLAB + up)
	draw_colored_polygon(PackedVector2Array([top[1], top[2], top[2] + drop, top[1] + drop]), Color(0.13, 0.16, 0.17))
	draw_colored_polygon(PackedVector2Array([top[2], top[3], top[3] + drop, top[2] + drop]), Color(0.08, 0.1, 0.11))
	draw_colored_polygon(top, fill)
	top.append(top[0])
	draw_polyline(top, Color(0, 0, 0, 0.55), 2.0)


## A sprite lying on the floor, `wide` pixels across, centred on `c`. `flip` mirrors it left to right.
func _flat(name: String, c: Vector2, wide: float, tint: Color, flip: bool = false) -> bool:
	if not art.has(name):
		return false
	var tex: Texture2D = art[name]
	var size := Vector2(wide, wide * tex.get_height() / tex.get_width())
	draw_texture_rect(tex, Rect2(c - size / 2.0, Vector2(-size.x if flip else size.x, size.y)), false, tint)
	return true


func _draw() -> void:
	draw_rect(Rect2(Vector2(-4000, -4000), Vector2(8000, 8000)), Color(0.05, 0.06, 0.07))
	var view: Vector2 = get_viewport_rect().size
	if art.has("backdrop"):
		# cover the whole window, cropped evenly if the shapes differ; nearest filtering off for a painting
		var btex: Texture2D = art["backdrop"]
		var k: float = maxf(view.x / btex.get_width(), view.y / btex.get_height())
		var bsize := Vector2(btex.get_width(), btex.get_height()) * k
		draw_texture_rect(btex, Rect2((view - bsize) / 2.0, bsize), false, Color(0.8, 0.8, 0.8))
	draw_rect(Rect2(Vector2(PANEL_X - 24.0, 0), Vector2(view.x - PANEL_X + 24.0, view.y)), Color(0.03, 0.04, 0.05, 0.82))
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
		var pick: int = posmod(h.x * 7 + h.y * 13, 9)
		var tile: String = "block_pipe" if pipes.has(h) else (["block_floor_a", "block_floor_b", "block_floor_a", "block_puddle", "block_floor_a", "block_floor_b", "block_grate", "block_floor_a", "block_floor_b"][pick])
		if not tiles.has(tile) and not art.has(tile):
			tile = "block_floor_a"
		_block(h, tile, 0.0, Color(0.17, 0.2, 0.21))
		if game.roots.has(h):
			draw_colored_polygon(_corners(c, 0.96), (Color(0.2, 0.8, 0.2, 0.2) if live.has(h) else Color(0.6, 0.5, 0.1, 0.2)) if art.has("root_hub") else (Color(0.2, 0.8, 0.2, 0.42) if live.has(h) else Color(0.6, 0.5, 0.1, 0.3)))
		if pipes.has(h) and not tiles.has("block_pipe"):
			_disc(c, HEX * 0.5, Color(0, 0, 0, 0.7))
		if game.gnawed.has(h):
			_ring(c, 0.9, Color(1.0, 0.25, 0.2), 5.0)
	# roots: a segment between joined cells and a knot on each cell; cut-off roots go dull
	var dull := Color(0.55, 0.45, 0.35)
	for h: Vector2i in game.roots:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
			if not game.roots.has(h + d):
				continue
			var joined: bool = live.has(h) and live.has(h + d)
			var mid: Vector2 = (_hex_to_pixel(h) + _hex_to_pixel(h + d)) / 2.0
			var seg: String = "root_lr" if d == Vector2i(1, 0) else "root_diag"
			if not _flat(seg, mid, TILE_W * (0.72 if d == Vector2i(1, 0) else 0.6), Color.WHITE if joined else dull, d == Vector2i(-1, 1)):
				draw_line(_hex_to_pixel(h), _hex_to_pixel(h + d), Color(0.35, 0.75, 0.3) if joined else Color(0.5, 0.45, 0.25), 9.0)
	for h: Vector2i in game.roots:
		if h == game.albie_pos:
			continue
		if game.gnawed.has(h):
			_flat("root_stump", _hex_to_pixel(h), TILE_W * 0.5, Color.WHITE)
		else:
			_flat("root_hub", _hex_to_pixel(h), TILE_W * 0.42, Color.WHITE if live.has(h) else dull)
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
				if art.has("unit_albie_" + pose):
					var atex: Texture2D = art["unit_albie_" + pose]
					var asize := Vector2(atex.get_width(), atex.get_height()) * ALBIE_K
					draw_texture_rect(atex, Rect2(foot + Vector2(-ALBIE_ANCHOR_X * ALBIE_K, 10.0 - asize.y), asize), false)
				else:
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
				var grade: String = "s" if int(p2["count"]) <= 3 else ("m" if int(p2["count"]) <= 6 else "l")
				var pname: String = "unit_%s_%s" % [p2["kind"], grade]
				if art.has(pname):
					var ptex: Texture2D = art[pname]
					var psize := Vector2(ptex.get_width(), ptex.get_height()) * float(PACK_K[p2["kind"]])
					draw_texture_rect(ptex, Rect2(foot + Vector2(-psize.x / 2.0, 10.0 - psize.y), psize), false)
				else:
					var fur := Color(0.55, 0.42, 0.35) if p2["kind"] == "rat" else Color(0.75, 0.45, 0.15)
					draw_circle(body, HEX * 0.44, Color(0, 0, 0, 0.7))
					draw_circle(body, HEX * 0.4, fur)
				labels.append([foot + Vector2(0, 28), "%s x%d" % [HexRules.plural(String(p2["kind"])), int(p2["count"])], 18, Color(1, 1, 0.7)])
	for l: Array in labels:
		_text(l[0], l[1], l[2], l[3])
	# short-lived effects, rising and fading
	for e: Dictionary in effects:
		var life: float = float(e["left"]) / FX_TIME
		var etex: Texture2D = e["tex"]
		var esize := Vector2(96.0, 96.0 * etex.get_height() / etex.get_width())
		var at: Vector2 = _hex_to_pixel(e["at"]) - Vector2(0, STAND + (1.0 - life) * 18.0)
		draw_texture_rect(etex, Rect2(at - esize / 2.0, esize), false, Color(1, 1, 1, minf(1.0, life * 2.0)))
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
