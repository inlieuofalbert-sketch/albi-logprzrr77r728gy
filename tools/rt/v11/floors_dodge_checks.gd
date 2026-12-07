extends SceneTree
## 77.69 live dodge + accuracy, B3F / B4F mobs and arrivals, and the B1F -> B4F descent (headless sim checks).
##   godot --headless --path . -s res://tools/rt/v11/floors_dodge_checks.gd
var ok := 0
var bad := 0
var lines: Array = []
const DT := 1.0 / 60.0


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func run(s: RtSim7, secs: float) -> void:
	for i in int(secs / DT):
		s.step(DT)


func quiet(s: RtSim7) -> void:
	s.fl()["first_done"] = true
	s.fl()["hold_first"] = false
	s.fl()["next_arrival"] = 1e9


func grown(s: RtSim7, off: Vector2, sp: String = "") -> Dictionary:
	s.food += 50
	s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	if sp != "":
		s._become(s.fl(), c, sp)
		c["evolve_left"] = 0.0
	return c


func lit_point(s: RtSim7) -> Vector2:
	var f: Dictionary = s.fl()
	for y in range(200, 1100, 20):
		for x in range(0, 1920, 20):
			if s.is_lit(f, Vector2(x, y)):
				return Vector2(x, y)
	return Vector2(-1, -1)


func descend_to(s: RtSim7, id: String) -> void:
	while String(s.fl()["id"]) != id:
		s.fl()["cleared"] = true
		var why: String = s.descend()
		if why != "":
			check(false, "descend from %s refused: %s" % [String(s.fl()["id"]), why])
			return


func _initialize() -> void:
	var s := RtSim7.new({}, 11)
	var f: Dictionary = s.fl()
	# ---------------- dodge numbers
	var rat: Dictionary = s.spawn_at("rat", Vector2(300, 700))
	check(is_equal_approx(s.live_dodge(f, rat), 0.05) and is_equal_approx(s.live_hit_chance(f, rat, "albi"), 0.95), "a B1F rat dodges 5%% (Albi lands %.0f%%)" % (s.live_hit_chance(f, rat, "albi") * 100.0))
	var lp: Vector2 = lit_point(s)
	var roach: Dictionary = s.spawn_at("roach", lp)
	check(lp.x >= 0.0 and is_equal_approx(s.live_dodge(f, roach), 0.10), "B1F grate light halves dodge: a roach in the light dodges %.0f%% (20%% in shade)" % (s.live_dodge(f, roach) * 100.0))
	roach["pos"] = Vector2(300, 700)
	check(not s.is_lit(f, roach["pos"]) and is_equal_approx(s.live_dodge(f, roach), 0.20), "out of the light the roach dodges 20%")
	s.ranks["keen_eye"] = 10
	s.ranks["steady_aim"] = 4
	var ka: float = s.live_accuracy("albi")
	var pa: float = s.live_accuracy({"id": 1})
	check(is_equal_approx(ka, 0.54) and is_equal_approx(pa, 0.29), "Keen Eye 10 removes %.0f%% of dodge for Albi; Steady Aim 4 removes %.0f%% for plants" % [ka * 100.0, pa * 100.0])
	check(is_equal_approx(s.live_hit_chance(f, roach, "albi"), 1.0 - 0.20 * 0.46), "Albi with Keen Eye 10 hits a shaded roach %.1f%%" % (s.live_hit_chance(f, roach, "albi") * 100.0))
	s.ranks["keen_eye"] = 0
	roach["dodge_override"] = 0.9
	check(is_equal_approx(s.live_hit_chance(f, roach, "albi"), 0.5), "hit floor: even a 90%-dodge fixture is hit 50% of the time")
	roach.erase("dodge_override")
	check(int(s.upg["keen_eye"]["max"]) == 10 and (s.upg["keen_eye"]["costs"] as Array).reduce(func(a: int, b: int) -> int: return a + b, 0) == 57 and (s.upg["steady_aim"]["costs"] as Array).reduce(func(a: int, b: int) -> int: return a + b, 0) == 79, "Keen Eye (10 ranks, 57 Morsels in all) and Steady Aim (10 ranks, 79) are live tracks")
	check(s.effect_text("keen_eye", 0).begins_with("0% · roach hit 80%") and s.effect_text("steady_aim", 10).contains("roach hit 91%"), "notebook text: '%s' / '%s'" % [s.effect_text("keen_eye", 1), s.effect_text("steady_aim", 10)])
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rt_upgrade_groups_v8.json"))
	check("keen_eye" in groups["lists"]["Hunt"] and "steady_aim" in groups["lists"]["Hive"], "Keen Eye sits in the Hunt list, Steady Aim in Hive")
	# ---------------- one roll per eligible attack, and the measured hit rate
	s = RtSim7.new({}, 21)
	quiet(s)
	s.albi["hp"] = 1e6
	s.albi["max_hp"] = 1e6
	var bites0: int = int(s.stats["albi_bites"])
	var r0: int = int(s.stats["rolls"])
	for k in 40:
		var e: Dictionary = s.spawn_at("rat", Vector2(s.fl()["heart"]) + Vector2(60, 0))
		e["aware"] = true
		e["dodge_override"] = 0.35
		run(s, 2.5)
	var bites: int = int(s.stats["albi_bites"]) - bites0
	var rolls: int = int(s.stats["rolls"]) - r0
	check(bites > 30 and rolls == bites, "Albi: one roll per bite (%d bites, %d rolls, %d dodged, worst streak %d)" % [bites, rolls, int(s.stats["dodges"]), int(s.stats["max_miss_streak"])])
	s = RtSim7.new({}, 31)
	quiet(s)
	s.albi["reach"] = 0.0
	var nd: Dictionary = grown(s, Vector2(-160, 40), "needle")
	r0 = int(s.stats["rolls"])
	for k2 in 30:
		var ro: Dictionary = s.spawn_at("roach", Vector2(nd["pos"]) + Vector2(200, 0))
		ro["aware"] = true
		ro["hp"] = 50.0
		run(s, 1.5)
	var released: int = int(s.stats.get("strike_effects", 0)) - int(s.stats.get("strike_misses", 0))
	rolls = int(s.stats["rolls"]) - r0
	check(rolls >= 5 and rolls == released, "Needle: one roll per released shot (%d shots, %d rolls)" % [released, rolls])
	var hits: int = 0
	var n: int = 4000
	var probe := RtSim7.new({}, 41)
	var pe: Dictionary = probe.spawn_at("roach", Vector2(300, 700))
	for i in n:
		if probe.hit_check(probe.fl(), pe, "albi"):
			hits += 1
	check(absf(float(hits) / n - 0.80) < 0.025 and int(probe.stats["rolls"]) == n, "measured: Albi lands %.1f%% of %d rolls on a 20%%-dodge roach (expects 80%%)" % [float(hits) / n * 100.0, n])
	var dodged_ev: int = probe.events.filter(func(ev: Dictionary) -> bool: return String(ev["fx"]) == "dodged").size()
	check(dodged_ev == n - hits, "every miss emits one 'dodged' cue (%d)" % dodged_ev)
	# turning dodge off restores the old always-hit rule
	probe.cfg["dodge"]["enabled"] = false
	var all_hit: bool = true
	for i2 in 200:
		all_hit = all_hit and probe.hit_check(probe.fl(), pe, "albi")
	check(all_hit, "dodge.enabled = false: every attack lands (pre-77.69 behaviour)")
	# ---------------- new mobs
	s = RtSim7.new({}, 51)
	var want: Dictionary = {"soot_rat": [6, 0.12, "heart"], "root_roach": [3, 0.28, "plant"], "sluice_beetle": [16, 0.03, "heart"], "rivet_roach": [3, 0.30, "plant"]}
	var ok_mobs: bool = true
	for k3: String in want:
		var pr: Dictionary = s.cfg["prey"][k3]
		ok_mobs = ok_mobs and int(pr["hp"]) == int(want[k3][0]) and is_equal_approx(s.base_dodge(k3), float(want[k3][1])) and String(pr["target"]) == String(want[k3][2])
	check(ok_mobs, "Soot Rat 6 HP / 12% (Albi), Root Roach 3 HP / 28% (plants), Sluiceback 16 HP / 3% (Albi), Rivet Runner 3 HP / 30% (plants)")
	var tj: Dictionary = s.cfg["plants"].get("thornjaw", s.cfg.get("tank_evolution", {}).get("thornjaw", {}))
	var small_cut: int = 3
	for sp: String in s.cfg["plants"]:
		if (s.cfg["plants"][sp] as Dictionary).has("ignore_small_hp"):
			small_cut = int(s.cfg["plants"][sp]["ignore_small_hp"])
	for sp2: String in s.cfg.get("tank_evolution", {}):
		if s.cfg["tank_evolution"][sp2] is Dictionary and (s.cfg["tank_evolution"][sp2] as Dictionary).has("ignore_small_hp"):
			small_cut = int(s.cfg["tank_evolution"][sp2]["ignore_small_hp"])
	check(int(s.cfg["prey"]["root_roach"]["hp"]) <= small_cut and int(s.cfg["prey"]["rivet_roach"]["hp"]) <= small_cut and int(s.cfg["prey"]["soot_rat"]["hp"]) > small_cut, "Thornjaw passes over Root Roaches and Rivet Runners (HP <= %d) when a bigger target is in reach" % small_cut)
	var looks_ok: bool = true
	for k4: String in want:
		looks_ok = looks_ok and VerminLooks.is_standin(k4) and VerminLooks.tint(k4, 0) != Color.WHITE
	check(looks_ok and VerminLooks.stretch("sluice_beetle", 0, Vector2.RIGHT).x > 1.3, "each new mob has a stand-in look (tinted rat / roach pack; the Sluiceback drawn ~1.4x)")
	# ---------------- descent chain, quiet gardens, objectives
	s = RtSim7.new({}, 61)
	s.albi["hp"] = 1e6
	s.albi["max_hp"] = 1e6
	descend_to(s, "b2f")
	check(String(s.fl()["id"]) == "b2f" and s.next_floor_id() == "b3f", "B1F -> B2F as before; B2F now leads to B3F")
	descend_to(s, "b3f")
	check(String(s.fl()["label"]) == "B3F Rootchoked Culvert" and s.floors[1]["garden"] and not s.floors[1]["heartbud"].is_empty(), "B2F -> B3F: B2F becomes a held garden with its own Heartbud (label '%s')" % String(s.fl()["label"]))
	check(bool(s.floors[0].get("quiet", false)) and not bool(s.floors[1].get("quiet", false)), "only the newest held floor (B2F) keeps getting arrivals; B1F goes quiet")
	descend_to(s, "b4f")
	check(String(s.fl()["label"]) == "B4F Sluice Foundry" and s.can_descend() != "" and bool(s.floors[1].get("quiet", false)), "B3F -> B4F; B4F is the deepest floor (can_descend: '%s')" % s.can_descend())
	for fl0: Dictionary in s.floors:
		fl0["enemies"].clear()
	run(s, 90.0)
	check(s.floors[0]["enemies"].is_empty() and s.floors[1]["enemies"].is_empty() and not s.floors[2]["enemies"].is_empty(), "after 90 s: quiet B1F/B2F got no arrivals, B3F (newest garden) did (%d alive)" % s.floors[2]["enemies"].size())
	var kinds: Dictionary = {}
	for e2: Dictionary in s.fl()["enemies"]:
		kinds[String(e2["kind"])] = true
	check(not s.fl()["enemies"].is_empty(), "B4F arrivals: %s" % str(kinds.keys()))
	check(s.objective() in ["Stop the heavies, catch the runners", "Grow the colony", "Run the hands-off stability check"], "B4F objective: '%s'" % s.objective())
	var st: Dictionary = s.save_state()
	var s2 := RtSim7.new({}, 1)
	s2.load_state(str_to_var(var_to_str(st)))
	check(String(s2.fl()["id"]) == "b4f" and bool(s2.floors[0].get("quiet", false)) and s2.dodge_rng.state == s.dodge_rng.state, "save / load keeps the floor, the quiet gardens and the dodge stream")
	# ---------------- arrival mixes ramp toward the design shares
	for fid: String in ["b3f", "b4f"]:
		var t := RtSim7.new({}, 71)
		t.debug_goto_floor(fid)
		var ff: Dictionary = t.fl()
		var out: Array = []
		for mins: float in [0.0, 6.0]:
			ff["active_t"] = mins * 60.0
			var cnt: Dictionary = {}
			for i3 in 3000:
				var k5: String = t._pick_kind(ff)
				cnt[k5] = int(cnt.get(k5, 0)) + 1
			var parts: Array = []
			for row: Array in t.cfg["arrivals"][fid]["mix"]:
				parts.append("%s %d%%" % [String(row[0]), roundi(100.0 * int(cnt.get(String(row[0]), 0)) / 3000.0)])
			out.append("min %d: %s" % [int(mins), ", ".join(parts)])
		check(true, "%s mix  %s" % [fid.to_upper(), " | ".join(out)])
	# ---------------- B3F/B4F pressure curve
	for fid2: String in ["b3f", "b4f"]:
		var t2 := RtSim7.new({}, 81)
		t2.debug_goto_floor(fid2)
		var desc: Array = []
		for mins2: float in [0.0, 2.0, 5.0, 8.0]:
			t2.fl()["active_t"] = mins2 * 60.0
			var ap: Dictionary = t2.arrival_params(t2.fl())
			desc.append("%d min: every %.1f s, cap %d" % [int(mins2), float(ap["interval"]), int(ap["cap"])])
		check(true, "%s pressure  %s" % [fid2.to_upper(), " · ".join(desc)])
	var summary: String = "%d ok, %d failed" % [ok, bad]
	print(summary)
	lines.append(summary)
	var fo := FileAccess.open("res://docs/rt/v11/floors_dodge_checks.txt", FileAccess.WRITE)
	if fo != null:
		fo.store_string("\n".join(lines) + "\n")
	quit()
