extends Node2D
## Hex test scene, hive version (12/2 evening): Leyline Pot (called the heart in code), energy, grabbing root, roots from meals.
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
const HEART_K: float = 0.3  # Leyline Pot art, about 530 x 450: a squat pot with roots spilling round it
const PACK_K: Dictionary = {"rat": 70.0 / 224.0, "roach": 66.0 / 214.0}
const BOARD_CENTER := Vector2(660, 500)
const PANEL_X: float = 1280.0
const ACTIONS: Array[Dictionary] = [
	{"id": "grow", "key": KEY_1, "label": "1  Place a root  (1 meal)", "icon": "grow"},
	{"id": "bud", "key": KEY_2, "label": "2  Bud a seedling  (2 energy)", "icon": "bud"},
	{"id": "feed_rat", "key": KEY_3, "label": "3  Feed seedling a rat meal", "icon": "rat"},
	{"id": "feed_roach", "key": KEY_4, "label": "4  Feed seedling a roach meal", "icon": "roach"},
	{"id": "wake", "key": KEY_5, "label": "5  Wake a plant  (1 energy)", "icon": "hp"},
	{"id": "grab", "key": KEY_6, "label": "6  Grabbing root  (1 energy)", "icon": "tongue"},
	{"id": "absorb", "key": KEY_7, "label": "7  Absorb held pack  (1 energy)", "icon": "swallow"},
	{"id": "hand", "key": KEY_8, "label": "8  Hand held pack to a plant  (1 energy)", "icon": "bite"},
]
const HELP: String = """GOAL: cover every floor hex with roots. You lose if the Leyline Pot breaks.
Pick an action (keys 1-8), click a glowing hex. Space ends the turn. R restarts.
- ENERGY refills every turn and grows as roots spread. What you do not spend is lost.
- Plants SLEEP unless you wake them: 1 energy each, every turn. Awake plants attack by themselves.
- MEALS buy roots (1 each) or feed seedlings. A plant kill gives 2 meals.
- Two meals decide a seedling: rat+rat BRUTE (tough, holds vermin), roach+roach VAT (acid all round), rat+roach SPITTER (hits from 3 hexes).
- GRABBING ROOT: snatch a pack of 3 or fewer within 2 hexes. It bites the pot while held. Next turn, ABSORB it (click the pot) for 4 meals and 1 HP, or HAND it alive to a plant: a seedling grows at once; a grown plant is healed and boosted for 2 turns.
- Vermin that sit on a root for a turn chew through it. Red arrows show their next move.
- Roaches have shells (1 less damage) and go for plants. Rats go for the pot. Wave on turn 10."""

var game: HexRules
var action: String = "grow"
var hover: Vector2i = Vector2i(99, 99)
var font: Font
var buttons: Dictionary = {}
var status: Label
var feed_box: RichTextLabel
var note: Label
var logged: bool = false
var art: Dictionary = {}  # every other optional sprite, by file name without .png
var clock: float = 0.0
var face: String = "content"  # Albie upstairs: content, hungry, fed, alarmed, asleep, smug
var face_left: float = 0.0
var heart_look: String = "healthy"
var heart_left: float = 0.0
var kills_seen: int = 0
var effects: Array[Dictionary] = []  # {"tex": Texture2D, "at": Vector2i, "left": float}
const FX_TIME: float = 0.8
const ART_NAMES: Array[String] = ["backdrop", "block_puddle", "block_grate", "root_hub", "root_lr", "root_diag", "root_stump",
		"heart_healthy", "heart_feeding", "heart_hurt", "heart_dormant",
		"pot_content", "pot_hungry", "pot_fed", "pot_alarmed", "pot_asleep", "pot_smug",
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
		_icon(b, String(a["icon"]))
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
	feed_box.custom_minimum_size = Vector2(600, 132)
	feed_box.scroll_following = true
	feed_box.add_theme_font_size_override("normal_font_size", 18)
	box.add_child(feed_box)
	var help := Label.new()
	help.text = HELP
	help.add_theme_font_size_override("font_size", 13)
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
	if face_left > 0.0:
		face_left -= delta
	if heart_left > 0.0:
		heart_left -= delta
	for e: Dictionary in effects.duplicate():
		e["left"] -= delta
		if e["left"] <= 0.0:
			effects.erase(e)
	queue_redraw()


## Turns what the rules just reported into Albie's face upstairs, the heart's look, and effects.
func _show_events() -> void:
	for e: Dictionary in game.events:
		var fx: String = e["fx"]
		if fx == "hurt":
			face = "alarmed"
			face_left = 1.6
			heart_look = "hurt"
			heart_left = 1.0
		elif fx == "gulp":
			face = "fed"
			face_left = 2.0
			if e["at"] == game.heart_pos:
				heart_look = "feeding"
				heart_left = 1.4
		if art.has("fx_" + fx):
			effects.append({"tex": art["fx_" + fx], "at": e["at"], "left": FX_TIME})
	game.events.clear()
	if int(game.stats["plant_kills"]) > kills_seen and face_left <= 0.0:
		face = "smug"
		face_left = 1.6
	kills_seen = int(game.stats["plant_kills"])


## The face Albie is making upstairs right now.
func _face() -> String:
	if game.phase == "lost":
		return "asleep"
	if game.phase == "won":
		return "smug"
	if face_left > 0.0:
		return face
	if not game.held().is_empty() or not game.targets("grab").is_empty():
		return "hungry"
	return "content"


func _heart_look() -> String:
	if game.phase == "lost":
		return "dormant"
	if heart_left > 0.0:
		return heart_look
	return "hurt" if game.heart_hp * 3 <= game.heart_max else "healthy"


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
			kills_seen = 0
			face_left = 0.0
			heart_left = 0.0
			note.text = ""
			_refresh()


func _refresh() -> void:
	_show_events()
	var wave: String = "THE WAVE IS HERE" if game.phase == "wave" else "Wave in %d turns" % game.turns_to_wave()
	if game.phase == "won":
		wave = "FLOOR COVERED"
	elif game.phase == "lost":
		wave = "THE POT WENT DARK"
	var cov: Array[int] = game.coverage()
	status.text = "Turn %d   |   %s\nRoots %d/%d   |   Leyline Pot %d/%d HP\nEnergy %d (makes %d a turn)   |   Plants %d/%d\nMeals:  rat %d   roach %d" % [
		game.turn, wave, cov[0], cov[1], game.heart_hp, game.heart_max, game.energy, game.income(),
		game.plants.size(), int(game.data.get("max_plants", 5)), int(game.meals["rat"]), int(game.meals["roach"])]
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
	var pipes: Dictionary = game.pipe_hexes()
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
			if not _flat(seg, mid, TILE_W * (0.72 if d == Vector2i(1, 0) else 0.6), Color(1, 1, 1, 0.6) if joined else dull, d == Vector2i(-1, 1)):
				draw_line(_hex_to_pixel(h), _hex_to_pixel(h + d), Color(0.35, 0.75, 0.3) if joined else Color(0.5, 0.45, 0.25), 9.0)
	for h: Vector2i in game.roots:
		if h == game.heart_pos:
			continue
		if game.gnawed.has(h):
			_flat("root_stump", _hex_to_pixel(h), TILE_W * 0.5, Color.WHITE)
		else:
			_flat("root_hub", _hex_to_pixel(h), TILE_W * 0.34, Color(1, 1, 1, 0.7) if live.has(h) else dull)
	# what the chosen action can reach
	for h: Vector2i in glow:
		_ring(_hex_to_pixel(h), 0.93, Color(1.0, 0.9, 0.3), 4.0)
	if game.in_board(hover):
		_ring(_hex_to_pixel(hover), 0.86, Color(1, 1, 1, 0.7), 2.0)
	# everything that stands on the board, back to front
	var standing: Array[Dictionary] = [{"pos": game.heart_pos, "what": "heart"}]
	for cl: Dictionary in game.plants:
		standing.append({"pos": cl["pos"], "what": "plant", "ref": cl})
	for p: Dictionary in game.packs:
		if not bool(p.get("held", false)):
			standing.append({"pos": p["pos"], "what": "pack", "ref": p})
	standing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["pos"].y < b["pos"].y)
	var labels: Array[Array] = []  # drawn after every sprite, so a nearer unit never hides a label
	for s2: Dictionary in standing:
		var foot: Vector2 = _hex_to_pixel(s2["pos"])
		var body: Vector2 = foot - Vector2(0, STAND)
		_disc(foot, HEX * 0.5, Color(0, 0, 0, 0.45))
		match String(s2["what"]):
			"heart":
				var hname: String = "heart_" + _heart_look()
				if art.has(hname):
					var htex: Texture2D = art[hname]
					var hsize := Vector2(htex.get_width(), htex.get_height()) * HEART_K
					draw_texture_rect(htex, Rect2(foot + Vector2(-hsize.x / 2.0, 38.0 - hsize.y), hsize), false)
				else:
					draw_line(foot - Vector2(0, 200), body, Color(0.55, 0.42, 0.28), 14.0)
					draw_circle(body - Vector2(0, 10), HEX * 0.5, Color(0.55, 0.42, 0.28))
					draw_circle(body - Vector2(0, 10), HEX * 0.34, Color(0.6, 0.95, 0.4))
				labels.append([foot + Vector2(0, 44), "Leyline Pot %d/%d" % [game.heart_hp, game.heart_max], 17, Color(1, 0.9, 0.9)])
				var hp2: Dictionary = game.held()
				if not hp2.is_empty():
					_pack_sprite(hp2, foot + Vector2(-62, -70))
					labels.append([foot + Vector2(-62, -52), "HELD %s x%d%s" % [HexRules.plural(String(hp2["kind"])), int(hp2["count"]),
							"" if game.held_ready() else " (reeling in)"], 15, Color(1.0, 0.75, 0.3)])
			"plant":
				var cl2: Dictionary = s2["ref"]
				var on: bool = live.has(cl2["pos"])
				var up: bool = on and bool(cl2["awake"])
				var type: String = cl2["type"]
				var tint: Color = Color.WHITE if up else (Color(0.74, 0.76, 0.86) if on else Color(0.35, 0.35, 0.4))
				if up:
					_ring(foot, 0.8, Color(0.5, 1.0, 0.5, 0.9), 3.0)
				if not _sprite(type, foot, tint):
					var col2: Color = {"blank": Color(0.75, 0.9, 0.7), "brute": Color(0.2, 0.55, 0.25),
							"spitter": Color(0.3, 0.7, 0.75), "vat": Color(0.65, 0.4, 0.8)}[type]
					var half: float = HEX * (0.26 if type == "blank" else 0.4)
					var tall: float = HEX * (0.5 if type == "blank" else 0.85)
					draw_rect(Rect2(foot - Vector2(half, tall), Vector2(half * 2.0, tall)), col2 * tint)
				var tag: String = "Seedling" if type == "blank" else type.capitalize()
				if type == "blank" and not cl2["fed"].is_empty():
					tag = "Seedling (ate %s)" % cl2["fed"][0]
				var state: String = ": cut off" if not on else (" %d/%d" % [int(cl2["hp"]), int(cl2["max"])]) + ("" if up else "  zz")
				if int(cl2["buff"]) > 0:
					state += "  BOOST %d" % int(cl2["buff"])
				labels.append([foot + Vector2(0, 28), tag + state, 15, Color(0.8, 1.0, 0.8) if up else Color(0.7, 0.75, 0.85)])
			"pack":
				var p2: Dictionary = s2["ref"]
				_pack_sprite(p2, foot)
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
	_window()
	# what each pack will do next
	if game.playing():
		for p3: Dictionary in game.packs:
			if bool(p3.get("held", false)):
				continue
			var from: Vector2 = _hex_to_pixel(p3["pos"]) - Vector2(0, STAND)
			var todo: Dictionary = game.plan(p3)
			var to: Vector2 = _hex_to_pixel(todo["at"]) - Vector2(0, STAND)
			match String(todo["do"]):
				"move":
					_arrow(from, to, Color(1.0, 0.5, 0.4, 0.8))
				"attack_heart", "attack_plant":
					_arrow(from, to, Color(1.0, 0.15, 0.15))
					_text((from + to) / 2.0 + Vector2(0, -8), "-%d" % int(todo["damage"]), 20, Color(1.0, 0.4, 0.4))
				"cut":
					_text(from + Vector2(0, -HEX * 0.6), "CHEWING ROOT", 15, Color(1.0, 0.3, 0.2))
	else:
		var won: bool = game.phase == "won"
		draw_rect(Rect2(BOARD_CENTER - Vector2(430, 70), Vector2(860, 140)), Color(0, 0, 0, 0.8))
		_text(BOARD_CENTER + Vector2(0, -8), "THE FLOOR IS YOURS" if won else "THE POT WENT DARK", 44,
				Color(0.6, 1.0, 0.5) if won else Color(1.0, 0.4, 0.4), 840.0)
		_text(BOARD_CENTER + Vector2(0, 38), "Press R to play again", 22, Color.WHITE)


func _pack_sprite(p: Dictionary, foot: Vector2) -> void:
	var grade: String = "s" if int(p["count"]) <= 3 else ("m" if int(p["count"]) <= 6 else "l")
	var pname: String = "unit_%s_%s" % [p["kind"], grade]
	if art.has(pname):
		var ptex: Texture2D = art[pname]
		var psize := Vector2(ptex.get_width(), ptex.get_height()) * float(PACK_K[p["kind"]])
		draw_texture_rect(ptex, Rect2(foot + Vector2(-psize.x / 2.0, 10.0 - psize.y), psize), false)
	else:
		var fur := Color(0.55, 0.42, 0.35) if p["kind"] == "rat" else Color(0.75, 0.45, 0.15)
		draw_circle(foot - Vector2(0, STAND), HEX * 0.44, Color(0, 0, 0, 0.7))
		draw_circle(foot - Vector2(0, STAND), HEX * 0.4, fur)


## Albie in his pot upstairs, in a framed window in the corner, reacting to what happens below.
func _window() -> void:
	var box := Rect2(Vector2(22, 22), Vector2(236, 268))
	draw_rect(box.grow(5.0), Color(0.36, 0.25, 0.14))
	draw_rect(box, Color(0.93, 0.84, 0.66))
	draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * 0.62)), Color(0.72, 0.86, 0.9))
	var pname: String = "pot_" + _face()
	if art.has(pname):
		var tex: Texture2D = art[pname]
		var wide: float = 216.0
		var size := Vector2(wide, wide * tex.get_height() / tex.get_width())
		var hop: float = absf(sin(clock * 6.0)) * 5.0 if _face() == "fed" else 0.0
		draw_texture_rect(tex, Rect2(box.position + Vector2((box.size.x - wide) / 2.0, box.size.y - size.y - 8.0 - hop), size), false)
	else:
		_text(box.get_center(), _face().to_upper(), 22, Color.WHITE)
	_text(box.position + Vector2(box.size.x / 2.0, box.size.y + 26.0), "Albie, upstairs", 18, Color(1.0, 0.95, 0.8))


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
