extends SceneTree
## 77.92 checks: Albi clones and the Rat King / Roach Queen war on RtSimB1F. Headless:
##   godot --headless --path . -s res://tools/rt/v12/b1f_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func fresh(lairs: bool = false) -> RtSimB1F:
	var s := RtSimB1F.new({}, 9, {})
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	s.upkeep_left = 1e9
	s.food = 600
	s.sun = 60.0
	s.lairs_on = lairs
	f["bulb_slots"] = int(f["bulb_slots"]) + 6
	return s


func run(s: RtSimB1F, secs: float) -> void:
	for i in int(secs / DT):
		s.step(DT)


func _initialize() -> void:
	# ---- clones
	var s := fresh()
	var f: Dictionary = s.fl()
	var a: Dictionary = MealScenario.put(s, "sprout", Vector2(196, 170))
	var b: Dictionary = MealScenario.put(s, "sprout", Vector2(286, 170))
	var k0: Dictionary = s.clone_cost()
	var far0: bool = s.in_creep(f, s.native_to_ground(Vector2(140, 172)))
	var opt: Dictionary = {}
	for o: Dictionary in s.evolve_options(a):
		if String(o["id"]) == "albi_clone":
			opt = o
	check(not opt.is_empty() and String(opt["why"]) == "", "a grown Sprout offers Albi Clone (%s)" % String(opt.get("cost", "")))
	var food0: float = s.food
	var e0: float = s.sun + s.mana
	check(s.evolve_option(int(a["id"]), opt) == "", "the Sprout becomes an Albi Clone")
	check(absf(food0 - s.food - float(k0["food"])) < 0.01 and absf(e0 - s.sun - s.mana - float(k0["energy"])) < 0.01, "it costs %d Morsels + %.1f energy" % [int(k0["food"]), float(k0["energy"])])
	var k1: Dictionary = s.clone_cost()
	check(int(k1["food"]) > int(k0["food"]) and float(k1["energy"]) > float(k0["energy"]), "the next clone on this floor costs more (%d -> %d Morsels)" % [int(k0["food"]), int(k1["food"])])
	run(s, 5.5)
	check(String(a["species"]) == "albi_clone" and float(a["grow"]) >= 1.0, "the clone grows in")
	check(not s.upkeep_list().any(func(r: Dictionary) -> bool: return int(r["plant"]["id"]) == int(a["id"])), "an Albi Clone has no upkeep")
	var far_spot: Vector2 = s.native_to_ground(Vector2(140, 172))
	check(not far0 and s.in_creep(f, far_spot), "the clone's creep reaches further out (a forward base: (140,172) is now plantable ground)")
	var rat: Dictionary = s.spawn_at("rat", a["pos"] + Vector2(-60, 0))
	var tg: Dictionary = s._choose_target(f, rat)
	check(int(tg.get("id", -1)) == int(a["id"]), "a rat next to the clone goes for it as it would for Albi (extra layer of defense)")
	var opt2: Dictionary = {}
	for o2: Dictionary in s.evolve_options(b):
		if String(o2["id"]) == "albi_clone":
			opt2 = o2
	check(s.evolve_option(int(b["id"]), opt2) == "" and s.clones_on(f) == 2, "a second clone is allowed at the higher price")
	# ---- the war
	var w := fresh(true)
	var wf: Dictionary = w.fl()
	run(w, 9.0)
	var broods: Array = w.war_log.filter(func(x): return x["what"] == "brood")
	check(broods.any(func(x): return x["lair"] == "rat_king") and broods.any(func(x): return x["lair"] == "roach_queen"), "the Rat King and the Roach Queen both breed mobs (%d so far)" % broods.size()) 
	var rk: Array = wf["enemies"].filter(func(e: Dictionary) -> bool: return String(e.get("lair", "")) == "rat_king")
	check(not rk.is_empty() and w.native_of(rk[0]["pos"]).x > 360.0, "rats come from the east, roaches from the west")
	# two scouts meet in the middle-north, away from Albi: they fight; bodies appear
	var w2 := fresh(false)
	var f2: Dictionary = w2.fl()
	var r1: Dictionary = w2.spawn_at("rat", w2.native_to_ground(Vector2(360, 110)))
	var q1: Dictionary = w2.spawn_at("roach", w2.native_to_ground(Vector2(366, 110)))
	r1["faction"] = "rat"
	q1["faction"] = "roach"
	var b0: int = f2["bodies"].size()
	for i in 600:
		w2.step(DT)
		w2._war_tick(f2, DT)
		if f2["bodies"].size() > b0:
			break
	check(f2["bodies"].size() > b0, "a rat and a roach that meet away from Albi fight; the loser is a body for Albi (%.1f s)" % w2.t)
	check(w2.war_log.any(func(x): return x["what"] == "war_kill"), "the war kill is logged (%s)" % str(w2.war_log.filter(func(x): return x["what"] == "war_kill")))
	# near Albi they team up
	var w3 := fresh(false)
	var f3: Dictionary = w3.fl()
	var r2: Dictionary = w3.spawn_at("rat", w3.native_to_ground(Vector2(232, 190)))
	var q2: Dictionary = w3.spawn_at("roach", w3.native_to_ground(Vector2(238, 190)))
	check(not w3.at_war(r2, q2), "a rat and a roach both close to Albi don't fight: they team up to eat him")
	r2["raid"] = true
	q2["raid"] = true
	r2["pos"] = w3.native_to_ground(Vector2(240, 100))
	q2["pos"] = w3.native_to_ground(Vector2(246, 100))
	check(not w3.at_war(r2, q2), "raid members of both factions don't fight each other anywhere")
	var w4 := fresh(true)
	w4.raid_left = 0.01
	var forced := false
	for i2 in 20:
		w4.raid_rng.seed = i2 + 100
		w4.raid_left = 0.01
		var n0: int = w4.war_log.filter(func(x): return x["what"] == "raid").size()
		w4.step(DT)
		if w4.war_log.filter(func(x): return x["what"] == "raid").size() > n0:
			forced = true
			break
	var raiders: Array = w4.fl()["enemies"].filter(func(e: Dictionary) -> bool: return bool(e.get("raid", false)))
	check(forced and raiders.any(func(e): return e["faction"] == "rat") and raiders.any(func(e): return e["faction"] == "roach"), "a joint raid sends rats and roaches together (%d raiders)" % raiders.size())
	run(w4, 0.5)
	check(raiders.all(func(e): return not w4.fl()["enemies"].has(e) or String((e.get("tgt", {}) as Dictionary).get("kind", "")) in ["heart", "plant"]), "raiders head for Albi or his plants, not each other")
	print("b1f_checks: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
