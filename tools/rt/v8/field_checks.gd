extends "res://tools/rt/v8/paper_ui_checks.gd"
## 77.56 Selected Reference HUD + Field Notebook: interaction checks with real mouse / key events through
## EcoGame7._input -> FieldHud, plus the three review captures.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/field_checks.gd
## (also run at 1920x1080). Writes user://field_checks.txt.

var f: FieldHud


func bclick(c: Control) -> void:
	click_native(c.get_global_rect().get_center())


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
	f = g.hud as FieldHud
	h = f
	match step:
		0:
			check(f != null, "EcoGame_v7 runs the Selected Reference HUD (FieldHud)")
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			if g.idles != null:
				g.idles.wait = 1e9
			m["a"] = grow(Vector2(-180, 60))
			m["b"] = grow(Vector2(170, 70))
			s.food = 24
			s.sun = 4
			s.albi["hp"] = 17.0
			s.upkeep_left = 21.5
			var r: Dictionary = s.spawn_at("rat", Vector2(s.fl()["heart"]) + Vector2(-300, -40))
			r["aware"] = false
			wait = 6
			step = 1
		1:
			check(not f.care_root.visible and not f.book_open(), "idle: no Sprout Care card, book closed")
			click_ground(Vector2(m["a"]["pos"]) + Vector2(0, -10))
			wait = 4
			step = 2
		2:
			var a: Dictionary = m["a"]
			check(g.selected == int(a["id"]) and f.care_root.visible, "clicking a Sprout selects it (gold ring) and opens Sprout Care")
			check(f.w["care_title"].text == String(a["name"]).to_upper() and f.w["care_due"].text.begins_with("DUE ") and f.care_pic.get_meta("tex", null) != null,
					"Sprout Care shows portrait, name and current upkeep: '%s' / '%s'" % [f.w["care_title"].text, f.w["care_due"].text])
			check(f.w["move"].text == "G  MOVE %d" % s.price("graft") and f.w["compost"].text == "K  COMPOST +%d" % s.compost_return(a), "Move and Compost show live cost / refund: '%s' / '%s'" % [f.w["move"].text, f.w["compost"].text])
			shot("1_sprout_care")
			# Compost: first click only asks
			m["f0"] = s.food
			bclick(f.hb["compost"])
			wait = 2
			step = 3
		3:
			var ret: int = s.compost_return(m["a"])
			check(f.armed_id == int(m["a"]["id"]) and f.w["compost"].text == "CONFIRM +%d" % ret and s.food == float(m["f0"]), "Compost keeps its confirmation: first press asks '%s', nothing paid" % f.w["compost"].text)
			key(KEY_ESCAPE)
			wait = 2
			step = 4
		4:
			check(f.armed_id == -1 and s.fl()["plants"].has(m["a"]) and g.selected == int(m["a"]["id"]), "Esc cancels the Compost confirmation (plant and card stay)")
			# book: E with speed x2, running
			g.paused = false
			g.speed = 2.0
			key(KEY_E)
			wait = 3
			step = 5
		5:
			check(f.book_open() and f.panel == "evolve" and f.bk_view.visible, "E opens the Field Notebook on Evolve")
			check(not g.paused and g.speed == 2.0, "the arena keeps running under the book (77.62; paused %s, speed x%d kept)" % [g.paused, int(g.speed)])
			check(not f.care_root.visible, "one overlay: Sprout Care hides under the book")
			var opts: Array = s.evolve_options(m["a"])
			var shown: Array = []
			for row: Dictionary in f.evo_rows:
				if (row["btn"] as Button).visible:
					shown.append((row["name"] as Label).text)
			check(shown == opts.map(func(o: Dictionary) -> String: return String(o["label"])), "Evolve lists the Sprout's real forms %s" % str(shown))
			m["t0"] = s.t
			shot("2_evolve")
			# arena click-through while open: click on Sprout B's spot (would select it) and on open floor
			click_ground(Vector2(m["b"]["pos"]) + Vector2(0, -10))
			wait = 2
			step = 6
		6:
			check(g.selected == int(m["a"]["id"]) and f.book_open(), "clicks over the book never reach the arena (selection unchanged)")
			check(s.t > float(m["t0"]) + 0.01, "the game keeps running while the book is open (sim t %.2f -> %.2f)" % [float(m["t0"]), s.t])
			# gameplay keys don't leak: 1 (plant), Space (pause), S (speed)
			key(KEY_1)
			key(KEY_SPACE)
			key(KEY_S)
			wait = 2
			step = 7
		7:
			check(g.mode == "" and not g.paused and g.speed == 2.0, "1 / Space / S don't reach the game while the book is open (mode '%s')" % g.mode)
			# pick a form by click: an unavailable one (if any) shows a disabled confirm and charges nothing
			var opts2: Array = s.evolve_options(m["a"])
			var lock_i: int = -1
			for i in opts2.size():
				if String(opts2[i]["why"]) != "":
					lock_i = i
					break
			m["lock_i"] = lock_i
			if lock_i >= 0:
				bclick(f.evo_rows[lock_i]["btn"])
			wait = 2
			step = 8
		8:
			if int(m["lock_i"]) >= 0:
				check(f.evo_pick == int(m["lock_i"]) and (f.bw["confirm"] as Button).disabled and f.bw["evo_req"].text != "Ready",
						"an unavailable form: confirm disabled with the reason ('%s' / '%s')" % [f.bw["confirm_l"].text, f.bw["evo_req"].text])
				m["f1"] = s.food
				bclick(f.bw["confirm"])
				key(KEY_ENTER)
			wait = 2
			step = 9
		9:
			if int(m["lock_i"]) >= 0:
				check(s.food == float(m["f1"]) and String(m["a"]["species"]) == "sprout" and f.book_open(), "clicking / Enter on a disabled Evolve changes nothing and charges nothing")
			# keyboard: Left/Right walk the forms
			var before: int = f.evo_pick
			key(KEY_RIGHT if before == 0 else KEY_LEFT)
			m["before"] = before
			wait = 2
			step = 10
		10:
			check(f.evo_pick != int(m["before"]), "arrow keys move the Evolve choice (%d -> %d)" % [int(m["before"]), f.evo_pick])
			# Tab switches to Upgrades, Tab back
			key(KEY_TAB)
			wait = 2
			step = 11
		11:
			check(f.panel == "upgrades" and not g.paused, "Tab switches the book to Upgrades (game still running)")
			key(KEY_TAB)
			wait = 2
			step = 12
		12:
			# choose Bulb by click, confirm once by click
			var opts3: Array = s.evolve_options(m["a"])
			var bi: int = opts3.map(func(o: Dictionary) -> String: return String(o["id"])).find("bulb")
			m["bi"] = bi
			bclick(f.evo_rows[bi]["btn"])
			wait = 2
			step = 13
		13:
			check(f.evo_pick == int(m["bi"]) and not (f.bw["confirm"] as Button).disabled and f.bw["confirm_l"].text == "Evolve · %d Morsels" % s.bulb_cost(),
					"choosing Bulb previews it with its real cost: '%s'" % f.bw["confirm_l"].text)
			check(String(m["a"]["species"]) == "sprout", "choosing a form doesn't evolve (a separate confirm is needed)")
			m["f2"] = s.food
			m["cost"] = s.bulb_cost()
			bclick(f.bw["confirm"])
			wait = 3
			step = 14
		14:
			check(String(m["a"]["species"]) == "bulb" and absf(float(m["f2"]) - s.food - float(m["cost"])) < 0.01, "Evolve confirm: one evolution, charged %d once" % int(m["cost"]))
			check(not f.book_open() and not g.paused and g.speed == 2.0, "the book closes after evolving; running + x2 restored (paused %s, x%d)" % [g.paused, int(g.speed)])
			# Upgrades from the dock button, game already paused by the player: stays paused after close
			g.paused = true
			g.speed = 1.0
			bclick(f.hb["upgrades"])
			wait = 3
			step = 15
		15:
			check(f.book_open() and f.panel == "upgrades", "the dock's Upgrades button opens the same book on Upgrades")
			var cats: Array = f.upg_cats.map(func(c: Dictionary) -> String: return String(c["name"]))
			check(cats == ["albie", "sprout", "tank", "needle", "bulb", "growers", "garden"], "Upgrades are by plant: Albie / Sprout / Tank / Needle / Bulb / Growers / Garden")
			check(f.upg_tab == "Bulb" and f.bw["ltitle"].text == "Bulb Upgrades", "with a Bulb selected, U opens on the Bulb's own upgrades (%s)" % f.upg_tab)
			var seen_ids: Array = []
			for ln: String in f.all_lists():
				seen_ids.append_array(f.lists[ln])
			var dup: bool = false
			for id0: String in seen_ids:
				if seen_ids.count(id0) > 1:
					dup = true
			var missing: Array = s.tile_ids().filter(func(id1: String) -> bool: return not (id1 in seen_ids))
			check(missing.is_empty() and not dup and seen_ids.size() == s.tile_ids().size(), "every catalog upgrade (%d) sits in exactly one plant page (missing %s)" % [s.tile_ids().size(), str(missing)])
			s.food = 24
			bclick(f.upg_cats[0]["btn"])
			wait = 2
			step = 16
		16:
			check(f.upg_tab == "Hunt" and (f.upg_subs[0]["btn"] as Button).visible and f.upg_subs.map(func(x: Dictionary) -> String: return String(x["list"])) == ["Hunt", "Hold", "Feed"], "the Albie chip shows his Hunt / Hold / Feed pages")
			shot("3_upgrades")
			# Right / Left change category; Down moves the pick
			key(KEY_RIGHT)
			wait = 2
			step = 17
		17:
			check(f.upg_tab == "Hold", "Right arrow moves to the next page (%s)" % f.upg_tab)
			key(KEY_LEFT)
			m["p0"] = ""
			wait = 2
			step = 18
		18:
			m["p0"] = f.upg_pick
			key(KEY_DOWN)
			wait = 2
			step = 19
		19:
			check(f.upg_tab == "Hunt" and f.upg_pick != String(m["p0"]), "Down arrow inspects the next upgrade (%s -> %s)" % [m["p0"], f.upg_pick])
			# locked tile: click it, Buy is disabled, clicking Buy spends nothing
			var locked: String = ""
			var lslot: int = -1
			for i in f.UPG_ROWS:
				var id: String = String(f.upg_rows[i]["id"])
				if id != "" and String(s.buy_state(id)["kind"]) == "locked" and lslot < 0:
					locked = id
					lslot = i
			m["locked"] = locked
			if lslot >= 0:
				bclick(f.upg_rows[lslot]["btn"])
			wait = 2
			step = 20
		20:
			check(m["locked"] != "" and f.upg_pick == String(m["locked"]) and (f.bw["confirm"] as Button).disabled and f.bw["confirm_l"].text == "Locked",
					"locked (%s): Buy reads '%s', reason '%s'" % [m["locked"], f.bw["confirm_l"].text, f.bw["confirm_sub"].text])
			m["f3"] = s.food
			bclick(f.bw["confirm"])
			key(KEY_ENTER)
			wait = 2
			step = 21
		21:
			check(s.food == float(m["f3"]) and s.rank(m["locked"]) == 0, "clicking / Enter on a locked Buy charges nothing")
			# unaffordable: 2 Morsels, the first unlocked tile
			s.food = 2
			f._upg_tab_book("Hunt")
			var una: String = ""
			for nd: Dictionary in s.grid["Hunt"]:
				if una == "" and String(s.buy_state(nd["id"])["kind"]) == "unaffordable":
					una = nd["id"]
			m["una"] = una
			f.upg_pick = una
			f.book_sig = ""
			f.refresh()
			m["f4"] = s.food
			bclick(f.bw["confirm"])
			wait = 2
			step = 22
		22:
			check(m["una"] != "" and (f.bw["confirm"] as Button).disabled and f.bw["confirm_l"].text.begins_with("Need ") and s.food == float(m["f4"]) and s.rank(m["una"]) == 0,
					"unaffordable (%s): '%s' / '%s', nothing spent" % [m["una"], f.bw["confirm_l"].text, f.bw["confirm_sub"].text])
			# available: one click on Buy = one rank, one charge
			s.food = 40
			f.book_sig = ""
			f.refresh()
			m["f5"] = s.food
			m["r5"] = s.rank(m["una"])
			m["c5"] = s.upgrade_cost(m["una"])
			wait = 1
			step = 23
		23:
			check(not (f.bw["confirm"] as Button).disabled and f.bw["confirm_l"].text == "Buy · %d Morsels" % int(m["c5"]), "available: '%s'" % f.bw["confirm_l"].text)
			bclick(f.bw["confirm"])
			wait = 2
			step = 24
		24:
			check(s.rank(m["una"]) == int(m["r5"]) + 1 and absf(float(m["f5"]) - s.food - float(m["c5"])) < 0.01, "one confirmed Buy = one rank, charged %d once" % int(m["c5"]))
			# Enter buys too (keyboard), once per press
			m["f6"] = s.food
			m["r6"] = s.rank(m["una"])
			m["c6"] = s.upgrade_cost(m["una"])
			key(KEY_ENTER)
			wait = 2
			step = 25
		25:
			check(s.rank(m["una"]) == int(m["r6"]) + 1 and absf(float(m["f6"]) - s.food - float(m["c6"])) < 0.01, "Enter buys once (rank %d, -%d)" % [s.rank(m["una"]), int(m["c6"])])
			# max rank
			s.ranks[m["una"]] = int(s.upg[m["una"]]["max"])
			f.book_sig = ""
			f.refresh()
			m["f7"] = s.food
			bclick(f.bw["confirm"])
			wait = 2
			step = 26
		26:
			check((f.bw["confirm"] as Button).disabled and f.bw["confirm_l"].text == "Max rank" and s.food == float(m["f7"]), "max rank: '%s', disabled, nothing spent" % f.bw["confirm_l"].text)
			# Esc closes; the player's own pause (on) and x1 come back
			key(KEY_ESCAPE)
			wait = 2
			step = 27
		27:
			if not m.has("after_plants"):
				check(not f.book_open() and g.paused and g.speed == 1.0, "Esc closes the book and restores the player's pause (on) and speed (x1)")
				step = 270
				wait = 1
				return false
			# the Esc tab and the dock Evolve button
			g.paused = false
			bclick(f.hb["evolve"])
			wait = 2
			step = 28
		270:
			# plant upgrades: select Sprout B, U opens on Sprout, buy Hardy Stems once -> B gains HP
			click_ground(Vector2(m["b"]["pos"]) + Vector2(0, -10))
			wait = 3
			step = 271
		271:
			key(KEY_U)
			wait = 3
			step = 272
		272:
			check(g.selected == int(m["b"]["id"]) and f.upg_tab == "Sprout" and f.bw["ltitle"].text == "Sprout Upgrades", "with a Sprout selected, U opens on the Sprout's upgrades")
			s.food = 30
			f.upg_pick = "sprout_hardy"
			f.book_sig = ""
			f.refresh()
			m["hp_b"] = float(m["b"]["max_hp"])
			m["f8"] = s.food
			m["c8"] = s.upgrade_cost("sprout_hardy")
			wait = 2
			step = 273
		273:
			check(f.bw["upg_eff_h"].text == "Sprout HP" and f.bw["upg_eff"].text == "8 → 10", "Hardy Stems shows the live stat: '%s' / '%s'" % [f.bw["upg_eff_h"].text, f.bw["upg_eff"].text])
			bclick(f.bw["confirm"])
			wait = 2
			step = 274
		274:
			check(s.rank("sprout_hardy") == 1 and absf(float(m["f8"]) - s.food - float(m["c8"])) < 0.01 and is_equal_approx(float(m["b"]["max_hp"]), float(m["hp_b"]) + 2.0) and is_equal_approx(float(s.cfg["plants"]["sprout"]["hp"]), 10.0),
					"Buy Hardy Stems: charged %d once; the living Sprout's max HP %d -> %d; new Sprouts get 10" % [int(m["c8"]), int(m["hp_b"]), int(m["b"]["max_hp"])])
			shot("4_plant_upgrades")
			# Tank page: locked until a Tank has grown, with the reason
			bclick(f.upg_cats[2]["btn"])
			wait = 2
			step = 275
		275:
			check(f.upg_tab == "Tank" and f.bw["confirm_l"].text == "Locked" and f.bw["confirm_sub"].text == "Grow a Cactus Tank first" and (f.bw["confirm"] as Button).disabled,
					"Tank upgrades stay locked until a Cactus Tank has grown ('%s')" % f.bw["confirm_sub"].text)
			# grow a Tank: the page unlocks, and a purchase reaches every Tank form's damage
			m["b"]["species"] = "tank"
			m["b"]["grow"] = 1.0
			s.food = 40
			f.book_sig = ""
			f.upg_pick = "tank_spines"
			f.refresh()
			wait = 2
			step = 276
		276:
			check(not (f.bw["confirm"] as Button).disabled, "after a Tank has grown, Tank upgrades unlock ('%s')" % f.bw["confirm_l"].text)
			m["d0"] = float(s.cfg["plants"]["tank_jaws"]["damage"])
			key(KEY_ENTER)
			wait = 2
			step = 277
		277:
			check(s.rank("tank_spines") == 1 and is_equal_approx(float(s.cfg["plants"]["tank_jaws"]["damage"]), float(m["d0"]) + 0.3) and is_equal_approx(float(s.cfg["plants"]["tank"]["damage"]), 0.8 + 0.3),
					"Spine Coat reaches every Tank form (Thornjaw %.1f -> %.1f)" % [float(m["d0"]), float(s.cfg["plants"]["tank_jaws"]["damage"])])
			m["b"]["species"] = "sprout"
			key(KEY_ESCAPE)
			wait = 2
			step = 278
		278:
			g.paused = false
			step = 27
			m["after_plants"] = true
			wait = 1
			return false
		28:
			check(f.book_open() and f.panel == "evolve", "the dock's Evolve button opens the book on Evolve")
			bclick(f.bw["esc"])
			wait = 2
			step = 29
		29:
			check(not f.book_open() and not g.paused, "the Esc tab closes the book; running restored")
			# no Sprout selected: E shows an instruction
			key(KEY_ESCAPE)  # deselect
			wait = 2
			step = 30
		30:
			key(KEY_E)
			wait = 2
			step = 31
		31:
			check(g.selected == -1 and f.book_open() and f.bw["ltitle"].text == "No Sprout selected" and (f.bw["evo_empty"] as Label).visible and (f.bw["confirm"] as Button).disabled,
					"E with no Sprout selected: the book explains '%s'" % f.bw["evo_empty"].text)
			key(KEY_E)
			wait = 2
			step = 32
		32:
			check(not f.book_open(), "E again closes the book")
			_clip_checks()
			_layout()
			_finish()
	return false


func _clip_checks() -> void:
	# long names and multi-digit values: every upgrade, every plant form, big numbers
	var s: RtSim7 = s7()
	s.food = 9999
	s.sun = 99
	s.mana = 99
	s.albi["hp"] = 120.0
	s.albi["max_hp"] = 120.0
	s.mage_mana = 10.0
	var b: Dictionary = m["b"]
	var over: Array = []
	for sp: String in ["sprout", "tank_pads", "tank_hook", "tank_jaws", "needle", "suncabbage", "manawick", "dewcup", "bulb"]:
		b["species"] = sp
		b["name"] = String(s.cfg["plants"][sp]["label"])
		g.selected = int(b["id"])
		f.refresh()
		over.append_array(f.clipped_labels())
	b["species"] = "sprout"
	b["name"] = "Bean Sprout"
	g.selected = int(b["id"])
	f.open_panel("upgrades")
	for tb: String in ["Hunt", "Hold", "Grow", "Feed", "Tend"]:
		f._upg_tab_book(tb)
		for nd: Dictionary in s.grid[tb]:
			f.upg_pick = nd["id"]
			f.book_sig = ""
			f.refresh()
			over.append_array(f.clipped_labels())
	f.open_panel("evolve")
	f.refresh()
	over.append_array(f.clipped_labels())
	f.open_panel("")
	check(over.is_empty(), "no clipping with every plant / upgrade name, MORSELS 9999, HP 120/120, 99 sun / dungeon (%s)" % str(over))


func _layout() -> void:
	check(f.psv.size == Vector2i(480, 270) and f.bk_sv.size == Vector2i(480, 270) and f.pview.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and f.bk_view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
			"HUD and notebook art on 480 x 270 native viewports, nearest filtering, shown x4 (x2 at 960 x 540)")
	var whole := true
	for c: Node in f.proot.find_children("*", "Control", true, false) + f.bk.find_children("*", "Control", true, false):
		var cc: Control = c
		if cc.position != cc.position.round() or cc.size != cc.size.round():
			whole = false
	check(whole, "every native HUD / notebook control sits on whole pixels")
	check(f.f600.base_font.resource_path.ends_with("RobotoCondensed-Variable.ttf"), "live labels use the bundled Roboto Condensed")


func _finish() -> void:
	var fa := FileAccess.open("user://field_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(PackedStringArray(lines)) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
