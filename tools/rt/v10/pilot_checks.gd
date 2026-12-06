extends SceneTree
## 77.67 progression pilot: sim checks (headless, no rendering). Phase A growth / curves / opening cap, phase B
## dodge rolls, phase C crosspaths, save / reload, rank-100 fixture.
##   godot --headless --path . -s res://tools/rt/v10/pilot_checks.gd   -> user://pilot_checks.txt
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


func run(s: RtSimPilot, secs: float) -> void:
	for i in int(secs / DT):
		s.step(DT)


func quiet(s: RtSimPilot) -> void:
	s.fl()["first_done"] = true
	s.fl()["hold_first"] = false
	s.fl()["next_arrival"] = 1e9


func grown_sprout(s: RtSimPilot, off: Vector2) -> Dictionary:
	s.food += 50
	s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	return c


func _initialize() -> void:
	var live := RtSim7.new({}, 11)
	var s := RtSimPilot.new({}, 11)
	# ---------------- phase A: anchors and long curves
	var same: bool = true
	for id: String in ["sharpen_bite", "deep_core"]:
		for r in 4:
			same = same and live.effect_text(id, r) == s.effect_text(id, r)
		for r2 in 3:
			same = same and int(live.upg[id]["costs"][r2]) == int(s.upg[id]["costs"][r2])
	check(same, "Sharpen Bite and Deep Core ranks 1-3 keep the live effects and prices (bite %s, HP %s)" % [s.effect_text("sharpen_bite", 3), s.effect_text("deep_core", 3)])
	check(int(s.upg["sharpen_bite"]["max"]) == 100 and int(s.upg["deep_core"]["max"]) == 100 and int(s.upg["sharpen_bite"]["costs"][3]) >= int(s.upg["sharpen_bite"]["costs"][2]), "both run to rank 100; rank 4 never costs less than rank 3 (%d -> %d)" % [int(s.upg["sharpen_bite"]["costs"][2]), int(s.upg["sharpen_bite"]["costs"][3])])
	check(int(s.upg["digestion_speed"]["max"]) == int(live.upg["digestion_speed"]["max"]) and str(s.upg["digestion_speed"]["values"]) == str(live.upg["digestion_speed"]["values"]), "Digestion Speed keeps its live 4 ranks")
	# ---------------- phase A: growth stages, Young half damage, maturity gates
	s = RtSimPilot.new({}, 22)
	quiet(s)
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-150, 60))
	var c: Dictionary = s.fl()["plants"][-1]
	check(is_equal_approx(float(c["grow_time"]), 150.0), "a new Sproutling takes 150 s (snapshot %.0f s)" % float(c["grow_time"]))
	run(s, 30.0)
	check(s.growth_label(c).begins_with("SEED · 2:00"), "seed stage shows time left: '%s'" % s.growth_label(c))
	run(s, 15.0)
	check(s.growth_label(c).begins_with("SPROUT"), "37.5 s+ is the Sprout stage: '%s'" % s.growth_label(c))
	check(s.upkeep_of(c) == 0 and not s.charged(c), "no upkeep while growing")
	check(not s.evolve_options(c).any(func(o: Dictionary) -> bool: return String(o.get("why", "")) == ""), "no evolution while growing")
	s.albi["reach"] = 0.0  # only the Sproutling bites in this check
	run(s, 47.0)  # 92 s: Young
	check(s.growth_label(c).begins_with("YOUNG"), "90 s+ is Young: '%s'" % s.growth_label(c))
	var r: Dictionary = s.spawn_at("rat", Vector2(c["pos"]) + Vector2(40, 0))
	r["hp"] = 50.0
	r["max_hp"] = 50.0
	r["aware"] = true
	r["dodge_override"] = 0.0
	var hp0: float = 50.0
	run(s, 3.0)
	var dealt: float = hp0 - float(r["hp"])
	var full: float = float(s.cfg["plants"]["sprout"]["damage"])
	check(dealt > 0.0 and absf(dealt / (full * 0.5) - roundf(dealt / (full * 0.5))) < 0.001 and dealt <= 0.5 * full * 4 + 0.001, "a Young Sproutling bites at half damage (%.2f dealt in 3 s, full bite %.2f)" % [dealt, full])
	s.fl()["enemies"].clear()
	run(s, 60.0)
	check(float(c["grow"]) >= 1.0 and s.first_mature_t > 0.0 and absf(s.first_mature_t - 150.0) < 1.0, "it matures at 150 s (%.1f)" % s.first_mature_t)
	check(s.charged(c), "upkeep starts at maturity")
	# ---------------- phase A: Fast Germination snapshot, never reverses progress
	s = RtSimPilot.new({}, 33)
	quiet(s)
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-150, 60))
	var c1: Dictionary = s.fl()["plants"][-1]
	run(s, 60.0)
	var g1: float = float(c1["grow"])
	s.food = 500
	for i in 10:
		s.buy_upgrade("fast_germination")
	check(is_equal_approx(float(c1["grow_time"]), 150.0) and is_equal_approx(float(c1["grow"]), g1), "Fast Germination never changes a planted seed's time or progress (%.0f s, %.2f)" % [float(c1["grow_time"]), float(c1["grow"])])
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(150, 60))
	var c2: Dictionary = s.fl()["plants"][-1]
	check(float(c2["grow_time"]) < 150.0 and float(c2["grow_time"]) >= 120.0, "a seed planted after 10 ranks grows in %.1f s (floor 120)" % float(c2["grow_time"]))
	s.food = 1e6
	for i2 in 200:
		s.buy_upgrade("fast_germination")
	check(s.rank("fast_germination") == 100 and float(s.cfg["plants"]["sprout"]["grow_time"]) >= 120.0, "rank 100 stops at the cap (%d) and 120 s floor (%.1f)" % [s.rank("fast_germination"), float(s.cfg["plants"]["sprout"]["grow_time"])])
	# ---------------- phase A: growth timer through save / reload, pause and speed
	s = RtSimPilot.new({}, 44)
	quiet(s)
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-150, 60))
	var cg: Dictionary = s.fl()["plants"][-1]
	run(s, 75.0)
	var lab: String = s.growth_label(cg)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://pilot_test"))
	s.save_to("user://pilot_test/grow.tres")
	var s2 := RtSimPilot.new({}, 44)
	s2.load_from("user://pilot_test/grow.tres")
	var cg2: Dictionary = s2.plant_anywhere(int(cg["id"]))
	check(not cg2.is_empty() and s2.growth_label(cg2) == lab and is_equal_approx(float(cg2["grow"]), float(cg["grow"])), "growth round-trips through save / reload ('%s' -> '%s')" % [lab, s2.growth_label(cg2) if not cg2.is_empty() else "?"])
	var gq: float = float(cg2["grow"])
	for i3 in 120:
		s2.step(0.0)  # paused: the game doesn't step the sim
	check(is_equal_approx(float(cg2["grow"]), gq), "no growth while paused")
	for i4 in 60:
		s2.step(DT * 4.0)  # x4: the sim steps 4x the time per frame
	check(absf(float(cg2["grow"]) - gq - 4.0 / 150.0) < 0.002, "x4 speed grows 4 s per real second (%.4f)" % (float(cg2["grow"]) - gq))
	# ---------------- phase A: opening cap
	s = RtSimPilot.new({}, 55)
	s.albi["hp"] = 1e6
	s.albi["max_hp"] = 1e6  # keep the run alive: active time stops when Albi is gone
	var caps: Array = []
	for sec in 260:
		run(s, 1.0)
		caps.append(int(s.arrival_params(s.fl())["cap"]))
	check(int(caps[100]) == 2 and int(caps[160]) == 2, "no plant: cap stays at 2 (min 1-2.7)")
	check(absf(float(s.stats.get("open_release_t", -1.0)) - 165.0) < 1.5 and String(s.stats.get("open_release_why", "")) == "time", "no plant: the cap releases at 165 active s (%.1f, %s)" % [float(s.stats.get("open_release_t", -1.0)), s.stats.get("open_release_why", "")])
	check(int(caps[193]) == 2 and int(caps[196]) == 3 and int(caps[226]) == 4, "then +1 every 30 s (194 s: %d, 196 s: %d, 226 s: %d)" % [caps[193], caps[196], caps[226]])
	s = RtSimPilot.new({}, 55)
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-150, 60))
	var cm: Dictionary = s.fl()["plants"][-1]
	cm["grow_time"] = 100.0
	run(s, 130.0)
	check(String(s.stats.get("open_release_why", "")) == "maturity" and float(s.stats.get("open_release_t", 999.0)) < 110.0 or cm.is_empty(), "an earlier first maturity releases the cap (%.1f s, %s)" % [float(s.stats.get("open_release_t", -1.0)), s.stats.get("open_release_why", "")])
	# no catch-up wave: count spawns in the 5 s after the time release
	s = RtSimPilot.new({}, 66)
	run(s, 164.0)
	var n0: int = int(s.stats.get("spawned_total", 0))
	var e0: Array = s.fl()["enemies"].map(func(e: Dictionary) -> int: return int(e["id"]))
	run(s, 6.0)
	var new_ids: int = s.fl()["enemies"].filter(func(e: Dictionary) -> bool: return not (int(e["id"]) in e0)).size()
	check(new_ids <= 1, "no catch-up wave: %d new arrival(s) in the 6 s after release" % new_ids)
	# ---------------- phase B: exactly one roll per eligible attack
	s = RtSimPilot.new({}, 77)
	quiet(s)
	s.albi["hp"] = 1e6
	s.albi["max_hp"] = 1e6
	var bites0: int = int(s.stats["albi_bites"])
	for k in 40:
		var rr: Dictionary = s.spawn_at("rat", Vector2(s.fl()["heart"]) + Vector2(60, 0))
		rr["aware"] = true
		run(s, 2.5)
	var albi_rolls: int = s.roll_log.filter(func(x: Dictionary) -> bool: return x["who"] == "albi").size()
	check(albi_rolls == int(s.stats["albi_bites"]) - bites0 and albi_rolls > 30, "Albi: one roll per bite (%d bites, %d rolls)" % [int(s.stats["albi_bites"]) - bites0, albi_rolls])
	# Needle shots: roll at release, never again on arrival
	s = RtSimPilot.new({}, 88)
	quiet(s)
	s.albi["reach"] = 0.0
	var nd: Dictionary = grown_sprout(s, Vector2(-160, 40))
	s._become(s.fl(), nd, "needle")
	nd["evolve_left"] = 0.0
	for k2 in 30:
		var ro: Dictionary = s.spawn_at("roach", Vector2(nd["pos"]) + Vector2(200, 0))
		ro["aware"] = true
		ro["hp"] = 50.0
		run(s, 1.5)
	var pk: String = "p%d" % int(nd["id"])
	var nrolls: int = s.roll_log.filter(func(x: Dictionary) -> bool: return x["who"] == pk).size()
	var released: int = int(s.stats.get("strike_effects", 0))
	check(nrolls >= 5 and nrolls == released - int(s.stats.get("strike_misses", 0)), "Needle: one roll per released shot (%d shots with a target, %d rolls)" % [released - int(s.stats.get("strike_misses", 0)), nrolls])
	# a dodged shot does no damage; a shot whose target dies in flight never rolls
	var dodged_ok: bool = true
	s = RtSimPilot.new({}, 99)
	quiet(s)
	var f: Dictionary = s.fl()
	var tgt: Dictionary = s.spawn_at("roach", Vector2(f["heart"]) + Vector2(300, 0))
	tgt["hp"] = 10.0
	f["shots"].append({"from": Vector2(f["heart"]), "target": tgt["id"], "dmg": 3.0, "eta": 0.05, "plant": -1, "end": "only", "to": tgt["pos"], "hit": false})
	var r0: int = s.roll_log.size()
	run(s, 0.2)
	dodged_ok = is_equal_approx(float(tgt["hp"]), 10.0) and s.roll_log.size() == r0
	f["shots"].append({"from": Vector2(f["heart"]), "target": tgt["id"], "dmg": 3.0, "eta": 0.05, "plant": -1, "end": "only", "to": tgt["pos"], "hit": true})
	f["enemies"].erase(tgt)  # physical miss: target gone
	run(s, 0.2)
	check(dodged_ok and s.roll_log.size() == r0, "a dodged shot does no damage; a shot at a vanished target fizzles with no roll")
	# crit only after a landed hit
	s = RtSimPilot.new({}, 101)
	quiet(s)
	s.albi["hp"] = 1e6
	s.albi["max_hp"] = 1e6
	s.ranks["serrated_teeth"] = 3
	s._apply_upgrades(false)
	for k3 in 40:
		var rt: Dictionary = s.spawn_at("rat", Vector2(s.fl()["heart"]) + Vector2(60, 0))
		rt["aware"] = true
		rt["dodge_override"] = 0.99
		run(s, 2.5)
	var hits: int = s.roll_log.filter(func(x: Dictionary) -> bool: return x["who"] == "albi" and x["hit"]).size()
	check(int(s.stats.get("crits", 0)) <= hits and int(s.stats["dodges"]) > 0, "crits (%d) only on landed bites (%d landed, %d dodged)" % [int(s.stats.get("crits", 0)), hits, int(s.stats["dodges"])])
	check(s.roll_log.all(func(x: Dictionary) -> bool: return float(x["p"]) >= 0.5 - 0.0001), "hit floor 50% holds at 99% dodge")
	# ---------------- phase C: unit crosspaths
	s = RtSimPilot.new({}, 111)
	quiet(s)
	var a: Dictionary = grown_sprout(s, Vector2(-160, 60))
	var b: Dictionary = grown_sprout(s, Vector2(160, 60))
	s.food = 1e6
	check(s.micro_ids(a) == ["p_briar_scout", "p_anchor_stem"], "Common Sprout pop-up rows: Briar Scout, Anchor Stem")
	var res: Dictionary = s.buy_micro_bulk(int(a["id"]), "p_briar_scout", -1)
	check(int(res["bought"]) == 8 and s.micro_rank(a, "p_briar_scout") == 8 and String(res["stop"]).begins_with("Stopped before a choice"), "Buy Max stops at rank 8, before the primary choice (%d bought: '%s')" % [int(res["bought"]), res["stop"]])
	s.buy_micro_bulk(int(a["id"]), "p_anchor_stem", 10)
	check(s.micro_rank(a, "p_anchor_stem") == 8, "both paths reach rank 8 (Anchor Stem %d)" % s.micro_rank(a, "p_anchor_stem"))
	var st9: Dictionary = s.micro_state(a, "p_briar_scout")
	var plain: String = s.buy_micro(int(a["id"]), "p_briar_scout")
	check(String(st9["kind"]) == "confirm_primary" and plain.begins_with("Needs confirmation") and s.micro_rank(a, "p_briar_scout") == 8, "rank 9 needs an explicit confirmation: '%s'" % String(st9["why"]))
	var hp_before: float = float(a["max_hp"])
	var f0: float = s.food
	check(s.buy_micro_confirmed(int(a["id"]), "p_briar_scout") == "" and s.micro_rank(a, "p_briar_scout") == 9 and String(a["paths"]["sprout"]["primary"]) == "p_briar_scout" and is_equal_approx(f0 - s.food, float(st9["cost"])), "confirm: Briar Scout is primary, charged once (%d)" % int(st9["cost"]))
	check(String(s.micro_state(a, "p_anchor_stem")["kind"]) == "locked" and s.micro_rank(a, "p_anchor_stem") == 8 and is_equal_approx(float(a["max_hp"]), hp_before), "Anchor Stem is capped at 8 and keeps its 8 ranks (HP %.1f): '%s'" % [float(a["max_hp"]), s.micro_state(a, "p_anchor_stem")["why"]])
	res = s.buy_micro_bulk(int(a["id"]), "p_briar_scout", -1)
	check(s.micro_rank(a, "p_briar_scout") == 14 and String(s.micro_state(a, "p_briar_scout")["kind"]) == "confirm_spec", "Buy Max stops again at 14, before the specialization (%s)" % res["stop"])
	var dmg14: float = float(s.unit_pc(a)["damage"])
	s.buy_micro_confirmed(int(a["id"]), "p_briar_scout")
	check(bool(a["paths"]["sprout"]["spec"]) and float(s.unit_pc(a)["damage"]) > dmg14 * 1.09, "rank 15 confirms the specialization (damage %.2f -> %.2f)" % [dmg14, float(s.unit_pc(a)["damage"])])
	check(s.micro_rank(b, "p_briar_scout") == 0 and (b.get("paths", {}) as Dictionary).is_empty(), "the other Sprout is untouched (rank 0, no choice)")
	s.buy_micro_bulk(int(b["id"]), "p_anchor_stem", 8)
	s.buy_micro_confirmed(int(b["id"]), "p_anchor_stem")
	check(String(b["paths"]["sprout"]["primary"]) == "p_anchor_stem" and String(a["paths"]["sprout"]["primary"]) == "p_briar_scout", "two Sprouts of the same form take different paths")
	# no free reroll
	check(String(s.micro_state(a, "p_anchor_stem")["kind"]) == "locked" and s.buy_micro_confirmed(int(a["id"]), "p_anchor_stem") != "", "no reroll: the rival can't be confirmed afterwards")
	# evolution parks family ranks; graft keeps everything; save / reload keeps choices
	s._become(s.fl(), a, "needle")
	a["evolve_left"] = 0.0
	var pk2: Array = s.parked(a)
	check(s.micro_ids(a).has("p_deadeye") and pk2.size() == 2 and int(a["micro"]["p_briar_scout"]) == 15, "evolving to Needle parks the Sprout ranks (%s) and shows Needle paths" % str(pk2.map(func(x: Dictionary) -> String: return "%s R%d" % [x["label"], x["rank"]])))
	check(is_equal_approx(float(s.unit_pc(a)["damage"]), float(s.cfg["plants"]["needle"]["damage"])), "parked Sprout ranks don't change the Needle's stats")
	check(String(a["paths"]["sprout"]["primary"]) == "p_briar_scout" and not (a["paths"] as Dictionary).has("needle"), "the Sprout family's choice is remembered; the Needle family starts open")
	var id_a: int = int(a["id"])
	s.food = 1e6
	s.buy_micro_bulk(id_a, "p_deadeye", 8)
	s.buy_micro_confirmed(id_a, "p_deadeye")
	s.buy_micro_bulk(id_a, "p_deadeye", 5)
	s.buy_micro_confirmed(id_a, "p_deadeye")
	s.save_to("user://pilot_test/paths.tres")
	s2 = RtSimPilot.new({}, 111)
	s2.load_from("user://pilot_test/paths.tres")
	var a2: Dictionary = s2.plant_anywhere(id_a)
	check(not a2.is_empty() and s2.micro_rank(a2, "p_deadeye") == 15 and bool(a2["paths"]["needle"]["spec"]) and String(a2["paths"]["sprout"]["primary"]) == "p_briar_scout", "save / reload keeps both families' choices and ranks")
	# Deadeye bonus: landed damage vs Evasive only
	var roach: Dictionary = {"kind": "roach", "id": -5}
	var rat: Dictionary = {"kind": "rat", "id": -6}
	check(is_equal_approx(s2.attack_mult(a2, roach), 1.3) and is_equal_approx(s2.attack_mult(a2, rat), 1.0), "Deadeye specialization: +30% landed vs Evasive roach, nothing vs rat")
	a2["micro"]["p_deadeye"] = 25
	check(is_equal_approx(s2.attack_mult(a2, roach), 1.5), "from rank 25: +50% total")
	# macro pair
	s = RtSimPilot.new({}, 121)
	s.food = 1e6
	var mb: Dictionary = s.buy_upgrade_bulk("hunters_focus", -1)
	check(s.rank("hunters_focus") == 12 and String(s.buy_state("hunters_focus")["kind"]) == "confirm_primary", "notebook: Hunter's Focus Buy Max stops at 12 before the choice (%s)" % mb["stop"])
	s.buy_upgrade_bulk("root_network", -1)
	check(s.rank("root_network") == 12 and s.buy_upgrade("hunters_focus").begins_with("Needs confirmation"), "Root Network also reaches 12; plain Buy refuses rank 13")
	s.buy_upgrade_confirmed("hunters_focus")
	check(String(s.macro_paths["primary"]) == "hunters_focus" and String(s.buy_state("root_network")["kind"]) == "locked" and s.rank("root_network") == 12, "rank 13 confirmed: Root Network capped at 12 and keeps its ranks ('%s')" % s.buy_state("root_network")["why"])
	s.buy_upgrade_bulk("hunters_focus", -1)
	check(s.rank("hunters_focus") == 24 and String(s.buy_state("hunters_focus")["kind"]) == "confirm_spec", "Buy Max stops at 24 before the specialization")
	s.buy_upgrade_confirmed("hunters_focus")
	s.buy_upgrade_bulk("hunters_focus", -1)
	check(s.rank("hunters_focus") == 100 and String(s.buy_state("hunters_focus")["kind"]) == "owned" and s.buy_upgrade_bulk("hunters_focus", -1)["bought"] == 0, "rank 100 fixture: stops at the cap, never overbuys (accuracy %d%%)" % roundi(s.albi_accuracy() * 100.0))
	# rank 100 on the long Albi tracks
	var before: float = s.food
	s.buy_upgrade_bulk("sharpen_bite", -1)
	var want: int = 0
	for cc in s.upg["sharpen_bite"]["costs"]:
		want += int(cc)
	check(s.rank("sharpen_bite") == 100 and is_equal_approx(before - s.food, float(want)), "rank 100 fixture: Sharpen Bite 0 -> 100 costs exactly the curve's total (%d Morsels, bite %.1f)" % [want, float(s.albi["damage"])])
	var fa := FileAccess.open("user://pilot_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
