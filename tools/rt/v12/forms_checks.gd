extends SceneTree
## 77.81 checks for RtSimForms (shooter / tank / healer evolutions). Headless, sim only:
##   godot --headless --path . -s res://tools/rt/v12/forms_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func quiet(sd: int = 5) -> RtSimForms:
	var s := RtSimForms.new({}, sd, {})
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	s.upkeep_left = 1e9
	s.food = 999
	return s


func put(s: RtSimForms, species: String, nat: Vector2) -> Dictionary:
	var why: String = s.plant("sprout", s.native_to_ground(nat))
	if why != "":
		print("  plant failed: ", why)
		return {}
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	if species == "thorn" or species == "seed" or species == "fan_needle" or species == "sap_lobber" or species == "piercing_burr":
		s._become(s.fl(), c, "needle")
	if species == "bristle" or species == "shield" or species == "anchor":
		s._become(s.fl(), c, "tank")
	if species != "sprout":
		s._become(s.fl(), c, species)
	c["evolve_left"] = 0.0
	return c


func mob(s: RtSimForms, kind: String, nat: Vector2) -> Dictionary:
	var e: Dictionary = s.spawn_at(kind, s.native_to_ground(nat))
	e["wander"] = false
	e["aware"] = true
	return e


func run(s: RtSimForms, secs: float) -> void:
	for i in int(secs / DT):
		s.step(DT)


func _initialize() -> void:
	# ---- evolution tree
	var s := quiet()
	var sp: Dictionary = put(s, "sprout", Vector2(195, 175))
	var ids: Array = s.evolve_options(sp).map(func(o: Dictionary) -> String: return String(o["id"]))
	check(ids.has("mender"), "grown sprout offers Mender Bloom (healer branch)")
	check(ids.has("needle") and String(s.evolve_options(sp).filter(func(o): return o["id"] == "needle")[0]["why"]).contains("Tank"), "Needle still locked behind a Cactus Tank")
	var nd: Dictionary = put(s, "needle", Vector2(200, 150))
	var nids: Array = s.evolve_options(nd).map(func(o: Dictionary) -> String: return String(o["id"]))
	check(nids.has("thorn") and nids.has("seed") and nids.has("fan_needle") and nids.has("sap_lobber") and nids.has("piercing_burr"), "Needle evolves into Thorn / Seed / Fan / Sap / Burr")
	var tk: Dictionary = put(s, "tank", Vector2(260, 150))
	var tids: Array = s.evolve_options(tk).map(func(o: Dictionary) -> String: return String(o["id"]))
	check(tids.has("bristle") and tids.has("shield") and tids.has("anchor") and tids.has("tank_pads"), "Cactus Tank evolves into Bristle / Shield / Anchor (old forms kept)")
	s.sun = 20.0
	check(s.evolve_form(int(nd["id"]), "seed") == "" and String(nd["species"]) == "seed" and s.sun < 20.0, "evolve_form spends energy and becomes the form")

	# ---- shooters: one interval, alternating hands, accuracy, release frame, range
	for spec: Array in [["needle", 0.55], ["thorn", 0.85], ["seed", 0.98]]:
		s = quiet(12)
		s.cfg["dodge"]["enabled"] = false  # measure each shooter's own accuracy, not the pests' live dodge
		s.albi["hp"] = 1e9
		s.albi["max_hp"] = 1e9
		var c: Dictionary = put(s, spec[0], Vector2(200, 166))
		var pc: Dictionary = s.unit_pc(c)
		var shots := 0
		var hits := 0
		var hands: Array = []
		var times: Array = []
		var starts: Dictionary = {}
		var release_ok := true
		for wave in (240 if spec[0] == "needle" else 60):
			var e: Dictionary = mob(s, "rat", Vector2(200 + 40 + (wave % 3) * 6, 166 + (wave % 5) * 4 - 8))
			e["hp"] = 1e9
			e["max_hp"] = 1e9
			e["speed"] = 0.0
			e["base_speed"] = 0.0
			for i in 12:
				s.events.clear()
				s.step(DT)
				for ev: Dictionary in s.events:
					if ev["fx"] == "strike_start" and int(ev["id"]) == int(c["id"]):
						starts[int(ev["no"])] = s.t
					if ev["fx"] == "spit" and int(ev["id"]) == int(c["id"]):
						var st0: float = float(starts.get(int(ev["no"]), -1.0))
						if absf((s.t - st0) - float(s.strike_cfg(spec[0])["release"])) > DT * 1.5:
							release_ok = false
			s.fl()["enemies"].erase(e)
		for r: Dictionary in s.shot_log:
			shots += 1
			hits += 1 if r["hit"] else 0
			hands.append(int(r["hand"]))
			times.append(float(r["t"]))
		var alt := true
		for k in range(1, hands.size()):
			if hands[k] == hands[k - 1]:
				alt = false
		var gaps: Array = []
		for k2 in range(1, times.size()):
			gaps.append(times[k2] - times[k2 - 1])
		var min_gap: float = gaps.min() if not gaps.is_empty() else 0.0
		var acc: float = float(hits) / maxf(1.0, shots)
		print("  %s: shots %d, landed %.2f (target %.2f), min gap %.2f s (cooldown %.2f)" % [spec[0], shots, acc, spec[1], min_gap, float(pc["cooldown"])])
		check(shots >= 3, "%s fires" % spec[0])
		check(alt, "%s alternates left / right hand cannons every shot" % spec[0])
		check(min_gap >= float(pc["cooldown"]) - DT * 2.0, "%s: one shared fire interval (no shot sooner than its cooldown)" % spec[0])
		check(absf(acc - float(spec[1])) < 0.2, "%s accuracy near %.2f" % [spec[0], spec[1]])
		check(release_ok, "%s effect lands on its release frame (%.2f s after commit)" % [spec[0], float(s.strike_cfg(spec[0])["release"])])
	check(abs(float(quiet().strike_cfg("needle")["release"]) - 0.14) < 0.0001, "Needle release frame unchanged (0.14 s)")
	# Seed reaches what Thorn cannot
	s = quiet()
	var seed: Dictionary = put(s, "seed", Vector2(185, 150))
	var thorn: Dictionary = put(s, "thorn", Vector2(185, 185))
	var far: Dictionary = mob(s, "rat", Vector2(300, 175))
	far["speed"] = 0.0
	far["base_speed"] = 0.0
	run(s, 4.0)
	var by: Array = s.shot_log.map(func(r: Dictionary) -> String: return String(r["species"]))
	check(by.has("seed") and not by.has("thorn"), "Seed hits at very long range; Thorn can't reach that far")

	# ---- specialists
	s = quiet()
	var fan: Dictionary = put(s, "fan_needle", Vector2(200, 166))
	for k in 3:
		var e2: Dictionary = mob(s, "rat", Vector2(230, 150 + k * 16))
		e2["speed"] = 0.0
		e2["base_speed"] = 0.0
		e2["hp"] = 99.0
	run(s, 1.5)
	var fan_targets: Dictionary = {}
	for r2: Dictionary in s.shot_log:
		pass
	for sh_ev in s.shot_log:
		pass
	var hurt3 := 0
	for e3: Dictionary in s.fl()["enemies"]:
		if float(e3["hp"]) < 99.0:
			hurt3 += 1
	check(hurt3 >= 2, "Fan Needle volley hits several pests in a close group (%d of 3)" % hurt3)
	s = quiet()
	put(s, "sap_lobber", Vector2(200, 166))
	var a1: Dictionary = mob(s, "rat", Vector2(260, 166))
	var a2: Dictionary = mob(s, "rat", Vector2(266, 174))
	for e4: Dictionary in [a1, a2]:
		e4["hp"] = 99.0
	run(s, 2.5)
	check(float(a1.get("sap", 0.0)) > 0.0 or bool(a1.get("slowed", false)), "Sap Lobber's splash slows the target")
	check(float(a2["hp"]) < 99.0, "Sap splash also hits the pest next to it")
	s = quiet()
	s.cfg["dodge"]["enabled"] = false
	put(s, "piercing_burr", Vector2(180, 140))
	var lane: Array = []
	for k in 3:
		var e5: Dictionary = mob(s, "rat", Vector2(195 + k * 15, 140))
		e5["hp"] = 99.0
		e5["speed"] = 0.0
		e5["base_speed"] = 0.0
		lane.append(e5)
	var off: Dictionary = mob(s, "rat", Vector2(205, 200))
	off["hp"] = 99.0
	off["speed"] = 0.0
	off["base_speed"] = 0.0
	run(s, 0.6)
	var lane_hit := lane.filter(func(e: Dictionary) -> bool: return float(e["hp"]) < 99.0).size()
	check(lane_hit == 3 and float(off["hp"]) >= 99.0, "Piercing Burr hits every pest lined up in its lane, not the one off-lane (%d / 3)" % lane_hit)

	# ---- tanks
	s = quiet()
	s.albi["hp"] = 1e9
	var br: Dictionary = put(s, "bristle", Vector2(240, 140))
	var biter: Dictionary = mob(s, "roach", Vector2(260, 140))
	biter["hp"] = 99.0
	run(s, 4.0)
	check(float(biter["hp"]) < 99.0 - 0.4 * 2, "Bristle returns thorns damage to its biter (roach hp %.1f)" % float(biter["hp"]))
	s = quiet()
	s.albi["hp"] = 1e9
	s.cfg["plants"]["shield"]["taunt"] = false  # test only: so the roach keeps biting the ally, not the Shield
	var sh: Dictionary = put(s, "shield", Vector2(230, 200))
	var ally: Dictionary = put(s, "thorn", Vector2(250, 205))
	ally["max_hp"] = 100.0
	ally["hp"] = 100.0
	var shp0: float = float(sh["hp"])
	var r1: Dictionary = mob(s, "roach", Vector2(262, 214))
	r1["hp"] = 1e9
	r1["tgt"] = {"kind": "plant", "pos": ally["pos"], "radius": float(s.cfg["creep"]["footprint"]), "id": ally["id"], "end": "only"}
	run(s, 5.0)
	var bites_on_ally: float = 100.0 - float(ally["hp"])
	check(int(sh.get("ward", -1)) == int(ally["id"]), "Shield wards the nearby ally being bitten")
	check(float(sh["hp"]) < shp0 and bites_on_ally > 0.0, "Shield takes a share of the ally's bites (ally lost %.1f, shield lost %.1f)" % [bites_on_ally, shp0 - float(sh["hp"])])
	s = quiet()
	s.albi["hp"] = 1e9
	var an: Dictionary = put(s, "anchor", Vector2(265, 135))
	var tkn: Dictionary = put(s, "tank", Vector2(265, 200))
	tkn["max_hp"] = 100.0
	tkn["hp"] = 100.0
	an["max_hp"] = 100.0
	an["hp"] = 100.0
	var ra: Dictionary = mob(s, "drain_rat", Vector2(282, 135))
	var rb: Dictionary = mob(s, "drain_rat", Vector2(282, 200))
	for e6: Dictionary in [ra, rb]:
		e6["hp"] = 1e9
	ra["tgt"] = {"kind": "plant", "pos": an["pos"], "radius": float(s.cfg["creep"]["footprint"]), "id": an["id"], "end": "only"}
	rb["tgt"] = {"kind": "plant", "pos": tkn["pos"], "radius": float(s.cfg["creep"]["footprint"]), "id": tkn["id"], "end": "only"}
	run(s, 6.0)
	var lost_a: float = 100.0 - float(an["hp"])
	var lost_t: float = 100.0 - float(tkn["hp"])
	check(lost_a > 0.0 and lost_a < lost_t * 0.8, "Anchor shrugs off part of each bite (Anchor lost %.1f vs Cactus Tank %.1f)" % [lost_a, lost_t])
	check(bool(ra.get("slowed", false)), "Anchor roots pests next to it (slowed)")
	check(float(s.pc_of("anchor")["hp"]) >= float(s.pc_of("bristle")["hp"]) and float(s.pc_of("anchor")["hp"]) >= float(s.pc_of("shield")["hp"]), "Anchor is the toughest plant")

	# ---- healer
	s = quiet()
	var m: Dictionary = put(s, "mender", Vector2(200, 166))
	var p1: Dictionary = put(s, "thorn", Vector2(205, 140))
	var p2: Dictionary = put(s, "tank", Vector2(215, 195))
	run(s, 5.0)
	check(s.heal_log.filter(func(r): return r["what"] == "cast").is_empty() and s.mender_state(m) == "ready", "Mender waits with its charge while everyone nearby is healthy")
	p1["hp"] = float(p1["max_hp"]) * 0.5
	p2["hp"] = float(p2["max_hp"]) * 0.3
	var hp1: float = float(p1["hp"])
	var hp2: float = float(p2["hp"])
	run(s, 0.2)
	var casts: Array = s.heal_log.filter(func(r): return r["what"] == "cast")
	check(casts.size() == 1 and int(casts[0]["target"]) == int(p2["id"]), "Mender casts on the lowest-% ally (Cactus Tank at 30%)")
	check(float(p2["hp"]) == hp2, "No heal before the release frame")
	run(s, 0.3)
	var rel: Array = s.heal_log.filter(func(r): return r["what"] == "release")
	check(rel.size() == 1 and absf(float(rel[0]["t"]) - float(casts[0]["t"]) - float(s.pc_of("mender")["release"])) < DT * 1.5, "Heal lands once on the release frame")
	check(absf(float(p2["hp"]) - (hp2 + float(s.pc_of("mender")["heal_hp"]))) < 0.001 and float(p1["hp"]) == hp1, "Exactly heal_hp to that one ally, nobody else")
	run(s, float(s.pc_of("mender")["recharge"]) - 1.0)
	check(s.heal_log.filter(func(r): return r["what"] == "cast").size() == 1 and s.mender_state(m) == "recharging", "While recharging it does not cast again (Thorn still wounded)")
	run(s, 2.0)
	var casts2: Array = s.heal_log.filter(func(r): return r["what"] == "cast")
	check(casts2.size() == 2 and float(casts2[1]["t"]) - float(casts2[0]["t"]) >= float(s.pc_of("mender")["recharge"]) + float(s.pc_of("mender")["cast_length"]) - DT * 2.0, "Casts again only after the charge returns (%.1f s later)" % (float(casts2[-1]["t"]) - float(casts2[0]["t"])))
	# Nature Heal still there
	s.mana = 10.0
	p1["hp"] = 1.0
	check(s.nature_heal() == "", "Player Nature Heal still works alongside the Mender")
	# ---- 77.82 Calm Leaves + Cuteness
	s = quiet()
	var tk2: Dictionary = put(s, "tank", Vector2(262, 140))
	var tk3: Dictionary = put(s, "tank", Vector2(262, 192))
	var roach: Dictionary = mob(s, "roach", Vector2(300, 162))
	check(int(s._choose_target(s.fl(), roach).get("id", -1)) == int(tk2["id"]), "rank 0: the roach goes for the nearer of two taunting tanks (existing rule)")
	for i in 5:
		check(s.buy_calm(int(tk2["id"])) == "", "Calm Leaves rank %d bought" % (i + 1))
	check(s.buy_calm(int(tk2["id"])) != "", "Calm Leaves stops at max rank")
	check(int(s._choose_target(s.fl(), roach).get("id", -1)) == int(tk3["id"]), "with Calm Leaves 5 that tank is passed over for the other one")
	s = quiet()
	var sp2: Dictionary = put(s, "thorn", Vector2(262, 150))
	var roach2: Dictionary = mob(s, "roach", Vector2(290, 150))
	check(int(s._choose_target(s.fl(), roach2).get("id", -1)) == int(sp2["id"]), "rank 0 Cuteness: the roach prefers the plant next to it")
	var r0: float = s.attraction_radius()
	var costs: Array = []
	s.food = 1e6
	for i in 12:
		costs.append(s.cuteness_cost())
		s.buy_cuteness()
	check(String(s._choose_target(s.fl(), roach2).get("kind", "")) == "heart", "Cuteness 12: Albi out-pulls that plant")
	check(s.attraction_radius() > r0 + 200.0, "Cuteness widens Albi's lure range (%.0f -> %.0f)" % [r0, s.attraction_radius()])
	check(costs[-1] > costs[0] * 10 and s.cuteness == 12, "Cuteness has no max rank; its cost keeps growing (%s)" % str(costs))
	# ---- 77.83 Mukbang Mode
	s = quiet(31)
	s.albi["hp"] = 1e9
	s.albi["max_hp"] = 1e9
	s.fl()["bulb_slots"] = int(s.fl()["bulb_slots"]) + 6
	var nest: Dictionary = put(s, "ant_nursery", Vector2(205, 150))   # its creep reaches the west clump
	put(s, "anchor", Vector2(285, 150))                                # its creep reaches the east clump
	check(s.start_mukbang() != "", "Mukbang refused while the meter is empty")
	var spots: Array = []
	for cpos: Vector2 in [Vector2(176, 168), Vector2(306, 168), Vector2(240, 224)]:   # one clump at the edge of each vine's reach
		for k in 4:
			spots.append(cpos + Vector2((k % 2) * 14 - 7, (k / 2) * 10 - 5))
	for k in 12:
		var ek: Dictionary = mob(s, "rat", spots[k])
		s._hurt(s.fl(), ek, 999.0, "test")
	for k in 3:   # far bodies on the nursery's creep, out of vine reach: the ants' job
		s._kill(s.fl(), mob(s, "rat", Vector2(150 + k * 6, 118)), "test")
	run(s, 0.1)
	check(s.muk_meter >= 0.95, "12 kills fill the Mukbang meter (%.0f%%)" % (s.muk_meter * 100.0))
	s.muk_meter = 1.0
	var vc0: int = s.vine_capacity()
	check(s.start_mukbang() == "" and s.mukbang_on(), "M triggers Mukbang Mode when the meter is full")
	check(s.vine_capacity() == 3 and vc0 < 3, "all 3 root vines work in Mukbang Mode (normally %d)" % vc0)
	var max_flight := 0
	var max_stack := 0
	for i in int(14.0 / DT):
		s.step(DT)
		max_flight = maxi(max_flight, s.bundle_count())
		for fe: Dictionary in s.fetches:
			max_stack = maxi(max_stack, 1 + (fe.get("riders", []) as Array).size())
	print("  mukbang: max bodies on the vines %d, max per vine %d, bodies left %d, sweeps %s" % [max_flight, max_stack, s.fl()["bodies"].size(), str(s.muk_log.filter(func(r): return r["what"] == "sweep").map(func(r): return r["bundle"]))])
	check(max_stack == 3, "each vine drags up to 3 bodies at once")
	check(max_flight >= 8, "up to 9 bodies on the three vines together (peak %d)" % max_flight)
	run(s, 10.0)
	run(s, 20.0)
	check(s.fl()["bodies"].is_empty(), "every body gets eaten, the far ones after the ants bring them in")
	check(not s.mukbang_on() and s.vine_capacity() == vc0, "the mode ends and vine capacity returns to normal")
	var drops: Array = s.ant_log.filter(func(r): return r["what"] == "drop")
	print("  ants: %d bred, %d bodies dropped at the vines' edge" % [s.ants.size(), drops.size()])
	check(s.ants.size() == 3 and drops.size() >= 1, "Ant Nursery ants haul far bodies in over creep and drop them at the edge of vine reach")
	check(s.vine_range() < 1e9, "Mukbang keeps the vines' normal reach (not map-wide)")
	# ---- 77.85 upgrade overhaul
	s = quiet(41)
	var long_ok := 0
	var tot := 0
	for id: String in s.upg.keys():
		if id.begins_with("_") or not (s.upg[id] is Dictionary) or not s.upg[id].has("max"):
			continue
		tot += 1
		if int(s.upg[id]["max"]) >= 50:
			long_ok += 1
	print("  upgrades with 50+ ranks: %d of %d" % [long_ok, tot])
	check(long_ok >= 40, "most upgrades now run 50-100 ranks")
	var lc: Array = s.upg["upkeep_efficiency"]["costs"]
	check(int(lc[0]) <= 3 and int(lc[-1]) > int(lc[0]) * 20, "costs start low and scale up (Lean Roots %d -> %d over %d ranks)" % [lc[0], lc[-1], lc.size()])
	var lv: Array = s.upg["upkeep_efficiency"]["values"]
	check(float(lv[1]) < 1.0 and float(lv[-1]) <= 0.31 and float(lv[1]) - float(lv[2]) > float(lv[-2]) - float(lv[-1]), "values ease toward the cap (diminishing returns)")
	check(s.vine_range() <= 61.0 and float(s.cfg["rootvine"]["range_by_rank"][-1]) == 300.0, "Snatch Range has 60 ranks up to 300 px, no map-wide rank")
	var newt: Array = ["photosynthesis", "slow_metabolism", "self_sufficient", "sleepy_gardens", "light_sleep", "sun_catchers", "mender_dew", "colony", "mukbang_feast"]
	check(newt.all(func(i): return s.upg.has(i) and s.tile(i).size() > 0), "new maintenance, form and Feast tracks are on the grid")
	# sunlight pays upkeep
	s = quiet(43)
	s.upkeep_left = 0.01
	for k in 4:
		var cc: Dictionary = put(s, "tank", Vector2(200 + (k % 2) * 60, 140 + (k / 2) * 55))
	s.food = 0.0
	s.sun = 20.0
	var bill: int = s.upkeep_total()
	s.step(DT)
	check(bill > 0 and s.food == 0.0 and s.sun < 20.0 and s.fl()["plants"].all(func(c): return not s.is_dormant(c)), "sunlight pays the upkeep bill (%d Morsels) with no Morsels banked; sun %.1f left" % [bill, s.sun])
	s.food = 999.0
	s.ranks["photosynthesis"] = 59
	s._apply_upgrades(false)
	check(float(s.cfg["upkeep"]["sun_value"]) > 7.5, "Photosynthesis raises how much upkeep each sunlight covers")
	s.ranks["self_sufficient"] = 40
	s._apply_upgrades(false)
	check(s.upkeep_total() < bill, "Self-Sufficient makes the oldest plants on a floor free (%d -> %d)" % [bill, s.upkeep_total()])
	var before: float = s.food
	check(s.buy_upgrade("slow_metabolism") == "" and float(s.cfg["upkeep"]["period"]) > 30.0, "buying Slow Metabolism lengthens the upkeep period (%.1f s)" % float(s.cfg["upkeep"]["period"]))
	print("forms_checks: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
