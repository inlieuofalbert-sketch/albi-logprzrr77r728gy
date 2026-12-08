extends SceneTree
## 77.91 checks: Heartblooms and Albi's flower garden on RtSimGarden. Headless:
##   godot --headless --path . -s res://tools/rt/v12/garden_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func fresh(sd: int = 5) -> RtSimGarden:
	var s := RtSimGarden.new({}, sd, {})
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	s.upkeep_left = 1e9
	s.food = 500
	f["bulb_slots"] = int(f["bulb_slots"]) + 6
	return s


func put(s: RtSimGarden, species: String, nat: Vector2) -> Dictionary:
	return MealScenario.put(s, species, nat)


func grow_all(s: RtSimGarden) -> void:
	for c: Dictionary in s.fl()["plants"]:
		c["grow"] = 1.0


func run(s: RtSimGarden, secs: float) -> void:
	for i in int(secs / DT):
		s.step(DT)


func _initialize() -> void:
	# ---- 1. flowers change which mobs Albi can draw
	var s := fresh()
	var f: Dictionary = s.fl()
	var base_r: float = s.attraction_radius()
	var far_rat: Dictionary = s.spawn_at("rat", f["heart"] + Vector2(base_r + 60.0, 0))
	far_rat["aware"] = false
	far_rat["wander"] = true
	check(s._notice(f, far_rat) == "", "before the garden: a rat %.0f units past Albi's draw does not notice him" % 60.0)
	for sp: String in ["flower_trumpets", "flower_sun", "flower_puffs"]:
		var why: String = s.plant_special(sp, s.native_to_ground(Vector2(240 + [-30, 30, 0][["flower_trumpets", "flower_sun", "flower_puffs"].find(sp)], 196)))
		check(why == "", "planted %s near Albi (%s)" % [sp, why if why != "" else "ok"])
	grow_all(s)
	var gd: Dictionary = s.garden_draw()
	check(float(gd["range"]) > 60.0, "the garden adds %.0f range (strength %.0f, persist %.1f s)" % [float(gd["range"]), float(gd["strength"]), float(gd["persist"])])
	check(s._notice(f, far_rat) == "lure", "after the garden: the same rat notices Albi (lure)")
	var beetle: Dictionary = s.spawn_at("drain_beetle", f["heart"] + Vector2(base_r + 60.0, 0))
	check(s._notice(f, beetle) == "", "a non-eligible mob (drain beetle) is not drawn by the flowers")
	# strength: a rat next to a sprout picks Albi only with the garden's strength
	var s2 := fresh()
	var f2: Dictionary = s2.fl()
	var sp2: Dictionary = put(s2, "sprout", Vector2(290, 166))
	var rat2: Dictionary = s2.spawn_at("roach", f2["heart"] + Vector2(0, 120))   # roaches prefer plants (plant_bonus 160)
	var t0: Dictionary = s2._choose_target(f2, rat2)
	for k in 4:
		s2.plant_special(["flower_hearts", "flower_roses", "flower_pink", "flower_stars"][k], s2.native_to_ground(Vector2(222 + k * 12, 198)))
	grow_all(s2)
	var t1: Dictionary = s2._choose_target(f2, rat2)
	check(String(t0.get("kind", "")) == "plant" and String(t1.get("kind", "")) == "heart", "garden strength turns a plant-hungry roach toward Albi (%s -> %s)" % [t0.get("kind", ""), t1.get("kind", "")])
	# persistence
	rat2["noticed"] = "lure"
	s2._choose_target(f2, rat2)
	check(float(rat2.get("lure_until", 0.0)) > s2.t, "a lured mob keeps Albi as its target for %.1f s through interruptions" % (float(rat2.get("lure_until", 0.0)) - s2.t))
	# ---- 2. a mob can destroy a flower, and flowers have no passive aggro
	var s3 := fresh()
	var f3: Dictionary = s3.fl()
	s3.plant_special("flower_bells", s3.native_to_ground(Vector2(240, 200)))
	grow_all(s3)
	var fl0: Dictionary = f3["plants"][-1]
	var near: Dictionary = s3.spawn_at("rat", fl0["pos"] + Vector2(80, 30))
	var tg: Dictionary = s3._choose_target(f3, near)
	check(int(tg.get("id", -1)) != int(fl0["id"]), "a rat near (not touching) the flower ignores it: zero passive aggro")
	near["aware"] = false
	check(s3._notice(f3, near) != "plant", "the flower never makes a mob notice it")
	var biter: Dictionary = s3.spawn_at("rat", fl0["pos"] + Vector2(10, 0))
	biter["aware"] = true
	biter["wander"] = false
	var r_before: float = float(s3.garden_draw()["range"])
	var lost := false
	for i in 900:
		s3.events.clear()
		s3.step(DT)
		for e: Dictionary in s3.events:
			if String(e["fx"]) == "flower_lost":
				lost = true
		if lost:
			break
	check(lost and not f3["plants"].has(fl0), "a rat touching the flower bites it to death (%.1f s)" % s3.t)
	check(float(s3.garden_draw()["range"]) < r_before, "its contribution is removed (range %.0f -> %.0f)" % [r_before, float(s3.garden_draw()["range"])])
	# ---- 3. Heartblooms: buff while alive, removed on death everywhere
	var s4 := fresh()
	var f4: Dictionary = s4.fl()
	var n1: Dictionary = put(s4, "needle", Vector2(214, 140))
	var n2: Dictionary = put(s4, "needle", Vector2(266, 140))
	var cd0: float = float(s4.unit_pc(n1)["cooldown"])
	check(s4.plant_special("bloom_needle", s4.native_to_ground(Vector2(240, 205))) == "", "Needle Bloom planted")
	var bloom: Dictionary = f4["plants"][-1]
	check(float(s4.unit_pc(n1)["cooldown"]) == cd0, "no buff while the bloom is still growing")
	run(s4, 6.2)
	var cd1: float = float(s4.unit_pc(n1)["cooldown"])
	check(cd1 < cd0 and float(s4.unit_pc(n2)["cooldown"]) < cd0, "grown Needle Bloom: both Needles fire faster (%.2f -> %.2f s)" % [cd0, cd1])
	check(float(s4.unit_pc(n1)["accuracy"]) == float(s4.pc_of("needle")["accuracy"]) and float(s4.unit_pc(n1)["damage"]) == float(s4.pc_of("needle")["damage"]), "accuracy and damage per shot unchanged")
	check(s4.affected_count("bloom_needle") == 2, "inspector count: affects 2 units")
	check(s4.plant_special("bloom_needle", s4.native_to_ground(Vector2(214, 200))) != "", "a second Needle Bloom is refused (one active per specialty)")
	check(not s4.upkeep_list().any(func(r: Dictionary) -> bool: return int(r["plant"]["id"]) == int(bloom["id"])), "Heartblooms have no upkeep")
	var lost_ev: Dictionary = {}
	s4.events.clear()
	s4._plant_dies(f4, bloom)
	for e2: Dictionary in s4.events:
		if String(e2["fx"]) == "bloom_lost":
			lost_ev = e2
	check(float(s4.unit_pc(n1)["cooldown"]) == cd0 and float(s4.unit_pc(n2)["cooldown"]) == cd0, "bloom destroyed: the buff is gone from every Needle at once")
	check(String(lost_ev.get("label", "")) == "Needle Bloom" and int(lost_ev.get("affected", 0)) == 2, "the loss names the bloom and its 2 units (%s)" % str(lost_ev.get("label", "")))
	# Thorn / Seed / Bark
	var s5 := fresh()
	var f5: Dictionary = s5.fl()
	var th: Dictionary = put(s5, "thorn", Vector2(214, 140))
	var sd: Dictionary = put(s5, "seed", Vector2(266, 140))
	var tk: Dictionary = put(s5, "tank", Vector2(240, 205))
	for b: String in ["bloom_thorn", "bloom_seed", "bloom_bark"]:
		s5.plant_special(b, s5.native_to_ground(Vector2(200 + ["bloom_thorn", "bloom_seed", "bloom_bark"].find(b) * 40, 112)))
	grow_all(s5)
	check(float(s5.unit_pc(th)["accuracy"]) > float(s5.pc_of("thorn")["accuracy"]) and float(s5.unit_pc(th)["damage"]) > float(s5.pc_of("thorn")["damage"]), "Thorn Bloom: more accuracy, a little more damage")
	check(float(s5.unit_pc(sd)["range"]) > float(s5.pc_of("seed")["range"]) and float(s5.unit_pc(sd)["cooldown"]) == float(s5.pc_of("seed")["cooldown"]), "Seed Bloom: more range, reload unchanged")
	sd["_first_hit"] = 1.0
	check(float(s5.unit_pc(sd)["damage"]) > float(s5.pc_of("seed")["damage"]) * 1.3, "Seed Bloom: the first hit on a new target is stronger")
	sd.erase("_first_hit")
	var rat5: Dictionary = s5.spawn_at("rat", tk["pos"] + Vector2(20, 0))
	rat5["aware"] = true
	rat5["tgt"] = {"kind": "plant", "pos": tk["pos"], "radius": 34.0, "id": tk["id"], "end": "only"}
	tk["hp"] = float(tk["max_hp"])
	var hp_a: float = float(tk["hp"])
	var hits := 0
	for i2 in 240:
		s5.events.clear()
		s5.step(DT)
		for e3: Dictionary in s5.events:
			if String(e3["fx"]) == "hit_plant" and int(e3["id"]) == int(tk["id"]):
				hits += 1
		if hits >= 1:
			break
	check(hits >= 1 and hp_a - float(tk["hp"]) < float(rat5["damage"]) - 0.01, "Bark Bloom: a tank takes less than the rat's full bite (%.2f of %.1f)" % [hp_a - float(tk["hp"]), float(rat5["damage"])])
	f5["enemies"].clear()
	var hp_b: float = float(tk["hp"])
	run(s5, 2.0)
	var hp_c: float = float(tk["hp"])
	run(s5, 3.0)
	check(absf(hp_c - hp_b) < 0.01 and float(tk["hp"]) > hp_c, "Bark Bloom: no regen right after damage, slow regen after the break (%.2f -> %.2f)" % [hp_c, float(tk["hp"])])
	print("garden_checks: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
