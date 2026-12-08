extends SceneTree
## 77.95 Lantern Tree checks on RtSimLantern. Headless:
##   godot --headless --path . -s res://tools/rt/v12/lantern_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func fresh(sd: int = 4) -> RtSimLantern:
	var s := RtSimLantern.new({}, sd, {})
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	s.upkeep_left = 1e9
	s.food = 300
	s.lairs_on = false
	f["bulb_slots"] = int(f["bulb_slots"]) + 8
	return s


func node(s: RtSimLantern, at: Vector2) -> Dictionary:
	var why: String = s.plant_special("root_node", s.native_to_ground(at))
	if why != "":
		print("  node: ", why)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	return c


## A stealth roach walks in from the east along y = 186; returns [native x where it was first revealed, hp lost before reaching Albi's bite].
func approach(s: RtSimLantern) -> Array:
	var e: Dictionary = s.spawn_stealth("roach", Vector2(468, 186))
	e["path_to"] = s.native_to_ground(Vector2(262, 186))
	e["wander"] = false
	var hp0: float = float(e["hp"])
	var first_x: float = -1.0
	var hidden_before: bool = true
	for i in 1200:
		s.step(DT)
		if not s.fl()["enemies"].has(e):
			break
		if s.targetable(e) and first_x < 0.0:
			first_x = s.native_of(e["pos"]).x
		if first_x < 0.0 and s.targetable(e):
			hidden_before = false
		if not e.has("path_to"):
			break
	return [first_x, hp0 - float(e["hp"]), e, hidden_before]


func _initialize() -> void:
	# ---- basic light scales with AoE
	var s := fresh()
	var n0: Dictionary = node(s, Vector2(300, 186))
	var L0: Dictionary = s.light_of(n0)
	s.RD["root_node"]["aoe_native"] = 90
	var L1: Dictionary = s.light_of(n0)
	check(float(L0["range"]) > 0.0 and float(L1["range"]) > float(L0["range"]) and float(L1["energy"]) > float(L0["energy"]) and float(L0["reveal"]) == 0.0, "a plain Root Node gives basic light that grows with its AoE (range %.0f -> %.0f) and reveals nothing" % [float(L0["range"]), float(L1["range"])])
	# ---- darkness: a plain node does not reveal
	var s0 := fresh()
	node(s0, Vector2(300, 186))
	var r0: Array = approach(s0)
	check(float(r0[0]) < 0.0, "a stealth roach passing a plain Root Node stays untargetable")
	# ---- Lesser
	var s1 := fresh()
	var t1: Dictionary = node(s1, Vector2(300, 186))
	check(s1.upgrade_lantern(int(t1["id"])) == "" and s1.tier_of(t1) == 1, "Root Node -> Lesser Lantern Tree (%d Morsels)" % int(s1.LT["tiers"][1]["cost"]))
	var r1: Array = approach(s1)
	check(float(r1[0]) > 0.0, "the roach is hidden in the dark and becomes targetable inside Lesser coverage (at x %.0f)" % float(r1[0]))
	check(float(r1[1]) == 0.0, "the Lantern Tree deals no damage (roach hp lost on the way: %.1f)" % float(r1[1]))
	# ---- Greater reveals sooner
	var s2 := fresh()
	var t2: Dictionary = node(s2, Vector2(300, 186))
	s2.upgrade_lantern(int(t2["id"]))
	check(s2.upgrade_lantern(int(t2["id"])) == "" and s2.tier_of(t2) == 2, "Lesser -> Greater Lantern Tree (%d Morsels)" % int(s2.LT["tiers"][2]["cost"]))
	var r2: Array = approach(s2)
	check(float(r2[0]) > float(r1[0]) + 10.0, "the Greater Tree reveals it sooner (x %.0f vs %.0f)" % [float(r2[0]), float(r1[0])])
	# ---- walls block reveal
	var s3 := fresh()
	var t3: Dictionary = node(s3, Vector2(300, 186))
	s3.upgrade_lantern(int(t3["id"]))
	s3.upgrade_lantern(int(t3["id"]))
	var e3: Dictionary = s3.spawn_stealth("roach", Vector2(350, 186))
	s3.step(DT)
	var open_rev: bool = s3.targetable(e3)
	s3.vis_walls.append([Vector2(326, 150), Vector2(326, 230)])
	s3.step(DT)
	check(open_rev and not s3.targetable(e3), "a wall between the tree and the roach blocks the reveal")
	s3.vis_walls.clear()
	s3.step(DT)
	# overlapping lanterns, then back to stealth
	var t4: Dictionary = node(s3, Vector2(340, 160))
	s3.upgrade_lantern(int(t4["id"]))
	s3.step(DT)
	var by: Array = s3.revealed_by(e3)
	s3._plant_dies(s3.fl(), t3)
	s3.step(DT)
	check(by.size() == 2 and s3.targetable(e3), "with two lanterns covering it, losing one keeps the roach revealed")
	e3["pos"] = s3.native_to_ground(Vector2(440, 230))
	s3.step(DT)
	check(not s3.targetable(e3), "out of every lantern's light it returns to stealth")
	e3["pos"] = s3.native_to_ground(Vector2(350, 172))
	s3.step(DT)
	var back: bool = s3.targetable(e3)
	s3._plant_dies(s3.fl(), t4)
	s3.step(DT)
	check(back and not s3.targetable(e3), "destroying the last tree covering it returns it to stealth")
	# ---- fog follows the light
	var s5 := fresh()
	s5.fog_on = true
	var t5: Dictionary = node(s5, Vector2(300, 186))
	s5.upgrade_lantern(int(t5["id"]))
	s5.upgrade_lantern(int(t5["id"]))
	s5.step(DT)
	var lit: Vector2 = Vector2(372, 186)
	var vis_before: int = s5.fog_at(lit)
	s5._plant_dies(s5.fl(), t5)
	s5.step(DT)
	check(vis_before == 2 and s5.fog_at(lit) == 1, "ground only the lantern lit is visible, then explored when the lantern is lost")
	print("lantern_checks: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
