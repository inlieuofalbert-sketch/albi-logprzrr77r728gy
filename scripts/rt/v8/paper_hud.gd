class_name PaperHud
extends EcoHud7
## Sewer Field Notes paper HUD + click-to-select Field Card (catalog 77.54, pack Albie_Paper_Field_Card_v1).
## Everything paper lives in its own 480 x 270 SubViewport (native grid, nearest filtering), shown x4 on the
## 1920 x 1080 canvas: exact x2 at 960 x 540 and x4 at 1920 x 1080. Text is
## Press Start 2P at 8 px (its pixel grid; 1 glyph pixel = 1 native pixel) with no smoothing; the pack's Jersey 15 was swapped for readability. All text, prices, ranks, bars and timers are live.
##
## Layout (layout.json, native px; the Field Card and both shelves are taller than the pack's boxes so the live
## 15 px text fits): health 8,8 / feeding 8,33 / floor + objective 146,8 / resources 344,8 / upkeep 344,44 /
## toast 146,44 / floor actions 146,62 / history 314,64 / Heal 8,242 / Plant 84,242 / history tab 160,242 /
## mana 184,245 / Upgrades 384,242 / Field Card 306,166 / Evolve shelf 78,168 / Upgrade shelf 62,150.
##
## One overlay at a time: the Field Card (a plant is selected, nothing else open), the Evolve shelf, the Upgrade
## shelf, or the history popover. Closing a shelf brings the Field Card back if its plant still exists. Mouse
## events go to this SubViewport first (route_mouse); a click on any paper panel or control never reaches the
## world. Keys: 1 Plant, H Nature Heal, E Evolve shelf, U Upgrade shelf, G Move, K Compost (twice), Esc closes /
## cancels; in a shelf Left / Right pick, Tab next tab, Enter buys / evolves. The game keeps running throughout.
## The legacy v4/v7 HUD stays alive underneath (hidden) only for its floor-action keys and dialogs.

const PU := "res://albie_paper_ui/"
const EVO_N := 2  # evolve cards per page
const UPG_N := 2  # upgrade tiles per page
const FS := 8  # Press Start 2P pixel size
const INK2 := Color("29382B")
const FERN := Color("56734E")
const CLAY := Color("B36951")
const DANGER := Color("8D4337")
const MUTED_INK := Color("576052")
const GOLD2 := Color("B28346")
const MANA_C := Color("75608D")
const FADED := Color("DDD2B6")
const CREAM2 := Color("FFF5DB")

var psv: SubViewport
var pview: TextureRect
var proot: Control
var pfont: FontFile
var pfont_v: FontVariation
var styles: Dictionary = {}
var tex: Dictionary = {}

var panel: String = ""  # "" | evolve | upgrades | history
var armed_id: int = -1  # Field Card compost confirmation
var paper_log: Array = []  # tests: {what, ...}
var last_sel: int = -1

# persistent HUD
var hp_lbl: Label
var hp_num: Label
var p_hp_bar: Dictionary
var hp_panel: Panel
var feed_lbl: Label
var feed_strip: Panel
var floor_lbl: Label
var obj_lbl: Label
var pause_b: Button
var speed_b: Button
var morsel_lbl: Label
var res_lbls: Dictionary = {}
var upkeep_panel2: Panel
var upkeep_lbl: Label
var toast_panel: Panel
var toast_lbl: Label
var factions: Control
var faction_btns: Array = []
var heal_b: Button
var plant_b: Button
var hist_b: Button
var mana_bar: Dictionary
var mana_lbl: Label
var upg_b: Button
# Field Card
var card: Panel
var card_portrait: TextureRect
var card_name2: Label
var card_state: Label
var card_hp: Label
var card_care: Label
var card_evolve: Button
var card_move: Button
var card_compost: Button
# shelves
var evo: Panel
var evo_title: Label
var evo_page_lbl: Label
var evo_cards: Array = []
var evo_page: int = 0
var evo_pick: int = 0
var evo_sig: String = ""
var upg: Panel
var upg_tabs: Array = []
var upg_tiles: Array = []
var upg_detail: Label
var upg_why: Label
var upg_buy: Button
var upg_prev: Button
var upg_next: Button
var upg_tab: String = "Hunt"
var upg_pick: String = ""
var upg_page: int = 0
var upg_sig: String = ""
var hist: Panel
var hist_lbl: Label
var hist_scroll: ScrollContainer


# ======================= build =======================

func _build() -> void:
	super._build()
	_load_paper()
	psv = SubViewport.new()
	psv.size = Vector2i(480, 270)
	psv.transparent_bg = true
	psv.disable_3d = true
	psv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	psv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	psv.gui_embed_subwindows = true
	psv.snap_2d_transforms_to_pixel = true
	psv.snap_2d_vertices_to_pixel = true
	var layer: Node = view.get_parent()
	layer.add_child(psv)
	proot = Control.new()
	proot.size = Vector2(480, 270)
	proot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	proot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	proot.theme = _paper_theme()
	psv.add_child(proot)
	pview = TextureRect.new()
	pview.texture = psv.get_texture()
	pview.size = Vector2(1920, 1080)
	pview.stretch_mode = TextureRect.STRETCH_SCALE
	pview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(pview)
	_build_paper()


func _load_paper() -> void:
	# 77.54 (Will picked it): Press Start 2P instead of the pack's Jersey 15 for readability. Its glyphs sit on a 1/8 em
	# grid, so at 8 px every glyph pixel is one native pixel (8 x 8 cells; 16 display px at 960 x 540, 32 at 1080p).
	# OFL (fonts/PressStart2P_OFL.txt). It is wide (8 px per letter), so labels are kept short.
	var f: FontFile = (load(PU + "fonts/PressStart2P-Regular.woff") as FontFile).duplicate()
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	f.multichannel_signed_distance_field = false
	pfont = f
	# Pad the 8 px line to the 16 px line the layout was built on (glyph top 4 px below the label top), so labels
	# keep their slots; still whole pixels.
	pfont_v = FontVariation.new()
	pfont_v.base_font = f
	pfont_v.spacing_top = 4
	pfont_v.spacing_bottom = 4
	pfont_v.spacing_space = -4  # 4 px word gaps instead of a full 8 px cell
	for n: String in ["panel_paper", "panel_warning", "panel_ledger", "tooltip", "button_normal", "button_hover", "button_pressed", "button_disabled",
			"button_focus", "button_selected", "button_locked", "button_unaffordable", "button_maxed", "card_normal", "card_hover", "card_pressed",
			"card_selected", "card_focus", "card_locked", "card_unaffordable", "card_maxed", "tab_normal", "tab_hover", "tab_selected", "tab_focus",
			"tab_locked", "bar_back", "bar_frame", "bar_health", "bar_danger", "bar_mana", "bar_cooldown"]:
		styles[n] = load(PU + "styles/%s.tres" % n)


func t(name: String) -> Texture2D:
	if not tex.has(name):
		var p: String = PU + "art/%s.png" % name if not name.begins_with("res://") else name
		tex[name] = load(p) if ResourceLoader.exists(p) else null
	return tex[name]


func _paper_theme() -> Theme:
	var th := Theme.new()
	th.default_font = pfont_v
	th.default_font_size = FS
	for k: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		th.set_stylebox(k, "Button", styles["button_" + k])
	th.set_stylebox("panel", "Panel", styles["panel_paper"])
	th.set_stylebox("panel", "TooltipPanel", styles["tooltip"])
	th.set_color("font_color", "TooltipLabel", INK2)
	th.set_font("font", "TooltipLabel", pfont_v)
	th.set_font_size("font_size", "TooltipLabel", FS)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		th.set_color(c, "Button", INK2)
	th.set_color("font_disabled_color", "Button", MUTED_INK)
	th.set_color("font_color", "Label", INK2)
	th.set_constant("line_spacing", "Label", -4)
	th.set_constant("outline_size", "Label", 0)
	return th


func ppanel(r: Rect2, style: String = "panel_paper", parent: Control = null) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", styles[style])
	p.mouse_filter = Control.MOUSE_FILTER_STOP  # paper eats clicks: nothing falls through to the floor
	(proot if parent == null else parent).add_child(p)
	return p


func plabel(parent: Control, text: String, pos: Vector2, w: float = 0.0, col: Color = INK2, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	if w > 0.0:
		l.size = Vector2(w, 12)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l


func picon(parent: Control, name: String, pos: Vector2, sz: Vector2 = Vector2(16, 16)) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t(name)
	r.position = pos
	r.size = sz
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(r)
	return r


func pbutton(parent: Control, r: Rect2, text: String, icon: String, cb: Callable, kind: String = "button") -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	if kind != "button":
		for k: String in ["normal", "hover", "pressed", "focus"]:
			var nm: String = "%s_%s" % [kind, k]
			b.add_theme_stylebox_override(k, styles[nm if styles.has(nm) else "%s_selected" % kind])
		b.add_theme_stylebox_override("disabled", styles["%s_locked" % kind])
	var pad: int = 4
	if icon != "":
		var ic := picon(b, icon, Vector2(3, floori((r.size.y - 16) / 2.0)))
		ic.name = "icon"
		pad = 20
	for k: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb: StyleBox = b.get_theme_stylebox(k).duplicate()
		sb.content_margin_left = pad
		sb.content_margin_right = 2
		sb.content_margin_top = 0
		sb.content_margin_bottom = 1
		b.add_theme_stylebox_override(k, sb)
	b.pressed.connect(cb)
	parent.add_child(b)
	b.size = r.size
	return b


func pskin(b: Button, state: String, kind: String = "button") -> void:
	## state: normal | selected | unaffordable | locked | maxed ; keeps each box's content margins
	var map: Dictionary = {
		"normal": "%s_%s" % [kind, state],
		"hover": "%s_%s" % [kind, "hover" if state == "normal" else state],
		"focus": "%s_%s" % [kind, "focus" if state == "normal" else state],
		"disabled": "%s_%s" % [kind, "disabled" if kind == "button" and state == "normal" else (state if state != "normal" else "locked")],
	}
	for k: String in map:
		var src: String = map[k] if styles.has(map[k]) else "%s_normal" % kind
		var sb: StyleBox = styles[src].duplicate()
		var old: StyleBox = b.get_theme_stylebox(k)
		sb.content_margin_left = old.content_margin_left
		sb.content_margin_right = old.content_margin_right
		sb.content_margin_top = old.content_margin_top
		sb.content_margin_bottom = old.content_margin_bottom
		b.add_theme_stylebox_override(k, sb)


func pbar(parent: Control, r: Rect2, fill: String) -> Dictionary:
	var back := Panel.new()
	back.position = r.position
	back.size = r.size
	back.add_theme_stylebox_override("panel", styles["bar_back"])
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(back)
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = r.position
	clip.size = r.size
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(clip)
	var fp := Panel.new()
	fp.size = r.size
	fp.add_theme_stylebox_override("panel", styles[fill])
	fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(fp)
	var frame := Panel.new()
	frame.position = r.position
	frame.size = r.size
	frame.add_theme_stylebox_override("panel", styles["bar_frame"])
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	return {"clip": clip, "fill": fp, "w": r.size.x}


func set_bar(b: Dictionary, frac: float, fill: String = "") -> void:
	(b["clip"] as Control).size.x = roundf(float(b["w"]) * clampf(frac, 0.0, 1.0))
	if fill != "":
		(b["fill"] as Panel).add_theme_stylebox_override("panel", styles[fill])


func _build_paper() -> void:
	# --- top left: Albie health + feeding strip
	hp_panel = ppanel(Rect2(8, 8, 128, 24))
	picon(hp_panel, "heart", Vector2(3, 1))
	hp_lbl = plabel(hp_panel, "Albie", Vector2(20, -2))
	hp_num = plabel(hp_panel, "20/20", Vector2(60, -2), 64, INK2, HORIZONTAL_ALIGNMENT_RIGHT)
	p_hp_bar = pbar(hp_panel, Rect2(5, 15, 118, 6), "bar_health")
	var fs := ppanel(Rect2(8, 33, 128, 19))
	picon(fs, "vines", Vector2(2, 1))
	feed_lbl = plabel(fs, "", Vector2(19, 0), 105)
	feed_strip = fs
	# --- top centre: floor + objective, pause / speed
	var fl := ppanel(Rect2(146, 8, 188, 34))
	floor_lbl = plabel(fl, "", Vector2(5, -2), 136)
	obj_lbl = plabel(fl, "", Vector2(5, 14), 178, FERN)
	pause_b = pbutton(fl, Rect2(143, 2, 18, 14), "", "pause", func() -> void: _toggle_pause())
	(pause_b.get_node("icon") as TextureRect).position = Vector2(1, -1)
	pause_b.tooltip_text = "Pause / resume (Space)"
	speed_b = pbutton(fl, Rect2(163, 2, 21, 14), "x1", "", func() -> void: _cycle_speed())
	speed_b.tooltip_text = "Game speed (S)"
	_tight(speed_b, 2)
	# --- top right: resources ledger + upkeep
	var rs := ppanel(Rect2(344, 8, 128, 34), "panel_ledger")
	picon(rs, "morsels", Vector2(3, 1))
	plabel(rs, "Morsels", Vector2(21, -2))
	morsel_lbl = plabel(rs, "0", Vector2(70, -2), 54, INK2, HORIZONTAL_ALIGNMENT_RIGHT)
	picon(rs, "sun", Vector2(3, 16))
	res_lbls["sun"] = plabel(rs, "0", Vector2(20, 13), 20)
	picon(rs, "dungeon", Vector2(40, 16))
	res_lbls["dungeon"] = plabel(rs, "0", Vector2(57, 13), 20)
	picon(rs, "capacity", Vector2(80, 16))
	res_lbls["plants"] = plabel(rs, "0/0", Vector2(97, 13), 28)
	upkeep_panel2 = ppanel(Rect2(344, 44, 128, 16))
	picon(upkeep_panel2, "upkeep", Vector2(2, 0))
	upkeep_lbl = plabel(upkeep_panel2, "", Vector2(19, -2), 105)
	# --- toast + floor actions under the floor panel
	toast_panel = ppanel(Rect2(146, 44, 188, 17), "panel_warning")
	toast_lbl = plabel(toast_panel, "", Vector2(5, -1), 178, DANGER)
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	factions = Control.new()
	factions.position = Vector2(146, 62)
	factions.size = Vector2(188, 16)
	factions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	proot.add_child(factions)
	for i in 2:
		var b := pbutton(factions, Rect2(i * 96, 0, 92, 16), "", "", func() -> void: _floor_btn(i))
		faction_btns.append(b)
	# --- bottom dock
	heal_b = pbutton(proot, Rect2(8, 242, 66, 20), "H Heal", "heal", func() -> void: press_heal())
	plant_b = pbutton(proot, Rect2(78, 242, 88, 20), "1 Plant", "plant", func() -> void: press_plant())
	hist_b = pbutton(proot, Rect2(170, 242, 20, 20), "", "history", func() -> void: open_panel("history" if panel != "history" else ""))
	(hist_b.get_node("icon") as TextureRect).position = Vector2(2, 2)
	hist_b.tooltip_text = "History: the full message log"
	var mp := ppanel(Rect2(194, 242, 116, 20))
	mp.mouse_filter = Control.MOUSE_FILTER_STOP
	picon(mp, "mage_mana", Vector2(2, 2))
	mana_bar = pbar(mp, Rect2(20, 7, 56, 6), "bar_mana")
	mana_lbl = plabel(mp, "0/10", Vector2(78, 1), 35, INK2, HORIZONTAL_ALIGNMENT_RIGHT)
	mp.tooltip_text = "Mage Mana: pays for Nature Heal"
	upg_b = pbutton(proot, Rect2(372, 242, 100, 20), "U Upgrades", "upgrades", func() -> void: open_panel("upgrades" if panel != "upgrades" else ""))
	_build_card()
	_build_evolve()
	_build_upgrades()
	_build_history()


func _tight(b: Button, pad: int) -> void:
	for k: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb: StyleBox = b.get_theme_stylebox(k).duplicate()
		sb.content_margin_left = pad
		sb.content_margin_right = 0
		b.add_theme_stylebox_override(k, sb)


func _build_card() -> void:
	card = ppanel(Rect2(306, 166, 166, 72))
	card.visible = false
	card_portrait = picon(card, "sprout_portrait", Vector2(5, 4), Vector2(17, 17))
	card_name2 = plabel(card, "", Vector2(26, -2), 135)
	card_state = plabel(card, "", Vector2(26, 9), 94, MUTED_INK)
	card_hp = plabel(card, "", Vector2(120, 9), 41, MUTED_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	card_care = plabel(card, "", Vector2(6, 20), 155, MUTED_INK)
	card_evolve = pbutton(card, Rect2(5, 35, 156, 16), "E Evolve", "evolve", func() -> void: open_panel("evolve"))
	# Move / Compost carry text only: Press Start 2P is 8 px a letter, and the key + cost / refund matter more than icons
	card_move = pbutton(card, Rect2(5, 52, 68, 16), "G Move", "", func() -> void: press_move())
	card_compost = pbutton(card, Rect2(75, 52, 86, 16), "K Compost", "", func() -> void: press_compost())


func _build_evolve() -> void:
	evo = ppanel(Rect2(78, 168, 324, 70))
	evo.visible = false
	evo_title = plabel(evo, "EVOLVE", Vector2(6, -2), 220)
	evo_page_lbl = plabel(evo, "", Vector2(230, -2), 88, MUTED_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in EVO_N:
		var b := pbutton(evo, Rect2(5 + i * 158, 14, 156, 51), "", "", func() -> void: _evo_click(i), "card")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = ""
		var ic := picon(b, "plant", Vector2(4, 4))
		var nm := plabel(b, "", Vector2(22, 0), 130)
		var cost := plabel(b, "", Vector2(22, 12), 130, GOLD2)
		var sub := plabel(b, "", Vector2(5, 24), 146, FERN)
		var sub2 := plabel(b, "", Vector2(5, 35), 130, MUTED_INK)
		var lk := picon(b, "lock", Vector2(137, 33))
		evo_cards.append({"btn": b, "icon": ic, "name": nm, "cost": cost, "sub": sub, "sub2": sub2, "lock": lk})
	evo.gui_input.connect(func(ev: InputEvent) -> void: _wheel(ev, "evolve"))


func _build_upgrades() -> void:
	upg = ppanel(Rect2(62, 150, 356, 88))
	upg.visible = false
	var tabs: Array = ["Hunt", "Hold", "Grow", "Feed", "Tend"]
	for i in tabs.size():
		var nm: String = tabs[i]
		var b := pbutton(upg, Rect2(5 + i * 69, 4, 67, 16), nm, "tab_%s_icon" % nm.to_lower(), func() -> void: _upg_tab(nm), "tab")
		upg_tabs.append({"btn": b, "name": nm})
	upg_prev = pbutton(upg, Rect2(5, 23, 9, 32), "<", "", func() -> void: _upg_page(-1))
	upg_next = pbutton(upg, Rect2(342, 23, 9, 32), ">", "", func() -> void: _upg_page(1))
	_tight(upg_prev, 1)
	_tight(upg_next, 1)
	for i in UPG_N:
		var b := pbutton(upg, Rect2(16 + i * 163, 22, 161, 34), "", "", func() -> void: _upg_click(i), "card")
		var ic := TextureRect.new()
		ic.position = Vector2(3, 5)
		ic.size = Vector2(24, 24)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		var nm := plabel(b, "", Vector2(29, 0), 129)
		var price := plabel(b, "", Vector2(29, 12), 80, GOLD2)
		var pips := HBoxContainer.new()
		pips.position = Vector2(66, 23)
		pips.add_theme_constant_override("separation", 0)
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pips)
		var lk := picon(b, "lock", Vector2(142, 12))
		upg_tiles.append({"btn": b, "icon": ic, "name": nm, "price": price, "pips": pips, "lock": lk, "id": ""})
	upg_detail = plabel(upg, "", Vector2(6, 55), 290)
	upg_why = plabel(upg, "", Vector2(6, 67), 290, MUTED_INK)
	upg_buy = pbutton(upg, Rect2(298, 60, 53, 22), "Buy", "", func() -> void: buy_pick())
	_tight(upg_buy, 6)
	upg.gui_input.connect(func(ev: InputEvent) -> void: _wheel(ev, "upgrades"))


func _build_history() -> void:
	hist = ppanel(Rect2(314, 64, 158, 100), "panel_ledger")
	hist.visible = false
	plabel(hist, "HISTORY", Vector2(5, -2), 100)
	hist_scroll = ScrollContainer.new()
	hist_scroll.position = Vector2(5, 12)
	hist_scroll.size = Vector2(149, 84)
	hist_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hist.add_child(hist_scroll)
	hist_lbl = Label.new()
	hist_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hist_lbl.custom_minimum_size = Vector2(140, 0)
	hist_lbl.add_theme_color_override("font_color", INK2)
	hist_scroll.add_child(hist_lbl)


# ======================= state helpers =======================

func _cycle_speed() -> void:
	if game.has_method("cycle_speed"):
		game.cycle_speed()
	else:
		game.speed = 2.0 if game.speed == 1.0 else 1.0
	refresh()


func sel_plant() -> Dictionary:
	var s: RtSim7 = s7()
	if s == null or game.selected < 0 or s.phase != "play":
		return {}
	return s.plant_by_id(s.fl(), game.selected)  # 77.60: s.fl() is the viewed garden while one is on screen


func open_panel(p: String) -> void:
	if p == "evolve" and sel_plant().is_empty():
		flash_note("SELECT A PLANT TO EVOLVE")
		return
	if p != panel:
		armed_id = -1
	panel = p
	evo_sig = ""
	upg_sig = ""
	if p == "evolve":
		evo_page = 0
		evo_pick = -1
	if p == "upgrades" and upg_pick == "":
		_upg_tab(upg_tab)
	paper_log.append({"what": "open", "panel": p})
	refresh()


func _toggle_pause() -> void:
	game.paused = not game.paused


func _floor_btn(i: int) -> void:
	var keys: Array = floor_keys.keys()
	keys.sort()
	if i < keys.size():
		_floor_action(floor_keys[keys[i]])


func press_heal() -> void:
	var s: RtSim7 = s7()
	if s == null:
		return
	var why: String = s.nature_heal()
	paper_log.append({"what": "heal", "why": why})
	if why != "":
		flash_note(why.to_upper())
	game._refresh_ui()


func press_plant() -> void:
	armed_id = -1
	if game.viewing_garden:
		# 77.60: plant on the viewed garden too (the older HUD's _action refuses while a garden is shown); same
		# toggle / check / aim as _action("sprout"), and the game runs it on the garden floor
		var s: RtSim7 = s7()
		if s == null or s.phase != "play":
			return
		if game.mode == "plant" and game.plant_species == "sprout":
			game.mode = ""
			return
		var why: String = s.why_not_plant("sprout")
		if why != "":
			game._cmd(why)
			return
		game._aim_plant("sprout", "buy")
		return
	_action("plant")


func press_move() -> void:
	var c: Dictionary = sel_plant()
	if c.is_empty():
		return
	armed_id = -1
	var s: RtSim7 = s7()
	var why: String = "" if c["graft"].is_empty() and float(c["grow"]) >= 1.0 and s.food >= s.price("graft") and String(c["species"]) != "bulb" else _move_why(c)
	if why != "":
		flash_note(why.to_upper())
		return
	game._aim_graft()
	paper_log.append({"what": "move_aim", "id": c["id"]})


func _move_why(c: Dictionary) -> String:
	var s: RtSim7 = s7()
	if String(c["species"]) == "bulb":
		return "Bulbs don't move"
	if not c["graft"].is_empty():
		return "Already moving"
	if float(c["grow"]) < 1.0:
		return "Still growing"
	if s.food < s.price("graft"):
		return "Needs %d Morsels" % s.price("graft")
	return ""


## Field Card compost: first press arms ("Confirm +N"), second commits once. Esc / another plant / another
## action cancels.
func press_compost() -> void:
	var s: RtSim7 = s7()
	var c: Dictionary = sel_plant()
	if s == null or c.is_empty():
		return
	var why: String = s.why_not_compost(c)
	if why != "":
		flash_note(why.to_upper())
		armed_id = -1
		return
	if armed_id != int(c["id"]):
		armed_id = int(c["id"])
		paper_log.append({"what": "compost_arm", "id": c["id"], "ret": s.compost_return(c)})
		refresh()
		return
	var ret: int = s.compost_return(c)
	why = s.compost(int(c["id"]))
	paper_log.append({"what": "compost", "id": c["id"], "ret": ret, "why": why})
	armed_id = -1
	if why == "":
		game.selected = -1
		flash_note("COMPOSTED  +%d MORSELS" % ret)
	else:
		flash_note(why.to_upper())
	refresh()


func press_sell() -> void:
	press_compost()


func cancel_compost(why: String) -> void:
	if armed_id >= 0:
		paper_log.append({"what": "compost_cancel", "id": armed_id, "why": why})
	armed_id = -1


# ======================= input =======================

func route_mouse(event: InputEvent) -> bool:
	var e: InputEvent = event.duplicate()
	var pos: Vector2 = game.get_canvas_transform().affine_inverse() * event.position / 4.0
	e.position = pos
	e.global_position = pos
	if e is InputEventMouseMotion:
		e.relative = event.relative / 4.0
	psv.push_input(e, true)
	if psv.is_input_handled():
		if event is InputEventMouseButton and event.pressed:
			paper_log.append({"what": "ui_click", "pos": pos})
		return true
	if _over_paper(pos):
		return true  # a gap inside a panel still belongs to the UI
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		paper_log.append({"what": "world_click", "pos": pos})
		cancel_compost("world click")
	return super.route_mouse(event)


func _over_paper(native_pos: Vector2) -> bool:
	for c: Control in proot.get_children():
		if c.visible and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and Rect2(c.position, c.size).has_point(native_pos):
			return true
	return false


func _wheel(ev: InputEvent, which: String) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var d: int = -1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		if which == "evolve":
			evo_page = clampi(evo_page + d, 0, maxi(0, _evo_pages() - 1))
			evo_sig = ""
		else:
			_upg_page(d)
		refresh()


## Keys the paper HUD owns. Called by EcoGame7 before any other key handling.
func paper_key(event: InputEventKey) -> bool:
	var k: int = event.keycode
	var s: RtSim7 = s7()
	if s == null:
		return false
	if k == KEY_ESCAPE:
		if armed_id >= 0:
			cancel_compost("esc")
			refresh()
			return true
		if panel != "":
			open_panel("")
			return true
		if game.mode != "":
			return false  # the game cancels planting / moving
		if game.selected >= 0:
			game.selected = -1
			paper_log.append({"what": "deselect", "why": "esc"})
			refresh()
			return true
		return false
	if s.phase != "play":
		return false
	match k:
		KEY_E:
			cancel_compost("evolve")
			open_panel("" if panel == "evolve" else "evolve")
			return true
		KEY_U:
			cancel_compost("upgrades")
			open_panel("" if panel == "upgrades" else "upgrades")
			return true
		KEY_H:
			press_heal()
			return true
		KEY_1:
			press_plant()
			return true
		KEY_G:
			if not sel_plant().is_empty():
				press_move()
			return true
		KEY_K:
			if panel == "" and not sel_plant().is_empty():
				press_compost()
			return true
	if panel == "upgrades":
		match k:
			KEY_LEFT, KEY_RIGHT:
				_upg_step(-1 if k == KEY_LEFT else 1)
				return true
			KEY_TAB:
				var names: Array = ["Hunt", "Hold", "Grow", "Feed", "Tend"]
				_upg_tab(names[(names.find(upg_tab) + (4 if event.shift_pressed else 1)) % 5])
				return true
			KEY_ENTER, KEY_KP_ENTER:
				buy_pick()
				return true
	if panel == "evolve":
		match k:
			KEY_LEFT, KEY_RIGHT:
				var n: int = _evo_opts().size()
				if n > 0:
					evo_pick = posmod((evo_pick if evo_pick >= 0 else 0) + (-1 if k == KEY_LEFT else 1), n)
					evo_page = evo_pick / EVO_N
					evo_sig = ""
					refresh()
				return true
			KEY_ENTER, KEY_KP_ENTER:
				if evo_pick >= 0:
					_evo_commit(evo_pick)
				return true
	return false


func route_key(event: InputEventKey) -> bool:
	if paper_key(event):
		return true
	return super.route_key(event)


# ======================= evolve shelf =======================

func _evo_opts() -> Array:
	var c: Dictionary = sel_plant()
	return [] if c.is_empty() else s7().evolve_options(c)


func _evo_pages() -> int:
	return maxi(1, ceili(_evo_opts().size() / float(EVO_N)))


func _evo_click(slot: int) -> void:
	var i: int = evo_page * EVO_N + slot
	var opts: Array = _evo_opts()
	if i >= opts.size():
		return
	if evo_pick == i:
		_evo_commit(i)
		return
	evo_pick = i
	evo_sig = ""
	paper_log.append({"what": "evo_pick", "id": opts[i]["id"]})
	refresh()


func _evo_commit(i: int) -> void:
	var s: RtSim7 = s7()
	var c: Dictionary = sel_plant()
	var opts: Array = _evo_opts()
	if c.is_empty() or i >= opts.size():
		return
	var o: Dictionary = opts[i]
	if String(o["why"]) != "":
		flash_note(String(o["why"]).to_upper())
		paper_log.append({"what": "evo_refused", "id": o["id"], "why": o["why"]})
		return
	var before: float = s.food
	var why: String = s.evolve_option(int(c["id"]), o)
	paper_log.append({"what": "evolve", "id": o["id"], "why": why, "spent": before - s.food})
	game._cmd(why)
	if why == "":
		flash_note("%s  >  %s" % [String(c["name"]).to_upper(), String(o["label"]).to_upper()])
		open_panel("")


func _evo_icon(id: String) -> String:
	match id:
		"bulb":
			return "bulb"
		"suncabbage":
			return "suncabbage"
		"dewcup":
			return "water"
		"manawick":
			return "dungeon"
		"needle":
			return "quick_pull"
	return "bite"


func _refresh_evolve() -> void:
	var c: Dictionary = sel_plant()
	if c.is_empty():
		open_panel("")
		return
	var s: RtSim7 = s7()
	var opts: Array = _evo_opts()
	var sig: String = "%d|%s|%d|%d|%s|%d" % [int(c["id"]), c["species"], evo_page, evo_pick, str(opts.map(func(o: Dictionary) -> String: return o["id"] + o["why"])), floori(s.food)]
	if sig == evo_sig:
		return
	evo_sig = sig
	evo_title.text = "EVOLVE %s" % String(c["name"]).to_upper()
	var pages: int = _evo_pages()
	evo_page = clampi(evo_page, 0, pages - 1)
	evo_page_lbl.text = ("%d/%d " % [evo_page + 1, pages] if pages > 1 else "") + "Esc"
	for slot in EVO_N:
		var ec: Dictionary = evo_cards[slot]
		var b: Button = ec["btn"]
		var i: int = evo_page * EVO_N + slot
		if i >= opts.size():
			b.visible = opts.is_empty() and slot == 0
			if b.visible:
				(ec["name"] as Label).text = "No evolution"
				(ec["cost"] as Label).text = ""
				(ec["sub"] as Label).text = "Still a seedling" if float(c["grow"]) < 1.0 else "Nothing further here"
				(ec["sub2"] as Label).text = ""
				(ec["lock"] as TextureRect).visible = true
				(ec["icon"] as TextureRect).texture = t("lock")
				pskin(b, "locked", "card")
			continue
		b.visible = true
		var o: Dictionary = opts[i]
		var why: String = String(o["why"])
		var state: String = "normal" if why == "" else ("unaffordable" if why.begins_with("Needs") else "locked")
		(ec["icon"] as TextureRect).texture = t(_evo_icon(String(o["id"])))
		(ec["name"] as Label).text = String(o["label"])
		(ec["cost"] as Label).text = String(o["cost"]).to_lower().capitalize()
		(ec["cost"] as Label).add_theme_color_override("font_color", GOLD2 if why == "" else (DANGER if state == "unaffordable" else MUTED_INK))
		(ec["sub"] as Label).text = String(o["sub"]).capitalize() if why == "" else why.get_slice(" (", 0).trim_suffix(".")
		(ec["sub"] as Label).add_theme_color_override("font_color", FERN if why == "" else DANGER)
		(ec["sub2"] as Label).text = ("Click again: evolve" if i == evo_pick else "") if why == "" else ""
		(ec["lock"] as TextureRect).visible = state == "locked"
		b.tooltip_text = "%s  /  %s\n%s" % [o["label"], o["cost"], "Click to choose, click again (or Enter) to evolve" if why == "" else why]
		pskin(b, "selected" if i == evo_pick else ("focus" if false else state), "card")


# ======================= upgrade shelf =======================

func _upg_nodes() -> Array:
	var s: RtSim7 = s7()
	return s.grid.get(upg_tab, []) if s != null else []


func _upg_tab(name: String) -> void:
	upg_tab = name
	upg_page = 0
	var nodes: Array = _upg_nodes()
	upg_pick = String(nodes[0]["id"]) if not nodes.is_empty() else ""
	upg_sig = ""
	paper_log.append({"what": "tab", "tab": name})
	refresh()


func _upg_page(d: int) -> void:
	var pages: int = maxi(1, ceili(_upg_nodes().size() / float(UPG_N)))
	upg_page = clampi(upg_page + d, 0, pages - 1)
	upg_sig = ""
	refresh()


func _upg_step(d: int) -> void:
	var nodes: Array = _upg_nodes()
	if nodes.is_empty():
		return
	var ids: Array = nodes.map(func(n: Dictionary) -> String: return String(n["id"]))
	var i: int = posmod(maxi(0, ids.find(upg_pick)) + d, ids.size())
	upg_pick = ids[i]
	upg_page = i / UPG_N
	upg_sig = ""
	refresh()


func _upg_click(slot: int) -> void:
	var id: String = String(upg_tiles[slot]["id"])
	if id == "":
		return
	upg_pick = id
	upg_sig = ""
	paper_log.append({"what": "inspect", "id": id})
	refresh()


func buy_pick() -> void:
	var s: RtSim7 = s7()
	if s == null or upg_pick == "":
		return
	var st: Dictionary = s.buy_state(upg_pick)
	var before: float = s.food
	if String(st["kind"]) != "ok":
		paper_log.append({"what": "buy_refused", "id": upg_pick, "kind": st["kind"], "why": st["why"], "spent": 0.0})
		flash_note(String(st["why"]).to_upper())
		return
	var why: String = s.buy_upgrade(upg_pick)
	paper_log.append({"what": "buy", "id": upg_pick, "why": why, "spent": before - s.food})
	if why != "":
		flash_note(why.to_upper())
	else:
		flash_note("%s  RANK %d" % [String(s.tile(upg_pick)["label"]).to_upper(), s.rank(upg_pick)])
	upg_sig = ""
	refresh()


func _refresh_upgrades() -> void:
	var s: RtSim7 = s7()
	var nodes: Array = _upg_nodes()
	if upg_pick == "" or not nodes.any(func(n: Dictionary) -> bool: return String(n["id"]) == upg_pick):
		upg_pick = String(nodes[0]["id"]) if not nodes.is_empty() else ""
	var states: Dictionary = {}
	for n: Dictionary in nodes:
		states[n["id"]] = s.buy_state(n["id"])
	var sig: String = "%s|%s|%d|%d|%s|%s" % [upg_tab, upg_pick, upg_page, floori(s.food), str(s.ranks), str(states.values().map(func(x: Dictionary) -> String: return x["kind"]))]
	if sig == upg_sig:
		return
	upg_sig = sig
	for tb: Dictionary in upg_tabs:
		pskin(tb["btn"], "selected" if tb["name"] == upg_tab else "normal", "tab")
	var pages: int = maxi(1, ceili(nodes.size() / float(UPG_N)))
	upg_page = clampi(upg_page, 0, pages - 1)
	upg_prev.disabled = upg_page == 0
	upg_next.disabled = upg_page >= pages - 1
	for slot in UPG_N:
		var tt: Dictionary = upg_tiles[slot]
		var b: Button = tt["btn"]
		var i: int = upg_page * UPG_N + slot
		if i >= nodes.size():
			b.visible = false
			tt["id"] = ""
			continue
		b.visible = true
		var n: Dictionary = nodes[i]
		var id: String = n["id"]
		tt["id"] = id
		var st: Dictionary = states[id]
		var kind: String = st["kind"]
		var r: int = s.rank(id)
		var mx: int = int(s.upg[id]["max"])
		(tt["icon"] as TextureRect).texture = load("res://ui/upgrade_grid/icons/%s.png" % s.icon_id(id))
		(tt["icon"] as TextureRect).modulate = Color(1, 1, 1) if kind in ["ok", "owned", "unaffordable"] else Color(0.62, 0.62, 0.58)
		(tt["name"] as Label).text = String(n["label"])
		var price: Label = tt["price"]
		match kind:
			"owned":
				price.text = "Max rank"
				price.add_theme_color_override("font_color", FERN)
			"locked", "gone":
				price.text = "Locked"
				price.add_theme_color_override("font_color", MUTED_INK)
			"pending":
				price.text = "Soon"
				price.add_theme_color_override("font_color", MUTED_INK)
			"unaffordable":
				price.text = "%d Morsels" % s.upgrade_cost(id)
				price.add_theme_color_override("font_color", DANGER)
			_:
				price.text = "%d Morsels" % s.upgrade_cost(id)
				price.add_theme_color_override("font_color", GOLD2)
		(tt["lock"] as TextureRect).visible = kind in ["locked", "pending", "gone"]
		var pips: HBoxContainer = tt["pips"]
		for ch: Node in pips.get_children():
			ch.queue_free()
		pips.position.x = 158 - mini(mx, 6) * 6
		for p in mini(mx, 6):
			var pr := TextureRect.new()
			pr.texture = t("pip_full" if p < r else ("pip_next" if p == r and kind == "ok" else "pip_empty"))
			pr.custom_minimum_size = Vector2(6, 8)
			pr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips.add_child(pr)
		var skin: String = {"ok": "normal", "owned": "maxed", "locked": "locked", "pending": "locked", "gone": "locked", "unaffordable": "unaffordable"}[kind]
		pskin(b, "selected" if id == upg_pick else skin, "card")
		b.tooltip_text = "%s  /  rank %d of %d\n%s%s" % [n["label"], r, mx, n["description"], "" if st["why"] == "" else "\n" + String(st["why"])]
	# details of the picked tile
	if upg_pick != "":
		var st2: Dictionary = s.buy_state(upg_pick)
		var u: Dictionary = s.upg[upg_pick]
		var r2: int = s.rank(upg_pick)
		var mx2: int = int(u["max"])
		var label: String = String(s.tile(upg_pick)["label"])
		if not bool(u["live"]):
			upg_detail.text = "%s: %s" % [label, s.tile(upg_pick)["description"]]
		elif r2 >= mx2:
			upg_detail.text = "%s (max)" % s.effect_text(upg_pick)
		else:
			upg_detail.text = "%s > %s" % [s.effect_text(upg_pick), s.effect_text(upg_pick, r2 + 1)]
		var kind2: String = st2["kind"]
		upg_why.text = "Rank %d/%d" % [r2, mx2] + ("" if String(st2["why"]) == "" else " · " + String(st2["why"]).trim_suffix("."))
		upg_why.add_theme_color_override("font_color", DANGER if kind2 in ["unaffordable", "locked", "gone"] else MUTED_INK)
		upg_buy.disabled = kind2 != "ok"
		upg_buy.text = ("Buy %d" % s.upgrade_cost(upg_pick)) if kind2 in ["ok", "unaffordable"] else ("Max" if kind2 == "owned" else "Locked")
		upg_buy.tooltip_text = "Spend %d Morsels on %s (Enter)" % [s.upgrade_cost(upg_pick), label] if kind2 == "ok" else String(st2["why"])


# ======================= refresh =======================

func refresh() -> void:
	super.refresh()
	if proot == null:
		return
	var s: RtSim7 = s7()
	# legacy HUD stays only for dialogs
	for ch: Node in root.get_children():
		(ch as CanvasItem).visible = ch == overlay and overlay.visible
	view.visible = overlay.visible
	if s == null:
		return
	_paper_refresh(s)


## Everything the paper HUD redraws each refresh (77.56: split out so FieldHud can replace the visuals and keep the rest).
func _paper_refresh(s: RtSim7) -> void:
	var playing: bool = s.phase == "play"  # 77.60: a viewed garden takes commands too
	var f: Dictionary = s.fl()
	# selection change cancels compost; a removed plant closes its card / shelf
	if game.selected != last_sel:
		if armed_id >= 0:
			cancel_compost("selection changed")
		last_sel = game.selected
		evo_sig = ""
		if panel == "evolve":
			evo_page = 0
			evo_pick = -1
	var c: Dictionary = sel_plant()
	if game.selected >= 0 and c.is_empty():
		game.selected = -1
		last_sel = -1
	if panel == "evolve" and c.is_empty():
		panel = ""
	# --- health
	var hp: float = float(s.albi["hp"])
	var mx: float = float(s.albi["max_hp"])
	var low: bool = hp / mx < 0.35
	hp_num.text = "%d/%d" % [ceili(hp), int(mx)]
	hp_num.add_theme_color_override("font_color", DANGER if low else INK2)
	set_bar(p_hp_bar, hp / mx, "bar_danger" if low else "bar_health")
	hp_panel.add_theme_stylebox_override("panel", styles["panel_warning" if low else "panel_paper"])
	# --- feeding strip (live sim state)
	feed_lbl.text = _feed_text(s)
	var rr: float = s.vine_range()
	feed_strip.tooltip_text = "Feeding: %s. %d feeding vine%s, snatch range %s." % [feed_lbl.text, s.vine_capacity(), "" if s.vine_capacity() == 1 else "s", "map-wide" if rr == INF else "%d px" % int(rr)]
	# --- floor + objective
	floor_lbl.text = _floor_name(f).replace("  /  ", " / ")
	obj_lbl.text = "Paused" if game.paused else s.objective()
	obj_lbl.add_theme_color_override("font_color", GOLD2 if game.paused else FERN)
	(pause_b.get_node("icon") as TextureRect).texture = t("resume" if game.paused else "pause")
	speed_b.text = "x%d" % int(game.speed)
	# --- resources
	morsel_lbl.text = str(floori(s.food))
	(res_lbls["sun"] as Label).text = str(floori(s.sun))
	(res_lbls["dungeon"] as Label).text = str(floori(s.mana))
	(res_lbls["plants"] as Label).text = "%d/%d" % [s.slots_used(f), s.capacity(f)]
	# --- upkeep
	var due: int = s.upkeep_total()
	var owed: int = s.owed_total()
	if owed > 0:
		upkeep_lbl.text = "Debt %d asleep" % owed
	else:
		upkeep_lbl.text = "Upkeep %d · %ds" % [due, ceili(maxf(0.0, s.upkeep_left))] if due > 0 else "No upkeep"
	var short: bool = owed > 0 or (due > 0 and due > floori(s.food) and s.upkeep_left < 10.0)
	upkeep_panel2.add_theme_stylebox_override("panel", styles["panel_warning" if short else "panel_paper"])
	upkeep_lbl.add_theme_color_override("font_color", DANGER if short else INK2)
	upkeep_panel2.tooltip_text = "Every %d s each awake grown sprout costs Morsels. Unpaid sprouts go dormant until their debt is covered." % int(s.cfg["upkeep"]["period"])
	# --- toast: developer notes, then real alerts
	var tt2: String = ""
	if Time.get_ticks_msec() < note_until:
		tt2 = note
	elif game.mode == "plant":
		tt2 = "Click lit creep · Esc"
	elif game.mode == "graft":
		tt2 = "Click green spot · Esc"
	elif playing and low:
		tt2 = "Albie hurt! H to heal"
	elif playing and owed > 0:
		tt2 = "Upkeep due · plant asleep"
	toast_panel.visible = tt2 != ""
	toast_lbl.text = tt2
	toast_lbl.add_theme_color_override("font_color", DANGER if (low or owed > 0) and Time.get_ticks_msec() >= note_until else INK2)
	# --- floor actions (stability check, descend, garden, water) from the legacy HUD's live rules
	var keys: Array = floor_keys.keys()
	keys.sort()
	for i in 2:
		var b: Button = faction_btns[i]
		b.visible = i < keys.size()
		if b.visible:
			var lb: Button = floor_btns[floor_keys[keys[i]]]
			b.text = lb.text.to_lower().capitalize().replace("  /  ", " / ")
			b.disabled = lb.disabled
			b.tooltip_text = lb.tooltip_text
	factions.position.y = 62 if toast_panel.visible else 44
	# --- dock
	var hwhy: String = s.why_not_heal()
	heal_b.disabled = not playing or hwhy != ""
	heal_b.text = "H Heal" if s.heal_cd <= 0.0 else "H %.1fs" % s.heal_cd
	heal_b.tooltip_text = "Nature Heal: %d Mage Mana, +%d HP to Albi and every hurt plant here (%d hurt)%s" % [int(s.cfg["mage"]["heal_cost"]), int(s.cfg["mage"]["heal_hp"]), s.hurt_plants().size(), "" if hwhy == "" else "\n" + hwhy]
	var pwhy: String = s.why_not_plant("sprout")
	plant_b.text = "1 Plant %d" % s.price("sprout")
	plant_b.disabled = not playing or (pwhy != "" and game.mode != "plant")
	plant_b.tooltip_text = "Plant a common Sprout on lit creep: %d Morsels%s" % [s.price("sprout"), "" if pwhy == "" else "\n" + pwhy]
	pskin(plant_b, "selected" if game.mode == "plant" else "normal")
	pskin(upg_b, "selected" if panel == "upgrades" else "normal")
	pskin(hist_b, "selected" if panel == "history" else "normal")
	var mmx: float = float(s.cfg["mage"]["mana_max"])
	set_bar(mana_bar, s.mage_mana / mmx)
	mana_lbl.text = "%d/%d" % [floori(s.mage_mana), int(mmx)]
	# --- one overlay at a time
	card.visible = panel == "" and not c.is_empty() and playing
	evo.visible = panel == "evolve"
	upg.visible = panel == "upgrades"
	hist.visible = panel == "history"
	if card.visible:
		_refresh_card(c)
	if evo.visible:
		_refresh_evolve()
	if upg.visible:
		_refresh_upgrades()
	if hist.visible:
		var lines: Array = s.log_lines.slice(maxi(0, s.log_lines.size() - 40))
		var txt: String = "\n".join(PackedStringArray(lines))
		if hist_lbl.text != txt:
			hist_lbl.text = txt
			hist_scroll.set_deferred("scroll_vertical", 100000)


func _feed_text(s: RtSim7) -> String:
	if not s.meal.is_empty():
		var names: Dictionary = {"extend": "Reaching", "grip": "Grip", "drag": "Dragging", "local": "Eating", "chew": "Chewing", "gulp": "Swallow"}
		var ph: String = String(s.meal["phase"])
		return "%s%s" % [names.get(ph, ph.capitalize()), " +%d" % s.fetches.size() if not s.fetches.is_empty() else ""]
	if s.digest_left > 0.0:
		return "Digest %.1fs" % s.digest_left
	var r: float = s.vine_range()
	return "Ready · %d vine%s" % [s.vine_capacity(), "" if s.vine_capacity() == 1 else "s"]


func _refresh_card(c: Dictionary) -> void:
	var s: RtSim7 = s7()
	var sp: String = String(c["species"])
	card_portrait.texture = t({"sprout": "sprout_portrait", "bulb": "bulb", "suncabbage": "suncabbage", "dewcup": "water", "manawick": "dungeon"}.get(sp, "plant"))
	card_portrait.modulate = Color(1, 1, 1) if sp in ["sprout", "bulb", "suncabbage", "dewcup", "manawick"] else game.form_tint(sp)
	card_name2.text = String(c["name"])
	var grow: float = float(c["grow"])
	var state: String
	if not c["graft"].is_empty():
		state = "Moving %d%%" % roundi(float(c["graft"]["p"]) * 100.0)
	elif s.is_dormant(c):
		state = "Dormant"
	elif grow < 1.0:
		state = "Seedling %d%%" % roundi(grow * 100.0)
	elif s.is_growing_bulb(c):
		state = "Bulb %d%%" % roundi(float(c["bulb_p"]) * 100.0)
	else:
		state = String(s.cfg["plants"][sp]["label"]) if sp != "sprout" else "Grown"
	card_state.text = state
	card_state.add_theme_color_override("font_color", DANGER if s.is_dormant(c) else MUTED_INK)
	card_hp.text = "%d/%d" % [ceili(float(c["hp"])), int(c["max_hp"])]
	card_hp.tooltip_text = "HP"
	card_hp.add_theme_color_override("font_color", DANGER if float(c["hp"]) < float(c["max_hp"]) * 0.5 else MUTED_INK)
	if s.is_dormant(c):
		card_care.text = "Owes %d · pay to wake" % int(c.get("owed", 0))
		card_care.add_theme_color_override("font_color", DANGER)
	elif s.charged(c):
		card_care.text = "Upkeep %d in %ds" % [s.upkeep_of(c), ceili(maxf(0.0, s.upkeep_left))]
		card_care.add_theme_color_override("font_color", MUTED_INK)
	else:
		card_care.text = "No upkeep yet" if sp != "bulb" else "Bulb: no upkeep"
		card_care.add_theme_color_override("font_color", MUTED_INK)
	# Evolve: live options
	var opts: Array = s.evolve_options(c)
	var avail: int = opts.filter(func(o: Dictionary) -> bool: return String(o["why"]) == "").size()
	card_evolve.disabled = opts.is_empty()
	card_evolve.text = "E Evolve" + (" · %d ready" % avail if avail > 0 else ("" if opts.is_empty() else " · 0 ready"))
	card_evolve.tooltip_text = "Evolve: %d option%s, %d ready" % [opts.size(), "" if opts.size() == 1 else "s", avail] if not opts.is_empty() else ("Still a sleeping seedling." if grow < 1.0 else "No further evolution.")
	# Move
	var mwhy: String = _move_why(c)
	card_move.disabled = mwhy != "" and game.mode != "graft"
	card_move.text = "Esc back" if game.mode == "graft" else "G Move %d" % s.price("graft")
	card_move.tooltip_text = "Graft / Move: the same sprout to a legal spot. Charged once; refunded if the move never completes." + ("" if mwhy == "" else "\n" + mwhy)
	pskin(card_move, "selected" if game.mode == "graft" else ("normal" if mwhy == "" else "locked"))
	# Compost
	var cwhy: String = s.why_not_compost(c)
	var armed: bool = armed_id == int(c["id"])
	card_compost.disabled = cwhy != ""
	card_compost.text = "Confirm +%d" % s.compost_return(c) if armed else "K Compost"
	card_compost.tooltip_text = "Compost for +%d Morsels (press twice; Esc cancels)" % s.compost_return(c)
	card_compost.tooltip_text = ("Press again to compost for +%d Morsels (Esc cancels)." if armed else "Compost / Sell: returns %d Morsels, frees the slot and ends upkeep. Asks once more.") % s.compost_return(c) + ("" if cwhy == "" else "\n" + cwhy)
	pskin(card_compost, "unaffordable" if armed else ("normal" if cwhy == "" else "locked"))


func flash_note(text: String) -> void:
	super.flash_note(text)
	paper_log.append({"what": "toast", "text": text})
