extends Node2D
## B1F, the one-floor prototype: Phase 1 production pass (12/2 night, decisions 78-100).
## The rules live in HexRules (scripts/hex/hex_rules.gd). This scene draws the board and runs the
## hybrid tactical HUD of decision 85:
##   top left    upstairs Albie's reaction portrait and the clone's health
##   top centre  tide pressure, next-wave forecast, call-the-wave button
##   top right   nutrition, specialized nutrients, hive mana, mage mana and Heal
##   centre      the board, with intents, previews and highlights
##   right       collapsible inspector: mastery, the selection, the System log
##   bottom      actions for the selected thing; End Turn bottom right
## Click a thing to select it; click it again (or press 1) to do its main action. Right-click or Esc
## cancels. Nothing is committed until an action is chosen; opening a pipe can never be undone.
## The preserved earlier prototype is scenes/hex/HexTest.tscn, which runs on frozen rules.

const NONE := Vector2i(99, 99)
const HEX: float = 74.0
const TILE_W: float = 148.0
const ART_K: float = TILE_W / 321.0
const SLANT: float = 69.0 * ART_K
const STRAIGHT: float = 90.0 * ART_K
const SLAB: float = 64.0 * ART_K
const ART_CORNER_ROW: float = 75.0
const GAP: float = 1.05
const BOB: float = 2.5
const WALL_UP: float = 24.0
const STAND: float = 24.0
const CLONE_K: float = 0.4
const POT_RIM_ROW: float = 212.0
const HEART_K: float = 0.3
const PACK_K: Dictionary = {"rat": 70.0 / 224.0, "roach": 66.0 / 214.0}
const UNIT_TALL: Dictionary = {"blank": 54.0, "brute": 94.0, "spitter": 104.0, "vat": 74.0}
const BOARD_CENTER := Vector2(760, 575)
const FX_TIME: float = 0.8
const FALLS: Array[Vector2] = [Vector2(0.167, 0.46), Vector2(0.886, 0.66)]
const RISK_COLOR: Dictionary = {"Low": Color(0.6, 1.0, 0.6), "Medium": Color(1.0, 0.85, 0.4), "High": Color(1.0, 0.5, 0.4)}
const KIND_COLOR: Dictionary = {"rat": Color(1.0, 0.82, 0.55), "roach": Color(1.0, 0.6, 0.25)}
const KNOWN_PATH: String = "user://hex_discoveries.json"
const SETTINGS_PATH: String = "user://settings.json"
const BRASS := Color(0.78, 0.6, 0.32)
const SLATE := Color(0.06, 0.08, 0.09, 0.9)
# decision 88's reactions, drawn with the six potted faces that exist so far
const MOOD_ART: Dictionary = {"content": "content", "hungry": "hungry", "excited": "hungry", "nervous": "alarmed",
		"disappointed": "asleep", "celebratory": "smug", "eating": "fed"}
# top-left portrait of upstairs Albie: all six moods of decision 88 now have their own art
# (assets/hex/v3, 12/3 deliveries). "content" plays the approved four-frame idle loop.
const PORTRAIT: Dictionary = {"content": "content", "hungry": "hungry", "excited": "excited", "nervous": "nervous",
		"disappointed": "disappointed", "celebratory": "celebratory", "eating": "fed"}
const IDLE_FRAME_MS: float = 180.0
# v3.2 sprite sheets: [frames, cell size, anchor x, anchor y, fps] in internal pixels (see import_log.json)
const V32: Dictionary = {
	"clone_sprout_idle_proto_v1_int": [4, 73, 36, 62, 6.0], "clone_sprout_hungry_proto_v1_int": [4, 73, 36, 62, 6.0],
	"clone_sprout_alarmed_proto_v1_int": [4, 73, 36, 62, 6.0], "clone_sprout_fed_proto_v1_int": [4, 73, 36, 62, 6.0],
	"pack_rat_s_proto_v1_int": [2, 68, 34, 59, 4.0], "pack_rat_m_proto_v1_int": [2, 68, 34, 59, 4.0], "pack_rat_l_proto_v1_int": [2, 65, 33, 56, 4.0],
	"pack_roach_s_proto_v1_int": [2, 68, 34, 58, 4.0], "pack_roach_m_proto_v1_int": [2, 68, 34, 58, 4.0], "pack_roach_l_proto_v1_int": [2, 65, 33, 56, 4.0],
	"plant_blank_proto_v1_int": [2, 44, 22, 38, 4.0], "plant_brute_proto_v1_int": [2, 67, 33, 57, 4.0],
	"plant_spitter_proto_v1_int": [2, 73, 36, 62, 4.0], "plant_vat_proto_v1_int": [2, 59, 30, 51, 4.0],
	"valve_wheel_proto_v1_int": [6, 40, 20, 21, 10.0],
}
const PLANT_TALL_INT: Dictionary = {"blank": 26.0, "brute": 40.0, "spitter": 44.0, "vat": 34.0}
# which B1F clone animation plays for each reaction (decision 88)
const CLONE_ANIM: Dictionary = {"content": "idle", "hungry": "hungry", "excited": "hungry", "nervous": "alarmed",
		"disappointed": "idle", "celebratory": "fed", "eating": "fed"}
const CLUE: Dictionary = {"brute": "something sturdy that holds vermin in place",
		"spitter": "something that reaches across the floor", "vat": "something that dissolves shells"}
const SYSTEM_LINES: Dictionary = {
	"start": "Leyline Pot occupant registered. Hunger: within normal parameters.",
	"first_pipe": "Pipe opened by the occupant. Vermin are now on the premises. This was voluntary.",
	"first_meal": "Consumption logged. Please keep receipts.",
	"discovery": "New species filed in the Botanical Journal. That paperwork is permanent.",
	"pressure": "Tide pressure elevated. The pipes are making a noise the System does not like.",
	"wave": "Major wave in progress. Remain seated.",
	"wave_called": "Early wave requested. Bonus pending survival.",
	"wave_beaten": "Wave processed. Survivors: one cactus, assorted plants.",
	"mastered": "B1F mastery confirmed. The passage below is open. There is no rush. There is also no refund.",
	"lost": "Occupant lost. A replacement Sprout has been requisitioned from the Leyline Pot. Discoveries retained.",
	"won": "Descent authorised. The System has questions about why there are two pots. It will not be asking them today.",
}
const HELP: String = """MASTER B1F: root 27 of 35 hexes, beat one major wave, and grow a root to the WAY DOWN. Then descend whenever you like. If little Albie dies, the run is over.

CLICK a thing to select it and see what you can do with it. CLICK IT AGAIN (or press 1) to do its main action. Right-click or Esc cancels. Shift-click a glowing hex to grow a root straight away.

- NUTRITION builds: roots (1), seedlings (3). It comes from prey: 1 per vermin, +2 if Albie swallows the pack whole.
- SPECIALIZED NUTRIENTS decide what a seedling becomes: two of them (rat or roach). You get them from each pack eaten.
- HIVE MANA runs things: each active plant costs 1 a turn. The rest pays for the grabbing root and for eating. Dormant plants cost nothing and do nothing.
- NOTHING COMES UNLESS YOU OPEN A PIPE. Hover a pipe to read its ticket: what is inside, what it is worth, how far the tide rises.
- THE TIDE rises 1 a turn and with every pipe opened. Full tide = MAJOR WAVE. Calling it early (W) brings the same wave, and pays bonus nutrition if you beat it.
- GRABBING ROOT: select Albie or a pack of 3 or fewer within 2 hexes. Next turn, Albie swallows it or a plant eats it alive.
- H: the mage upstairs casts Heal on the whole hive.

Space ends the turn. Tab hides the inspector. I = immersive mode. M = sound. F1 = these rules."""

var game: HexRules
var font: Font
var art: Dictionary = {}
var tiles: Dictionary = {}
var units: Dictionary = {}
var known: Array = []
var settings: Dictionary = {"reduce_motion": false, "sound": true}
var sel: Vector2i = NONE
var hover: Vector2i = NONE
var mode: String = ""  # "" or "grab" (choosing a pack for the grabbing root)
var clock: float = 0.0
var mood: String = "content"
var mood_left: float = 0.0
var heart_look: String = "healthy"
var heart_left: float = 0.0
var effects: Array[Dictionary] = []
var motes: Array[Dictionary] = []  # {path: Array[Vector2], start: float, dur: float, color: Color}
var floaters: Array[Dictionary] = []  # {pos, text, left, color}
var valves: Dictionary = {}  # pipe hex -> clock when it was opened
var seen_packs: Dictionary = {}  # pack id -> clock when it first appeared
var said: Dictionary = {}
var logged: bool = false
var mastered_shown: bool = false
var immersive: bool = false
var flood_now: float = 0.0
var glow_now: float = 0.45
var swell_now: float = 1.0
var backdrop: Sprite2D
var water: ShaderMaterial
var mists: Array[CPUParticles2D] = []
var dust: CPUParticles2D
var fitted: Vector2 = Vector2.ZERO
var sounds: Dictionary = {}
# HUD
var layer: CanvasLayer
var res_label: RichTextLabel
var heal_btn: Button
var wave_btn: Button
var toast: Label
var toast_left: float = 0.0
var inspector: PanelContainer
var insp_title: Label
var insp_body: RichTextLabel
var insp_mastery: RichTextLabel
var insp_log: RichTextLabel
var insp_tab: Button
var action_title: Label
var action_btns: Array[Button] = []
var action_list: Array[Dictionary] = []
var end_btn: Button
var descend_btn: Button
var ticket: PanelContainer
var ticket_text: RichTextLabel
var help_card: PanelContainer
var overlay: PanelContainer
var overlay_text: RichTextLabel
var overlay_btns: HBoxContainer
var pause_menu: PanelContainer


func _ready() -> void:
	font = ThemeDB.fallback_font
	game = HexRules.new()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_settings()
	for n: String in ["block_floor_a", "block_floor_b", "block_pipe", "block_wall", "block_puddle", "block_grate"]:
		_try_load(tiles, n)
	for n2: String in ["backdrop", "root_hub", "root_lr", "root_diag", "root_stump",
			"heart_healthy", "heart_feeding", "heart_hurt", "heart_dormant",
			"clone_content", "clone_hungry", "clone_fed", "clone_alarmed", "clone_asleep", "clone_smug",
			"pot_content", "pot_hungry", "pot_fed", "pot_alarmed", "pot_asleep", "pot_smug",
			"unit_rat_s", "unit_rat_m", "unit_rat_l", "unit_roach_s", "unit_roach_m", "unit_roach_l",
			"fx_bite", "fx_acid", "fx_puddle", "fx_gulp", "fx_grow", "fx_chew", "fx_heal", "fx_burst",
			"icon_grow", "icon_bite", "icon_tongue", "icon_swallow", "icon_bud", "icon_rat", "icon_roach",
			"icon_end", "icon_hp", "icon_mage_heal"]:
		_try_load(art, n2)
	# v3 art: cleaned portraits (magenta removed), the four new moods, the idle loop, the ticket frame
	for mood: String in ["content", "hungry", "fed", "alarmed", "asleep", "smug"]:
		var cpath: String = "res://assets/hex/v3/pot_%s_clean_v1.png" % mood
		if ResourceLoader.exists(cpath):
			art["pot_" + mood] = load(cpath)
	for mood2: String in ["excited", "nervous", "disappointed", "celebratory"]:
		var mpath: String = "res://assets/hex/v3/pot_%s_v2.png" % mood2
		if ResourceLoader.exists(mpath):
			art["pot_" + mood2] = load(mpath)
	for extra: String in ["upstairs_albie_idle_stable_v1", "ui_ticket_frame_v2", "clone_sprout_idle_proto_v1"]:
		var epath: String = "res://assets/hex/v3/%s.png" % extra
		if ResourceLoader.exists(epath):
			art[extra] = load(epath)
	# v3.2 prototype sprites (assets/hex/v3_2): pre-scaled to internal size, drawn at 2x with nearest
	for f: String in V32:
		var vp: String = "res://assets/hex/v3_2/%s.png" % f
		if ResourceLoader.exists(vp):
			art[f] = load(vp)
	for u: String in UNIT_TALL:
		var upath: String = "res://assets/hex/unit_%s.png" % u
		if ResourceLoader.exists(upath):
			units[u] = load(upath)
	if FileAccess.file_exists(KNOWN_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(KNOWN_PATH))
		if saved is Array:
			known = saved
	for s: String in ["valve", "gulp", "root", "wave", "tick", "chime", "hurt"]:
		var path: String = "res://assets/audio/sfx_%s.wav" % s
		if ResourceLoader.exists(path):
			var player := AudioStreamPlayer.new()
			player.stream = load(path)
			player.volume_db = -6.0
			add_child(player)
			sounds[s] = player
	_build_backdrop()
	_build_hud()
	_system("start")
	_refresh()


func _try_load(into: Dictionary, n: String) -> void:
	var path: String = "res://assets/hex/%s.png" % n
	if ResourceLoader.exists(path):
		into[n] = load(path)


func _load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if saved is Dictionary:
			for k: String in saved:
				settings[k] = saved[k]


func _save_settings() -> void:
	var f: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))


func _play(name: String, pitch: float = 1.0) -> void:
	if not bool(settings.get("sound", true)) or not sounds.has(name):
		return
	var p: AudioStreamPlayer = sounds[name]
	p.pitch_scale = pitch
	p.play()


# ---------- HUD ----------

func _panel_style(bg: Color = SLATE, border: Color = BRASS) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(12)
	return st


## The 9-slice ticket frame (queue item 009): 24 px corners, plain stretchable centre.
func _frame_style() -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = art["ui_ticket_frame_v2"]
	st.set_texture_margin_all(24)
	st.set_content_margin_all(18)
	return st


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 18
	var normal := _panel_style(Color(0.12, 0.14, 0.15, 0.95), BRASS.darkened(0.3))
	normal.set_content_margin_all(8)
	var hov := _panel_style(Color(0.18, 0.2, 0.2, 0.98), BRASS)
	hov.set_content_margin_all(8)
	var press := _panel_style(Color(0.3, 0.24, 0.14, 1.0), BRASS.lightened(0.3))
	press.set_content_margin_all(8)
	var off := _panel_style(Color(0.08, 0.09, 0.1, 0.8), Color(0.3, 0.3, 0.3))
	off.set_content_margin_all(8)
	th.set_stylebox("normal", "Button", normal)
	th.set_stylebox("hover", "Button", hov)
	th.set_stylebox("pressed", "Button", press)
	th.set_stylebox("disabled", "Button", off)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color(0.96, 0.92, 0.84))
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.55))
	th.set_stylebox("panel", "PanelContainer", _panel_style())
	return th


func _button(text: String, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	return b


func _rich(size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	return r


func _build_hud() -> void:
	layer = CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	layer.add_child(root)
	# top right: resources and the mage
	var res := PanelContainer.new()
	res.position = Vector2(1520, 16)
	res.custom_minimum_size = Vector2(384, 0)
	root.add_child(res)
	var rbox := VBoxContainer.new()
	res.add_child(rbox)
	res_label = _rich(19)
	res_label.custom_minimum_size = Vector2(356, 0)
	rbox.add_child(res_label)
	heal_btn = _button("", 17)
	if art.has("icon_mage_heal"):
		heal_btn.icon = art["icon_mage_heal"]
		heal_btn.add_theme_constant_override("icon_max_width", 26)
	heal_btn.pressed.connect(_heal)
	rbox.add_child(heal_btn)
	# right: the inspector
	inspector = PanelContainer.new()
	inspector.position = Vector2(1520, 218)
	inspector.custom_minimum_size = Vector2(384, 730)
	inspector.size = Vector2(384, 730)
	root.add_child(inspector)
	var ibox := VBoxContainer.new()
	ibox.add_theme_constant_override("separation", 8)
	inspector.add_child(ibox)
	insp_mastery = _rich(17)
	insp_mastery.custom_minimum_size = Vector2(356, 0)
	ibox.add_child(insp_mastery)
	ibox.add_child(HSeparator.new())
	insp_title = Label.new()
	insp_title.add_theme_font_size_override("font_size", 22)
	insp_title.add_theme_color_override("font_color", BRASS.lightened(0.3))
	ibox.add_child(insp_title)
	insp_body = _rich(17)
	insp_body.custom_minimum_size = Vector2(356, 0)
	ibox.add_child(insp_body)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ibox.add_child(spacer)
	ibox.add_child(HSeparator.new())
	insp_log = _rich(15)
	insp_log.custom_minimum_size = Vector2(356, 0)
	ibox.add_child(insp_log)
	insp_tab = _button("Tab  show inspector", 15)
	insp_tab.position = Vector2(1700, 218)
	insp_tab.visible = false
	insp_tab.pressed.connect(_toggle_inspector)
	root.add_child(insp_tab)
	# top centre: call the wave (the gauge itself is drawn on the board layer)
	wave_btn = _button("", 16)
	wave_btn.position = Vector2(470, 92)
	wave_btn.custom_minimum_size = Vector2(580, 0)
	wave_btn.pressed.connect(_call_wave)
	root.add_child(wave_btn)
	toast = Label.new()
	toast.position = Vector2(270, 140)
	toast.custom_minimum_size = Vector2(980, 0)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.add_theme_font_size_override("font_size", 18)
	toast.add_theme_color_override("font_color", Color(0.75, 0.95, 0.85))
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	toast.add_theme_constant_override("outline_size", 6)
	root.add_child(toast)
	# bottom: actions for the selection
	var bar := PanelContainer.new()
	bar.position = Vector2(200, 966)
	bar.custom_minimum_size = Vector2(1300, 98)
	root.add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	bar.add_child(hb)
	action_title = Label.new()
	action_title.custom_minimum_size = Vector2(250, 0)
	action_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_title.add_theme_font_size_override("font_size", 17)
	action_title.add_theme_color_override("font_color", BRASS.lightened(0.35))
	action_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(action_title)
	for i: int in range(4):
		var b := _button("", 16)
		b.custom_minimum_size = Vector2(250, 74)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_do_action.bind(i))
		hb.add_child(b)
		action_btns.append(b)
	# bottom right: end turn, and descend once mastered
	end_btn = _button("", 20)
	end_btn.position = Vector2(1520, 966)
	end_btn.custom_minimum_size = Vector2(384, 98)
	if art.has("icon_end"):
		end_btn.icon = art["icon_end"]
		end_btn.add_theme_constant_override("icon_max_width", 36)
	end_btn.pressed.connect(_end_turn)
	root.add_child(end_btn)
	descend_btn = _button("Descend: finish B1F", 20)
	descend_btn.position = Vector2(1520, 890)
	descend_btn.custom_minimum_size = Vector2(384, 64)
	descend_btn.visible = false
	descend_btn.pressed.connect(_descend)
	root.add_child(descend_btn)
	# the pipe ticket
	ticket = PanelContainer.new()
	ticket.add_theme_stylebox_override("panel", _frame_style() if art.has("ui_ticket_frame_v2") else _panel_style(Color(0.1, 0.09, 0.07, 0.96), BRASS.lightened(0.2)))
	ticket.visible = false
	ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticket_text = _rich(17)
	ticket_text.custom_minimum_size = Vector2(330, 0)
	ticket_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticket.add_child(ticket_text)
	root.add_child(ticket)
	# end-of-run and mastery card
	overlay = PanelContainer.new()
	overlay.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.05, 0.06, 0.96), BRASS))
	overlay.position = Vector2(330, 300)
	overlay.custom_minimum_size = Vector2(860, 0)
	overlay.visible = false
	root.add_child(overlay)
	var obox := VBoxContainer.new()
	obox.add_theme_constant_override("separation", 14)
	overlay.add_child(obox)
	overlay_text = _rich(20)
	overlay_text.custom_minimum_size = Vector2(830, 0)
	obox.add_child(overlay_text)
	overlay_btns = HBoxContainer.new()
	overlay_btns.add_theme_constant_override("separation", 12)
	obox.add_child(overlay_btns)
	# pause menu
	pause_menu = PanelContainer.new()
	pause_menu.position = Vector2(560, 360)
	pause_menu.custom_minimum_size = Vector2(400, 0)
	pause_menu.visible = false
	root.add_child(pause_menu)
	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 10)
	pause_menu.add_child(pbox)
	for item: Array in [["Resume", _toggle_pause], ["Rules (F1)", _toggle_help], ["Restart this run", _restart],
			["Reduce motion: switch", _toggle_motion], ["Sound: switch (M)", _toggle_sound],
			["Quit to title", _to_title], ["Quit game", func() -> void: get_tree().quit()]]:
		var pb := _button(String(item[0]), 20)
		pb.pressed.connect(item[1])
		pbox.add_child(pb)
	# rules
	help_card = PanelContainer.new()
	help_card.position = Vector2(160, 170)
	help_card.custom_minimum_size = Vector2(1200, 0)
	help_card.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.06, 0.07, 0.97), Color(0.45, 0.8, 0.6)))
	var help := Label.new()
	help.text = HELP + "\n\nPress F1 to close this and play."
	help.add_theme_font_size_override("font_size", 19)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(1170, 0)
	help_card.add_child(help)
	root.add_child(help_card)
	help_card.visible = not FileAccess.file_exists("user://hex_seen_rules")
	if help_card.visible:
		FileAccess.open("user://hex_seen_rules", FileAccess.WRITE)


# ---------- backdrop and water ----------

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
	_apply_motion_setting()
	_fit_backdrop()


func _apply_motion_setting() -> void:
	var calm: bool = bool(settings.get("reduce_motion", false))
	for m: CPUParticles2D in mists:
		m.emitting = not calm
	if dust != null:
		dust.emitting = not calm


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
	var under: Vector2 = (BOARD_CENTER + Vector2(0, 170) - backdrop.position) / size
	water.set_shader_parameter("board_uv", under)
	water.set_shader_parameter("board_size", Vector2(560.0, 185.0) / size)


# ---------- per frame ----------

func _process(delta: float) -> void:
	clock += delta
	_fit_backdrop()
	var calm: bool = bool(settings.get("reduce_motion", false))
	if water != null:
		var want_glow: float = 0.0 if game.phase == "lost" else (1.0 if heart_left > 0.0 and heart_look == "feeding" else 0.45)
		glow_now = lerpf(glow_now, want_glow, minf(1.0, delta * 3.0))
		swell_now = lerpf(swell_now, 1.5 if game.phase == "wave" else 1.0, minf(1.0, delta * 1.5))
		var want_flood: float = 1.0 if game.phase == "wave" else float(game.tide) / float(game.tide_max())
		flood_now = want_flood if calm else lerpf(flood_now, want_flood, minf(1.0, delta * 1.8))
		water.set_shader_parameter("glow", glow_now)
		water.set_shader_parameter("swell", 0.0 if calm else swell_now)
		water.set_shader_parameter("flood", flood_now)
		var fc: float = -1.0
		var hp: Dictionary = _ticket_pipe()
		if not hp.is_empty():
			fc = float(game.offer_yield(hp)["tide_after"]) / float(game.tide_max())
		water.set_shader_parameter("forecast", fc)
	if mood_left > 0.0:
		mood_left -= delta
	if heart_left > 0.0:
		heart_left -= delta
	if toast_left > 0.0:
		toast_left -= delta
		toast.modulate.a = clampf(toast_left, 0.0, 1.0)
	for e: Dictionary in effects.duplicate():
		e["left"] -= delta
		if e["left"] <= 0.0:
			effects.erase(e)
	for f: Dictionary in floaters.duplicate():
		f["left"] -= delta
		if f["left"] <= 0.0:
			floaters.erase(f)
	for m: Dictionary in motes.duplicate():
		if clock > float(m["start"]) + float(m["dur"]):
			motes.erase(m)
	queue_redraw()


# ---------- events from the rules ----------

func _show_events() -> void:
	var calm: bool = bool(settings.get("reduce_motion", false))
	for e: Dictionary in game.events:
		var fx: String = e["fx"]
		match fx:
			"hurt":
				_set_mood("nervous", 1.4)
				heart_look = "hurt"
				heart_left = 1.0
				_play("hurt")
			"gulp":
				_set_mood("eating", 1.6)
				_play("gulp", randf_range(0.9, 1.1))
				if e["at"] == game.heart_pos:
					heart_look = "feeding"
					heart_left = 1.4
			"grow":
				_play("root", randf_range(0.95, 1.25))
			"open":
				valves[e["at"]] = clock
				_play("valve")
				_set_mood("excited", 1.2)
				if not said.has("first_pipe"):
					_system("first_pipe")
			"wave":
				_play("wave")
				_system("wave_called" if game.early_bonus > 0 else "wave")
			"mastered":
				_play("chime")
				_set_mood("celebratory", 2.0)
			"meal":
				_meal_feedback(e, calm)
				if not said.has("first_meal"):
					_system("first_meal")
		if art.has("fx_" + fx):
			effects.append({"tex": art["fx_" + fx], "at": e["at"], "left": FX_TIME})
	game.events.clear()


func _set_mood(m: String, secs: float) -> void:
	mood = m
	mood_left = secs


func _system(key: String) -> void:
	said[key] = true
	toast.text = "SYSTEM: " + String(SYSTEM_LINES.get(key, key))
	toast_left = 6.0
	toast.modulate.a = 1.0


## Nutrients travel along the living roots to the pot, and the numbers float up.
func _meal_feedback(e: Dictionary, calm: bool) -> void:
	var at: Vector2i = e["at"]
	var col: Color = KIND_COLOR.get(String(e["kind"]), Color.WHITE)
	floaters.append({"pos": _hex_to_pixel(at) - Vector2(0, 70), "left": 1.6, "color": Color(0.8, 1.0, 0.7),
			"text": "+%d nutrition  +%d %s" % [int(e["nutrition"]), int(e["nutrients"]), e["kind"]]})
	if calm or at == game.heart_pos:
		return
	var path: Array[Vector2] = []
	for h: Vector2i in _root_path(at):
		path.append(_hex_base(h) - Vector2(0, 8))
	if path.size() < 2:
		path = [_hex_base(at) - Vector2(0, 8), _hex_base(game.heart_pos) - Vector2(0, 8)]
	var n: int = clampi(int(e["nutrition"]), 2, 8)
	for i: int in range(n):
		motes.append({"path": path, "start": clock + i * 0.07, "dur": 0.25 + 0.12 * path.size(), "color": col})


## Shortest path through living roots from h to the pot (falls back to the nearest root next to h).
func _root_path(h: Vector2i) -> Array[Vector2i]:
	var live: Dictionary = game.connected()
	var start: Vector2i = h
	if not live.has(start):
		for d: Vector2i in HexRules.DIRS:
			if live.has(h + d):
				start = h + d
				break
	if not live.has(start):
		return []
	var prev: Dictionary = {start: start}
	var todo: Array[Vector2i] = [start]
	var i: int = 0
	while i < todo.size():
		var c: Vector2i = todo[i]
		i += 1
		if c == game.heart_pos:
			break
		for d: Vector2i in HexRules.DIRS:
			var n: Vector2i = c + d
			if live.has(n) and not prev.has(n):
				prev[n] = c
				todo.append(n)
	if not prev.has(game.heart_pos):
		return []
	var out: Array[Vector2i] = [game.heart_pos]
	var cur: Vector2i = game.heart_pos
	while cur != start:
		cur = prev[cur]
		out.push_front(cur)
	if start != h:
		out.push_front(h)
	return out


## Albie's reaction right now (decision 88). No meter, no penalties: it only reflects the game.
func _mood() -> String:
	if game.phase == "lost":
		return "disappointed"
	if game.phase == "won":
		return "celebratory"
	if mood_left > 0.0:
		return mood
	var hp: Dictionary = _ticket_pipe()
	if not hp.is_empty():
		return "hungry" if String(game.offer_of(hp).get("risk", "Low")) == "Low" else "excited"
	if game.phase == "wave" or game.tide >= game.tide_max() - 3 or game.heart_hp * 3 <= game.heart_max:
		return "nervous"
	if not game.held().is_empty() or not game.targets("grab").is_empty():
		return "hungry"
	return "content"


func _heart_look() -> String:
	if game.phase == "lost":
		return "dormant"
	if heart_left > 0.0:
		return heart_look
	return "hurt" if game.heart_hp * 3 <= game.heart_max else "healthy"


# ---------- selection and actions ----------

## What can be done with the thing on h right now: [{id, act, label, why}], best first.
## `act` is the HexRules action, or a scene-only one ("grab_mode", "descend").
func _actions_for(h: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not game.playing() or not game.in_board(h):
		return out
	var c: Dictionary = game.plant_at(h)
	var p: Dictionary = game.pack_at(h)
	var pipe: Dictionary = game.pipe_at(h)
	if h == game.heart_pos:
		if not game.held().is_empty():
			out.append(_act("absorb", h, "Swallow the held pack whole  (1 mana)"))
		out.append({"act": "grab_mode", "at": h, "label": "Grabbing root: pick a pack  (1 mana)",
				"why": "" if not game.targets("grab").is_empty() else _grab_reason()})
	elif not c.is_empty():
		if not game.held().is_empty():
			out.append(_act("hand", h, "Feed it the held pack alive  (1 mana)"))
		if c["type"] == "blank":
			out.append(_act("feed_rat", h, "Feed 1 rat nutrient"))
			out.append(_act("feed_roach", h, "Feed 1 roach nutrient"))
		var up: bool = bool(c["active"])
		out.append(_act("toggle", h, "Go dormant  (frees %d mana a turn)" % game.upkeep_of(c) if up else "Wake  (%d mana a turn)" % game.upkeep_of(c)))
	elif not p.is_empty():
		out.append(_act("grab", h, "Grab with the root  (1 mana)"))
	elif not pipe.is_empty():
		out.append(_act("open", h, "OPEN THE PIPE  (final)"))
	elif not game.walls.has(h):
		if game.connected().has(h):
			out.append(_act("bud", h, "Grow a seedling  (%d nutrition)" % game.cost("bud_nutrition")))
		else:
			out.append(_act("grow", h, "Grow a root here  (%d nutrition)" % game.cost("root_nutrition")))
	if h == game.exit_pos and game.mastered:
		out.append({"act": "descend", "at": h, "label": "Descend: finish B1F", "why": ""})
	return out


func _act(id: String, h: Vector2i, label: String) -> Dictionary:
	return {"act": id, "at": h, "label": label, "why": game.why_not(id, h)}


func _grab_reason() -> String:
	if not game.held().is_empty():
		return "The root is already holding a pack."
	if game.energy < game.cost("grab"):
		return "Not enough mana this turn."
	return "No pack of %d or fewer within %d hexes." % [int(game.data.get("heart", {}).get("grab_max", 3)), int(game.data.get("heart", {}).get("grab_range", 2))]


func _select(h: Vector2i) -> void:
	if mode == "grab":
		mode = ""
		if game.why_not("grab", h) == "":
			_commit("grab", h)
			return
	if h == sel and game.in_board(h):
		# second click on the same thing: its main action
		var list: Array[Dictionary] = _actions_for(h)
		for a: Dictionary in list:
			if String(a["why"]) == "":
				_run(a)
				return
		_refresh()
		return
	sel = h if game.in_board(h) else NONE
	_play("tick")
	_refresh()


func _do_action(i: int) -> void:
	if i < action_list.size() and String(action_list[i]["why"]) == "":
		_run(action_list[i])


func _run(a: Dictionary) -> void:
	match String(a["act"]):
		"grab_mode":
			mode = "grab"
			_refresh()
		"descend":
			_descend()
		_:
			_commit(String(a["act"]), a["at"])


func _commit(id: String, h: Vector2i) -> void:
	var why: String = game.act(id, h)
	if why != "":
		_toast_plain(why)
	_after_change()


func _toast_plain(text: String) -> void:
	toast.text = text
	toast_left = 3.0
	toast.modulate.a = 1.0


func _cancel() -> void:
	if mode != "":
		mode = ""
	elif sel != NONE:
		sel = NONE
	else:
		_toggle_pause()
	_refresh()


func _heal() -> void:
	var why: String = game.cast_heal()
	if why != "":
		_toast_plain(why)
	_after_change()


func _call_wave() -> void:
	var why: String = game.call_wave()
	if why != "":
		_toast_plain(why)
	_after_change()


func _end_turn() -> void:
	if not game.playing():
		return
	var tide_was: int = game.tide
	var phase_was: String = game.phase
	game.end_turn()
	mode = ""
	if phase_was == "wave" and game.phase == "hunt":
		_system("wave_beaten")
		_set_mood("celebratory", 2.0)
		_play("chime")
	elif game.phase == "hunt" and game.tide >= game.tide_max() - 3 and tide_was < game.tide_max() - 3 and not said.has("pressure"):
		_system("pressure")
	_after_change()


func _descend() -> void:
	if game.descend() == "":
		_play("chime")
	_after_change()


func _after_change() -> void:
	if sel != NONE and _actions_for(sel).is_empty() and game.plant_at(sel).is_empty() and game.pack_at(sel).is_empty():
		sel = NONE
	_refresh()


func _restart() -> void:
	game.reset()
	sel = NONE
	mode = ""
	logged = false
	mastered_shown = false
	said.clear()
	effects.clear()
	motes.clear()
	floaters.clear()
	valves.clear()
	seen_packs.clear()
	mood_left = 0.0
	heart_left = 0.0
	overlay.visible = false
	pause_menu.visible = false
	_system("start")
	_refresh()


func _to_title() -> void:
	if ResourceLoader.exists("res://scenes/hex/Title.tscn"):
		get_tree().change_scene_to_file("res://scenes/hex/Title.tscn")
	else:
		get_tree().quit()


func _toggle_pause() -> void:
	pause_menu.visible = not pause_menu.visible


func _toggle_help() -> void:
	help_card.visible = not help_card.visible
	pause_menu.visible = false


func _toggle_inspector() -> void:
	inspector.visible = not inspector.visible
	insp_tab.visible = not inspector.visible


func _toggle_motion() -> void:
	settings["reduce_motion"] = not bool(settings.get("reduce_motion", false))
	_save_settings()
	_apply_motion_setting()
	_toast_plain("Reduce motion: %s" % ("on" if settings["reduce_motion"] else "off"))


func _toggle_sound() -> void:
	settings["sound"] = not bool(settings.get("sound", true))
	_save_settings()
	_toast_plain("Sound: %s" % ("on" if settings["sound"] else "off"))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h: Vector2i = _pixel_to_hex(event.position)
		if h != hover:
			hover = h
			_refresh()
	elif event is InputEventMouseButton and event.pressed:
		if overlay.visible or pause_menu.visible or help_card.visible:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		elif event.button_index == MOUSE_BUTTON_LEFT and game.playing():
			var h2: Vector2i = _pixel_to_hex(event.position)
			if event.shift_pressed and game.why_not("grow", h2) == "":
				_commit("grow", h2)
				return
			_select(h2)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1:
				_toggle_help()
			KEY_ESCAPE:
				if help_card.visible:
					help_card.visible = false
				else:
					_cancel()
			KEY_TAB:
				_toggle_inspector()
			KEY_I:
				immersive = not immersive
				inspector.visible = not immersive
				insp_tab.visible = false
				_refresh()
			KEY_M:
				_toggle_sound()
			KEY_W:
				_call_wave()
			KEY_H:
				_heal()
			KEY_SPACE:
				_end_turn()
			KEY_ENTER, KEY_KP_ENTER:
				if sel != NONE:
					_select(sel)
			KEY_1, KEY_2, KEY_3, KEY_4:
				_do_action(event.keycode - KEY_1)
			KEY_R:
				if not game.playing():
					_restart()


# ---------- refreshing the HUD ----------

func _refresh() -> void:
	_show_events()
	_learn()
	var m: Dictionary = game.mastery()
	# top right
	var cap: int = int(game.data.get("mage", {}).get("max", 4))
	res_label.text = "[b]Nutrition  %d[/b]\nSpecialized nutrients:  rat %d  |  roach %d\n[color=#66e0ff]Hive mana  %d free[/color]  of %d  [color=#8a96a0](%d on upkeep)[/color]\nMage mana  %d / %d" % [
		game.nutrition, int(game.nutrients["rat"]), int(game.nutrients["roach"]), game.energy, game.turn_income,
		game.upkeep_total(), game.mage_mana, cap]
	var heal_cost: int = int(game.data.get("mage", {}).get("heal_cost", 4))
	heal_btn.text = "H  Mage casts Heal on the hive  (%d mana)" % heal_cost
	heal_btn.disabled = not game.playing() or game.mage_mana < heal_cost
	# top centre
	wave_btn.visible = game.phase == "hunt"
	var bonus: int = game.early_bonus_now()
	wave_btn.text = "W  Call the major wave now" + ("   (+%d nutrition if beaten)" % bonus if bonus > 0 else "   (no bonus: only the first wave qualifies)")
	# bottom
	action_list = _actions_for(sel) if mode == "" else []
	if mode == "grab":
		action_title.text = "Grabbing root: click a glowing pack. Right-click cancels."
	elif sel == NONE:
		action_title.text = "Click anything on the board."
	else:
		action_title.text = _name_of(sel)
	for i: int in range(action_btns.size()):
		var b: Button = action_btns[i]
		if i < action_list.size():
			var a: Dictionary = action_list[i]
			b.visible = true
			b.text = "%d  %s" % [i + 1, a["label"]]
			b.disabled = String(a["why"]) != ""
			b.tooltip_text = String(a["why"])
		else:
			b.visible = false
	var spare: int = game.energy
	end_btn.text = "Space  End turn %d" % game.turn + ("\n%d mana unused" % spare if spare > 0 and game.playing() else "")
	end_btn.disabled = not game.playing()
	descend_btn.visible = game.mastered and game.playing()
	# right
	if not immersive:
		insp_mastery.text = "[b]B1F MASTERY[/b]\n%s Roots  %d / %d\n%s Major wave beaten  %d / %d\n%s Root on the WAY DOWN" % [
			_tick(int(m["roots"]) >= int(m["roots_needed"])), int(m["roots"]), int(m["roots_needed"]),
			_tick(int(m["waves"]) >= int(m["waves_needed"])), int(m["waves"]), int(m["waves_needed"]),
			_tick(bool(m["exit"]))]
		var ins: Array[String] = _inspect(sel if sel != NONE else hover)
		insp_title.text = ins[0]
		insp_body.text = ins[1]
		insp_log.text = "[color=#9fb4a8]" + "\n".join(PackedStringArray(game.lines.slice(maxi(0, game.lines.size() - 7)))) + "[/color]"
	# pipe ticket
	_update_ticket()
	# end of run, mastery card
	if game.mastered and not mastered_shown and game.playing():
		mastered_shown = true
		_system("mastered")
		_show_overlay("[font_size=34][color=#9be37a]B1F MASTERED[/color][/font_size]\n\nThe passage below is open. You can descend now to finish the run, or stay and keep eating: the pipes still work, and the tide still rises.",
				[["Descend now", _descend], ["Stay and keep eating", func() -> void: overlay.visible = false]])
	if not game.playing() and not logged:
		logged = true
		_save_result()
		_system("won" if game.phase == "won" else "lost")
		_end_card()
	queue_redraw()


func _tick(ok: bool) -> String:
	return "[color=#9be37a][OK][/color]" if ok else "[color=#a0a0a0][  ][/color]"


## Writes newly grown species to the profile: the one thing a wipe does not take.
func _learn() -> void:
	var changed: bool = false
	for t: Variant in game.stats["grown"]:
		if not known.has(t):
			known.append(t)
			changed = true
	if changed:
		_system("discovery")
		_play("chime", 1.2)
		var kf: FileAccess = FileAccess.open(KNOWN_PATH, FileAccess.WRITE)
		if kf != null:
			kf.store_string(JSON.stringify(known))


func _name_of(h: Vector2i) -> String:
	if h == game.heart_pos:
		return "Little Albie (Sprout)"
	var c: Dictionary = game.plant_at(h)
	if not c.is_empty():
		return "Seedling" if c["type"] == "blank" else String(c["type"]).capitalize()
	var p: Dictionary = game.pack_at(h)
	if not p.is_empty():
		return "%s x%d" % [HexRules.plural(String(p["kind"])), int(p["count"])]
	if not game.pipe_at(h).is_empty():
		return "Vermin pipe"
	if h == game.exit_pos:
		return "The way down"
	if game.walls.has(h):
		return "Wall"
	return "Rooted floor" if game.connected().has(h) else "Bare floor"


## [title, bbcode body] for the inspector.
func _inspect(h: Vector2i) -> Array[String]:
	if not game.in_board(h):
		return ["Inspector", "Hover or click anything on the board to see what it is and what it will do.\n\nAlbie is %s." % _mood()]
	var title: String = _name_of(h)
	var body: String = ""
	var live: Dictionary = game.connected()
	if h == game.heart_pos:
		body = "HP %d / %d. If he dies, the run ends.\n\nThe clone of the Albie upstairs, grown by the Leyline Pot. He makes %d hive mana a turn (more as roots spread).\n\nGrabbing root: snatches a pack of %d or fewer within %d hexes. It bites him while held." % [
			game.heart_hp, game.heart_max, game.income(), int(game.data.get("heart", {}).get("grab_max", 3)), int(game.data.get("heart", {}).get("grab_range", 2))]
		var hp: Dictionary = game.held()
		if not hp.is_empty():
			body += "\n\n[color=#ffbf60]Holding %s%s.[/color]\nSwallow: %s" % [_pack_name(hp), "" if game.held_ready() else " (reeling in: ready next turn)", game.feed_preview(h)]
	elif not game.plant_at(h).is_empty():
		var c: Dictionary = game.plant_at(h)
		var on: bool = live.has(h)
		body = "HP %d / %d   |   %s   |   upkeep %d mana a turn\n" % [int(c["hp"]), int(c["max"]),
				("[color=#9be37a]active[/color]" if bool(c["active"]) else "[color=#a0b0c0]dormant[/color]") if on else "[color=#d0a040]cut off from the pot[/color]", game.upkeep_of(c)]
		if c["type"] == "blank":
			body += "\n" + _seedling_clues(c)
		else:
			body += "\nDamage %d, reach %d. Instinct: %s." % [game.plant_damage(c), game.plant_range(c), _instinct(String(c["type"]))]
			if int(c["buff"]) > 0:
				body += "\n[color=#ffbf60]Boosted for %d more turns.[/color]" % int(c["buff"])
		if not game.held().is_empty() and game.held_ready():
			body += "\n\nFeed it the held pack: %s" % game.feed_preview(h)
	elif not game.pack_at(h).is_empty():
		var p: Dictionary = game.pack_at(h)
		var plan: Dictionary = game.plan(p)
		var shell: int = int(game.data.get("vermin", {}).get(p["kind"], {}).get("armor", 0))
		body = "%d %s. Bite %d. %s\nGoes for %s.\n\n[b]Next:[/b] %s\n\n[b]Worth:[/b] %d nutrition (%d if swallowed whole), %d %s nutrient%s." % [
			int(p["count"]), HexRules.plural(String(p["kind"])).to_lower(), game.pack_damage(p),
			"Shell: 1 less damage from plants." if shell > 0 else "No shell.",
			"Albie" if String(game.data.get("vermin", {}).get(p["kind"], {}).get("target", "heart")) == "heart" else "plants",
			_plan_text(plan), game.meal_value(p, false), game.meal_value(p, true), game.nutrient_value(p, false), p["kind"],
			"" if game.nutrient_value(p, false) == 1 else "s"]
		if bool(p.get("wave", false)):
			body += "\n[color=#ff8070]Major-wave vermin: barely worth eating.[/color]"
	elif not game.pipe_at(h).is_empty():
		body = _ticket_body(game.pipe_at(h)) + "\n\nOpening a pipe is final: it cannot be undone."
	else:
		if h == game.exit_pos:
			body = "Root this hex to complete mastery. After that you choose when to descend.\n\n"
		if live.has(h):
			body += "Living root: part of Albie. Vermin that sit on a root for a turn chew through it.\n\nGrow a seedling here for %d nutrition." % game.cost("bud_nutrition")
		elif game.why_not("grow", h) == "":
			var g: Dictionary = game.grow_preview(h)
			body += "Grow a root: %d nutrition.\nAdds %d hex%s (%d / %d for mastery)%s%s." % [int(g["cost"]), int(g["gain"]), "" if int(g["gain"]) == 1 else "es",
					int(g["roots_after"]), int(g["roots_needed"]), ", reconnects %d plant%s" % [int(g["reconnects"]), "" if int(g["reconnects"]) == 1 else "s"] if int(g["reconnects"]) > 0 else "",
					", REACHES THE WAY DOWN" if bool(g["exit"]) else ""]
		else:
			body += game.why_not("grow", h)
	return [title, body]


func _pack_name(p: Dictionary) -> String:
	return "%s x%d" % [HexRules.plural(String(p["kind"])), int(p["count"])]


func _instinct(type: String) -> String:
	return {"brute": "bites the biggest pack beside it; vermin next to it must fight it",
			"spitter": "spits at the biggest pack within 3 hexes",
			"vat": "splashes acid on every pack beside it, ignores shells, sprays back when bitten"}.get(type, "bites")


func _plan_text(plan: Dictionary) -> String:
	match String(plan["do"]):
		"move":
			return "moves one hex%s." % (" onto a root, and will chew it next turn" if bool(plan.get("gnaw", false)) else "")
		"attack_heart":
			return "[color=#ff7060]bites Albie for %d.[/color]" % int(plan["damage"])
		"attack_plant":
			return "[color=#ff7060]bites a plant for %d.[/color]" % int(plan["damage"])
		"cut":
			return "[color=#ff7060]chews through the root it is on.[/color]"
		"held":
			return "bites Albie from the root's grip for %d." % int(plan["damage"])
	return "waits."


## Decision 90: undiscovered species give clues; once grown, the recipe is known for good.
func _seedling_clues(c: Dictionary) -> String:
	var fed: Array = c["fed"]
	var lines: Array[String] = ["Two specialized nutrients decide what it becomes. Fed so far: %s." % ("nothing" if fed.is_empty() else ", ".join(PackedStringArray(fed)))]
	var recipes: Dictionary = game.data.get("recipes", {})
	for key: String in recipes:
		var parts: PackedStringArray = key.split("+")
		if not fed.is_empty() and not parts.has(String(fed[0])):
			continue
		var into: String = String(recipes[key])
		var full: String = game._full(into)
		var label: String = into.capitalize() if known.has(into) else "??? (%s)" % CLUE.get(into, "unknown")
		lines.append("  %s + %s  ->  %s%s" % [parts[0], parts[1], label, "  [color=#a0a0a0](hive has 2 already)[/color]" if full != "" else ""])
	return "\n".join(PackedStringArray(lines))


# ---------- pipe ticket ----------

func _ticket_pipe() -> Dictionary:
	if game.phase != "hunt":
		return {}
	var h: Vector2i = hover if not game.pipe_at(hover).is_empty() else sel
	var pipe: Dictionary = game.pipe_at(h)
	if pipe.is_empty() or not game.pack_at(h).is_empty() or not game.plant_at(h).is_empty():
		return {}
	return pipe


func _ticket_body(pipe: Dictionary) -> String:
	var o: Dictionary = game.offer_of(pipe)
	var y: Dictionary = game.offer_yield(pipe)
	var risk: String = String(o.get("risk", "Low"))
	var col: String = RISK_COLOR.get(risk, Color.WHITE).to_html(false)
	var parts: Array[String] = []
	for pk: Variant in o.get("packs", []):
		parts.append("%s x%d" % [HexRules.plural(String(pk[0])), int(pk[1])])
	var nut: Array[String] = []
	for k: String in y["nutrients"]:
		nut.append("%d %s" % [int(y["nutrients"][k]), k])
	var s: String = "[b]%s[/b]   [color=#%s]%s risk[/color]\n%s\nNutrition: %d to %d\nSpecialized nutrients: %s\nTide: %d -> [b]%d[/b] / %d" % [
		o.get("name", "Pipe"), col, risk, " + ".join(PackedStringArray(parts)),
		int(y["nutrition_messy"]), int(y["nutrition_clean"]), ", ".join(PackedStringArray(nut)),
		game.tide, int(y["tide_after"]), game.tide_max()]
	if bool(y["starts_wave"]):
		s += "\n[color=#ff6050][b]This fills the tide: the MAJOR WAVE comes at the end of the turn.[/b][/color]"
	return s


func _update_ticket() -> void:
	var pipe: Dictionary = _ticket_pipe()
	if pipe.is_empty():
		ticket.visible = false
		return
	ticket_text.text = _ticket_body(pipe) + ("\n[color=#c8b890]Click again or press 1 to open.[/color]" if sel == pipe["pos"] else "\n[color=#c8b890]Click to select, click again to open.[/color]")
	ticket.visible = true
	ticket.reset_size()
	var at: Vector2 = _hex_base(pipe["pos"])
	var pos: Vector2 = at + (Vector2(60, -150) if at.x < BOARD_CENTER.x else Vector2(-420, -150))
	ticket.position = Vector2(clampf(pos.x, 10.0, 1500.0 - 360.0), clampf(pos.y, 200.0, 760.0))


# ---------- results ----------

func _save_result() -> void:
	var out: Dictionary = game.summary()
	out["scene"] = "HexFloor"
	var line: String = JSON.stringify(out)
	print("HEX FLOOR RESULT ", line)
	var path: String = "user://hex_test_log.jsonl"
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) \
			else FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)


func _show_overlay(bb: String, btns: Array) -> void:
	overlay_text.text = bb
	for c: Node in overlay_btns.get_children():
		c.queue_free()
	for b: Array in btns:
		var btn := _button(String(b[0]), 22)
		btn.custom_minimum_size = Vector2(260, 60)
		btn.pressed.connect(b[1])
		overlay_btns.add_child(btn)
	overlay.visible = true


func _end_card() -> void:
	var st: Dictionary = game.stats
	var names: Array[String] = []
	for t: Variant in known:
		names.append(String(t).capitalize())
	var grown: Dictionary = {}
	for c: Dictionary in game.plants:
		var label: String = "seedling" if c["type"] == "blank" else String(c["type"])
		grown[label] = int(grown.get(label, 0)) + 1
	var garden: Array[String] = []
	for k: String in grown:
		garden.append("%d %s" % [int(grown[k]), k])
	var m: Dictionary = game.mastery()
	if game.phase == "won":
		_show_overlay("[font_size=34][color=#9be37a]B1F IS YOURS[/color][/font_size]\n\nYour garden: %d hexes of root, %s.\nTurns: %d.  Packs swallowed whole: %d.  Packs eaten by plants: %d.\nPipes opened: %d.  Waves beaten: %d.\n\n[b]Kept forever:[/b] %s." % [
			int(m["roots"]), "no plants" if garden.is_empty() else ", ".join(PackedStringArray(garden)), game.turn,
			int(st["absorbed"]), int(st["plant_kills"]) + st["live_feeds"].size(), st["opened"].size(), game.waves_beaten,
			"nothing new" if names.is_empty() else "species known: " + ", ".join(PackedStringArray(names))],
			[["Grow again", _restart], ["Title", _to_title]])
	else:
		_show_overlay("[font_size=34][color=#ff7060]LITTLE ALBIE IS GONE[/color][/font_size]\n\nUpstairs, the original Albie wakes up hungry. The Leyline Pot will grow another Sprout.\n\n[b]Lost:[/b] the roots, the plants, the nutrition.\n[b]Kept:[/b] %s.\n\nThis run: %d turns, %d pipes opened, tide %d / %d, roots %d / %d." % [
			"nothing yet" if names.is_empty() else "species known: " + ", ".join(PackedStringArray(names)),
			game.turn, st["opened"].size(), game.tide, game.tide_max(), int(m["roots"]), int(m["roots_needed"])],
			[["Grow again  (R)", _restart], ["Title", _to_title]])


# ---------- geometry ----------

func _hex_base(h: Vector2i) -> Vector2:
	return BOARD_CENTER + Vector2(TILE_W * (h.x + h.y / 2.0), (SLANT + STRAIGHT) * h.y) * GAP


func _hex_to_pixel(h: Vector2i) -> Vector2:
	if bool(settings.get("reduce_motion", false)):
		return _hex_base(h)
	return _hex_base(h) + Vector2(0, sin(clock * 1.3 + h.x * 1.7 + h.y * 2.9) * BOB)


func _pixel_to_hex(p: Vector2) -> Vector2i:
	if p.x > 1510.0 and not immersive and inspector.visible:
		return NONE
	if p.y > 958.0:
		return NONE
	var best := NONE
	var best_d: float = TILE_W * 0.62
	for h: Vector2i in game.cells():
		var d: float = (_hex_base(h) - p).length()
		if d < best_d:
			best_d = d
			best = h
	return best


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


func _disc(c: Vector2, radius: float, color: Color) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, 0.55))
	draw_circle(Vector2.ZERO, radius, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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


func _flat(name: String, c: Vector2, wide: float, tint: Color, flip: bool = false) -> bool:
	if not art.has(name):
		return false
	var tex: Texture2D = art[name]
	var size := Vector2(wide, wide * tex.get_height() / tex.get_width())
	draw_texture_rect(tex, Rect2(c - size / 2.0, Vector2(-size.x if flip else size.x, size.y)), false, tint)
	return true


# ---------- drawing ----------

func _draw() -> void:
	if backdrop == null:
		draw_rect(Rect2(Vector2(-4000, -4000), Vector2(8000, 8000)), Color(0.05, 0.06, 0.07))
	var live: Dictionary = game.connected()
	var pipes: Dictionary = game.pipe_hexes()
	var ticket_pipe: Dictionary = _ticket_pipe()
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
		if not tiles.has(tile):
			tile = "block_floor_a"
		_block(h, tile, 0.0, Color(0.17, 0.2, 0.21))
		if game.roots.has(h):
			draw_colored_polygon(_corners(c, 0.96), Color(0.2, 0.8, 0.2, 0.2) if live.has(h) else Color(0.6, 0.5, 0.1, 0.2))
		if game.gnawed.has(h):
			_ring(c, 0.9, Color(1.0, 0.25, 0.2), 5.0)
	# roots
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
	# where roots could grow (faint), and a ghost root under the pointer
	if game.playing() and mode == "":
		var growable: Array[Vector2i] = game.targets("grow")
		for h: Vector2i in growable:
			_ring(_hex_to_pixel(h), 0.82, Color(0.55, 1.0, 0.55, 0.45), 3.0)
		if growable.has(hover):
			var gc: Vector2 = _hex_to_pixel(hover)
			var pulse: float = 0.45 + 0.2 * sin(clock * 5.0)
			draw_colored_polygon(_corners(gc, 0.9), Color(0.4, 1.0, 0.4, pulse * 0.5))
			_flat("root_hub", gc, TILE_W * 0.34, Color(1, 1, 1, pulse))
			for d2: Vector2i in HexRules.DIRS:
				if live.has(hover + d2):
					draw_line(gc, _hex_to_pixel(hover + d2), Color(0.5, 1.0, 0.5, pulse), 4.0)
			var g: Dictionary = game.grow_preview(hover)
			var line: String = "-%d nutrition   +%d root   %d/%d" % [int(g["cost"]), int(g["gain"]), int(g["roots_after"]), int(g["roots_needed"])]
			_text(gc + Vector2(0, -34), line, 16, Color(0.75, 1.0, 0.7), 320.0)
			if bool(g["exit"]):
				_text(gc + Vector2(0, -54), "REACHES THE WAY DOWN", 16, Color(0.6, 1.0, 1.0), 320.0)
			elif int(g["reconnects"]) > 0:
				_text(gc + Vector2(0, -54), "reconnects %d plant%s" % [int(g["reconnects"]), "" if int(g["reconnects"]) == 1 else "s"], 16, Color(1.0, 0.9, 0.5), 320.0)
	# grab targets
	if mode == "grab":
		for h: Vector2i in game.targets("grab"):
			_ring(_hex_to_pixel(h), 0.93, Color(1.0, 0.75, 0.3), 5.0)
	# selection
	if game.in_board(sel):
		_ring(_hex_to_pixel(sel), 0.97, Color(1.0, 0.9, 0.35), 5.0)
	if game.in_board(hover):
		_ring(_hex_to_pixel(hover), 0.86, Color(1, 1, 1, 0.6), 2.0)
	# everything standing, back to front
	var standing: Array[Dictionary] = [{"pos": game.heart_pos, "what": "heart"}]
	for cl: Dictionary in game.plants:
		standing.append({"pos": cl["pos"], "what": "plant", "ref": cl})
	for p: Dictionary in game.packs:
		if not bool(p.get("held", false)):
			standing.append({"pos": p["pos"], "what": "pack", "ref": p})
			if not seen_packs.has(p["id"]):
				seen_packs[p["id"]] = clock
	standing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["pos"].y < b["pos"].y)
	var labels: Array[Array] = []
	var feeding: bool = game.held_ready() and game.playing()
	for s2: Dictionary in standing:
		var foot: Vector2 = _hex_to_pixel(s2["pos"])
		_disc(foot, HEX * 0.5, Color(0, 0, 0, 0.45))
		match String(s2["what"]):
			"heart":
				_draw_heart(foot, labels)
				if feeding:
					labels.append([foot + Vector2(0, -150), "SWALLOW: " + game.feed_preview(game.heart_pos), 15, Color(1.0, 0.85, 0.45)])
			"plant":
				var cl2: Dictionary = s2["ref"]
				var on: bool = live.has(cl2["pos"])
				var up: bool = on and bool(cl2["active"])
				var type: String = cl2["type"]
				var tint: Color = Color.WHITE if up else (Color(0.74, 0.76, 0.86) if on else Color(0.35, 0.35, 0.4))
				if up:
					_ring(foot, 0.8, Color(0.5, 1.0, 0.5, 0.9), 3.0)
				if not _sprite(type, foot, tint):
					draw_rect(Rect2(foot - Vector2(20, 50), Vector2(40, 50)), Color(0.4, 0.8, 0.4) * tint)
				var tag: String = "Seedling" if type == "blank" else type.capitalize()
				var state: String = " cut off" if not on else (" %d/%d" % [int(cl2["hp"]), int(cl2["max"])]) + ("" if up else "  zz")
				if int(cl2["buff"]) > 0:
					state += "  BOOST"
				labels.append([foot + Vector2(0, 28), tag + state, 15, Color(0.8, 1.0, 0.8) if up else Color(0.7, 0.75, 0.85)])
				if feeding and on:
					labels.append([foot + Vector2(0, -PLANT_TALL_INT.get(type, 30.0) * 2.0 - 24.0), "FEED: " + game.feed_preview(cl2["pos"]).split(",")[0], 14, Color(1.0, 0.85, 0.45)])
			"pack":
				var p2: Dictionary = s2["ref"]
				var age: float = clock - float(seen_packs.get(p2["id"], -9.0))
				var pop: float = 1.0 if bool(settings.get("reduce_motion", false)) else clampf(0.35 + age * 3.0, 0.35, 1.0)
				_pack_sprite(p2, foot, pop)
				labels.append([foot + Vector2(0, 28), _pack_name(p2), 18, Color(1, 1, 0.7)])
	# the way down
	var ex: Vector2 = _hex_to_pixel(game.exit_pos)
	var ex_ok: bool = live.has(game.exit_pos)
	var ex_col: Color = Color(0.5, 1.0, 0.6) if ex_ok else Color(0.4, 0.9, 1.0)
	_ring(ex, 0.92, ex_col, 3.0)
	if game.pack_at(game.exit_pos).is_empty() and game.plant_at(game.exit_pos).is_empty():
		var bob2: float = 0.0 if bool(settings.get("reduce_motion", false)) else sin(clock * 3.0) * 3.0
		draw_colored_polygon(PackedVector2Array([ex + Vector2(-12, -22 + bob2), ex + Vector2(12, -22 + bob2), ex + Vector2(0, -6 + bob2)]), ex_col)
		labels.append([ex + Vector2(0, 14), "WAY DOWN" + (": rooted" if ex_ok else ""), 14, ex_col])
	# pipes: valve, and a short label of what is inside
	for pipe: Dictionary in game.pipes:
		var pc: Vector2 = _hex_to_pixel(pipe["pos"])
		_valve(pc + Vector2(0, -8), float(valves.get(pipe["pos"], -9.0)), pipe == ticket_pipe)
		if game.phase == "hunt" and game.pack_at(pipe["pos"]).is_empty() and game.plant_at(pipe["pos"]).is_empty():
			var o: Dictionary = game.offer_of(pipe)
			var rc: Color = RISK_COLOR.get(String(o.get("risk", "Low")), Color.WHITE)
			labels.append([pc + Vector2(0, 26), String(o.get("risk", "")).to_upper() + "  tide +%d" % int(o.get("tide", 1)), 13, rc])
	for l: Array in labels:
		_text(l[0], l[1], l[2], l[3], 360.0)
	# effects
	for e: Dictionary in effects:
		var life: float = float(e["left"]) / FX_TIME
		var etex: Texture2D = e["tex"]
		var esize := Vector2(96.0, 96.0 * etex.get_height() / etex.get_width())
		var at: Vector2 = _hex_to_pixel(e["at"]) - Vector2(0, STAND + (1.0 - life) * 18.0)
		draw_texture_rect(etex, Rect2(at - esize / 2.0, esize), false, Color(1, 1, 1, minf(1.0, life * 2.0)))
	# nutrients running home through the roots
	for m: Dictionary in motes:
		var t: float = (clock - float(m["start"])) / float(m["dur"])
		if t < 0.0 or t > 1.0:
			continue
		var path: Array = m["path"]
		var f: float = t * (path.size() - 1)
		var i0: int = mini(int(f), path.size() - 2)
		var pos: Vector2 = (path[i0] as Vector2).lerp(path[i0 + 1], f - i0)
		draw_circle(pos, 7.0, Color(m["color"], 0.35))
		draw_circle(pos, 3.5, m["color"])
	for fl: Dictionary in floaters:
		var life2: float = float(fl["left"]) / 1.6
		_text(Vector2(fl["pos"]) - Vector2(0, (1.0 - life2) * 40.0), fl["text"], 17, Color(fl["color"], minf(1.0, life2 * 2.0)), 360.0)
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
	_portrait()
	_tide_gauge(ticket_pipe)


func _draw_heart(foot: Vector2, labels: Array[Array]) -> void:
	var hname: String = "heart_" + _heart_look()
	# queue 001 prototype: the 4-frame idle (256 cells, anchor 128,216) at 6 fps whenever Albie is at
	# rest and healthy; other moods and the hurt/feeding/dormant pots keep the older layered art
	# v3.2: four animated B1F faces in the Leyline Pot (idle, hungry, alarmed, fed); the pot is pixel-identical
	# in all four, so switching mood never moves it. Hurt shows alarmed, feeding shows fed. Only the
	# dormant pot (run lost) still uses the older layered art.
	if game.phase != "lost" and art.has("clone_sprout_idle_proto_v1_int"):
		var anim: String = CLONE_ANIM.get(_mood(), "idle")
		if _heart_look() == "hurt":
			anim = "alarmed"
		elif _heart_look() == "feeding":
			anim = "fed"
		_sheet("clone_sprout_%s_proto_v1_int" % anim, foot + Vector2(0, 22))
		labels.append([foot + Vector2(0, 46), "Albie %d/%d" % [game.heart_hp, game.heart_max], 17, Color(1, 0.9, 0.9)])
		var held0: Dictionary = game.held()
		if not held0.is_empty():
			_pack_sprite(held0, foot + Vector2(-70, -70), 1.0)
			labels.append([foot + Vector2(-70, -52), "HELD %s%s" % [_pack_name(held0), "" if game.held_ready() else " (next turn)"], 15, Color(1.0, 0.75, 0.3)])
		return
	if art.has(hname):
		var htex: Texture2D = art[hname]
		var hsize := Vector2(htex.get_width(), htex.get_height()) * HEART_K
		var hbox := Rect2(foot + Vector2(-hsize.x / 2.0, 38.0 - hsize.y), hsize)
		draw_texture_rect(htex, hbox, false)
		var cname: String = "clone_" + MOOD_ART.get(_mood(), "content")
		if game.phase != "lost" and art.has(cname):
			var ctex: Texture2D = art[cname]
			var csize := Vector2(ctex.get_width(), ctex.get_height()) * CLONE_K
			var seat: Vector2 = hbox.position + Vector2(hsize.x / 2.0, POT_RIM_ROW * HEART_K + 9.0)
			draw_texture_rect(ctex, Rect2(seat + Vector2(-csize.x / 2.0, -csize.y), csize), false)
			draw_texture_rect_region(htex, Rect2(hbox.position + Vector2(0, POT_RIM_ROW * HEART_K), Vector2(hsize.x, hsize.y - POT_RIM_ROW * HEART_K)),
					Rect2(0, POT_RIM_ROW, htex.get_width(), htex.get_height() - POT_RIM_ROW))
	else:
		draw_circle(foot - Vector2(0, 30), HEX * 0.45, Color(0.55, 0.42, 0.28))
		draw_circle(foot - Vector2(0, 40), HEX * 0.3, Color(0.6, 0.95, 0.4))
	labels.append([foot + Vector2(0, 46), "Albie %d/%d" % [game.heart_hp, game.heart_max], 17, Color(1, 0.9, 0.9)])
	var hp2: Dictionary = game.held()
	if not hp2.is_empty():
		_pack_sprite(hp2, foot + Vector2(-70, -70), 1.0)
		labels.append([foot + Vector2(-70, -52), "HELD %s%s" % [_pack_name(hp2), "" if game.held_ready() else " (next turn)"], 15, Color(1.0, 0.75, 0.3)])


## A small valve wheel on every pipe; it spins for half a second when the pipe is opened.
func _valve(c: Vector2, opened_at: float, lit: bool) -> void:
	if art.has("valve_wheel_proto_v1_int"):
		# still until its pipe is opened, then one full turn (6 frames, 0.6 s); never spins on its own
		var age2: float = clock - opened_at
		var fr: int = 0
		if age2 >= 0.0 and age2 < 0.6 and not bool(settings.get("reduce_motion", false)):
			fr = int(age2 / 0.1) % 6
		_sheet("valve_wheel_proto_v1_int", c, fr, 1.0, Color(1.25, 1.15, 0.9) if lit else Color.WHITE)
		return
	var age: float = clock - opened_at
	var spin: float = 0.0 if age > 0.6 or bool(settings.get("reduce_motion", false)) else (1.0 - age / 0.6) * 12.0
	var ang: float = clock * spin + float(c.x) * 0.01
	var col: Color = BRASS.lightened(0.35) if lit else BRASS.darkened(0.15)
	draw_set_transform(c, 0.0, Vector2(1.0, 0.6))
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, Color(0, 0, 0, 0.7), 7.0)
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, col, 4.0)
	for k: int in range(4):
		var a: float = ang + k * PI / 2.0
		draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * 15.0, col, 3.0)
	draw_circle(Vector2.ZERO, 4.0, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draws a v3.2 sheet with its anchor on `foot`, at 2x (one internal pixel = two screen pixels).
## `frame` < 0 means loop at the sheet's own rate; reduce-motion holds frame 0.
func _sheet(name: String, foot: Vector2, frame: int = -1, k: float = 1.0, tint: Color = Color.WHITE) -> bool:
	if not art.has(name):
		return false
	var spec: Array = V32[name]
	var cell: float = float(spec[1])
	var f: int = frame
	if f < 0:
		f = 0 if bool(settings.get("reduce_motion", false)) else int(clock * float(spec[4])) % int(spec[0])
	var z: float = 2.0 * k
	var at: Vector2 = (foot - Vector2(float(spec[2]), float(spec[3])) * z).round()
	draw_texture_rect_region(art[name], Rect2(at, Vector2(cell, cell) * z), Rect2(f * cell, 0, cell, cell), tint)
	return true


func _pack_sprite(p: Dictionary, foot: Vector2, k: float) -> void:
	var g: String = "s" if int(p["count"]) <= 3 else ("m" if int(p["count"]) <= 6 else "l")
	if _sheet("pack_%s_%s_proto_v1_int" % [p["kind"], g], foot + Vector2(0, 8), -1, k):
		return
	var grade: String = "s" if int(p["count"]) <= 3 else ("m" if int(p["count"]) <= 6 else "l")
	var pname: String = "unit_%s_%s" % [p["kind"], grade]
	if art.has(pname):
		var ptex: Texture2D = art[pname]
		var psize := Vector2(ptex.get_width(), ptex.get_height()) * float(PACK_K[p["kind"]]) * k
		draw_texture_rect(ptex, Rect2(foot + Vector2(-psize.x / 2.0, 10.0 - psize.y), psize), false)
	else:
		draw_circle(foot - Vector2(0, STAND), HEX * 0.4 * k, Color(0.55, 0.42, 0.35))


func _sprite(kind: String, foot: Vector2, tint: Color = Color.WHITE) -> bool:
	if _sheet("plant_%s_proto_v1_int" % kind, foot + Vector2(0, 8), -1, 1.0, tint):
		return true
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


## Top left: the original Albie upstairs, reacting; and the clone's health underneath.
func _portrait() -> void:
	var box := Rect2(Vector2(20, 16), Vector2(170, 190))
	draw_rect(box.grow(4.0), Color(0.36, 0.25, 0.14))
	draw_rect(box, Color(0.93, 0.84, 0.66))
	draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * 0.6)), Color(0.72, 0.86, 0.9))
	var md: String = _mood()
	var pname: String = "pot_" + PORTRAIT.get(md, "content")
	var calm: bool = bool(settings.get("reduce_motion", false))
	if md == "content" and art.has("upstairs_albie_idle_stable_v1"):
		# the approved idle loop: 4 frames of 512, subject 376 px wide, bottom 12 px above the cell edge
		var strip: Texture2D = art["upstairs_albie_idle_stable_v1"]
		var k: float = 149.5 / 376.0
		var frame: int = 0 if calm else int(clock * 1000.0 / IDLE_FRAME_MS) % 4
		var cell := Vector2(512, 512) * k
		var at := box.position + Vector2((box.size.x - cell.x) / 2.0, box.size.y - 6.0 - (500.0 * k))
		draw_texture_rect_region(strip, Rect2(at, cell), Rect2(frame * 512, 0, 512, 512))
	elif art.has(pname):
		var tex: Texture2D = art[pname]
		var wide: float = 156.0
		var size := Vector2(wide, wide * tex.get_height() / tex.get_width())
		var hop: float = 0.0
		var shake: float = 0.0
		if not calm:
			if md in ["eating", "celebratory", "excited"]:
				hop = absf(sin(clock * 7.0)) * 6.0
			elif md == "nervous":
				shake = sin(clock * 40.0) * 1.5
		draw_texture_rect(tex, Rect2(box.position + Vector2((box.size.x - wide) / 2.0 + shake, box.size.y - size.y - 6.0 - hop), size), false)
	_text(box.position + Vector2(box.size.x + 52.0, 34), "Albie", 18, Color(1.0, 0.95, 0.8), 120.0)
	_text(box.position + Vector2(box.size.x + 52.0, 58), md, 15, Color(0.85, 0.9, 0.85), 120.0)
	# clone health
	var hb := Rect2(Vector2(20, 216), Vector2(170, 16))
	draw_rect(hb.grow(2.0), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(hb.position, Vector2(hb.size.x * clampf(float(game.heart_hp) / game.heart_max, 0.0, 1.0), hb.size.y)),
			Color(0.45, 0.85, 0.4) if game.heart_hp * 3 > game.heart_max else Color(0.95, 0.35, 0.3))
	_text(Vector2(105, 252), "Little Albie  %d / %d" % [game.heart_hp, game.heart_max], 16, Color.WHITE, 200.0)


## Top centre: the tide as a row of cells, with a ghost forecast for the hovered pipe.
func _tide_gauge(ticket_pipe: Dictionary) -> void:
	var n: int = game.tide_max()
	var cell := Vector2(40, 22)
	var gap: float = 4.0
	var start := Vector2(760 - n * (cell.x + gap) / 2.0, 22)
	var fc: int = game.tide
	if not ticket_pipe.is_empty():
		fc = int(game.offer_yield(ticket_pipe)["tide_after"])
	for i: int in range(n):
		var r := Rect2(start + Vector2(i * (cell.x + gap), 0), cell)
		draw_rect(r.grow(2.0), Color(0, 0, 0, 0.75))
		var full: bool = i < game.tide or game.phase == "wave"
		var col: Color = (Color(0.9, 0.25, 0.2) if game.phase == "wave" else Color(0.25, 0.75, 0.85)) if full else Color(0.14, 0.18, 0.2)
		draw_rect(r, col)
		if not full and i < fc:
			var pulse: float = 0.55 + 0.35 * sin(clock * 6.0)
			draw_rect(r, Color(1.0, 0.8, 0.35, pulse))
	var total: int = 0
	for pk: Variant in game.wave_preview():
		total += int(pk[1])
	var line: String
	if game.phase == "wave":
		line = "MAJOR WAVE: eat them all"
	elif game.playing():
		line = "TIDE %d / %d   |   next major wave: %d vermin" % [game.tide, n, total]
		if fc > game.tide:
			line = "TIDE %d -> %d / %d%s" % [game.tide, fc, n, "   |   THIS STARTS THE MAJOR WAVE" if fc >= n else ""]
	else:
		line = ""
	_text(Vector2(760, 74), line, 18, Color(1.0, 0.55, 0.45) if game.phase == "wave" or fc >= n else Color(0.8, 0.95, 1.0), 900.0)
