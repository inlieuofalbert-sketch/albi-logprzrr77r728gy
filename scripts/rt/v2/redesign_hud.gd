class_name RedesignHud
extends BotanicalHud
## Botanical HUD (77.21 layout, Palette C, Jersey 15) bound to RtSim2. Changes from the integration HUD:
##  - floor island: the actual floor and the current objective (no wave panel, no countdown).
##  - resource line under food: sunlight / dungeon energy / water, and plant capacity used / total.
##  - five action cells: SPROUT, BULB, BITE, RIND, AGGRO with real costs and effect tooltips.
##  - inspector: lineage, state, behaviour text, and the branch / evolution buttons with their real costs
##    and the reason a choice is locked.
##  - floor actions: STABILITY CHECK, DESCEND, VIEW GARDEN / BACK, WATER COLONY.

const ACTIONS2: Array = [["sprout", "SPROUT"], ["bulb", "BULB"], ["bite", "BITE"], ["rind", "RIND"], ["aggro", "AGGRO"]]
const BRANCH_ORDER: Array = ["tank", "suncabbage", "dewcup", "manawick", "needle"]
const SPECIES_TEXT: Dictionary = {
	"sprout": "Common cactus sprout: weak melee. Grown, it picks a first branch.",
	"bulb": "Nursery Bulb: no plant slot. Mature, it adds 2 slots on this floor.",
	"tank": "Cactus Tank: sturdy melee that draws vermin off Albi. Evolves by energy mix.",
	"needle": "Needle Cactus: ranged spines, the earned escalation.",
	"suncabbage": "Suncabbage: banks sunlight while lit and connected.",
	"manawick": "Mana Wick: draws dungeon energy from a deposit.",
	"dewcup": "Dew Cup: catches pipe drops or scoops the puddle.",
}

var res_text: Label
var obj_text: Label
var act_box: VBoxContainer
var insp_col: VBoxContainer
var _act_sig: String = ""
var floor_order2: Array = ["stability", "descend", "garden", "water"]


func _build() -> void:
	super._build()
	# floor island -> floor + objective, wider (the wave panel is gone)
	var w: Control = floor_title.get_parent()
	w.position = Vector2(142, 6)
	w.size = Vector2(206, 28)
	w.custom_minimum_size = w.size
	floor_title.position = Vector2(8, 3)
	floor_sub.position = Vector2(8, 14)
	obj_text = floor_sub
	pause_btn.position = Vector2(176, 4)
	speed_btn.position = Vector2(189, 4)
	# food island: resources + capacity on the second line
	res_text = food_sub
	# action strip: five cells
	var old_strip: Control = cells[0]["btn"].get_parent()
	old_strip.queue_free()
	cells.clear()
	var strip := _panel(Rect2(48, 237, 384, 27))
	for i in ACTIONS2.size():
		var b := Button.new()
		b.position = Vector2(6 + i * 75, 4)
		b.size = Vector2(72, 19)
		b.custom_minimum_size = Vector2(72, 19)
		b.focus_mode = Control.FOCUS_NONE
		var id: String = ACTIONS2[i][0]
		b.pressed.connect(func() -> void: _action(id))
		strip.add_child(b)
		var num := _label_abs(b, str(i + 1), GOLD, 8, Vector2(4, 4))
		var nm := _label_abs(b, ACTIONS2[i][1], CREAM, 8, Vector2(15, 4))
		var cost := _label_abs(b, "", MUTED, 8, Vector2(48, 4))
		cost.size = Vector2(21, 10)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cells.append({"btn": b, "num": num, "name": nm, "cost": cost, "id": id})
	# inspector: taller, with an action column (graft + branches)
	# one column that sizes itself: state, lineage, behaviour text, stats, then the action buttons
	insp.position = Vector2(352, 40)
	insp.size = Vector2(122, 80)
	insp.custom_minimum_size = Vector2.ZERO
	insp_col = VBoxContainer.new()
	insp_col.position = Vector2(7, 15)
	insp_col.add_theme_constant_override("separation", 1)
	insp.add_child(insp_col)
	for l: Label in [insp_state, insp_trait, insp_text, insp_stats]:
		insp.remove_child(l)
		l.position = Vector2.ZERO
		l.custom_minimum_size = Vector2(108, 0)
		insp_col.add_child(l)
	insp_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp_text.add_theme_font_size_override("font_size", fs(7))
	insp_trait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	act_box = VBoxContainer.new()
	act_box.add_theme_constant_override("separation", 1)
	insp_col.add_child(act_box)
	graft_btn.get_parent().remove_child(graft_btn)
	graft_btn.custom_minimum_size = Vector2(108, 11)
	act_box.add_child(graft_btn)
	# floor actions
	for b: Button in floor_btns.values():
		b.queue_free()
	floor_btns.clear()
	var fb: VBoxContainer = floor_panel.get_child(floor_panel.get_child_count() - 1) as VBoxContainer
	for ch in floor_panel.get_children():
		if ch is VBoxContainer:
			fb = ch
	floor_panel.position = Vector2(6, 40)
	for id: String in floor_order2:
		var b2 := Button.new()
		b2.custom_minimum_size = Vector2(122, 12)
		b2.add_theme_font_size_override("font_size", fs(7))
		b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b2.clip_text = true
		b2.focus_mode = Control.FOCUS_NONE
		b2.pressed.connect(func() -> void: _floor_action(id))
		fb.add_child(b2)
		floor_btns[id] = b2
	log_label.size = Vector2(330, 24)


func _action(id: String) -> void:
	var sim: RtSim2 = game.sim as RtSim2
	if sim == null or sim.phase != "play" or game.viewing_garden:
		return
	if id == "sprout" or id == "bulb":
		if game.mode == "plant" and game.plant_species == id:
			game.mode = ""
		else:
			var why: String = sim.why_not_plant(id)
			if why != "":
				game._cmd(why)
				return
			game._aim_plant(id, "buy")
	else:
		game._cmd(sim.upgrade_albi(id))


func _floor_action(id: String) -> void:
	var sim: RtSim2 = game.sim as RtSim2
	match id:
		"stability":
			game._cmd(sim.start_stability())
		"descend":
			game._cmd(sim.descend())
		"garden":
			game._toggle_garden()
		"water":
			game._cmd(sim.water_colony())


func route_key(event: InputEventKey) -> bool:
	var k: int = event.keycode
	if k >= KEY_1 and k <= KEY_5:
		_action(ACTIONS2[k - KEY_1][0])
		return true
	if floor_keys.has(k):
		_floor_action(floor_keys[k])
		return true
	if k == KEY_G:
		game._aim_graft()
		return true
	if k == KEY_S:
		if game.has_method("cycle_speed"):
			game.cycle_speed()  # 77.61: x1 / x2 / x4 where the game offers it
		else:
			game.speed = 2.0 if game.speed == 1.0 else 1.0
		return true
	if k == KEY_TAB:
		show_inspector = not show_inspector
		return true
	return false


func refresh() -> void:
	var sim: RtSim2 = game.sim as RtSim2
	if sim == null:
		return
	var f: Dictionary = sim.fl()
	var shown: Dictionary = sim.garden() if game.viewing_garden else f
	var a: Dictionary = sim.albi
	var playing: bool = sim.phase == "play" and not game.viewing_garden
	var hp: float = float(a["hp"])
	var mx: float = float(a["max_hp"])
	hp_text.text = "HEALTH  %d/%d" % [ceili(hp), int(mx)]
	hp_fill.size.x = roundf(106.0 * clampf(hp / mx, 0, 1))
	hp_fill.color = HEALTH if hp / mx >= 0.5 else HEALTH_LOW
	# floor + objective
	if game.viewing_garden:
		var hb: Dictionary = shown["heartbud"]
		floor_title.text = "%s  /  HEARTBUD GARDEN" % String(shown["id"]).to_upper()
		obj_text.text = ("HEARTBUD %d/%d  /  LIVE" % [ceili(float(hb["hp"])), int(hb["max_hp"])]) if bool(shown["support"]) else "HEARTBUD LOST  /  SUPPLY CUT"
	else:
		floor_title.text = _floor_name(f)
		obj_text.text = sim.objective().to_upper()
	pause_btn.text = ">" if game.paused else "II"
	speed_btn.text = "x%d" % int(game.speed)
	obj_text.add_theme_color_override("font_color", GOLD if game.paused else GREEN)
	if game.paused:
		obj_text.text = "PAUSED"
	if Time.get_ticks_msec() < note_until:
		obj_text.text = note
	# food + resources
	food_text.text = "FOOD  %d" % floori(sim.food)
	res_text.text = "SUN %d  MANA %d%s  PLANTS %d/%d" % [floori(sim.sun), floori(sim.mana), ("  H2O %d" % int(sim.water)) if bool(sim.seen["water_taught"]) else "", sim.slots_used(shown), sim.capacity(shown)]
	# action cells
	for c: Dictionary in cells:
		var id: String = c["id"]
		var price: int = sim.price(id)
		var why: String = sim.why_not_plant(id) if id == "sprout" or id == "bulb" else ("" if sim.food >= price else "Not enough food (%d needed)." % price)
		var ok: bool = why == ""
		var on: bool = game.mode == "plant" and game.plant_species == id
		var b: Button = c["btn"]
		b.disabled = not playing or (not ok and not on)
		c["cost"].text = str(price)
		c["name"].add_theme_color_override("font_color", GREEN if on else (CREAM if not b.disabled else DIM))
		c["num"].add_theme_color_override("font_color", GOLD if not b.disabled or on else DIM)
		c["cost"].add_theme_color_override("font_color", MUTED if sim.food >= price else HEALTH_LOW)
		b.tooltip_text = "%s  /  %d food\n%s%s" % [_cell_title(sim, id), price, _cell_effect(sim, id), "" if ok else "\n" + why]
		var st: StyleBox = b.get_theme_stylebox("pressed") if on else null
		if on:
			b.add_theme_stylebox_override("normal", st)
			b.add_theme_stylebox_override("disabled", st)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("disabled")
	_refresh_inspector(sim, shown, playing)
	# floor actions
	var g: Dictionary = sim.garden()
	var st2: Dictionary = f["stability"]
	var running: bool = not st2.is_empty() and st2.get("result", "") == ""
	var vis: Dictionary = {
		"stability": playing and not f["cleared"] and f["id"] == "b1f" and (sim.can_start_stability() == "" or running),
		"descend": playing and sim.can_descend() == "",
		"garden": not g.is_empty() and sim.phase == "play",
		"water": playing and sim.water >= float(sim.cfg["water"]["heal_cost"]),
	}
	floor_keys.clear()
	var n: int = 0
	for id: String in floor_order2:
		var b2: Button = floor_btns[id]
		b2.visible = vis[id]
		if vis[id]:
			var key: int = [KEY_6, KEY_7, KEY_8, KEY_9][n]
			floor_keys[key] = id
			var label: String = {"stability": "STABILITY CHECK" if not running else "CHECK RUNNING  /  HANDS OFF",
					"descend": "DESCEND  /  LEAVE HEARTBUD", "garden": "BACK TO EXPEDITION" if game.viewing_garden else "VIEW B1F GARDEN",
					"water": "WATER COLONY  /  %d H2O" % int(sim.cfg["water"]["heal_cost"])}[id]
			b2.text = "%d  %s" % [n + 6, label]
			b2.disabled = id == "stability" and running
			b2.tooltip_text = {"stability": "Hands off for %ds once enemies engage. Albi may be hit and enemies may live; any command voids it." % int(sim.cfg["stability"]["duration"]),
					"descend": "A 10 HP Heartbud keeps this floor and its vines. Albi goes deeper.",
					"garden": "The garden keeps running while you look.",
					"water": "Spend %d water: every plant here mends %d HP." % [int(sim.cfg["water"]["heal_cost"]), int(sim.cfg["water"]["heal_hp"])]}[id]
			n += 1
	floor_panel.visible = n > 0
	floor_panel.size = Vector2(132, 10 + n * 14 - 2)
	# alert: real conditions only
	var at: String = ""
	var ax: String = ""
	if game.mode == "plant":
		at = "PLANTING  %s" % String(sim.cfg["plants"][game.plant_species]["label"]).to_upper()
		ax = "Click lit creep. Right-click cancels."
	elif game.mode == "graft":
		at = "GRAFTING"
		ax = "Click the new spot. Right-click cancels."
	elif not g.is_empty() and not bool(g["support"]) and not game.viewing_garden:
		at = "B1F SUPPLY CUT"
		ax = "Heartbud fell. Expedition continues."
	elif sim.phase == "play" and hp / mx < 0.5 and not game.viewing_garden:
		at = "ALBI IS HURT"
		ax = "Health %d of %d. Feed or defend him." % [ceili(hp), int(mx)]
	elif running and not game.viewing_garden:
		at = "STABILITY  /  HANDS OFF"
		ax = "Holding %d%%. Any command voids it." % roundi(sim.stability_progress(f) * 100.0) if float(st2.get("measure_from", -1.0)) >= 0.0 else "Waiting for first contact."
	alert.visible = at != ""
	alert_title.text = at
	alert_text.text = ax
	fit_overlay()
	var lines: Array[String] = sim.log_lines.slice(maxi(0, sim.log_lines.size() - 2))
	log_label.text = "\n".join(PackedStringArray(lines))


func _cell_title(sim: RtSim2, id: String) -> String:
	if id == "sprout" or id == "bulb":
		return String(sim.cfg["plants"][id]["label"])
	return String(sim.cfg["albi"]["upgrades"][id]["label"])


func _cell_effect(sim: RtSim2, id: String) -> String:
	match id:
		"sprout":
			return "Sleeping seedling; wakes in %ds with weak melee." % int(sim.cfg["plants"]["sprout"]["grow_time"])
		"bulb":
			return "Uses no slot; +%d plant slots when mature." % int(sim.cfg["capacity"]["bulb_bonus"])
		"aggro":
			return "%s (now level %d)." % [sim.cfg["albi"]["upgrades"]["aggro"]["effect"], sim.aggro_level]
	return String(sim.cfg["albi"]["upgrades"][id]["effect"])


func _refresh_inspector(sim: RtSim2, shown: Dictionary, playing: bool) -> void:
	var sel: Dictionary = sim.plant_by_id(shown, game.selected) if game.selected >= 0 else {}
	insp.visible = show_inspector and not sel.is_empty()
	if sel.is_empty():
		return
	var sp: String = sel["species"]
	insp_name.text = String(sel["name"]).to_upper()
	var grow: float = float(sel["grow"])
	var state: String = "SLEEPING  %d%%" % roundi(grow * 100) if grow < 1.0 else ("GRAFTING  %d%%" % roundi(float(sel["graft"]["p"]) * 100) if not sel["graft"].is_empty() else "AWAKE")
	insp_state.text = "%s  /  %s" % [String(sim.cfg["plants"][sp]["label"]).to_upper(), state]
	var conn: bool = sim.plant_connected(shown, sel)
	var lineage: PackedStringArray = []
	for s: String in sel["lineage"]:
		lineage.append(String(sim.cfg["plants"][s]["label"]).get_slice(" ", 0).to_upper())
	insp_trait.text = "%s  /  %s" % [" > ".join(lineage), "LINKED" if conn else "CUT OFF"]
	insp_text.text = String(sim.cfg["plants"][sp].get("text", SPECIES_TEXT.get(sp, "")))
	var extra: String = ""
	if sel["absorb_kind"] != "":
		extra = "  %s %.1f/%d" % ["SUN" if sel["absorb_kind"] == "suncabbage" else "MANA", float(sel["absorbed"]), int(sim.cfg["branches"][sel["absorb_kind"]]["cost"])]
	insp_stats.text = "HP %d/%d  KILLS %d%s" % [ceili(float(sel["hp"])), int(sel["max_hp"]), int(sel["kills"]), extra]
	graft_btn.visible = not game.viewing_garden and sp != "bulb"
	graft_btn.disabled = not (playing and sim.food >= sim.price("graft") and sel["graft"].is_empty() and grow >= 1.0)
	graft_btn.text = "G  GRAFT  %d FOOD" % sim.price("graft") if game.mode != "graft" else "G  GRAFT  /  PICK SPOT"
	insp_text.visible = insp_text.text != ""
	graft_btn.tooltip_text = "Move this plant: charged once; old end withers while the new grows (both weaker); counts as one plant."
	# branch / evolution buttons (rebuilt only when something they show changes)
	var opts: Array = []
	if not game.viewing_garden and sp == "sprout" and grow >= 1.0:
		for br: String in BRANCH_ORDER:
			if not sim.branch_unlocked(br) and br != "needle":
				continue
			opts.append({"label": "%s  %d EN" % [String(sim.cfg["plants"][br]["label"]).to_upper(), int(sim.cfg["branches"][br]["cost"])],
					"why": sim.why_not_branch(sel, br), "tip": SPECIES_TEXT[br], "do": ["branch", br]})
	elif not game.viewing_garden and sp == "tank":
		var te: Dictionary = sim.cfg["tank_evolution"]
		for pr: Array in te["presets"]:
			var form: String = sim.tank_form_for(float(pr[0]), float(pr[1]))
			var mix: String = ("%d SUN" % int(pr[0]) if pr[0] > 0 else "") + (" + " if pr[0] > 0 and pr[1] > 0 else "") + ("%d MANA" % int(pr[1]) if pr[1] > 0 else "")
			opts.append({"label": "%s  %s" % [String(sim.cfg["plants"][form]["label"]).get_slice(" ", 0).to_upper(), mix],
					"why": sim.why_not_tank_evolve(sel, float(pr[0]), float(pr[1])), "tip": String(sim.cfg["plants"][form]["text"]), "do": ["tank", pr[0], pr[1]]})
	var sig: String = "%d|%s|%s" % [int(sel["id"]), sp, str(opts.map(func(o: Dictionary) -> String: return o["label"] + o["why"]))]
	if sig != _act_sig:
		_act_sig = sig
		for ch: Node in act_box.get_children():
			if ch != graft_btn:
				ch.queue_free()
		for o: Dictionary in opts:
			var b := Button.new()
			b.text = o["label"]
			b.clip_text = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", fs(7))
			b.focus_mode = Control.FOCUS_NONE
			b.disabled = not playing or o["why"] != ""
			b.tooltip_text = o["tip"] + ("" if o["why"] == "" else "\n" + o["why"])
			var id: int = int(sel["id"])
			var act: Array = o["do"]
			b.pressed.connect(func() -> void:
				if act[0] == "branch":
					game._cmd(sim.evolve_branch(id, act[1]))
				else:
					game._cmd(sim.evolve_tank(id, float(act[1]), float(act[2])))
				_act_sig = "")
			act_box.add_child(b)
			b.custom_minimum_size = Vector2(108, 11)
			if o["why"] != "":
				var l := Label.new()
				l.text = "  " + String(o["why"]).get_slice(" (", 0).trim_suffix(".").replace("Requires a ", "Needs a ").replace("Requires ", "Needs ")
				l.add_theme_font_size_override("font_size", fs(6))
				l.add_theme_color_override("font_color", DIM)
				l.custom_minimum_size = Vector2(108, 0)
				l.clip_text = true
				act_box.add_child(l)
	insp_col.reset_size()
	insp.size = Vector2(122, insp_col.get_combined_minimum_size().y + 20)
