class_name RedesignHud3
extends RedesignHud
## v3 HUD: the v2 botanical HUD plus
##  - MORSELS (the existing prey income) in the food island,
##  - an interim Mage Mana island with a bar (not in the 77.34 pack; labelled interim),
##  - a digestion-state island with the dedicated digestion-cooldown icon (simulation timer),
##  - action strip: SPROUT, BULB, UPGRADES (U), NATURE HEAL (H) - Bite / Rind / Aggro moved into the grid,
##  - the upgrade grid panel (UpgradeGridPanel).

const ACTIONS3: Array = [["sprout", "SPROUT"], ["bulb", "BULB"], ["upgrades", "UPGRADES"], ["heal", "NATURE HEAL"]]

var grid_panel: UpgradeGridPanel
var mana_text: Label
var mana_fill: ColorRect
var digest_panel: BotanicalPanel
var digest_text: Label
var digest_icon: TextureRect


func _build() -> void:
	super._build()
	var old: Control = cells[0]["btn"].get_parent()
	old.queue_free()
	cells.clear()
	var strip := _panel(Rect2(81, 237, 318, 27))
	var widths: Array = [62, 62, 86, 96]
	var x: float = 5.0
	for i in ACTIONS3.size():
		var b := Button.new()
		b.position = Vector2(x, 4)
		b.size = Vector2(widths[i] - 3, 19)
		b.custom_minimum_size = b.size
		b.focus_mode = Control.FOCUS_NONE
		var id: String = ACTIONS3[i][0]
		b.pressed.connect(func() -> void: _action(id))
		strip.add_child(b)
		var num := _label_abs(b, ["1", "2", "U", "H"][i], GOLD, 8, Vector2(4, 4))
		var nm := _label_abs(b, ACTIONS3[i][1], CREAM, 8, Vector2(15, 4))
		var cost := _label_abs(b, "", MUTED, 8, Vector2(widths[i] - 28, 4))
		cost.size = Vector2(21, 10)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cells.append({"btn": b, "num": num, "name": nm, "cost": cost, "id": id})
		x += widths[i]
	# interim Mage Mana island under the food island
	var mp := _panel(Rect2(142, 36, 118, 18))
	var mi := TextureRect.new()
	mi.texture = load("res://ui/upgrade_grid/icons/mage_mana.png")
	mi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mi.position = Vector2(4, 3)
	mi.size = Vector2(12, 12)
	mi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mp.add_child(mi)
	mana_text = _label_abs(mp, "MAGE MANA", CREAM, 7, Vector2(19, 1))
	var bar := ColorRect.new()
	bar.color = Color("2a2440")
	bar.position = Vector2(19, 12)
	bar.size = Vector2(94, 3)
	mp.add_child(bar)
	mana_fill = ColorRect.new()
	mana_fill.color = Color("a77fe0")
	mana_fill.size = Vector2(94, 3)
	bar.add_child(mana_fill)
	mp.tooltip_text = "Interim Mage Mana (placeholder rules): regenerates; Nature Heal spends it."
	# digestion state (simulation timer), dedicated icon
	digest_panel = _panel(Rect2(6, 36, 132, 18))
	digest_icon = TextureRect.new()
	digest_icon.texture = load("res://ui/upgrade_grid/icons/digestion_cooldown.png")
	digest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	digest_icon.position = Vector2(4, 3)
	digest_icon.size = Vector2(12, 12)
	digest_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	digest_panel.add_child(digest_icon)
	digest_text = _label_abs(digest_panel, "", CREAM, 7, Vector2(20, 2))
	floor_panel.position = Vector2(6, 58)
	grid_panel = UpgradeGridPanel.new(game, self)
	grid_panel.visible = false
	root.add_child(grid_panel)


func _action(id: String) -> void:
	var sim: RtSim3 = game.sim as RtSim3
	if sim == null:
		return
	match id:
		"upgrades":
			game.toggle_upgrades(not grid_panel.visible)
		"heal":
			game._cmd(sim.nature_heal())
		_:
			super._action(id)


func route_key(event: InputEventKey) -> bool:
	var k: int = event.keycode
	if k == KEY_1 or k == KEY_2:
		_action(ACTIONS3[k - KEY_1][0])
		return true
	if k == KEY_U:
		_action("upgrades")
		return true
	if k == KEY_H:
		_action("heal")
		return true
	if k >= KEY_3 and k <= KEY_5:
		return true  # v2 Bite / Rind / Aggro keys retired (those upgrades live in the grid now)
	return super.route_key(event)


func _cell_title(sim: RtSim2, id: String) -> String:
	match id:
		"upgrades":
			return "Upgrades"
		"heal":
			return "Nature Heal (interim)"
	return super._cell_title(sim, id)


func _cell_effect(sim: RtSim2, id: String) -> String:
	match id:
		"upgrades":
			return "Hunt / Hold / Grow grid. Combat keeps running while it is open."
		"heal":
			return "The Mage heals Albi %d HP for %d Mage Mana." % [int(sim.cfg["mage"]["heal_hp"]), int(sim.cfg["mage"]["heal_cost"])]
	return super._cell_effect(sim, id)


func refresh() -> void:
	var sim: RtSim3 = game.sim as RtSim3
	if sim == null:
		return
	super.refresh()
	food_text.text = "MORSELS  %d" % floori(sim.food)
	var shown: Dictionary = sim.garden() if game.viewing_garden else sim.fl()
	res_text.text = "SUN %d  DUNGEON %d%s  PLANTS %d/%d" % [floori(sim.sun), floori(sim.mana), ("  H2O %d" % int(sim.water)) if bool(sim.seen["water_taught"]) else "", sim.slots_used(shown), sim.capacity(shown)]
	var playing: bool = sim.phase == "play"
	for c: Dictionary in cells:
		var id: String = c["id"]
		var b: Button = c["btn"]
		if id == "upgrades":
			b.disabled = not playing
			c["cost"].text = ""
			c["name"].add_theme_color_override("font_color", GREEN if grid_panel.visible else (CREAM if playing else DIM))
			c["num"].add_theme_color_override("font_color", GOLD)
		elif id == "heal":
			var why: String = "" if sim.mage_mana >= float(sim.cfg["mage"]["heal_cost"]) else "Needs %d Mage Mana" % int(sim.cfg["mage"]["heal_cost"])
			b.disabled = not playing or why != ""
			c["cost"].text = str(int(sim.cfg["mage"]["heal_cost"]))
			c["cost"].add_theme_color_override("font_color", Color("a77fe0") if why == "" else HEALTH_LOW)
			c["name"].add_theme_color_override("font_color", CREAM if not b.disabled else DIM)
			c["num"].add_theme_color_override("font_color", GOLD if not b.disabled else DIM)
			b.tooltip_text = "%s\n%s%s" % [_cell_title(sim, id), _cell_effect(sim, id), "" if why == "" else "\n" + why]
	var mx: float = float(sim.cfg["mage"]["mana_max"])
	mana_text.text = "MAGE MANA  %d/%d" % [floori(sim.mage_mana), int(mx)]
	mana_fill.size.x = roundf(94.0 * clampf(sim.mage_mana / mx, 0.0, 1.0))
	# digestion: simulation timer only
	if not sim.meal.is_empty():
		digest_text.text = "MEAL  /  %s" % String(sim.meal["phase"]).to_upper()
		digest_icon.modulate = Color(1, 1, 1, 0.5)
	elif sim.digest_left > 0.0:
		digest_text.text = "DIGESTING  %.1fS" % sim.digest_left
		digest_icon.modulate = Color(1, 1, 1)
	else:
		digest_text.text = "READY TO EAT  /  GRAB %d" % int(sim.grab_reach())
		digest_icon.modulate = Color(1, 1, 1, 0.5)
	if grid_panel.visible:
		insp.visible = false
		grid_panel.refresh()
