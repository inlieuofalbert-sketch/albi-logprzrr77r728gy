class_name EcoHud7
extends RedesignHud5
## Eco v1 HUD additions on the v5 dock:
##   - top: UPKEEP island (total due next period, seconds until due, dormant debt) and the vine count
##   - above the dock, when a sprout is selected: SPROUT CARE (its upkeep or debt; G GRAFT / MOVE with the
##     price; K COMPOST / SELL: one action, the real return shown before the second press confirms (77.50))

const RED := Color("c0674f")

var upkeep_panel: BotanicalPanel
var upkeep_text: Label
var care: BotanicalPanel
var care_name: Label
var care_line: Label
var move_btn: Button
var compost_btn: Button
var sell_btn: Button
var compost_armed: int = -1
var compost_armed_t: float = -99.0
var care_log: Array = []


func _build() -> void:
	super._build()
	upkeep_panel = _panel(Rect2(142, 36, 108, 18))
	upkeep_text = _label_abs(upkeep_panel, "", CREAM, 7, Vector2(6, 2))
	care = _panel(Rect2(304, 199, 160, 35))
	care.set_icon(false)
	care_name = _label_abs(care, "SPROUT CARE", GOLD, 7, Vector2(6, 2))
	care_line = _label_abs(care, "", MUTED, 6, Vector2(6, 11))
	move_btn = _small_btn(care, Rect2(4, 21, 56, 11), "G MOVE", func() -> void: game._aim_graft())
	compost_btn = _small_btn(care, Rect2(62, 21, 94, 11), "K COMPOST / SELL", func() -> void: press_compost())
	sell_btn = _small_btn(care, Rect2(124, 21, 32, 11), "SELL", func() -> void: press_compost())
	sell_btn.visible = false  # 77.50: Compost and Sell are one action
	for b: Button in [move_btn, compost_btn, sell_btn]:
		b.add_theme_font_size_override("font_size", fs(6))
	care.visible = false


func s7() -> RtSim7:
	return game.sim as RtSim7


func selected_plant() -> Dictionary:
	var s: RtSim7 = s7()
	if s == null or game.selected < 0 or game.viewing_garden:
		return {}
	return s.plant_by_id(s.fl(), game.selected)


func press_compost() -> void:
	var s: RtSim7 = s7()
	var c: Dictionary = selected_plant()
	if s == null or c.is_empty():
		return
	var why: String = s.why_not_compost(c)
	if why != "":
		flash_note(why.to_upper())
		return
	if compost_armed != int(c["id"]) or s.t - compost_armed_t > 3.0:
		compost_armed = int(c["id"])
		compost_armed_t = s.t
		flash_note("COMPOST / SELL %s FOR +%d MORSELS?  PRESS AGAIN" % [String(c["name"]).to_upper(), s.compost_return(c)])
		care_log.append({"what": "arm", "id": c["id"], "ret": s.compost_return(c)})
		refresh()
		return
	var ret: int = s.compost_return(c)
	why = s.compost(int(c["id"]))
	care_log.append({"what": "compost", "id": c["id"], "ret": ret, "why": why})
	compost_armed = -1
	if why == "":
		game.selected = -1
		flash_note("COMPOSTED  +%d MORSELS" % ret)
	else:
		flash_note(why.to_upper())
	refresh()


func press_sell() -> void:
	press_compost()  # 77.50: one action, one confirmation, one return


func route_key(event: InputEventKey) -> bool:
	if event.keycode == KEY_K:
		press_compost()
		return true
	return super.route_key(event)


func refresh() -> void:
	super.refresh()
	var s: RtSim7 = s7()
	if s == null:
		return
	# 77.52: Nature Heal mends Albi and every hurt plant on this floor
	var hwhy: String = s.why_not_heal()
	var nh: int = s.hurt_plants().size()
	_dock_state("heal", s.phase == "play" and not game.viewing_garden and hwhy == "", "Nature Heal: %d Mage Mana, +%d HP to Albi and every hurt plant on this floor (%d hurt now)%s" % [int(s.cfg["mage"]["heal_cost"]), int(s.cfg["mage"]["heal_hp"]), nh, "" if hwhy == "" else "\n" + hwhy], false)
	var due: int = s.upkeep_total()
	var owed: int = s.owed_total()
	upkeep_text.text = "UPKEEP %d IN %ds" % [due, ceili(maxf(0.0, s.upkeep_left))] + ("  OWE %d" % owed if owed > 0 else "")
	upkeep_text.add_theme_color_override("font_color", RED if owed > 0 or due > floori(s.food) else CREAM)
	upkeep_panel.tooltip_text = "Every %d s each awake grown sprout costs Morsels (the n-th costs more). Unpaid sprouts go dormant until their debt is covered." % int(s.cfg["upkeep"]["period"])
	if s.meal.is_empty() and s.digest_left <= 0.0:
		var r: float = s.vine_range()
		digest_text.text = "READY  /  %d VINE%s  /  %s" % [s.vine_capacity(), "" if s.vine_capacity() == 1 else "S", "MAP-WIDE" if r == INF else "REACH %d" % int(r)]
	if not s.fetches.is_empty():
		digest_text.text += "  +%d FETCH" % s.fetches.size()
	var c: Dictionary = selected_plant()
	var show: bool = not c.is_empty() and s.phase == "play" and String(c["species"]) != "bulb"
	care.visible = show and not grid_panel.visible and not tray.visible
	if not show:
		return
	care_name.text = String(c["name"]).to_upper()
	if s.is_dormant(c):
		care_line.text = "DORMANT  /  OWES %d  /  WAKES WHEN PAID" % int(c.get("owed", 0))
		care_line.add_theme_color_override("font_color", RED)
	elif s.charged(c):
		care_line.text = "UPKEEP %d EVERY %ds  /  NEXT IN %ds" % [s.upkeep_of(c), int(s.cfg["upkeep"]["period"]), ceili(maxf(0.0, s.upkeep_left))]
		care_line.add_theme_color_override("font_color", MUTED)
	else:
		care_line.text = "NO UPKEEP WHILE IT GROWS"
		care_line.add_theme_color_override("font_color", MUTED)
	var mwhy: String = "" if c["graft"].is_empty() and float(c["grow"]) >= 1.0 and s.food >= s.price("graft") else ("Moving" if not c["graft"].is_empty() else ("Still growing" if float(c["grow"]) < 1.0 else "Needs %d Morsels" % s.price("graft")))
	move_btn.text = "G MOVE %d" % s.price("graft")
	move_btn.disabled = mwhy != ""
	move_btn.tooltip_text = "Graft / Move: same sprout (growth, branch, HP) to a legal spot. Charged once; refunded if the move never completes." + ("" if mwhy == "" else "\n" + mwhy)
	var cwhy: String = s.why_not_compost(c)
	var armed: bool = compost_armed == int(c["id"]) and s.t - compost_armed_t <= 3.0
	compost_btn.text = ("SURE?  +%d MORSELS" if armed else "K COMPOST / SELL +%d") % s.compost_return(c)
	compost_btn.disabled = cwhy != ""
	compost_btn.tooltip_text = "Compost returns %d%% of what this sprout cost (%d Morsels in): +%d. Frees its slot and its upkeep." % [roundi(s.compost_yield() * 100.0), int(c.get("invested", 0)), s.compost_return(c)] + ("" if cwhy == "" else "\n" + cwhy)
	sell_btn.visible = false
