extends SceneTree
## Sewer Field Notes paper HUD (catalog 77.54): the six review states as screenshots plus interaction checks, all in
## the real EcoGame_v7 scene. Clicks are synthesized as real mouse events through EcoGame7._input -> PaperHud.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/paper_ui_checks.gd
## (also run at --resolution 1920x1080; screenshots are saved at the window size)
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var h: PaperHud
var n := 0
var dir := ""
var step := 0
var wait := 0
var m: Dictionary = {}


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func s7() -> RtSim7:
	return g.sim


## A real left click at a native (480 x 270) position, through the window like a player's mouse.
func click_native(p: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var win: Vector2 = Vector2(DisplayServer.window_get_size())
	var at: Vector2 = p / Vector2(480, 270) * win
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


## A left click on the floor at a ground position (through the same path).
func click_ground(gp: Vector2) -> void:
	click_native((g.get_canvas_transform() * g.P(gp)) / 4.0)


func key(k: int, shift: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	ev.shift_pressed = shift
	Input.parse_input_event(ev)
	var up: InputEventKey = ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func shot(name: String) -> void:
	if dir == "":
		return
	DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = root.get_viewport().get_texture().get_image()
	var w: Vector2i = DisplayServer.window_get_size()
	if img.get_size() != w:
		img.resize(w.x, w.y, Image.INTERPOLATE_NEAREST)
	img.save_png(dir.path_join("%s_%dx%d.png" % [name, w.x, w.y]))


func grow(off: Vector2) -> Dictionary:
	var s: RtSim7 = s7()
	s.food = 100
	s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	return c


func btn_center(b: Control) -> Vector2:
	return b.get_global_rect().get_center()


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n < 3:
		return false
	if wait > 0:
		wait -= 1
		return false
	var s: RtSim7 = s7()
	h = g.hud as PaperHud
	match step:
		0:
			check(h != null, "EcoGame_v7 runs the paper HUD")
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			s.albi["hp"] = 20.0
			if g.idles != null:
				g.idles.wait = 1e9
			m["a"] = grow(Vector2(-180, 60))
			m["b"] = grow(Vector2(170, 70))
			s.food = 19
			s.sun = 2
			s.upkeep_left = 18.5
			# a wandering rat for life on the floor
			var r: Dictionary = s.spawn_at("rat", Vector2(s.fl()["heart"]) + Vector2(260, 120))
			r["aware"] = false
			wait = 6
			step = 1
		1:
			shot("1_idle")
			check(not h.card.visible and not h.evo.visible and not h.upg.visible and not h.hist.visible, "idle: no card, shelf or history open")
			# select sprout A by clicking it on the floor
			click_ground(Vector2(m["a"]["pos"]) + Vector2(0, -10))
			wait = 3
			step = 2
		2:
			check(g.selected == int(m["a"]["id"]) and h.card.visible, "clicking a plant selects it and opens its Field Card (selected %d)" % g.selected)
			check(h.card_name2.text == String(m["a"]["name"]) and h.card_hp.text.contains("/") and h.card_care.text != "", "the card shows its name, growth, HP and upkeep: '%s' / '%s' / '%s' / '%s'" % [h.card_name2.text, h.card_state.text, h.card_hp.text, h.card_care.text])
			shot("2_sprout_selected")
			# Evolve from the card
			click_native(h.card_evolve.get_global_rect().get_center())
			wait = 3
			step = 3
		3:
			check(h.panel == "evolve" and h.evo.visible and not h.card.visible, "Evolve on the card opens the Evolve shelf and hides the card (one overlay)")
			var opts: Array = s.evolve_options(m["a"])
			var shown: Array = []
			for ec: Dictionary in h.evo_cards:
				if (ec["btn"] as Button).visible:
					shown.append((ec["name"] as Label).text)
			check(shown.size() == mini(h.EVO_N, opts.size()) and shown[0] == String(opts[0]["label"]), "the shelf lists the real options %s (sim: %s)" % [str(shown), str(opts.map(func(o): return [o["label"], o["why"]]))])
			shot("3_evolve_open")
			m["food_ev"] = s.food
			# one click picks, no charge
			click_native((h.evo_cards[0]["btn"] as Button).get_global_rect().get_center())
			wait = 2
			step = 4
		4:
			check(s.food == float(m["food_ev"]) and h.evo_pick == 0 and String(m["a"]["species"]) == "sprout", "opening the shelf and picking a card charges nothing")
			key(KEY_ESCAPE)
			wait = 2
			step = 5
		5:
			check(h.panel == "" and h.card.visible, "Esc closes the shelf and the Field Card comes back for the same plant")
			# Upgrades shelf while a plant is selected
			key(KEY_U)
			wait = 2
			step = 6
		6:
			check(h.panel == "upgrades" and h.upg.visible and not h.card.visible, "U opens the Upgrade shelf (card hidden)")
			var names: Array = h.upg_tabs.map(func(x: Dictionary) -> String: return x["name"])
			check(names == ["Hunt", "Hold", "Grow", "Feed", "Tend"], "tabs Hunt / Hold / Grow / Feed / Tend")
			shot("4_upgrades_open")
			# unaffordable: with 2 Morsels, pick the first unlocked tile that costs more
			s.food = 2
			var una: String = ""
			for tab0: String in ["Hunt", "Hold", "Grow", "Feed", "Tend"]:
				for nd0: Dictionary in s.grid[tab0]:
					if una == "" and String(s.buy_state(nd0["id"])["kind"]) == "unaffordable":
						una = nd0["id"]
						h._upg_tab(tab0)
			h.upg_pick = una
			h.upg_page = h._upg_nodes().map(func(n: Dictionary) -> String: return n["id"]).find(una) / h.UPG_N
			h.upg_sig = ""
			h.refresh()
			m["una"] = una
			m["f0"] = s.food
			m["r0"] = s.rank(una)
			click_native(h.upg_buy.get_global_rect().get_center())
			wait = 2
			step = 7
		7:
			check(m["una"] != "" and s.food == float(m["f0"]) and s.rank(m["una"]) == int(m["r0"]) and h.upg_buy.disabled and h.upg_why.text.contains("Morsels"), "unaffordable (%s): Buy is disabled, says what's missing ('%s' / '%s'), and spends nothing" % [m["una"], h.upg_buy.text, h.upg_why.text])
			# locked: a tile whose prerequisite is missing
			var locked: String = ""
			for tab: String in ["Hunt", "Hold", "Grow", "Feed", "Tend"]:
				for nd: Dictionary in s.grid[tab]:
					if locked == "" and String(s.buy_state(nd["id"])["kind"]) == "locked":
						locked = nd["id"]
						h._upg_tab(tab)
			s.food = 100
			h.upg_pick = locked
			h.upg_sig = ""
			h.refresh()
			m["locked"] = locked
			m["f1"] = s.food
			h.buy_pick()  # Enter / explicit buy on a locked tile
			check(s.food == float(m["f1"]) and s.rank(locked) == 0 and h.upg_buy.disabled and h.upg_buy.text == "Locked", "locked (%s): Buy reads Locked, shows the reason ('%s'), and spends nothing" % [locked, h.upg_why.text])
			# available: select a tile, then the explicit Buy spends once
			h._upg_tab("Hunt")
			h.upg_pick = "long_vine"
			h.upg_sig = ""
			h.refresh()
			m["f2"] = s.food
			m["r2"] = s.rank("long_vine")
			click_native(h.upg_buy.get_global_rect().get_center())
			wait = 2
			step = 8
		8:
			var cost: int = int(s.upg["long_vine"]["costs"][int(m["r2"])])
			check(s.rank("long_vine") == int(m["r2"]) + 1 and absf(float(m["f2"]) - s.food - cost) < 0.01, "available: one explicit Buy = one rank, %d Morsels" % cost)
			# Nature Heal with the shelf open; the shelf stays, combat keeps running
			s.albi["hp"] = 8.0
			s.mage_mana = 10.0
			s.heal_cd = 0.0
			m["t0"] = s.t
			g.paused = false
			wait = 2  # let the dock see that Albi is hurt (Heal enables on the next refresh)
			step = 90
		90:
			click_native(h.heal_b.get_global_rect().get_center())
			wait = 20
			step = 9
		9:
			check(float(s.albi["hp"]) > 8.0 and s.mage_mana < 10.0 and h.panel == "upgrades", "Nature Heal from the dock works with the Upgrade shelf open (HP %.0f, shelf still open)" % float(s.albi["hp"]))
			check(s.t > float(m["t0"]), "the game keeps running while a shelf is open (sim t +%.2f s)" % (s.t - float(m["t0"])))
			g.paused = true
			# click-through: a click on the shelf's empty paper area while planting does not plant
			s.food = 100
			g._aim_plant("sprout", "buy")
			var n_pl: int = s.fl()["plants"].size()
			var gap: Vector2 = h.upg.position + Vector2(300, 6)
			click_native(gap)
			wait = 2
			m["n_pl"] = n_pl
			step = 10
		10:
			check(s.fl()["plants"].size() == int(m["n_pl"]) and g.mode == "plant", "click-through: clicking the paper shelf while planting plants nothing")
			key(KEY_ESCAPE)  # cancel planting (game)
			key(KEY_ESCAPE)  # close the shelf
			wait = 2
			step = 11
		11:
			check(g.mode == "" and h.panel == "", "Esc cancels planting first, then closes the shelf")
			check(h.card.visible and g.selected == int(m["a"]["id"]), "closing the shelf restores the Field Card of the still-selected plant")
			# Compost: arm, then cancel by Esc
			m["f3"] = s.food
			click_native(h.card_compost.get_global_rect().get_center())
			wait = 2
			step = 12
		12:
			var ret: int = s.compost_return(m["a"])
			check(h.armed_id == int(m["a"]["id"]) and h.card_compost.text == "Confirm +%d" % ret and s.food == float(m["f3"]), "first Compost press only asks: '%s' (refund shown, nothing paid)" % h.card_compost.text)
			key(KEY_ESCAPE)
			wait = 2
			step = 13
		13:
			check(h.armed_id == -1 and h.card.visible and s.fl()["plants"].has(m["a"]), "Esc cancels the confirmation; the card and plant stay")
			# arm again, then change selection: cancels
			click_native(h.card_compost.get_global_rect().get_center())
			wait = 2
			step = 14
		14:
			click_ground(Vector2(m["b"]["pos"]) + Vector2(0, -10))
			wait = 3
			step = 15
		15:
			check(g.selected == int(m["b"]["id"]) and h.armed_id == -1 and s.fl()["plants"].has(m["a"]), "selecting another plant cancels the armed Compost")
			# confirm twice on B: one refund
			m["f4"] = s.food
			m["ret_b"] = s.compost_return(m["b"])
			m["n4"] = s.fl()["plants"].size()
			click_native(h.card_compost.get_global_rect().get_center())
			wait = 2
			step = 16
		16:
			click_native(h.card_compost.get_global_rect().get_center())
			wait = 2
			step = 17
		17:
			check(absf(s.food - float(m["f4"]) - int(m["ret_b"])) < 0.01 and s.fl()["plants"].size() == int(m["n4"]) - 1 and int(s.stats["composted"]) == 1 and not h.card.visible, "two presses: composted once, refund +%d, slot freed, card closed" % int(m["ret_b"]))
			# Move: select A, G, invalid spot then valid spot
			click_ground(Vector2(m["a"]["pos"]) + Vector2(0, -10))
			wait = 3
			step = 18
		18:
			s.food = 20
			key(KEY_G)
			wait = 2
			step = 19
		19:
			check(g.mode == "graft", "G on a selected sprout starts Move (mode %s)" % g.mode)
			# invalid: onto Albi himself
			m["f5"] = s.food
			click_ground(Vector2(s.fl()["heart"]))
			wait = 2
			step = 20
		20:
			check(m["a"]["graft"].is_empty() and s.food == float(m["f5"]) and g.mode == "graft", "invalid Move spot (on Albi) is refused: no move, no charge, still choosing")
			var spots: Array = s.move_spots(m["a"])
			var to: Vector2 = spots[0]
			for sp: Vector2 in spots:
				if absf(sp.distance_to(m["a"]["pos"]) - 220.0) < absf(to.distance_to(m["a"]["pos"]) - 220.0) and absf(sp.y - Vector2(s.fl()["heart"]).y) < 120.0:
					to = sp
			m["to"] = to
			click_ground(to)
			wait = 2
			step = 21
		21:
			check(not m["a"]["graft"].is_empty() and absf(float(m["f5"]) - s.food - s.price("graft")) < 0.01 and g.mode == "", "valid Move spot: the move starts and charges %d once" % s.price("graft"))
			# history popover (closes others), then Esc
			click_native(h.hist_b.get_global_rect().get_center())
			wait = 2
			step = 22
		22:
			check(h.panel == "history" and h.hist.visible and not h.card.visible and h.hist_lbl.text != "", "history tab opens the popover with the running log (%d lines)" % h.hist_lbl.text.count("\n"))
			key(KEY_ESCAPE)
			# upkeep due with a dormant sprout
			s.food = 0
			s.upkeep_left = 0.01
			g.paused = false
			wait = 30
			step = 23
		23:
			g.paused = true
			var dormant: bool = s.fl()["plants"].any(func(c: Dictionary) -> bool: return s.is_dormant(c))
			check(dormant and h.upkeep_lbl.text.begins_with("Debt") and h.toast_panel.visible, "unpaid upkeep: a dormant sprout, DEBT in the upkeep strip and a warning ('%s')" % h.toast_lbl.text)
			if dormant:
				for c: Dictionary in s.fl()["plants"]:
					if s.is_dormant(c):
						g.selected = int(c["id"])
			wait = 3
			step = 24
		24:
			check(h.card.visible and h.card_care.text.begins_with("Owes"), "the dormant sprout's card shows its debt: '%s'" % h.card_care.text)
			shot("5_upkeep_dormant")
			# low health
			s.food = 19
			s.albi["hp"] = 4.0
			g.selected = -1
			h.note_until = 0  # let the last toast expire
			wait = 3
			step = 25
		25:
			check(h.hp_num.text == "4/20" and h.toast_lbl.text.begins_with("Albie hurt"), "low HP: exact HP '%s' and a short alert '%s'" % [h.hp_num.text, h.toast_lbl.text])
			shot("6_albie_low_health")
			_layout_checks()
			_icon_checks()
			_state_checks()
			_finish()
			step = 99
	return false


func _icon_checks() -> void:
	# every upgrade tile in the paper shelf shows its own manifest icon, across all tabs and pages
	var s: RtSim7 = g.sim
	var seen: Dictionary = {}
	var wrong: Array = []
	var total: int = 0
	for tb: String in ["Hunt", "Hold", "Grow", "Feed", "Tend"]:
		h._upg_tab(tb)
		var pages: int = maxi(1, ceili(h._upg_nodes().size() / float(h.UPG_N)))
		total += h._upg_nodes().size()
		for pg in pages:
			h.upg_page = pg
			h.upg_sig = ""
			h._refresh_upgrades()
			for tt: Dictionary in h.upg_tiles:
				if String(tt["id"]) == "":
					continue
				var tex: Texture2D = (tt["icon"] as TextureRect).texture
				var want: String = "res://ui/upgrade_grid/icons/%s.png" % s.icon_id(tt["id"])
				if tex == null or tex.resource_path != want:
					wrong.append(tt["id"])
				seen[tt["id"]] = true
	check(wrong.is_empty() and seen.size() == total and total == 32, "paper Upgrade shelf: all %d tiles reachable by tab + page, each with its own icon (wrong %s)" % [seen.size(), str(wrong)])


func _skin_name(b: Button) -> String:
	var tx: Texture2D = (b.get_theme_stylebox("normal") as StyleBoxTexture).texture
	for k: String in h.styles:
		if h.styles[k] is StyleBoxTexture and (h.styles[k] as StyleBoxTexture).texture == tx and k.begins_with("card_"):
			return k
	return "?"


func _state_checks() -> void:
	# every tile kind wears its own skin: available / unaffordable / locked / maxed (picked tile excluded)
	var s: RtSim7 = g.sim
	var oks: Array = []
	for nd: Dictionary in s.grid["Hunt"]:
		if String(s.buy_state(nd["id"])["kind"]) == "ok":
			oks.append(nd["id"])
	var maxed: String = oks[1] if oks.size() > 1 else oks[0]  # not the first tile (that one starts picked)
	var keep: int = s.rank(maxed)
	s.ranks[maxed] = int(s.upg[maxed]["max"])
	var food0: float = s.food
	var want: Dictionary = {"ok": "card_normal", "unaffordable": "card_unaffordable", "locked": "card_locked", "pending": "card_locked", "owned": "card_maxed"}
	var seen: Dictionary = {}
	var bad: Array = []
	for fd: float in [100.0, 0.0]:
		s.food = fd
		for tb: String in ["Hunt", "Hold", "Grow", "Feed", "Tend"]:
			h._upg_tab(tb)
			for pg in maxi(1, ceili(h._upg_nodes().size() / float(h.UPG_N))):
				h.upg_page = pg
				h.upg_sig = ""
				h._refresh_upgrades()
				for tt: Dictionary in h.upg_tiles:
					var id: String = tt["id"]
					if id == "" or id == h.upg_pick:
						continue
					var kind: String = s.buy_state(id)["kind"]
					var got: String = _skin_name(tt["btn"])
					seen[kind] = got
					if got != want.get(kind, "?"):
						bad.append([id, kind, got])
	s.ranks[maxed] = keep
	s.food = food0
	check(bad.is_empty() and seen.has("ok") and seen.has("unaffordable") and seen.has("locked") and seen.has("owned"), "tile skins: available / unaffordable / locked / maxed are distinct %s (bad %s)" % [str(seen), str(bad)])


func _layout_checks() -> void:
	# whole-pixel positions on the native grid; centre of the floor and both vermin entrances clear
	var whole := true
	var clear := true
	var centre := Rect2(150, 90, 180, 70)
	var west := Rect2(0, 100, 40, 120)
	var east := Rect2(440, 100, 40, 120)
	for c: Control in h.proot.get_children():
		if not c.visible:
			continue
		var r := Rect2(c.position, c.size)
		whole = whole and c.position == c.position.round() and c.size == c.size.round()
		for z: Rect2 in [centre, west, east]:
			clear = clear and not r.intersects(z)
	check(whole, "every paper control sits on whole native pixels")
	check(clear, "the floor centre and both vermin entrances stay clear of the HUD (in this state)")
	check(h.psv.size == Vector2i(480, 270) and h.pview.size == Vector2(1920, 1080) and h.pview.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "480 x 270 SubViewport shown x4 with nearest filtering (x2 at 960 x 540, x4 at 1920 x 1080)")
	check(h.pfont.antialiasing == TextServer.FONT_ANTIALIASING_NONE, "Press Start 2P 8 px without smoothing")


func _finish() -> void:
	var f := FileAccess.open("user://paper_ui_checks.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
