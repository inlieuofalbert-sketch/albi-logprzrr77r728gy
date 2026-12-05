extends SceneTree
## Acceptance checks for the upgrade-grid build (RtSim3 + RedesignGame_v3 + UpgradeGridPanel).
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v3/v3_checks.gd
## The grid panel is driven through its own handlers (open_tab / _tile_pressed / buy_selected) - the same
## calls its buttons make. Where a precondition is set directly (Morsels, a corpse at a spot) it says so.

const H := Vector2(960, 650)
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v3_test/hive.json"))
	OS.set_environment("RT_SEED", "7")
	g = load("res://scenes/rt/v3/RedesignGame_v3.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	g.paused = true
	t_grid_data()
	t_tabs_and_inspect()
	t_buy_in_combat()
	t_unavailable_spends_nothing()
	t_save_restore()
	t_nature_heal()
	t_long_vine_and_pull()
	t_chew_vs_quick()
	t_feed_frames_and_payout()
	t_pay_once_across_save()
	t_live_effects()
	t_specialist_gates()
	t_continuous()
	print("\n%d ok, %d failed" % [ok, bad])
	var fa := FileAccess.open("res://docs/rt/v3/v3_checks_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	return true


func panel() -> UpgradeGridPanel:
	return (g.hud as RedesignHud3).grid_panel


func fresh_game() -> RtSim3:
	g.new_run({})
	g.paused = true
	return g.sim as RtSim3


func ticks(k: int) -> void:
	for i in k:
		g.sim_tick()
		g.sim.events.clear()


func t_grid_data() -> void:
	var s: RtSim3 = g.sim
	var counts: Array = [s.grid["Hunt"].size(), s.grid["Hold"].size(), s.grid["Grow"].size()]
	check(counts == [9, 7, 9], "grid_data.json: 25 tiles, Hunt 9 / Hold 7 / Grow 9")
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ui/upgrade_grid/atlas_regions.json"))
	var missing: Array = []
	for id: String in s.tile_ids():
		if not regions.has(id) or not ResourceLoader.exists("res://ui/upgrade_grid/icons/%s.png" % id) or not s.upg.has(id):
			missing.append(id)
	for extra: String in ["morsels", "digestion_cooldown", "mage_mana", "locked", "owned", "unaffordable", "hunt_tab", "hold_tab", "grow_tab"]:
		if not ResourceLoader.exists("res://ui/upgrade_grid/icons/%s.png" % extra):
			missing.append(extra)
	check(missing.is_empty(), "every tile has its supplied 24 px icon, an atlas ID and live rank data %s" % str(missing))
	var st: StyleBoxTexture = panel().skins["normal"]
	check(st.texture.get_width() == 20 and st.get_texture_margin(SIDE_LEFT) == 4 and panel().texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "20 px frames, 4 px nine-slice margins, nearest filtering")
	check(s.tile("quick_chew")["requires"] == ["long_vine"] and s.grid["Hunt"][0]["id"] == "long_vine", "Long Vine is the first Hunt tile; Quick Chew (replacing Long Jaw) follows it")


func t_tabs_and_inspect() -> void:
	var s: RtSim3 = fresh_game()
	g.toggle_upgrades(true)
	var p: UpgradeGridPanel = panel()
	var seen_tabs: Dictionary = {}
	for tab: String in ["Hunt", "Hold", "Grow"]:
		p.open_tab(tab)
		var shown: Array = p.tiles.filter(func(t: Dictionary) -> bool: return t["btn"].visible).map(func(t: Dictionary) -> String: return t["id"])
		seen_tabs[tab] = shown
		check(shown == s.grid[tab].map(func(x: Dictionary) -> String: return x["id"]), "%s tab shows its %d tiles in grid order" % [tab, shown.size()])
	var food0: float = s.food
	p.open_tab("Hunt")
	p._tile_pressed(3)
	check(p.selected == "sharpen_bite" and s.food == food0, "selecting a tile inspects it and spends nothing")
	check(p.card_fx.text.contains(">") and p.buy_btn.text.begins_with("BUY"), "card shows current > next effect and the Buy cost: \"%s\" / %s" % [p.card_fx.text, p.buy_btn.text])
	g.toggle_upgrades(false)


func t_buy_in_combat() -> void:
	var s: RtSim3 = fresh_game()
	var fought: bool = false
	for i in 60 * 40:
		g.sim_tick()
		g.sim.events.clear()
		if int(s.albi["target"]) >= 0:
			fought = true
			break
	s.food = 30.0  # precondition: enough Morsels
	g.toggle_upgrades(true)
	g.paused = false
	var t0: float = s.t
	var bites0: int = int(s.stats["albi_bites"])
	var p: UpgradeGridPanel = panel()
	p.open_tab("Hunt")
	p._tile_pressed(0)
	var food0: float = s.food
	p.buy_selected()
	var spent: float = food0 - s.food
	for i in 60 * 3:
		g._process(1.0 / 60.0)
	check(fought, "an enemy was engaging Albi when the grid opened")
	check(s.rank("long_vine") == 1 and spent == 4.0 and s.grab_reach() == 184.0, "bought Long Vine during active combat: rank 1, 4 Morsels spent once")
	check(s.t > t0 + 2.5 and int(s.stats["albi_bites"]) > bites0, "combat keeps running with the grid open (sim +%.1f s, %d more bites)" % [s.t - t0, int(s.stats["albi_bites"]) - bites0])
	check(g.paused == false and panel().visible, "the panel stays open and the game is not paused")
	g.paused = true
	g.toggle_upgrades(false)


func t_unavailable_spends_nothing() -> void:
	var s: RtSim3 = fresh_game()
	s.food = 50.0
	g.toggle_upgrades(true)
	var p: UpgradeGridPanel = panel()
	p.open_tab("Hunt")
	p._tile_pressed(5)  # Split Husk: no gameplay yet
	var f0: float = s.food
	check(p.buy_btn.disabled and s.buy_state("split_husk")["kind"] == "pending", "Split Husk (no gameplay effect yet) shows as unavailable: %s" % s.buy_state("split_husk")["why"])
	p.buy_selected()
	check(s.food == f0 and s.rank("split_husk") == 0, "pressing Buy on it anyway spends nothing")
	p._tile_pressed(1)  # Quick Chew before Long Vine
	p.buy_selected()
	check(s.food == f0 and s.rank("quick_chew") == 0 and p.card_why.text.contains("Long Vine"), "a prerequisite-locked tile explains itself (\"%s\") and spends nothing" % p.card_why.text)
	s.food = 2.0
	p._tile_pressed(0)
	p.buy_selected()
	check(s.food == 2.0 and s.rank("long_vine") == 0 and p.card_why.text.begins_with("Needs"), "an unaffordable tile spends nothing (\"%s\")" % p.card_why.text)
	var pend: Array = []
	for id: String in s.tile_ids():
		if not bool(s.upg[id]["live"]):
			pend.append(id)
	check(pend == ["split_husk", "second_snap", "flexible_stalk", "storage_bulb"], "tiles without gameplay yet: %s" % str(pend))
	g.toggle_upgrades(false)


func t_save_restore() -> void:
	var s: RtSim3 = fresh_game()
	s.food = 80.0
	for id: String in ["long_vine", "quick_chew", "sharpen_bite", "sharpen_bite", "thicken_rind", "deep_core", "heart_scent", "root_reach"]:
		s.buy_upgrade(id)
	ticks(60 * 5)
	var want: Dictionary = s.ranks.duplicate()
	var food: float = s.food
	var reach: float = s.grab_reach()
	var dmg: float = float(s.albi["damage"])
	var mx: float = float(s.albi["max_hp"])
	var creep: float = float(s.cfg["creep"]["heart_radius"])
	s.save_to(String(s.cfg["save_path"]))
	var s2: RtSim3 = fresh_game()
	check(s2.rank("long_vine") == 0 and s2.food == 4.0, "a new game starts with no ranks and 4 Morsels")
	check(s2.load_from(String(s2.cfg["save_path"])), "test save loads (F9 path)")
	g._after_load()
	check(s2.ranks == want and s2.food == food, "restored ranks and Morsels match (Morsels %d)" % int(food))
	check(s2.grab_reach() == reach and float(s2.albi["damage"]) == dmg and float(s2.albi["max_hp"]) == mx and float(s2.cfg["creep"]["heart_radius"]) == creep, "restored effects re-applied (grab %d, bite %.1f, max HP %d, creep %d)" % [int(reach), dmg, int(mx), int(creep)])
	var s3 := RtSim3.new({}, 3, s2.hive_snapshot())
	check(s3.rank("deep_core") == 1 and s3.food == 4.0, "Mage replant keeps the hive's upgrade ranks and resets Morsels")


func t_nature_heal() -> void:
	var s: RtSim3 = fresh_game()
	s.albi["hp"] = 8.0
	s.mage_mana = 8.0
	var food0: float = s.food
	(g.hud as RedesignHud3)._action("heal")
	check(s.mage_mana == 5.0 and float(s.albi["hp"]) == 11.0 and s.food == food0, "Nature Heal spends 3 Mage Mana (not Morsels) and heals Albi 3 (77.35 sheet values)")
	(g.hud as RedesignHud3)._action("heal")
	check(s.mage_mana == 5.0 and float(s.albi["hp"]) == 11.0, "a second cast inside the 6 s cooldown does nothing")
	s.heal_cd = 0.0
	s.mage_mana = 2.0
	(g.hud as RedesignHud3)._action("heal")
	check(s.mage_mana == 2.0 and float(s.albi["hp"]) == 11.0, "without enough Mage Mana it does nothing")
	g.toggle_upgrades(true)
	g._refresh_ui()
	var heal_cell: Dictionary = (g.hud as RedesignHud3).cells[3]
	check(heal_cell["id"] == "heal" and heal_cell["btn"].visible and (g.hud as RedesignHud3).mana_text.visible, "Mage Mana and Nature Heal stay on screen with the grid open")
	g.toggle_upgrades(false)
	var m0: float = s.mage_mana
	ticks(60 * 5)
	check(s.mage_mana > m0, "Mage Mana regenerates over time (interim rule)")


func _corpse(s: RtSim3, at: Vector2, kind: String = "rat") -> Dictionary:
	var e: Dictionary = s.spawn_at(kind, at)
	e["path_to"] = at
	s._kill(s.fl(), e, "test")
	return s.fl()["bodies"][-1]


func t_long_vine_and_pull() -> void:
	var s: RtSim3 = fresh_game()
	s.fl()["next_arrival"] = 999.0  # precondition: a quiet floor for this measurement
	s.fl()["first_done"] = true
	var b: Dictionary = _corpse(s, H + Vector2(150, 0))  # beyond bite/grab reach 120, inside Long Vine rank 1 (184)
	ticks(30)
	check(s.meal.is_empty() and not b["claimed"], "a corpse 150 px away is out of reach without Long Vine")
	s.food = 10.0
	s.buy_upgrade("long_vine")
	check(float(s.albi["reach"]) == float(s.cfg0["albi"]["reach"]), "Long Vine leaves bite reach unchanged (%d)" % int(s.albi["reach"]))
	var paid0: int = int(s.stats["bodies_paid"])
	var food0: float = s.food
	ticks(2)
	check(not s.meal.is_empty() and int(s.meal["id"]) == int(b["id"]), "with Long Vine (grab %d) Albi claims it" % int(s.grab_reach()))
	ticks(60 * 4)
	check(int(s.stats["bodies_paid"]) == paid0 + 1 and s.food == food0 + float(b["swallow"]), "the far corpse pays once (+%d Morsels)" % int(b["swallow"]))
	check(s.pull_ticks() == 65, "normal pull 65 ticks")
	s.food = 20.0
	s.buy_upgrade("quick_pull")
	check(s.pull_ticks() == 52 and s.phase_ticks("chew") == 64 and s.phase_ticks("entry") == 4, "Quick Pull rank 1 (reel 72 -> 90 px/s): pull 65 -> 52 ticks; entry and chew unchanged")


func _meal_timeline(quick: bool) -> Dictionary:
	var s: RtSim3 = fresh_game()
	s.fl()["next_arrival"] = 999.0
	s.fl()["first_done"] = true
	if quick:
		s.food = 20.0
		s.buy_upgrade("long_vine")
		s.buy_upgrade("quick_chew")
	var b: Dictionary = _corpse(s, H + Vector2(60, 0))
	var marks: Dictionary = {}
	var k: int = 0
	var food_changes: Array = []
	var last_food: float = s.food
	while k < 60 * 8:
		g.sim_tick()
		k += 1
		for e: Dictionary in s.feed_log:
			if not marks.has(e["what"]):
				marks[e["what"]] = k
		if s.food != last_food:
			food_changes.append(k)
			last_food = s.food
		if marks.has("swallow") and s.digest_left <= 0.0 and not marks.has("digest_end"):
			marks["digest_end"] = k
		g.sim.events.clear()
	return {"marks": marks, "food": food_changes}


func t_chew_vs_quick() -> void:
	var a: Dictionary = _meal_timeline(false)
	var q: Dictionary = _meal_timeline(true)
	var ma: Dictionary = a["marks"]
	var mq: Dictionary = q["marks"]
	var chew_a: int = int(ma["gulp"]) - int(ma["chew"])
	var chew_q: int = int(mq["gulp"]) - int(mq["chew"])
	check(chew_a == 64 and chew_q == 32, "chew phase: normal %d ticks (1.067 s), Quick Chew %d ticks (0.533 s)" % [chew_a, chew_q])
	check(int(ma["entry"]) - int(ma["claim"]) == int(mq["entry"]) - int(mq["claim"]) and int(ma["chew"]) - int(ma["entry"]) == 4 and int(mq["chew"]) - int(mq["entry"]) == 4 and int(ma["swallow"]) - int(ma["gulp"]) == 3, "pull, mouth entry (4) and gulp (3) are the same in both")
	var dig_a: int = int(ma["digest_end"]) - int(ma["swallow"])
	var dig_q: int = int(mq["digest_end"]) - int(mq["swallow"])
	check(dig_a == dig_q and absi(dig_a - 150) <= 1, "digestion cooldown is identical: %d vs %d ticks (2.5 s)" % [dig_a, dig_q])
	check(a["food"].size() == 1 and int(a["food"][0]) == int(ma["swallow"]) and q["food"].size() == 1 and int(q["food"][0]) == int(mq["swallow"]), "the single Morsel payout happens on the confirmed-swallow tick (normal tick %d, quick %d); nothing at digestion end" % [int(ma["swallow"]), int(mq["swallow"])])
	check(int(mq["swallow"]) - int(mq["claim"]) == int(ma["swallow"]) - int(ma["claim"]) - 32, "Quick Chew swallows 32 ticks sooner (%d vs %d after claim)" % [int(mq["swallow"]) - int(mq["claim"]), int(ma["swallow"]) - int(ma["claim"])])


func t_feed_frames_and_payout() -> void:
	for quick: bool in [false, true]:
		var s: RtSim3 = fresh_game()
		s.fl()["next_arrival"] = 999.0
		s.fl()["first_done"] = true
		if quick:
			s.food = 20.0
			s.buy_upgrade("long_vine")
			s.buy_upgrade("quick_chew")
		_corpse(s, H + Vector2(60, 0))
		var prev_prey: bool = false
		var pay_ok: bool = false
		var chew_frames: Dictionary = {}
		for i in 60 * 6:
			g.sim_tick()
			var sw: bool = false
			for e: Dictionary in s.events:
				if e["fx"] == "swallow" and e.get("who", "") == "albi":
					sw = true
			if not s.meal.is_empty() and s.meal["phase"] == "chew":
				chew_frames[str(g.vw.get("body", []))] = true
			if sw:
				var body: Array = g.vw.get("body", ["", -1])
				pay_ok = body[0] == "feed_body" and int(body[1]) == 55 and g.vw.get("prey") == null and prev_prey
			prev_prey = g.vw.get("prey") != null
			s.events.clear()
		check(pay_ok, "%s: frame 55 (prey gone) shows on the confirmed-swallow tick, prey visible the tick before" % ("Quick Chew" if quick else "normal chew"))
		check(chew_frames.size() == 1 and chew_frames.keys()[0].contains("51"), "%s: during chew the existing mouth-entry pose (frame 51) holds; the chew candidate art is not drawn" % ("Quick Chew" if quick else "normal chew"))


func t_pay_once_across_save() -> void:
	var s: RtSim3 = fresh_game()
	s.fl()["next_arrival"] = 999.0
	s.fl()["first_done"] = true
	var b: Dictionary = _corpse(s, H + Vector2(60, 0))
	var bid: int = int(b["id"])
	for i in 60 * 3:
		g.sim_tick()
		s.events.clear()
		if not s.meal.is_empty() and s.meal["phase"] == "chew":
			break
	check(not s.meal.is_empty() and s.meal["phase"] == "chew", "mid-meal (chewing) before saving")
	var path := "user://rt_v3_test/check_midmeal.txt"
	s.save_to(path)
	var s2: RtSim3 = fresh_game()
	s2.load_from(path)
	g._after_load()
	for i in 60 * 4:
		g.sim_tick()
		s2.events.clear()
	var pays: int = (s2.stats["paid_ids"] as Array).count(bid)
	check(pays == 1 and int(s2.stats["bodies_paid"]) == (s2.stats["paid_ids"] as Array).size(), "after save/load mid-chew the corpse pays exactly once")
	# interruption: an enemy in bite reach holds the meal, it resumes, still one payment
	var s3: RtSim3 = fresh_game()
	s3.fl()["next_arrival"] = 999.0
	s3.fl()["first_done"] = true
	var b3: Dictionary = _corpse(s3, H + Vector2(60, 0))
	ticks(30)
	var r: Dictionary = s3.spawn_at("rat", H + Vector2(-80, 0))
	r["hp"] = 6.0
	var held: bool = false
	var ph: String = s3.meal.get("phase", "")
	var tk: int = int(s3.meal.get("tick", 0))
	ticks(3)
	held = int(s3.albi["target"]) >= 0 and s3.meal.get("phase", "") == ph and int(s3.meal.get("tick", 0)) == tk
	ticks(60 * 8)
	check(held and (s3.stats["paid_ids"] as Array).count(int(b3["id"])) == 1, "a bite interrupts (holds) the meal; it resumes and still pays once")


func t_live_effects() -> void:
	var changed: Array = []
	var unchanged: Array = []
	for id: String in RtSim3.new({}, 1).tile_ids():
		var s: RtSim3 = RtSim3.new({}, 1)
		if not bool(s.upg[id]["live"]):
			continue
		for req: String in s.tile(id)["requires"]:
			s.ranks[req] = maxi(1, s.rank(req))
		s.seen["suncabbage"] = true
		s.seen["dewcup"] = true
		s.seen["bulb"] = true
		s.food = 100.0
		var before: String = s.effect_text(id)
		var why: String = s.buy_upgrade(id)
		var after: String = s.effect_text(id)
		if why == "" and before != after:
			changed.append(id)
		else:
			unchanged.append("%s(%s)" % [id, why])
	check(unchanged.is_empty() and changed.size() == 21, "all 21 live tiles change their effect when bought %s" % str(unchanged))
	# a few concrete hooks
	var s2 := RtSim3.new({}, 1)
	s2.food = 100.0
	s2.buy_upgrade("thicken_rind")
	check(s2._albi_damage_from(s2.fl(), {"damage": 2.0}) == 1.0 and s2._albi_damage_from(s2.fl(), {"damage": 1.0}) == 1.0, "Thicken Rind rank 1 blocks 1 per hit, clamped to at least 1 (a 2-damage drain-rat hit lands as 1; a 1-damage rat hit is unchanged)")
	s2.buy_upgrade("fast_germination")
	s2.plant("sprout", H + Vector2(240, 120))
	check(absf(float(s2.fl()["plants"][-1]["grow_time"]) - 7.0) < 0.01, "Fast Germination rank 1: a new seedling wakes in 7 s (was 8)")
	var p0: float = float(s2.arrival_params(s2.fl())["interval"])
	s2.buy_upgrade("spore_attractor")
	check(float(s2.arrival_params(s2.fl())["interval"]) < p0, "Spore Attractor shortens the arrival interval (cap unchanged)")


func t_specialist_gates() -> void:
	var s := RtSim3.new({}, 1)
	s.food = 100.0
	check(s.buy_state("sap_channels")["kind"] == "locked" and s.buy_state("cupped_leaves")["kind"] == "locked" and s.buy_state("quick_nursery")["kind"] == "locked", "Sap Channels / Cupped Leaves / Quick Nursery locked until their specialists exist")
	s.plant("bulb", H + Vector2(0, -130))
	check(s.buy_state("quick_nursery")["kind"] == "ok", "planting a Nursery Bulb unlocks Quick Nursery")


func t_continuous() -> void:
	var s := RtSim3.new({}, 7)
	var overlap := 0
	for i in 60 * 180:
		var alive: int = s.fl()["enemies"].size()
		s.step(1.0 / 60.0)
		for e: Dictionary in s.events:
			if e["fx"] == "arrive" and alive > 0:
				overlap += 1
		s.events.clear()
		if s.phase != "play":
			break
	check(overlap >= 3 and int(s.fl()["wave_no"]) == 0, "continuous arrivals unchanged under RtSim3 (%d overlapping arrivals in 3 min, no waves)" % overlap)
	check(int(s.stats["bodies_paid"]) == (s.stats["paid_ids"] as Array).size() and s.ledger["food_from_prey"] > 0, "every corpse paid once over the run (%d payments)" % int(s.stats["bodies_paid"]))
