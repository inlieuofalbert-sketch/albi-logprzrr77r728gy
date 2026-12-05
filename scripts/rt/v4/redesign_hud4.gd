class_name RedesignHud4
extends RedesignHud3
## Sprout-first bottom dock (77.37 approved concept) on the botanical HUD:
##   left   - Mage Mana bar + H NATURE HEAL
##   centre - the selected plant (portrait from its live sprite) and its growth state
##   right  - 1 PLANT, E EVOLVE, U UPGRADES
## E opens the contextual Evolve tray above the dock; U opens the approved upgrade grid. Only one is shown at a
## time; combat keeps running. Costs and lock reasons come from RtSim4. The old plant inspector is folded
## into the dock + tray.

const DOCK := Rect2(4, 236, 472, 31)
const TRAY_X := 262.0  # right of Albi (his body ends at native x 259), like the approved concept

var dock_btns: Dictionary = {}  # id -> {btn, name, key}
var sel_icon: TextureRect
var sel_name: Label
var sel_state: Label
var tray: BotanicalPanel
var tray_title: Label
var tray_src: TextureRect
var tray_box: GridContainer
var tray_note: Label
var _tray_sig: String = ""
var tray_log: Array = []


func _build() -> void:
	super._build()
	# retire the v3 strip and the separate Mage Mana island (the dock carries both now)
	cells[0]["btn"].get_parent().queue_free()
	cells.clear()
	mana_text.get_parent().queue_free()
	var dock := _panel(DOCK)
	# left: Mage Mana + Nature Heal
	var mi := _icon_rect(dock, "res://ui/upgrade_grid/icons/mage_mana.png", Rect2(5, 4, 12, 12))
	mi.tooltip_text = "Interim Mage Mana"
	mana_text = _label_abs(dock, "MAGE MANA", CREAM, 7, Vector2(19, 3))
	var bar := ColorRect.new()
	bar.color = Color("2a2440")
	bar.position = Vector2(6, 20)
	bar.size = Vector2(80, 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(bar)
	mana_fill = ColorRect.new()
	mana_fill.color = Color("a77fe0")
	mana_fill.size = Vector2(80, 4)
	mana_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(mana_fill)
	_dock_button(dock, "heal", "H", "NATURE HEAL", Rect2(92, 5, 80, 21), "res://ui/upgrade_grid/icons/nature_heal.png")
	_sep(dock, 177)
	# centre: selected plant
	var frame := _panel_in(dock, Rect2(181, 2, 30, 27))
	sel_icon = TextureRect.new()
	sel_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sel_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sel_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sel_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(sel_icon)
	sel_icon.position = Vector2(-5, -1)
	sel_icon.size = Vector2(40, 28)
	sel_name = _label_abs(dock, "NO PLANT", CREAM, 7, Vector2(214, 3))
	sel_state = _label_abs(dock, "CLICK A PLANT", MUTED, 6, Vector2(214, 15))
	_sep(dock, 283)
	# right: Plant / Evolve / Upgrades
	_dock_button(dock, "plant", "1", "PLANT", Rect2(287, 5, 56, 21), "")
	_dock_button(dock, "evolve", "E", "EVOLVE", Rect2(346, 5, 60, 21), "")
	_dock_button(dock, "upgrades", "U", "UPGRADES", Rect2(409, 5, 59, 21), "")
	# the contextual Evolve tray above the dock (right side, like the approved concept)
	tray = _panel(Rect2(TRAY_X, 158, 212, 76))
	tray.set_icon(false)
	tray_title = _label_abs(tray, "EVOLVE", GOLD, 8, Vector2(8, 3))
	var src_frame := _panel_in(tray, Rect2(5, 15, 34, 34))
	tray_src = TextureRect.new()
	tray_src.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tray_src.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tray_src.mouse_filter = Control.MOUSE_FILTER_IGNORE
	src_frame.add_child(tray_src)
	tray_src.position = Vector2(-3, 3)
	tray_src.size = Vector2(40, 28)
	tray_box = GridContainer.new()
	tray_box.columns = 4
	tray_box.position = Vector2(42, 15)
	tray_box.add_theme_constant_override("h_separation", 2)
	tray_box.add_theme_constant_override("v_separation", 2)
	tray.add_child(tray_box)
	tray_note = _label_abs(tray, "", MUTED, 6, Vector2(6, 52))
	tray.visible = false
	digest_panel.position = Vector2(6, 36)
	floor_panel.position = Vector2(6, 58)
	grid_panel.position = Vector2(262, 34)  # leave Albi (native x 223-259) and the dock clear


func _icon_rect(parent: Control, path: String, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture = load(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(t)
	t.position = r.position
	t.size = r.size
	return t


func _sep(parent: Control, x: float) -> void:
	var s := ColorRect.new()
	s.color = Color("65764e")
	s.position = Vector2(x, 5)
	s.size = Vector2(1, 21)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)


func _panel_in(parent: Control, r: Rect2) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", grid_panel.skins["normal"])
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	p.position = r.position
	p.size = r.size
	return p


func _dock_button(parent: Control, id: String, key: String, text: String, r: Rect2, icon_path: String) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	b.pressed.connect(func() -> void: _action(id))
	var keycap := Panel.new()
	keycap.add_theme_stylebox_override("panel", grid_panel.skins["normal"])
	keycap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(keycap)
	keycap.position = Vector2(3, 3)
	keycap.size = Vector2(14, 15)
	var k := _label_abs(keycap, key, GOLD, 8, Vector2(0, 0))
	k.size = Vector2(14, 15)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var x: float = 20.0
	if icon_path != "":
		_icon_rect(b, icon_path, Rect2(20, 4, 12, 12)).mouse_filter = Control.MOUSE_FILTER_IGNORE
		x = 34.0
	var nm := _label_abs(b, text, CREAM, 7, Vector2(x, 4))
	dock_btns[id] = {"btn": b, "name": nm, "key": k}


func _action(id: String) -> void:
	var sim: RtSim4 = game.sim as RtSim4
	if sim == null:
		return
	match id:
		"plant":
			super._action("sprout")
		"evolve":
			game.toggle_evolve(not tray.visible)
		_:
			super._action(id)


func route_key(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_1:
			_action("plant")
			return true
		KEY_E:
			_action("evolve")
			return true
		KEY_2, KEY_3, KEY_4, KEY_5:
			return true  # retired v2/v3 bindings (Bulb is an evolution now)
	return super.route_key(event)


func refresh() -> void:
	var sim: RtSim4 = game.sim as RtSim4
	if sim == null:
		return
	super.refresh()
	insp.visible = false  # folded into the dock and the Evolve tray
	var playing: bool = sim.phase == "play" and not game.viewing_garden
	var heal_why: String = ""
	if sim.mage_mana < float(sim.cfg["mage"]["heal_cost"]):
		heal_why = "Needs %d Mage Mana" % int(sim.cfg["mage"]["heal_cost"])
	elif sim.heal_cd > 0.0:
		heal_why = "Recharging %.1f s" % sim.heal_cd
	_dock_state("heal", playing and heal_why == "", "Nature Heal: %d Mage Mana, +%d HP to Albi%s" % [int(sim.cfg["mage"]["heal_cost"]), int(sim.cfg["mage"]["heal_hp"]), "" if heal_why == "" else "\n" + heal_why], false)
	var pwhy: String = sim.why_not_plant("sprout")
	_dock_state("plant", playing and (pwhy == "" or game.mode == "plant"), "Plant a common Sprout on lit creep: %d Morsels%s" % [sim.price("sprout"), "" if pwhy == "" else "\n" + pwhy], game.mode == "plant")
	_dock_state("evolve", playing, "Evolve the selected plant", tray.visible)
	_dock_state("upgrades", sim.phase == "play", "Hunt / Hold / Grow upgrades", grid_panel.visible)
	(dock_btns["plant"]["name"] as Label).text = "PLANT %d" % sim.price("sprout")
	# centre: selection
	var f: Dictionary = sim.garden() if game.viewing_garden else sim.fl()
	var c: Dictionary = sim.plant_by_id(f, game.selected) if game.selected >= 0 else {}
	if c.is_empty():
		sel_icon.texture = null
		sel_name.text = "NO PLANT"
		sel_state.text = "CLICK A PLANT" if f["plants"].size() > 0 else "1  PLANT A SPROUT"
	else:
		var ps: Dictionary = game._plant_sprite(c, sim.plant_ends(c)[0])
		sel_icon.texture = ps["tex"]
		sel_icon.modulate = ps["mod"]
		sel_name.text = game.plant_state_name(c)
		sel_state.text = game.plant_state_text(c)
	_refresh_tray(sim, c, playing)


func _dock_state(id: String, enabled: bool, tip: String, on: bool) -> void:
	var d: Dictionary = dock_btns[id]
	var b: Button = d["btn"]
	b.disabled = not enabled
	b.tooltip_text = tip
	(d["name"] as Label).add_theme_color_override("font_color", GREEN if on else (CREAM if enabled else DIM))
	if on:
		b.add_theme_stylebox_override("normal", grid_panel.skins["selected"])
		b.add_theme_stylebox_override("disabled", grid_panel.skins["selected"])
	else:
		b.remove_theme_stylebox_override("normal")
		b.remove_theme_stylebox_override("disabled")


func _refresh_tray(sim: RtSim4, c: Dictionary, playing: bool) -> void:
	if not tray.visible:
		return
	var opts: Array = sim.evolve_options(c) if not c.is_empty() else []
	var stage: String = "" if c.is_empty() else ("seed" if float(c["grow"]) < 1.0 else ("growbulb" if sim.is_growing_bulb(c) else "ready"))
	var sig: String = "%d|%s|%s|%s|%d" % [int(c.get("id", -1)), c.get("species", ""), stage, str(opts.map(func(o: Dictionary) -> String: return o["id"] + o["why"])), floori(sim.food)]
	if sig == _tray_sig:
		return
	_tray_sig = sig
	for ch: Node in tray_box.get_children():
		ch.queue_free()
	tray.size = Vector2(212, 76)
	tray.position = Vector2(TRAY_X, 158)
	if c.is_empty():
		tray_title.text = "EVOLVE"
		tray_src.texture = null
		tray_note.text = "Select a grown plant on the floor."
		return
	tray_title.text = "EVOLVE %s" % String(sim.cfg["plants"][c["species"]]["label"]).to_upper()
	var ps: Dictionary = game._plant_sprite(c, sim.plant_ends(c)[0])
	tray_src.texture = ps["tex"]
	if opts.is_empty():
		tray_note.text = "Still a sleeping seedling." if float(c["grow"]) < 1.0 else ("Growing into a Bulb: it holds its slot until it matures." if sim.is_growing_bulb(c) else ("Mature Bulb: +%d capacity, no attack." % int(sim.cfg["capacity"]["bulb_bonus"]) if c["species"] == "bulb" else "No further evolution here yet."))
		return
	tray_note.text = ""
	var rows: int = int(ceil(opts.size() / 4.0))
	tray.size = Vector2(212, 20 + rows * 58)
	tray.position = Vector2(TRAY_X, 234 - tray.size.y)
	for o: Dictionary in opts:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 56)
		var ok: bool = o["why"] == "" and playing
		b.add_theme_stylebox_override("normal", grid_panel.skins["normal" if ok else ("unaffordable" if String(o["why"]).begins_with("Needs") else "locked")])
		b.add_theme_stylebox_override("hover", grid_panel.skins["selected"] if ok else grid_panel.skins["locked"])
		b.add_theme_stylebox_override("pressed", grid_panel.skins["pressed"])
		b.add_theme_stylebox_override("disabled", grid_panel.skins["locked"])
		b.tooltip_text = "%s  /  %s\n%s" % [o["label"], o["cost"], "Click to evolve" if ok else String(o["why"])]
		tray_box.add_child(b)
		var nm := _label_abs(b, String(o["label"]).to_upper(), CREAM if ok else MUTED, 6, Vector2(2, 1))
		nm.size = Vector2(36, 0)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_constant_override("line_spacing", -3)
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.texture = game.form_preview(String(o["id"]))
		pic.modulate = game.form_tint(String(o["id"])) * (Color(1, 1, 1) if ok else Color(0.6, 0.65, 0.65))
		b.add_child(pic)
		pic.position = Vector2(0, 12)
		pic.size = Vector2(40, 28)
		var cost := _label_abs(b, String(o["cost"]), GOLD if ok else MUTED, 5, Vector2(2, 38))
		cost.size = Vector2(36, 0)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var sub := _label_abs(b, String(o["sub"]) if o["why"] == "" else String(o["why"]).get_slice(" (", 0).trim_suffix("."), GREEN if ok else HEALTH_LOW, 5, Vector2(1, 46))
		sub.size = Vector2(38, 0)
		sub.clip_text = true
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var oid: int = int(c["id"])
		var opt: Dictionary = o
		b.pressed.connect(func() -> void:
			var before: float = sim.food
			var why: String = sim.evolve_option(oid, opt)
			tray_log.append({"id": opt["id"], "why": why, "spent_morsels": before - sim.food})
			game._cmd(why)
			_tray_sig = "")
		b.disabled = not ok
