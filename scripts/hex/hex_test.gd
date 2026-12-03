extends Node2D
## Hex test scene, Phase 1 alignment build (12/2 late): clone Albie in the Leyline Pot (the heart in code),
## mana with upkeep and dormancy, nutrition for growth, pipes, tide, one major wave, a way down, mage Heal.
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
const CLONE_K: float = 0.4  # the clone of Albie sitting in the Leyline Pot (top of the potted sprites)
const POT_RIM_ROW: float = 212.0  # row of the pot art where its front wall starts
const HEART_K: float = 0.3  # Leyline Pot art, about 530 x 450: a squat pot with roots spilling round it
const PACK_K: Dictionary = {"rat": 70.0 / 224.0, "roach": 66.0 / 214.0}
const BOARD_CENTER := Vector2(660, 500)
const PANEL_X: float = 1280.0
const ACTIONS: Array[Dictionary] = [
	{"id": "grow", "key": KEY_1, "label": "1  Place a root  (1 nutrition)", "icon": "grow"},
	{"id": "bud", "key": KEY_2, "label": "2  Bud a seedling  (2 nutrition)", "icon": "bud"},
	{"id": "feed_rat", "key": KEY_3, "label": "3  Feed seedling rat nutrition", "icon": "rat"},
	{"id": "feed_roach", "key": KEY_4, "label": "4  Feed seedling roach nutrition", "icon": "roach"},
	{"id": "toggle", "key": KEY_5, "label": "5  Wake a plant / let it go dormant", "icon": "hp"},
	{"id": "grab", "key": KEY_6, "label": "6  Grabbing root  (1 mana)", "icon": "tongue"},
	{"id": "absorb", "key": KEY_7, "label": "7  Albie eats the held pack  (1 mana)", "icon": "swallow"},
	{"id": "hand", "key": KEY_8, "label": "8  Hand held pack to a plant  (1 mana)", "icon": "bite"},
	{"id": "open", "key": KEY_9, "label": "9  Open a pipe  (free, the tide rises)", "icon": "roach"},
]
const RISK_COLOR: Dictionary = {"Low": Color(0.6, 1.0, 0.6), "Medium": Color(1.0, 0.85, 0.4), "High": Color(1.0, 0.5, 0.4)}
const KNOWN_PATH: String = "user://hex_discoveries.json"
const HELP: String = """MASTER THE FLOOR: root 27 of 35 hexes, beat one major wave, and grow a root to the WAY DOWN. If Albie dies, the run is over.
Pick an action (keys 1-9), click a glowing hex. Space ends the turn. R restarts.
- NUTRITION builds things: roots, seedlings, and what a seedling becomes. It comes from prey: 1 per vermin, +2 if Albie eats the pack whole.
- MANA runs things: each active plant costs 1 a turn; the rest pays for the grabbing root and for eating. Dormant plants cost nothing and do nothing (key 5).
- NOTHING COMES UNLESS YOU OPEN A PIPE. Each pipe shows what is behind it.
- THE TIDE rises 1 a turn and with every pipe opened. Full tide = MAJOR WAVE. W calls it now: same size, but the first one you call early pays bonus nutrition when beaten, more the emptier the meter.
- Two nutrition decide a seedling: rat+rat BRUTE, roach+roach VAT, rat+roach SPITTER. At most 2 of each kind.
- GRABBING ROOT: snatch a pack of 3 or fewer within 2 hexes. It bites Albie while held. Next turn Albie eats it (7, click Albie) or a plant does (8): a seedling grows at once; a grown plant is healed and boosted.
- H: the mage upstairs casts Heal on the whole hive when they have 4 mana.
- Vermin that sit on a root for a turn chew through it. Roaches have shells and go for plants. Rats go for Albie."""

var game: HexRulesV1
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
var backdrop: Sprite2D
var water: ShaderMaterial
var mists: Array[CPUParticles2D] = []
var dust: CPUParticles2D
var fitted: Vector2 = Vector2.ZERO
var glow_now: float = 0.45
var swell_now: float = 1.0
const FALLS: Array[Vector2] = [Vector2(0.167, 0.46), Vector2(0.886, 0.66)]  # where the waterfalls land, as a fraction of the painting
var known: Array = []  # plant types grown in any run on this PC; the one thing a wipe does not take
var wave_btn: Button
var heal_btn: Button
var help_card: PanelContainer
var effects: Array[Dictionary] = []  # {"tex": Texture2D, "at": Vector2i, "left": float}
const FX_TIME: float = 0.8
const ART_NAMES: Array[String] = ["backdrop", "block_puddle", "block_grate", "root_hub", "root_lr", "root_diag", "root_stump",
		"heart_healthy", "heart_feeding", "heart_hurt", "heart_dormant",
		"clone_content", "clone_hungry", "clone_fed", "clone_alarmed", "clone_asleep", "clone_smug",
		"pot_content", "pot_hungry", "pot_fed", "pot_alarmed", "pot_asleep", "pot_smug",
		"unit_rat_s", "unit_rat_m", "unit_rat_l", "unit_roach_s", "unit_roach_m", "unit_roach_l",
		"fx_bite", "fx_acid", "fx_puddle", "fx_gulp", "fx_grow", "fx_chew", "fx_heal", "fx_burst",
		"icon_grow", "icon_bite", "icon_tongue", "icon_swallow", "icon_bud", "icon_rat", "icon_roach", "icon_end", "icon_hp"]
var units: Dictionary = {}  # optional art: res://assets/hex/unit_<name>.png
const UNIT_TALL: Dictionary = {"blank": 54.0, "brute": 94.0, "spitter": 104.0, "vat": 74.0}
var tiles: Dictionary = {}  # optional art: res://assets/hex/block_<name>.png (floor_a, floor_b, pipe, wall)


func _ready() -> void:
	font = ThemeDB.fallback_font
	game = HexRulesV1.new()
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
	if FileAccess.file_exists(KNOWN_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(KNOWN_PATH))
		if saved is Array:
			known = saved
	_build_backdrop()
	_build_panel()
	_refresh()


## The cistern painting on its own node behind everything, with the water shader on it,
## plus mist where the waterfalls land and dust drifting in the light shafts.
func _build_backdrop() -> void:
	var shader_path: String = "res://shaders/hex_water.gdshader"
	var mask_path: String = "res://assets/hex/backdrop_mask.png"
	if not art.has("backdrop") or not ResourceLoader.exists(shader_path) or not ResourceLoader.exists(mask_path):
		return
	backdrop = Sprite2D.new()
	backdrop.texture = art["backdrop"]
	backdrop.centered = false
	backdrop.z_index = -10
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	water = ShaderMaterial.new()
	water.shader = load(shader_path)
	water.set_shader_parameter("mask", load(mask_path))
	backdrop.material = water
	add_child(backdrop)
	var soft := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = grad
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	for at: Vector2 in FALLS:
		var mist := CPUParticles2D.new()
		mist.texture = soft
		mist.z_index = -9
		mist.amount = 26
		mist.lifetime = 2.6
		mist.preprocess = 3.0
		mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		mist.emission_rect_extents = Vector2(16, 4)
		mist.direction = Vector2(0, -1)
		mist.spread = 60.0
		mist.gravity = Vector2(0, -6)
		mist.initial_velocity_min = 8.0
		mist.initial_velocity_max = 26.0
		mist.scale_amount_min = 0.5
		mist.scale_amount_max = 1.3
		mist.color = Color(0.75, 0.95, 0.88, 0.16)
		mist.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mist.set_meta("uv", at)
		add_child(mist)
		mists.append(mist)
	dust = CPUParticles2D.new()
	dust.texture = soft
	dust.z_index = -9
	dust.amount = 70
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.direction = Vector2(0.3, 1)
	dust.spread = 40.0
	dust.gravity = Vector2(0, 2)
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 12.0
	dust.scale_amount_min = 0.05
	dust.scale_amount_max = 0.14
	dust.color = Color(0.85, 1.0, 0.9, 0.5)
	dust.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(dust)
	_fit_backdrop()


## Scales the painting to cover the window and puts the particles where the painting's features are.
func _fit_backdrop() -> void:
	if backdrop == null:
		return
	var view: Vector2 = get_viewport_rect().size
	if view == fitted:
		return
	fitted = view
	var tex: Texture2D = backdrop.texture
	var k: float = maxf(view.x / tex.get_width(), view.y / tex.get_height())
	var size := Vector2(tex.get_width(), tex.get_height()) * k
	backdrop.scale = Vector2(k, k)
	backdrop.position = (view - size) / 2.0
	for mist: CPUParticles2D in mists:
		mist.position = backdrop.position + Vector2(mist.get_meta("uv")) * size
	dust.position = backdrop.position + Vector2(0.5, 0.2) * size
	dust.emission_rect_extents = Vector2(size.x * 0.42, size.y * 0.16)
	# the board's shadow and the leyline glow sit under the board, wherever the window puts it
	var under: Vector2 = (BOARD_CENTER + Vector2(0, 170) - backdrop.position) / size
	water.set_shader_parameter("board_uv", under)
	water.set_shader_parameter("board_size", Vector2(560.0, 185.0) / size)


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(PANEL_X, 30)
	box.custom_minimum_size = Vector2(600, 0)
	box.add_theme_constant_override("separation", 4)
	layer.add_child(box)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 19)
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
	wave_btn = Button.new()
	wave_btn.text = "W  Call the major wave now"
	wave_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	wave_btn.focus_mode = Control.FOCUS_NONE
	wave_btn.add_theme_font_size_override("font_size", 19)
	_icon(wave_btn, "rat")
	wave_btn.pressed.connect(_call_wave)
	box.add_child(wave_btn)
	heal_btn = Button.new()
	heal_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	heal_btn.focus_mode = Control.FOCUS_NONE
	heal_btn.add_theme_font_size_override("font_size", 19)
	_icon(heal_btn, "hp")
	heal_btn.pressed.connect(_heal)
	box.add_child(heal_btn)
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
	feed_box.custom_minimum_size = Vector2(600, 260)
	feed_box.scroll_following = true
	feed_box.add_theme_font_size_override("normal_font_size", 18)
	box.add_child(feed_box)
	var hint := Label.new()
	hint.text = "F1 shows the rules.   R restarts.   Esc quits."
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.78))
	box.add_child(hint)
	# the rules, as a card over the board: shown when the game opens, F1 hides and shows it
	help_card = PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.04, 0.06, 0.07, 0.94)
	skin.border_color = Color(0.45, 0.8, 0.6)
	skin.set_border_width_all(2)
	skin.set_content_margin_all(22)
	help_card.add_theme_stylebox_override("panel", skin)
	help_card.position = Vector2(150, 150)
	help_card.custom_minimum_size = Vector2(1000, 0)
	var help := Label.new()
	help.text = HELP + "\n\nPress F1 to close this and play. F1 brings it back."
	help.add_theme_font_size_override("font_size", 19)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(950, 0)
	help_card.add_child(help)
	layer.add_child(help_card)


func _icon(b: Button, name: String) -> void:
	if art.has("icon_" + name):
		b.icon = art["icon_" + name]
		b.add_theme_constant_override("icon_max_width", 30)


func _process(delta: float) -> void:
	clock += delta
	_fit_backdrop()
	if water != null:
		# the leyline glows under the board while Albie lives, flares when he feeds, and the water
		# gets rougher while a major wave is on the board
		var want_glow: float = 0.0 if game.phase == "lost" else (1.0 if heart_left > 0.0 and heart_look == "feeding" else 0.45)
		glow_now = lerpf(glow_now, want_glow, minf(1.0, delta * 3.0))
		swell_now = lerpf(swell_now, 1.5 if game.phase == "wave" else 1.0, minf(1.0, delta * 1.5))
		water.set_shader_parameter("glow", glow_now)
		water.set_shader_parameter("swell", swell_now)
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
		return "hungry"  # the clone is gone; upstairs, Albie wakes up hungry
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


func _heal() -> void:
	note.text = game.cast_heal()
	_refresh()


func _call_wave() -> void:
	note.text = game.call_wave()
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
		if event.keycode == KEY_F1:
			help_card.visible = not help_card.visible
		elif event.keycode == KEY_ESCAPE:
			get_tree().quit()
		elif event.keycode == KEY_W:
			_call_wave()
		elif event.keycode == KEY_H:
			_heal()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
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
	var wave: String = "MAJOR WAVE!" if game.phase == "wave" else "Tide %d/%d" % [game.tide, game.tide_max()]
	if game.phase == "won":
		wave = "B1F IS YOURS"
	elif game.phase == "lost":
		wave = "LITTLE ALBIE IS GONE"
	var changed: bool = false
	for t: Variant in game.stats["grown"]:
		if not known.has(t):
			known.append(t)
			changed = true
	if changed:
		var kf: FileAccess = FileAccess.open(KNOWN_PATH, FileAccess.WRITE)
		if kf != null:
			kf.store_string(JSON.stringify(known))
	var names: Array[String] = []
	for t2: Variant in known:
		names.append(String(t2).capitalize())
	var m: Dictionary = game.mastery()
	status.text = "Turn %d   |   %s   |   Albie %d/%d HP\nMASTERY:  roots %d/%d %s   wave %d/%d %s   way down %s\nMana %d free  (pot makes %d, plants use %d)   |   Mage mana %d/%d\nNutrition:  rat %d   roach %d   |   Plants %d/%d\nKnown plants (kept after a wipe): %s" % [
		game.turn, wave, game.heart_hp, game.heart_max,
		int(m["roots"]), int(m["roots_needed"]), "OK" if int(m["roots"]) >= int(m["roots_needed"]) else "",
		int(m["waves"]), int(m["waves_needed"]), "OK" if int(m["waves"]) >= int(m["waves_needed"]) else "",
		"OK" if bool(m["exit"]) else "not rooted",
		game.energy, game.turn_income, game.upkeep_total(), game.mage_mana, int(game.data.get("mage", {}).get("max", 4)),
		int(game.meals["rat"]), int(game.meals["roach"]), game.plants.size(), int(game.data.get("max_plants", 5)),
		"none yet" if names.is_empty() else ", ".join(PackedStringArray(names))]
	wave_btn.disabled = not game.playing() or game.phase == "wave"
	var bonus: int = game.early_bonus_now()
	wave_btn.text = "W  Call the major wave now" + ("  (+%d nutrition if you beat it)" % bonus if bonus > 0 else "")
	var heal_cost: int = int(game.data.get("mage", {}).get("heal_cost", 4))
	heal_btn.text = "H  Mage casts Heal on the hive  (%d/%d mage mana)" % [game.mage_mana, heal_cost]
	heal_btn.disabled = not game.playing() or game.mage_mana < heal_cost
	for id: String in buttons:
		var b: Button = buttons[id]
		b.disabled = game.targets(id).is_empty()
		b.modulate = Color(1.0, 0.9, 0.3) if id == action else Color.WHITE
	var hp: Dictionary = game.pipe_at(hover)
	if game.playing() and not hp.is_empty() and game.why_not("open", hover) == "" and action == "open":
		var o: Dictionary = game.offer_of(hp)
		note.text = "%s. Risk: %s. Tide +%d." % [o["name"], o["risk"], int(o["tide"])]
	elif game.playing() and game.in_board(hover):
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
	if backdrop == null:
		draw_rect(Rect2(Vector2(-4000, -4000), Vector2(8000, 8000)), Color(0.05, 0.06, 0.07))
	var view: Vector2 = get_viewport_rect().size
	if art.has("backdrop") and backdrop == null:
		# no water shader available: the still painting, covering the whole window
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
		var tile: String = "block_grate" if h == game.exit_pos else "block_pipe" if pipes.has(h) else (["block_floor_a", "block_floor_b", "block_floor_a", "block_puddle", "block_floor_a", "block_floor_b", "block_grate", "block_floor_a", "block_floor_b"][pick])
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
					var hbox := Rect2(foot + Vector2(-hsize.x / 2.0, 38.0 - hsize.y), hsize)
					draw_texture_rect(htex, hbox, false)
					# the clone sits in the pot: drawn over it, then the pot's front wall is drawn again over his base
					var cname: String = "clone_" + _face()
					if game.phase != "lost" and art.has(cname):
						var ctex: Texture2D = art[cname]
						var csize := Vector2(ctex.get_width(), ctex.get_height()) * CLONE_K
						var seat: Vector2 = hbox.position + Vector2(hsize.x / 2.0, POT_RIM_ROW * HEART_K + 9.0)
						draw_texture_rect(ctex, Rect2(seat + Vector2(-csize.x / 2.0, -csize.y), csize), false)
						draw_texture_rect_region(htex, Rect2(hbox.position + Vector2(0, POT_RIM_ROW * HEART_K), Vector2(hsize.x, hsize.y - POT_RIM_ROW * HEART_K)),
								Rect2(0, POT_RIM_ROW, htex.get_width(), htex.get_height() - POT_RIM_ROW))
				else:
					draw_line(foot - Vector2(0, 200), body, Color(0.55, 0.42, 0.28), 14.0)
					draw_circle(body - Vector2(0, 10), HEX * 0.5, Color(0.55, 0.42, 0.28))
					draw_circle(body - Vector2(0, 10), HEX * 0.34, Color(0.6, 0.95, 0.4))
				labels.append([foot + Vector2(0, 44), "Albie %d/%d" % [game.heart_hp, game.heart_max], 17, Color(1, 0.9, 0.9)])
				var hp2: Dictionary = game.held()
				if not hp2.is_empty():
					_pack_sprite(hp2, foot + Vector2(-62, -70))
					labels.append([foot + Vector2(-62, -52), "HELD %s x%d%s" % [HexRulesV1.plural(String(hp2["kind"])), int(hp2["count"]),
							"" if game.held_ready() else " (reeling in)"], 15, Color(1.0, 0.75, 0.3)])
			"plant":
				var cl2: Dictionary = s2["ref"]
				var on: bool = live.has(cl2["pos"])
				var up: bool = on and bool(cl2["active"])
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
				labels.append([foot + Vector2(0, 28), "%s x%d" % [HexRulesV1.plural(String(p2["kind"])), int(p2["count"])], 18, Color(1, 1, 0.7)])
	# the way down to the next floor
	var ex: Vector2 = _hex_to_pixel(game.exit_pos)
	var ex_ok: bool = live.has(game.exit_pos)
	var ex_col: Color = Color(0.5, 1.0, 0.6) if ex_ok else Color(0.4, 0.9, 1.0)
	_ring(ex, 0.92, ex_col, 3.0)
	if game.pack_at(game.exit_pos).is_empty() and game.plant_at(game.exit_pos).is_empty():
		var bob2: float = sin(clock * 3.0) * 3.0
		draw_colored_polygon(PackedVector2Array([ex + Vector2(-12, -22 + bob2), ex + Vector2(12, -22 + bob2), ex + Vector2(0, -6 + bob2)]), ex_col)
		labels.append([ex + Vector2(0, 14), "WAY DOWN" + (": rooted" if ex_ok else ""), 14, ex_col])
	# what waits behind each pipe
	if game.phase == "hunt":
		for pipe: Dictionary in game.pipes:
			if not game.pack_at(pipe["pos"]).is_empty() or not game.plant_at(pipe["pos"]).is_empty():
				continue
			var o: Dictionary = game.offer_of(pipe)
			var parts: Array[String] = []
			for pk: Variant in o.get("packs", []):
				parts.append("%s x%d" % [HexRulesV1.plural(String(pk[0])), int(pk[1])])
			var pc: Vector2 = _hex_to_pixel(pipe["pos"])
			var rc: Color = RISK_COLOR.get(String(o.get("risk", "Low")), Color.WHITE)
			labels.append([pc + Vector2(0, -6), " + ".join(PackedStringArray(parts)), 15, rc])
			labels.append([pc + Vector2(0, 12), "%s  tide +%d" % [o.get("risk", ""), int(o.get("tide", 1))], 13, rc])
	for l: Array in labels:
		_text(l[0], l[1], l[2], l[3])
	_tide_bar()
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
		_text(BOARD_CENTER + Vector2(0, -8), "B1F IS YOURS" if won else "LITTLE ALBIE IS GONE", 44,
				Color(0.6, 1.0, 0.5) if won else Color(1.0, 0.4, 0.4), 840.0)
		_text(BOARD_CENTER + Vector2(0, 38), "Press R to play again" if won else "The leyline will grow another. What you discovered is kept. Press R.", 22, Color.WHITE, 840.0)


## The tide meter across the top of the board, and how big the major wave would be right now.
func _tide_bar() -> void:
	var n: int = game.tide_max()
	var cell := Vector2(44, 20)
	var start := Vector2(BOARD_CENTER.x - n * (cell.x + 4.0) / 2.0 + 60.0, 34)
	var total: int = 0
	for pk: Variant in game.wave_preview():
		total += int(pk[1])
	for i: int in range(n):
		var r := Rect2(start + Vector2(i * (cell.x + 4.0), 0), cell)
		draw_rect(r.grow(2.0), Color(0, 0, 0, 0.7))
		var full: bool = i < game.tide or game.phase == "wave"
		draw_rect(r, (Color(0.9, 0.25, 0.2) if game.phase == "wave" else Color(0.25, 0.75, 0.85)) if full else Color(0.14, 0.18, 0.2))
	var mid: Vector2 = start + Vector2(n * (cell.x + 4.0) / 2.0, 0)
	if game.phase == "wave":
		_text(mid + Vector2(0, 52), "MAJOR WAVE: eat them all", 20, Color(1.0, 0.5, 0.4), 600.0)
	elif game.playing():
		var extra: int = game.early_bonus_now()
		_text(mid + Vector2(0, 52), "TIDE %d/%d   major wave: %d vermin%s" % [game.tide, n, total,
				"" if extra < 1 else "   call it now (W): +%d nutrition if beaten" % extra], 18, Color(0.8, 0.95, 1.0), 900.0)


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
