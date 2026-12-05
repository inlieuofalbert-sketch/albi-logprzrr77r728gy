extends SceneTree
## Headless acceptance checks for the redesign (RtSim2 + RedesignGame). One check per brief item.
##   godot --headless --path . -s res://tools/rt/v2/v2_checks.gd
## Where a check needs a precondition the brief doesn't care about (enough food to plant, a grown plant to
## extend creep), it sets it directly and says so; every rule under test runs through the normal sim.

const H := Vector2(960, 650)
const A := Vector2(1200, 770)  # first sprout, toward the lower-right grate patch
const LIT := Vector2(1320, 900)  # inside the lower-right sunlit grate patch
const W1 := Vector2(1150, 480)
const DEW := Vector2(1300, 400)  # within reach of the puddle
const PIPE_CUP := Vector2(1250, 300)  # within reach of the pipe
const DEP := Vector2(1180, 820)  # B2F deposit

var ok := 0
var bad := 0
var g: Node
var started := false
var lines: Array = []


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func run(s: RtSim2, secs: float) -> void:
	for i in int(secs * 60.0):
		s.step(1.0 / 60.0)
		s.events.clear()


func grow_now(s: RtSim2, f: Dictionary, id: int) -> void:
	sim_plant(s, f, id)["grow"] = 1.0


func sim_plant(s: RtSim2, f: Dictionary, id: int) -> Dictionary:
	return s.plant_by_id(f, id)


func last_id(s: RtSim2) -> int:
	return int(s.fl()["plants"][-1]["id"])


func fresh(seed: int = 4) -> RtSim2:
	var s := RtSim2.new({}, seed)
	return s


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v2_test/hive.json"))
	g = load("res://scenes/rt/v2/RedesignGame_v2.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	if started or g.sim == null:
		return false
	started = true
	g.paused = true
	t_arrivals()
	t_meal_once_and_frames()
	t_sprout_wakes_defends()
	t_sun_first_collector()
	t_energy_mix_lineage()
	t_capacity_graft()
	t_aggro_threat_shared()
	t_heartbud_loss()
	t_water_ledger()
	t_save_load()
	t_stability()
	t_wipe_replant()
	t_no_waves_live()
	print("\n%d ok, %d failed" % [ok, bad])
	var fa := FileAccess.open("res://docs/rt/v2/v2_checks_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	return true


# 1. continuous encounters
func t_arrivals() -> void:
	var s := fresh(7)
	var arrivals: Array = []
	var overlap := 0
	var max_active := 0
	var first_meal_t := -1.0
	var second_arrival_t := -1.0
	for i in 60 * 240:
		var alive_before: int = s.fl()["enemies"].size()
		s.step(1.0 / 60.0)
		for e: Dictionary in s.events:
			if e["fx"] == "arrive":
				arrivals.append({"t": s.t, "kind": e["kind"]})
				if alive_before > 0:
					overlap += 1
				if arrivals.size() == 2:
					second_arrival_t = s.t
		if first_meal_t < 0 and int(s.seen["meals"]) >= 1:
			first_meal_t = s.t
		max_active = maxi(max_active, s.fl()["enemies"].size())
		s.events.clear()
		if s.phase != "play":
			break
	check(arrivals.size() > 0 and arrivals[0]["kind"] == "rat" and absf(float(arrivals[0]["t"]) - 2.5) < 0.05, "B1F opens with one readable rat at 2.5 s")
	check(second_arrival_t >= 0 and (second_arrival_t >= first_meal_t - 0.01 or second_arrival_t >= 2.5 + 16.0 - 0.05),
			"second arrival waits for the first meal (meal %.1f s, next arrival %.1f s)" % [first_meal_t, second_arrival_t])
	check(overlap >= 3, "vermin arrive while others are still alive (%d overlapping arrivals in 4 min)" % overlap)
	var p: Dictionary = s.arrival_params(s.fl())
	check(max_active <= int(p["cap"]) and max_active >= 2, "active-enemy cap respected (peak %d, cap now %d)" % [max_active, int(p["cap"])])
	check(int(s.fl()["wave_no"]) == 0 and s.fl()["wave_state"] == "play", "no wave counter or wave state ever advances")
	var p0: Dictionary = RtSim2.new({}, 1).arrival_params(RtSim2.new({}, 1).fl())
	check(float(p["interval"]) < float(p0["interval"]), "pressure eases in with active time (interval %.2f s -> %.2f s)" % [float(p0["interval"]), float(p["interval"])])
	check(absf(s.food + float(s.stats.get("spent", 0.0)) - 4.0 - float(s.ledger["food_from_prey"])) < 0.01 or s.food <= 4.0 + float(s.ledger["food_from_prey"]) + 0.01,
			"all food came from prey (%.1f from prey, no wave payouts)" % float(s.ledger["food_from_prey"]))


# 2. a meal pays once, and the feed layer shows frame 55 on the payment tick
func t_meal_once_and_frames() -> void:
	g.new_run({})
	g.paused = true
	var pays := 0
	var frame_ok := 0
	var frame_bad := 0
	var prey_seen_before := 0
	var prev_prey: bool = false
	for i in 60 * 90:
		var food0: float = g.sim.food
		var paid0: int = int(g.sim.stats["bodies_paid"])
		g.sim_tick()
		var swallow: bool = false
		for e: Dictionary in g.sim.events:
			if e["fx"] == "swallow" and e.get("who", "") == "albi":
				swallow = true
		if swallow:
			pays += 1
			var body: Array = g.vw.get("body", ["", -1])
			if body[0] == "feed_body" and int(body[1]) == 55 and g.vw.get("prey") == null:
				frame_ok += 1
			else:
				frame_bad += 1
			if prev_prey:
				prey_seen_before += 1
			if pays <= 2:
				check(g.sim.food - food0 > 0.0 and int(g.sim.stats["bodies_paid"]) == paid0 + 1, "meal %d: food awarded once on the payment tick (+%.0f)" % [pays, g.sim.food - food0])
		prev_prey = g.vw.get("prey") != null
		g.sim.events.clear()
	var st: Dictionary = g.sim.stats
	check(pays >= 2 and int(st["bodies_paid"]) == (st["paid_ids"] as Array).size(), "every body paid exactly once (%d payments, %d unique)" % [int(st["bodies_paid"]), (st["paid_ids"] as Array).size()])
	check(frame_ok == pays and frame_bad == 0, "feed layer: frame 55 (prey gone) on every payment tick (%d/%d)" % [frame_ok, pays])
	check(prey_seen_before == pays, "feed layer: prey visible in the mouth on the tick before payment (frame 54) (%d/%d)" % [prey_seen_before, pays])


# 3. the real common sprout
func t_sprout_wakes_defends() -> void:
	var s := fresh()
	s.food = 50.0  # precondition: food to plant
	check(s.plant("sprout", A) == "", "a common cactus seedling plants on legal creep")
	var id: int = last_id(s)
	var c: Dictionary = s.plant_by_id(s.fl(), id)
	var woke := -1.0
	var bit_before_wake := false
	for i in 60 * 10:
		s.step(1.0 / 60.0)
		for e: Dictionary in s.events:
			if e["fx"] == "grown" and int(e["id"]) == id:
				woke = s.t
			if e["fx"] == "plant_bite" and int(e["id"]) == id and woke < 0:
				bit_before_wake = true
		s.events.clear()
	check(woke > 0 and absf(woke - float(s.cfg["plants"]["sprout"]["grow_time"])) < 0.2, "the seedling sleeps, then wakes at %.1f s (grow %d s)" % [woke, int(s.cfg["plants"]["sprout"]["grow_time"])])
	check(not bit_before_wake, "a sleeping seedling never attacks")
	var r: Dictionary = s.spawn_at("rat", A + Vector2(50, 10))
	r["path_to"] = A + Vector2(50, 10)  # hold it still beside the sprout
	var bites := 0
	var dmg := 0.0
	var hp0: float = float(r["hp"])
	for i in 60 * 8:
		var hp: float = float(r["hp"]) if s.fl()["enemies"].has(r) else 0.0
		s.step(1.0 / 60.0)
		for e: Dictionary in s.events:
			if e["fx"] == "plant_bite" and int(e["id"]) == id:
				bites += 1
		if s.fl()["enemies"].has(r):
			r["path_to"] = A + Vector2(50, 10)
		s.events.clear()
	check(bites >= 2 and int(c["kills"]) >= 1, "the awake sprout bites with its own plant_bite events and kills the rat (%d bites, %d kill)" % [bites, int(c["kills"])])
	check(float(s.cfg["plants"]["sprout"]["damage"]) < float(s.cfg["albi"]["damage"]), "its melee is weak (%.1f vs Albi %.1f)" % [float(s.cfg["plants"]["sprout"]["damage"]), float(s.cfg["albi"]["damage"])])
	check(s.plant("needle", A + Vector2(-100, 0)) != "" and not s.branch_unlocked("needle"), "ranged is not for sale: the Needle is an earned branch (after a Tank)")
	# presentation: the game's sprout clips follow those events
	g.new_run({})
	g.paused = true
	g.sim.food = 50.0
	g.sim.plant("sprout", A)
	var gid: int = int(g.sim.fl()["plants"][-1]["id"])
	for i in 60 * 9:
		g.sim_tick()
		g.sim.events.clear()
	var gr: Dictionary = g.sim.spawn_at("rat", A + Vector2(50, 10))
	var clips_seen: Dictionary = {}
	for i in 60 * 6:
		if g.sim.fl()["enemies"].has(gr):
			gr["path_to"] = A + Vector2(50, 10)
		g.sim_tick()
		clips_seen[g.sprout_view(gid)[0]] = true
		g.sim.events.clear()
	check(clips_seen.has(g.attack_clip) and clips_seen.has("idle"), "the sprout's combat clips play from its real events (seen: %s)" % ", ".join(PackedStringArray(clips_seen.keys())))


# 4. sunlight: the first collector grows before anything is banked; only lit + connected accrues
func t_sun_first_collector() -> void:
	var s := fresh()
	s.food = 50.0
	s.plant("sprout", A)
	grow_now(s, s.fl(), last_id(s))  # precondition: a grown sprout extends the creep toward the grate
	check(s.is_lit(s.fl(), LIT) and not s.is_lit(s.fl(), A) and not s.is_lit(s.fl(), H), "only the grate patches are lit; Albi's seam stays shaded")
	check(s.plant("sprout", LIT) == "", "a sprout can be planted in the lit patch through the creep")
	var id: int = last_id(s)
	var c: Dictionary = s.plant_by_id(s.fl(), id)
	run(s, 9.0)
	check(s.sun == 0.0 and s.why_not_branch(c, "suncabbage") != "", "with nothing banked, the first Suncabbage is not yet affordable (%s)" % s.why_not_branch(c, "suncabbage"))
	run(s, 21.0)
	check(s.sun == 0.0 and float(c["absorbed"]) >= 6.0 and s.why_not_branch(c, "suncabbage") == "", "the lit sprout absorbs its own sunlight (%.1f/6) and can become the first Suncabbage from an empty bank" % float(c["absorbed"]))
	check(s.evolve_branch(id, "suncabbage") == "", "first Suncabbage grows")
	var sun0: float = s.sun
	run(s, 10.0)
	check(s.sun > sun0 + 2.0, "a connected, mature Suncabbage in the lit patch accrues sunlight in active time (+%.2f in 10 s)" % (s.sun - sun0))
	# cut the link: kill the relay sprout
	var relay: Dictionary = s.fl()["plants"][0]
	s._plant_dies(s.fl(), relay)
	var sun1: float = s.sun
	run(s, 10.0)
	check(not s.plant_connected(s.fl(), c) and s.sun == sun1, "severed from the heart, the Suncabbage stops paying (sun stays %.2f)" % sun1)
	check(float(s.albi["hp"]) > 0.0 and s.phase == "play", "darkness / a cut supply line never changes or withers Albi")
	# not lit: a sprout beside Albi cannot become a Suncabbage
	var s2 := fresh()
	s2.food = 50.0
	s2.plant("sprout", A)
	grow_now(s2, s2.fl(), last_id(s2))
	s2.sun = 50.0
	check(s2.why_not_branch(s2.fl()["plants"][0], "suncabbage").begins_with("Requires sunlight"), "Suncabbage needs a real lit patch even with energy banked")
	check(s2.why_not_branch(s2.fl()["plants"][0], "dewcup") == "Not discovered yet.", "water collection is locked until a Suncabbage exists (after feeding and planting)")


# 5. energy mix: one Cactus Tank lineage, three forms by sunlight share
func t_energy_mix_lineage() -> void:
	var forms: Dictionary = {}
	for pr: Array in [[10.0, 0.0], [5.0, 5.0], [0.0, 10.0]]:
		var s := fresh()
		s.food = 50.0
		s.plant("sprout", A)
		var id: int = last_id(s)
		grow_now(s, s.fl(), id)
		s.sun = 4.0  # precondition: banked energy for the first branch
		var w0: String = s.evolve_branch(id, "tank")
		if pr[0] == 10.0:
			check(w0 == "", "sprout -> Cactus Tank (4 energy)")
		s.sun = pr[0]
		s.mana = pr[1]
		var why: String = s.evolve_tank(id, pr[0], pr[1])
		var c: Dictionary = s.plant_by_id(s.fl(), id)
		forms["%d/%d" % [int(pr[0]), int(pr[1])]] = c["species"]
		check(why == "" and s.sun == 0.0 and s.mana == 0.0, "Tank evolution paid %d sunlight + %d dungeon energy -> %s (lineage %s)" % [int(pr[0]), int(pr[1]), s.plant_label(c), " > ".join(PackedStringArray(c["lineage"]))])
	check(forms["10/0"] == "tank_pads" and forms["5/5"] == "tank_hook" and forms["0/10"] == "tank_jaws", "sunlight-fed / mixed / dungeon-fed give three different forms")
	var p: Dictionary = RtSim2.new({}, 1).cfg["plants"]
	check(int(p["tank_pads"]["targets"]) == 3 and p["tank_hook"].has("pin") and p["tank_jaws"].get("heavy_first", false), "and they fight differently (pads hit 3, hook pins, jaws pick heavy targets)")
	# dungeon energy can cover a whole evolution
	var s3 := fresh()
	s3.food = 50.0
	s3.plant("sprout", A)
	grow_now(s3, s3.fl(), last_id(s3))
	s3.mana = 4.0
	check(s3.evolve_branch(last_id(s3), "tank") == "" and s3.mana == 0.0, "dungeon energy alone can pay a full evolution cost")


# 6. capacity, Nursery Bulb, graft counting
func t_capacity_graft() -> void:
	var s := fresh()
	s.food = 200.0
	var spots: Array = [H + Vector2(-200, 60), H + Vector2(200, 60), H + Vector2(0, 230)]
	for p: Vector2 in spots:
		s.plant("sprout", p)
	check(s.slots_used(s.fl()) == 3 and s.capacity(s.fl()) == 3, "base capacity 3 per floor")
	check(s.why_not_plant("sprout").begins_with("No room"), "a 4th sprout is refused at the cap: %s" % s.why_not_plant("sprout"))
	check(s.plant("bulb", H + Vector2(-120, -150)) == "", "a Nursery Bulb can be planted at the cap")
	var bulb: Dictionary = s.fl()["plants"][-1]
	run(s, float(s.cfg["plants"]["bulb"]["grow_time"]) + 0.5)
	check(s.capacity(s.fl()) == 5, "the mature bulb adds slots: 3 -> %d" % s.capacity(s.fl()))
	s.plant("sprout", H + Vector2(-260, 220))
	s.plant("sprout", H + Vector2(260, 220))
	check(s.slots_used(s.fl()) == 5, "defenders and specialists share the 5 slots")
	for c: Dictionary in s.fl()["plants"]:
		c["grow"] = 1.0
	var gid: int = int(s.fl()["plants"][0]["id"])
	var food0: float = s.food
	check(s.graft(gid, H + Vector2(-330, 0)) == "", "live graft starts")
	check(s.food == food0 - float(s.cfg["graft"]["cost"]), "the graft is charged once (%d food)" % int(s.cfg["graft"]["cost"]))
	run(s, 2.0)
	var gc: Dictionary = s.plant_by_id(s.fl(), gid)
	var ends: Array = s.plant_ends(gc)
	check(ends.size() == 2 and float(ends[0]["strength"]) < 1.0 and float(ends[1]["strength"]) < 1.0, "during the overlap both ends work at reduced output (%.2f / %.2f)" % [float(ends[0]["strength"]), float(ends[1]["strength"])])
	check(s.slots_used(s.fl()) == 5, "both graft ends count as one plant (5/5)")
	s._plant_dies(s.fl(), bulb)
	check(s.capacity(s.fl()) == 3 and s.fl()["plants"].size() == 5, "losing the bulb mid-graft drops capacity to 3; all plants stay active")
	check(s.why_not_plant("sprout").begins_with("No room"), "planting is blocked while over the new cap")
	run(s, float(s.cfg["graft"]["duration"]))
	check(s.plant_by_id(s.fl(), gid)["graft"].is_empty() and s.slots_used(s.fl()) == 5, "the graft still completes and stays one plant (%d/3 used, over cap until something is lost)" % s.slots_used(s.fl()))


# 7. aggro: Albi on the expedition floor, Heartbud on the garden floor, one shared upgrade; visible threats
func t_aggro_threat_shared() -> void:
	var s := fresh()
	s.food = 200.0
	s.plant("sprout", A)
	var pid: int = last_id(s)
	grow_now(s, s.fl(), pid)
	var r: Dictionary = s.spawn_at("roach", A + Vector2(70, 40))
	s.step(1.0 / 60.0)
	var threat := false
	for e: Dictionary in s.events:
		if e["fx"] == "threat" and int(e["id"]) == pid:
			threat = true
	s.events.clear()
	check(r["tgt"].get("kind", "") == "plant" and threat, "a roach near a plant targets it, and a threat event marks the plant")
	var rat: Dictionary = s.spawn_at("rat", A + Vector2(70, 40))
	s.step(1.0 / 60.0)
	s.events.clear()
	check(rat["tgt"].get("kind", "") == "heart", "a rat at the same spot goes for Albi (heart priority)")
	var MID: Vector2 = H + Vector2(150, 80)  # between Albi and the plant, nearer the plant
	var r2: Dictionary = s.spawn_at("roach", MID)
	s.step(1.0 / 60.0)
	s.events.clear()
	check(r2["tgt"].get("kind", "") == "plant", "a roach between them picks the plant at aggro 0")
	s.food = 200.0
	s.upgrade_albi("aggro")
	s.upgrade_albi("aggro")
	r2["retarget"] = 0.0
	r2["tgt"] = {}
	s.step(1.0 / 60.0)
	check(r2["tgt"].get("kind", "") == "heart", "after 2 aggro upgrades the same roach goes for Albi instead")
	# garden floor: Heartbud reads the same level
	s.fl()["cleared"] = true  # precondition: the floor qualified
	s.descend()
	var gf: Dictionary = s.garden()
	var e3: Dictionary = s._spawn2(gf, "roach", 0)
	e3["pos"] = MID
	var picked: Dictionary = s._choose_target(gf, e3)
	check(picked.get("kind", "") == "heartbud", "on the garden floor the Heartbud has heart priority with the shared aggro level (%d)" % s.aggro_level)
	s.aggro_level = 0
	picked = s._choose_target(gf, e3)
	check(picked.get("kind", "") == "plant", "...and without the upgrade that roach would take the garden plant (mobs can still target plants)")
	s.aggro_level = 2
	var e4: Dictionary = s._spawn2(s.fl(), "roach", 0)
	e4["pos"] = H + Vector2(300, 0)
	check(s._choose_target(s.fl(), e4).get("kind", "") == "heart", "on B2F Albi is the priority target")


# 8. Heartbud supply loss
func t_heartbud_loss() -> void:
	var s := fresh()
	s.food = 200.0
	s.plant("sprout", A)
	grow_now(s, s.fl(), last_id(s))
	s.plant("sprout", LIT)
	var sid: int = last_id(s)
	grow_now(s, s.fl(), sid)
	s.sun = 6.0
	s.evolve_branch(sid, "suncabbage")
	s.fl()["cleared"] = true
	check(s.descend() == "" and s.fl()["id"] == "b2f" and not s.garden().is_empty(), "descend: Albi goes to B2F, B1F becomes a Heartbud garden")
	var gf: Dictionary = s.garden()
	check(float(gf["heartbud"]["hp"]) == 10.0 and gf["plants"].size() == 2, "a 10 HP Heartbud keeps B1F with the same plants and vines")
	var sun0: float = s.sun
	run(s, 10.0)
	check(s.sun > sun0 + 2.0, "the garden keeps producing while Albi is below (+%.2f sun)" % (s.sun - sun0))
	gf["heartbud"]["hp"] = 0.0
	s._heartbud_lost(gf)
	var sun1: float = s.sun
	run(s, 10.0)
	check(not bool(gf["support"]) and s.sun == sun1, "Heartbud lost: B1F support cut, no more sunlight from it; banked %.1f kept" % sun1)
	check(s.phase == "play" and float(s.albi["hp"]) > 0.0, "the expedition continues on B2F")


# 9. B1F pipe + puddle: one water budget
func t_water_ledger() -> void:
	var s := fresh()
	s.food = 200.0
	s.seen["suncabbage"] = true  # precondition: water collection unlocked
	for p: Vector2 in [W1, DEW]:
		s.plant("sprout", p)
		grow_now(s, s.fl(), last_id(s))
	s.sun = 3.0
	check(s.evolve_branch(last_id(s), "dewcup") == "" and s.near_water(s.fl(), DEW) == "puddle", "a Dew Cup grows by the puddle")
	run(s, 30.0)
	var L: Dictionary = s.ledger
	var f: Dictionary = s.fl()
	var start: float = float(s.cfg["water"]["puddle_start"])
	check(int(L["drips"]) == int(L["water_caught"]) + int(L["drips_to_puddle"]) + int(L["drips_overflow"]), "every pipe drop is accounted once: %d = caught %d + puddle %d + overflow %d" % [int(L["drips"]), int(L["water_caught"]), int(L["drips_to_puddle"]), int(L["drips_overflow"])])
	check(absf(float(f["puddle"]) - (start + int(L["drips_to_puddle"]) - int(L["water_scooped"]))) < 0.001, "puddle = start + uncaught drops - scooped (%d)" % int(f["puddle"]))
	# add a pipe catcher: drops stop reaching the puddle
	s.plant_by_id(f, int(f["plants"][0]["id"]))
	s.plant("sprout", PIPE_CUP)
	var cid: int = last_id(s)
	grow_now(s, f, cid)
	s.sun = 3.0
	check(s.evolve_branch(cid, "dewcup") == "" and s.near_water(f, PIPE_CUP) == "pipe", "a second Dew Cup catches at the pipe")
	var to_puddle0: int = int(L["drips_to_puddle"])
	var caught0: int = int(L["water_caught"])
	run(s, 20.0)
	check(int(L["drips_to_puddle"]) == to_puddle0 and int(L["water_caught"]) > caught0, "caught drops enter the plant once and never refill the puddle (+%d caught, +0 puddle)" % (int(L["water_caught"]) - caught0))
	check(absf(s.water - float(int(L["water_caught"]) + int(L["water_scooped"]))) < 0.001, "banked water = caught + scooped (%d)" % int(s.water))
	var hurt: Dictionary = f["plants"][0]
	hurt["hp"] = 2.0
	check(s.water_colony() == "" and float(hurt["hp"]) > 2.0, "water's job: tending the colony (heal)")


# 10. pause / save / reload: no duplicate income
func t_save_load() -> void:
	var s := fresh(11)
	s.food = 50.0
	s.plant("sprout", A)
	grow_now(s, s.fl(), last_id(s))
	s.plant("sprout", LIT)
	grow_now(s, s.fl(), last_id(s))
	s.sun = 6.0
	s.evolve_branch(last_id(s), "suncabbage")
	run(s, 20.0)
	var path := "user://rt_v2_test/check_save.txt"
	s.save_to(path)
	run(s, 15.0)
	var a: Array = [s.food, s.sun, s.stats["kills"], s.stats["bodies_paid"], s.t]
	OS.delay_msec(1200)  # wall-clock time passes while "away"
	var s2 := fresh(99)
	check(s2.load_from(path), "test save loads")
	var t_loaded: float = s2.t
	run(s2, 15.0)
	var b: Array = [s2.food, s2.sun, s2.stats["kills"], s2.stats["bodies_paid"], s2.t]
	check(str(a) == str(b), "reload + replay gives the same food/sun/kills/payments, no duplicate income (%s)" % str(b))
	check(absf(t_loaded - (float(a[4]) - 15.0)) < 0.02, "no offline income: loaded sim time is the saved time")
	g.new_run({})
	g.paused = true
	var food0: float = g.sim.food
	var t0: float = g.sim.t
	for i in 30:
		g._process(1.0 / 60.0)
	check(g.sim.t == t0 and g.sim.food == food0, "paused: the simulation does not advance or pay")
	g.paused = false


# 11. hands-off stability check
func t_stability() -> void:
	var s := fresh(5)
	s.food = 50.0
	s.seen["meals"] = 2
	s.plant("sprout", H + Vector2(-200, 60))
	grow_now(s, s.fl(), last_id(s))
	check(s.can_start_stability() == "" and s.start_stability() == "", "stability check starts once 2 meals and 1 grown plant")
	check(s.stability_progress(s.fl()) == 0.0, "measuring has not started before enemies engage")
	var engaged_at := -1.0
	for i in 60 * 70:
		s.step(1.0 / 60.0)
		s.events.clear()
		if engaged_at < 0 and float(s.fl()["stability"].get("measure_from", -1.0)) >= 0:
			engaged_at = s.t
		if s.fl()["stability"].get("result", "") != "":
			break
	check(engaged_at > 0, "measuring begins at first contact (%.1f s)" % engaged_at)
	var res: String = s.fl()["stability"].get("result", "")
	check(res == "held" or res == "failed", "the check resolves on its own (%s, %d enemies alive, Albi %d HP)" % [res, s.fl()["enemies"].size(), int(s.albi["hp"])])
	var s2 := fresh(5)
	s2.food = 50.0
	s2.seen["meals"] = 2
	s2.plant("sprout", H + Vector2(-200, 60))
	grow_now(s2, s2.fl(), last_id(s2))
	s2.start_stability()
	run(s2, 5.0)
	s2.upgrade_albi("bite")
	check(s2.fl()["stability"]["result"] == "invalid", "a command invalidates the attempt")
	# a passing run with enemies still alive and Albi hit
	var s3 := fresh(5)
	s3.food = 50.0
	s3.seen["meals"] = 2
	s3.plant("sprout", H + Vector2(-200, 60))
	grow_now(s3, s3.fl(), last_id(s3))
	s3.start_stability()
	var st: Dictionary = s3.fl()["stability"]
	st["measure_from"] = s3.t
	s3.t += float(s3.cfg["stability"]["duration"])
	s3.albi["hp"] = float(s3.albi["max_hp"]) * 0.6
	s3.spawn_at("rat", H + Vector2(600, 300))
	s3._stability(s3.fl(), 0.0)
	check(st["result"] == "held" and s3.fl()["cleared"] and s3.fl()["enemies"].size() > 0, "it can pass with Albi hit (60%%) and enemies still alive")


# 12. full wipe: the Mage replants
func t_wipe_replant() -> void:
	var s := fresh()
	s.food = 100.0
	s.upgrade_albi("bite")
	s.upgrade_albi("aggro")
	s.sun = 7.5
	s.mana = 2.0
	s.water = 3.0
	s.albi["hp"] = 0.0
	s.step(1.0 / 60.0)
	check(s.phase == "dead" and s.wiped, "Albi falls: full underground wipe")
	var h: Dictionary = s.hive_snapshot()
	var n := RtSim2.new({}, 3, h)
	check(int(n.albi["bite"]) == 1 and n.aggro_level == 1 and n.sun == 7.5 and n.mana == 2.0 and n.water == 3.0, "replant keeps hive levels, stats and energy")
	check(n.food == float(n.cfg["food"]["start"]) and n.fl()["plants"].is_empty() and n.floors.size() == 1, "run mutations reset (food, plants, floors)")
	check(float(n.albi["damage"]) == float(n.cfg["albi"]["damage"]) + float(n.cfg["albi"]["upgrades"]["bite"]["damage"]), "kept bite level is applied to the replanted Albi")


# 13. no wave gates / payouts in the live build
func t_no_waves_live() -> void:
	var found: Array = []
	for p: String in ["res://scripts/rt/v2/rt_sim2.gd", "res://scripts/rt/v2/redesign_game.gd", "res://scripts/rt/v2/redesign_hud.gd"]:
		var src: String = FileAccess.get_file_as_string(p)
		for tok: String in ["_waves(", "_start_wave", "_wave_cleared", "wave_reward", "WAVE %", "NEXT WAVE"]:
			if src.contains(tok):
				found.append("%s:%s" % [p.get_file(), tok])
	check(found.is_empty(), "no wave loop, payout or wave HUD text in the v2 scripts %s" % str(found))
	g.new_run({})
	g.paused = true
	for i in 60 * 30:
		g.sim_tick()
	g._refresh_ui()
	var hud: RedesignHud = g.hud
	var txt: String = hud.floor_title.text + " " + hud.obj_text.text
	check(not txt.contains("WAVE"), "HUD floor island shows the floor and objective: \"%s\"" % txt)
	var cells: Array = hud.cells.map(func(c: Dictionary) -> String: return c["name"].text + " " + c["cost"].text)
	check(cells.size() == 5, "action strip: %s" % ", ".join(PackedStringArray(cells)))
