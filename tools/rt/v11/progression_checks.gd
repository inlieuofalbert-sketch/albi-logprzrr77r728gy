extends SceneTree
## 77.70 progression changes (headless): per-floor upkeep with half-price quiet gardens, the starter seed, named
## stability failures, B4F Rivet Runners from 120 s, the garden summary, and the 45 s / Young A/B knob.
##   godot --headless --path . -s res://tools/rt/v11/progression_checks.gd
var ok := 0
var bad := 0
var lines: Array = []
const DT := 1.0 / 60.0
const SPOTS: Array = [Vector2(-230, 40), Vector2(230, 40), Vector2(-120, 150), Vector2(120, 150), Vector2(0, 220)]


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


func grown(s: RtSim7, off: Vector2) -> Dictionary:
	s.food += 50
	var why: String = s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	if why != "":
		print("plant refused: ", why)
		return {}
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	return c


func down(s: RtSim7) -> void:
	s.fl()["cleared"] = true
	var why: String = s.descend()
	if why != "":
		check(false, "descend refused: " + why)


func _initialize() -> void:
	# ---------------- per-floor upkeep
	var s := RtSim7.new({}, 11)
	s.albi["hp"] = 1e6
	s.albi["max_hp"] = 1e6
	quiet(s)
	for k in 3:
		grown(s, SPOTS[k])
	down(s)
	quiet(s)
	s.fl()["free_seed"] = 0
	for k2 in 3:
		grown(s, SPOTS[k2])
	down(s)
	quiet(s)
	s.fl()["free_seed"] = 0
	grown(s, SPOTS[0])
	var bills: Array = [s.floor_upkeep(s.floors[0]), s.floor_upkeep(s.floors[1]), s.floor_upkeep(s.floors[2])]
	check(bool(s.floors[0]["quiet"]) and not bool(s.floors[1]["quiet"]) and bills == [3, 6, 1], "per floor: quiet B1F garden pays half of 1+2+3 = %d, live B2F garden 1+2+3 = %d, the first B3F plant %d" % [bills[0], bills[1], bills[2]])
	check(s.upkeep_total() == 10, "total upkeep %d per 30 s (the 77.69 single queue charged 1+2+...+7 = 28)" % s.upkeep_total())
	s.cfg["upkeep"]["per_floor"] = false
	var old_total: int = s.upkeep_total()
	s.cfg["upkeep"]["per_floor"] = true
	check(old_total == 28, "upkeep.per_floor = false restores the single queue (%d)" % old_total)
	s.ranks["upkeep_efficiency"] = 3
	s._apply_upgrades(false)
	var lean: Array = [s.floor_upkeep(s.floors[0]), s.floor_upkeep(s.floors[1]), s.floor_upkeep(s.floors[2])]
	check(lean == [3, 6, 1], "Lean Roots x0.7 still rounds up per plant (ceil 0.7 / 1.4 / 2.1 = 1+2+3), then the quiet half: %s" % str(lean))
	s.ranks["upkeep_efficiency"] = 0
	s._apply_upgrades(false)
	s.food = 9.0
	s.upkeep_left = 0.001
	run(s, 0.05)
	var asleep: Array = []
	for f: Dictionary in s.floors:
		for c: Dictionary in f["plants"]:
			if s.is_dormant(c):
				asleep.append(String(f["id"]))
	check(asleep.size() == 1 and int(s.stats["upkeep_paid"]) >= 9, "short by 1 Morsel: payment still goes oldest first and only the newest plant (%s) falls asleep" % str(asleep))
	var gs: Array = s.garden_summary()
	check(gs.size() == 2 and String(gs[0]["status"]) == "quiet" and String(gs[1]["status"]) == "live" and float(gs[1]["heartbud_max"]) > 0.0 and int(gs[0]["upkeep"]) == 3, "garden summary: %s" % str(gs.map(func(r: Dictionary) -> String: return "%s %s upkeep %d hb %d/%d" % [r["id"], r["status"], int(r["upkeep"]), int(r["heartbud"]), int(r["heartbud_max"])])))
	# ---------------- starter seed
	s = RtSim7.new({}, 21)
	quiet(s)
	check(not s.has_free_seed(), "B1F has no starter seed")
	grown(s, SPOTS[0])
	down(s)
	quiet(s)
	check(s.has_free_seed() and s.price("sprout") == 0, "first entry to B2F: one free Common Sprout (price %d)" % s.price("sprout"))
	s.food = 0.0
	var why: String = s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-150, 60))
	var seed: Dictionary = s.fl()["plants"][-1] if why == "" else {}
	check(why == "" and s.food == 0.0 and int(seed.get("invested", -1)) == 0 and bool(seed.get("starter_seed", false)), "planted with 0 Morsels in the bank; planting-cost basis 0")
	check(not s.has_free_seed() and s.price("sprout") > 0, "used up: the next Sprout costs %d" % s.price("sprout"))
	check(s.compost_return(seed) == 0, "composting the unpaid starter seed returns 0")
	check(float(seed["grow"]) < 1.0 and s.floor_upkeep(s.fl()) == 0, "it pays no upkeep until it matures")
	s.debug_goto_floor("b1f")
	s.debug_goto_floor("b2f")
	check(not s.has_free_seed(), "revisiting B2F grants no second seed")
	s.debug_goto_floor("b3f")
	check(s.has_free_seed(), "first entry to B3F grants its own seed")
	var cap_s := RtSim7.new({}, 22)
	quiet(cap_s)
	grown(cap_s, SPOTS[0])
	down(cap_s)
	quiet(cap_s)
	for k3 in cap_s.capacity(cap_s.fl()):
		cap_s.food += 50
		cap_s.fl()["free_seed"] = 0
		cap_s.plant("sprout", Vector2(cap_s.fl()["heart"]) + SPOTS[k3 % SPOTS.size()])
	cap_s.fl()["free_seed"] = 1
	var full: String = cap_s.plant("sprout", Vector2(cap_s.fl()["heart"]) + Vector2(0, 150))
	check(full.begins_with("No room") and cap_s.has_free_seed(), "slot rules still apply: '%s' (the seed is kept)" % full)
	# ---------------- named stability failures
	s = RtSim7.new({}, 31)
	quiet(s)
	s.seen["meals"] = 2
	var victim: Dictionary = grown(s, Vector2(-150, 60))
	grown(s, Vector2(150, 60))
	check(s.start_stability() == "", "check started")
	s._engage(s.fl())
	s._plant_dies(s.fl(), victim)
	run(s, 0.05)
	var st: Dictionary = s.fl()["stability"]
	check(String(st.get("result", "")) == "failed" and String(st.get("why", "")) == "%s the %s died." % [String(victim["name"]), s.plant_label(victim)], "a lost plant is named: '%s'" % String(st.get("why", "")))
	st["result"] = "invalid"
	check(s.start_stability() == "", "a new attempt starts")
	s._engage(s.fl())
	s.albi["hp"] = 6.0
	run(s, 41.0)
	st = s.fl()["stability"]
	check(String(st.get("why", "")).begins_with("Albi ended at ") and String(st.get("why", "")).contains("HP (needs %d)" % ceili(float(s.albi["max_hp"]) * 0.5)), "low HP shows the HP and the threshold: '%s'" % String(st.get("why", "")))
	# ---------------- B4F Rivet Runners from 120 s
	var t := RtSim7.new({}, 41)
	t.debug_goto_floor("b4f")
	var early: int = 0
	var late: int = 0
	for mins: float in [0.0, 1.0, 1.95]:
		t.fl()["active_t"] = mins * 60.0
		for i in 2000:
			if t._pick_kind(t.fl()) == "rivet_roach":
				early += 1
	t.fl()["active_t"] = 180.0
	for i2 in 2000:
		if t._pick_kind(t.fl()) == "rivet_roach":
			late += 1
	check(early == 0 and late > 100, "B4F: no Rivet Runner picks before 120 s (%d of 6000), %d%% at 3 min" % [early, roundi(late / 20.0)])
	# ---------------- 45 s / Young A/B knob
	var y := RtSim7.new({}, 51)
	y.cfg["growth_stages"]["grow_mult"] = 5.625
	y.cfg["growth_stages"]["young_at"] = 0.6
	y._apply_upgrades(false)
	quiet(y)
	y.albi["reach"] = 0.0
	y.food += 50
	y.plant("sprout", Vector2(y.fl()["heart"]) + Vector2(-150, 60))
	var sp: Dictionary = y.fl()["plants"][-1]
	check(is_equal_approx(float(sp["grow_time"]), 45.0), "A/B knob: a Sproutling takes %.0f s" % float(sp["grow_time"]))
	run(y, 20.0)
	var e: Dictionary = y.spawn_at("rat", Vector2(sp["pos"]) + Vector2(30, 0))
	e["hp"] = 100.0
	e["max_hp"] = 100.0
	e["aware"] = true
	e["speed"] = 0.0
	var hp0: float = float(e["hp"])
	run(y, 5.0)
	check(is_equal_approx(float(e["hp"]), hp0), "Seed / Sprout (before 27 s) never attacks")
	run(y, 10.0)
	var dealt_young: float = hp0 - float(e["hp"])
	check(dealt_young > 0.0 and y.floor_upkeep(y.fl()) == 0, "Young (27-45 s) attacks (%.1f damage dealt) and still pays no upkeep" % dealt_young)
	var full_dmg: float = float(y.cfg["plants"]["sprout"]["damage"])
	sp["_young"] = true
	var half: float = float(y.unit_pc(sp)["damage"])
	sp.erase("_young")
	check(is_equal_approx(half, full_dmg * 0.5), "Young hits at half damage (%.2f of %.2f)" % [half, full_dmg])
	run(y, 12.0)
	check(float(sp["grow"]) >= 1.0, "mature at 45 s")
	var summary: String = "%d ok, %d failed" % [ok, bad]
	print(summary)
	lines.append(summary)
	var fo := FileAccess.open("res://docs/rt/v11/progression_checks.txt", FileAccess.WRITE)
	if fo != null:
		fo.store_string("\n".join(lines) + "\n")
	quit()
