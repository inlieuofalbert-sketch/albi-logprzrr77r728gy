class_name UpgradeGridPanel
extends Control
## The approved brass-and-teal upgrade grid (catalog 77.34), live-bound to RtSim3.
## Native 480 x 270 coordinates inside the botanical HUD's SubViewport (root scale 2, so the 24 px icons and
## 20 px nine-slice frames are drawn at exactly 2x). Hunt / Hold / Grow tabs, three columns of tiles, a
## selected-tile card and a dedicated Buy button. Selecting inspects; only Buy spends. Tabs are free.
## Frames: ui/upgrade_grid/ui/*.png, 4 px nine-slice margins, nearest filtering.

const DIR := "res://ui/upgrade_grid/"
const TABS: Array = ["Hunt", "Hold", "Grow"]
const TILE := Vector2(68, 34)
const GAP := 2.0
const CREAM := Color("e5ddae")
const GOLD := Color("d9b45a")
const MUTED := Color("94aaa0")
const DIM := Color("5d7470")
const GREEN := Color("a8c76b")
const RED := Color("c0674f")

var game: Node
var hud: BotanicalHud
var tab: String = "Hunt"
var selected: String = "long_vine"
var skins: Dictionary = {}
var icons: Dictionary = {}
var tab_btns: Dictionary = {}
var tiles: Array = []  # {id, btn, icon, name, cost, mark, coin}
var card_icon: TextureRect
var card_name: Label
var card_rank: Label
var card_fx: Label
var card_why: Label
var buy_btn: Button
var purse: Label
var _sig: String = ""
var log: Array = []  # {what, id, ...} for checks


func _init(g: Node, h: BotanicalHud) -> void:
	game = g
	hud = h
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = Vector2(258, 38)
	size = Vector2(216, 196)
	for key: String in ["normal", "hover", "pressed", "selected", "locked", "unaffordable", "owned", "tab_active", "tab_inactive", "panel", "focus"]:
		var st := StyleBoxTexture.new()
		st.texture = load(DIR + "ui/%s.png" % key)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			st.set_texture_margin(side, 4)
			st.set_content_margin(side, 2)
		skins[key] = st
	_build()


func icon(id: String) -> Texture2D:
	if not icons.has(id):
		var p: String = DIR + "icons/%s.png" % id
		icons[id] = load(p) if ResourceLoader.exists(p) else null
	return icons[id]


func _lbl(parent: Control, text: String, c: Color, sz: int, pos: Vector2, w: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_color_override("font_color", c)
	l.add_theme_font_size_override("font_size", BotanicalHud.fs(sz))
	l.add_theme_constant_override("line_spacing", -3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w > 0.0:
		l.size = Vector2(w, 0)
		l.custom_minimum_size = Vector2(w, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _tex(parent: Control, t: Texture2D, r: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture = t
	tr.position = r.position
	tr.size = r.size
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	tr.size = r.size
	return tr


func _skin_button(b: Button, normal: String) -> void:
	b.add_theme_stylebox_override("normal", skins[normal])
	b.add_theme_stylebox_override("hover", skins["hover"] if normal != "selected" else skins["selected"])
	b.add_theme_stylebox_override("pressed", skins["pressed"])
	b.add_theme_stylebox_override("focus", skins["focus"])
	b.add_theme_stylebox_override("disabled", skins["locked"])
	b.add_theme_stylebox_override("hover_pressed", skins["pressed"])


func _build() -> void:
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", skins["panel"])
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_lbl(self, "UPGRADES", GOLD, 9, Vector2(8, 2))
	_tex(self, icon("morsels"), Rect2(140, 3, 12, 12))
	purse = _lbl(self, "", CREAM, 8, Vector2(154, 3))
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", BotanicalHud.fs(7))
	_skin_button(close, "normal")
	add_child(close)
	close.position = Vector2(197, 3)
	close.size = Vector2(14, 12)
	close.tooltip_text = "Close (U)"
	close.pressed.connect(func() -> void: game.toggle_upgrades(false))
	_build_tabs(TABS)
	for k in 9:
		var t := Button.new()
		t.focus_mode = Control.FOCUS_NONE
		add_child(t)
		t.position = Vector2(5 + (k % 3) * (TILE.x + GAP), 35 + (k / 3) * (TILE.y + GAP))
		t.size = TILE
		var slot: int = k
		t.pressed.connect(func() -> void: _tile_pressed(slot))
		var ic := _tex(t, null, Rect2(3, 5, 24, 24))
		var nm := _lbl(t, "", CREAM, 6, Vector2(29, 2), 38)
		var coin := _tex(t, icon("morsels"), Rect2(29, 21, 10, 10))
		var cost := _lbl(t, "", GOLD, 7, Vector2(41, 20))
		var mark := _tex(t, null, Rect2(55, 21, 10, 10))
		tiles.append({"btn": t, "icon": ic, "name": nm, "coin": coin, "cost": cost, "mark": mark, "id": ""})
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", skins["normal"])
	card.position = Vector2(5, 143)
	card.size = Vector2(206, 49)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card_icon = _tex(card, null, Rect2(4, 4, 24, 24))
	card_name = _lbl(card, "", GOLD, 8, Vector2(32, 1))
	card_rank = _lbl(card, "", MUTED, 7, Vector2(32, 11))
	card_fx = _lbl(card, "", CREAM, 7, Vector2(4, 22), 150)
	card_why = _lbl(card, "", RED, 6, Vector2(4, 35), 150)
	buy_btn = Button.new()
	buy_btn.focus_mode = Control.FOCUS_NONE
	buy_btn.add_theme_font_size_override("font_size", BotanicalHud.fs(8))
	_skin_button(buy_btn, "normal")
	card.add_child(buy_btn)
	buy_btn.position = Vector2(156, 15)
	buy_btn.size = Vector2(46, 20)
	buy_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	buy_btn.pressed.connect(buy_selected)
	open_tab("Hunt")


## Tab buttons for the sim's grid (Hunt / Hold / Grow; eco v1 adds Feed and Tend). Three tabs keep the original
## 66 px layout; more tabs share the same 207 px row.
func _build_tabs(names: Array) -> void:
	for b: Button in tab_btns.values():
		b.queue_free()
	tab_btns.clear()
	var w: float = 66.0 if names.size() <= 3 else floorf((207.0 - 2.0 * (names.size() - 1)) / names.size())
	for i in names.size():
		var name: String = names[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = ""
		add_child(b)
		b.position = Vector2(6 + i * (w + (3.0 if names.size() <= 3 else 2.0)), 17)
		b.size = Vector2(w, 15)
		b.pressed.connect(func() -> void: open_tab(name))
		var ti: Texture2D = icon(name.to_lower() + "_tab")
		if names.size() <= 3:
			_tex(b, ti, Rect2(4, 1.5, 12, 12))
			_lbl(b, name.to_upper(), CREAM, 8, Vector2(20, 1))
		else:
			_lbl(b, name.to_upper(), CREAM, 7, Vector2(5, 2))
		tab_btns[name] = b


func _tab_names() -> Array:
	var s: RtSim3 = sim3()
	return s.grid.keys() if s != null else TABS


func _icon_for(id: String) -> Texture2D:
	var s: RtSim3 = sim3()
	if s != null and s.has_method("icon_id"):
		return icon(s.icon_id(id))
	return icon(id)


func sim3() -> RtSim3:
	return game.sim as RtSim3


func open_tab(name: String) -> void:
	tab = name
	var s: RtSim3 = sim3()
	if s != null:
		selected = String(s.grid[tab][0]["id"])
	log.append({"what": "tab", "tab": name})
	_sig = ""
	refresh()


func _tile_pressed(slot: int) -> void:
	var id: String = tiles[slot]["id"]
	if id == "":
		return
	selected = id
	log.append({"what": "inspect", "id": id})
	_sig = ""
	refresh()


func buy_selected() -> void:
	var s: RtSim3 = sim3()
	if s == null:
		return
	var before: float = s.food
	var why: String = s.buy_upgrade(selected)
	log.append({"what": "buy", "id": selected, "why": why, "spent": before - s.food})
	if why != "":
		hud.flash_note(why.to_upper())
	_sig = ""
	refresh()


func refresh() -> void:
	var s: RtSim3 = sim3()
	if s == null or not visible:
		return
	var states: Dictionary = {}
	for n: Dictionary in s.grid[tab]:
		states[n["id"]] = s.buy_state(n["id"])
	var sig: String = "%s|%s|%d|%s|%s" % [tab, selected, floori(s.food), str(s.ranks), str(states.values().map(func(x: Dictionary) -> String: return x["kind"]))]
	purse.text = "MORSELS %d" % floori(s.food)
	if sig == _sig:
		return
	_sig = sig
	if _tab_names() != tab_btns.keys():
		_build_tabs(_tab_names())
	for name: String in tab_btns.keys():
		var b: Button = tab_btns[name]
		_skin_button(b, "tab_active" if name == tab else "tab_inactive")
	var nodes: Array = s.grid[tab]
	for k in tiles.size():
		var tt: Dictionary = tiles[k]
		var b2: Button = tt["btn"]
		if k >= nodes.size():
			b2.visible = false
			tt["id"] = ""
			continue
		b2.visible = true
		var n: Dictionary = nodes[k]
		var id: String = n["id"]
		tt["id"] = id
		var st: Dictionary = states[id]
		var kind: String = st["kind"]
		var skin: String = {"ok": "normal", "owned": "owned", "locked": "locked", "pending": "locked", "unaffordable": "unaffordable", "gone": "locked"}[kind]
		if id == selected:
			skin = "selected"
		_skin_button(b2, skin)
		(tt["icon"] as TextureRect).texture = _icon_for(id)
		(tt["icon"] as TextureRect).modulate = Color(1, 1, 1) if kind in ["ok", "owned", "unaffordable"] else Color(0.55, 0.6, 0.6)
		(tt["name"] as Label).text = String(n["label"]).to_upper()
		var r: int = s.rank(id)
		var mx: int = int(s.upg[id]["max"])
		var cost_l: Label = tt["cost"]
		var mark: TextureRect = tt["mark"]
		(tt["coin"] as TextureRect).visible = kind in ["ok", "unaffordable"]
		match kind:
			"owned":
				cost_l.text = "%d/%d" % [r, mx]
				cost_l.position.x = 29
				mark.texture = icon("owned")
			"locked", "gone":
				cost_l.text = ""
				mark.texture = icon("locked")
			"pending":
				cost_l.text = "SOON"
				cost_l.position.x = 29
				mark.texture = icon("locked")
			_:
				cost_l.text = str(s.upgrade_cost(id))
				cost_l.position.x = 41
				mark.texture = icon("unaffordable") if kind == "unaffordable" else null
		cost_l.add_theme_color_override("font_color", GOLD if kind == "ok" else (RED if kind == "unaffordable" else MUTED))
		b2.tooltip_text = "%s  /  rank %d of %d\n%s%s" % [n["label"], r, mx, n["description"], "" if st["why"] == "" else "\n" + String(st["why"])]
	# the selected card
	var sel: Dictionary = s.tile(selected)
	var st2: Dictionary = s.buy_state(selected)
	var u: Dictionary = s.upg[selected]
	card_icon.texture = _icon_for(selected)
	card_name.text = String(sel["label"]).to_upper()
	var r2: int = s.rank(selected)
	card_rank.text = "RANK %d/%d" % [r2, int(u["max"])] + ("  /  NOT IN GAME YET" if not bool(u["live"]) else "")
	if not bool(u["live"]):
		card_fx.text = String(sel["description"])
	elif r2 >= int(u["max"]):
		card_fx.text = "%s (max)" % s.effect_text(selected)
	else:
		card_fx.text = "%s  >  %s" % [s.effect_text(selected), s.effect_text(selected, r2 + 1)]
	card_why.text = String(st2["why"])
	card_why.add_theme_color_override("font_color", RED if st2["kind"] in ["unaffordable", "locked", "gone"] else MUTED)
	buy_btn.disabled = st2["kind"] != "ok"
	buy_btn.text = ("BUY %d" % s.upgrade_cost(selected)) if st2["kind"] in ["ok", "unaffordable"] else ("OWNED" if st2["kind"] == "owned" else "LOCKED")
	buy_btn.tooltip_text = "Spend Morsels on the selected upgrade" if st2["kind"] == "ok" else String(st2["why"])
