extends SceneTree
## 77.94 ant logistics + fruit upkeep checks on RtSimAnts. Headless:
##   godot --headless --path . -s res://tools/rt/v12/ants_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func fresh(sd: int = 4) -> RtSimAnts:
	var s := RtSimAnts.new({}, sd, {})
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	s.upkeep_left = 1e9
	s.food = 200
	s.lairs_on = false
	f["bulb_slots"] = int(f["bulb_slots"]) + 8
	return s


## One porter, one medic, one Fruit Flower on one vulnerable road (Albi -> Root Node).
func world() -> RtSimAnts:
	var s := fresh()
	var f: Dictionary = s.fl()
	s.plant_special("root_node", s.native_to_ground(Vector2(176, 176)))
	f["plants"][-1]["grow"] = 1.0
	var nest: Dictionary = MealScenario.put(s, "ant_nursery", Vector2(150, 196))
	s.ants.append({"id": s._id(), "home": int(nest["id"]), "pos": s.native_to_ground(Vector2(152, 200)), "state": "idle", "body": -1, "think": 0.2, "face": 0, "t": 0.0, "sock": ""})
	s.add_medic(nest, Vector2(156, 200))
	for i in 300:
		s.step(DT)   # the road grows in
	return s


func run_until(s: RtSimAnts, secs: float, cond: Callable) -> bool:
	for i in int(secs / DT):
		s.step(DT)
		if cond.call():
			return true
	return false


func _initialize() -> void:
	var s := world()
	var f: Dictionary = s.fl()
	var rid: StringName = s.roads.keys()[0]
	var spot: Vector2 = s._road_point(rid) + Vector2(0, 10)
	check(s.plant_fruit(s.native_to_ground(spot), false) != "", "Fruit Flowers stay locked until Fruiting Gardens is bought")
	check(s.unlock_fruiting() == "", "Fruiting Gardens unlocked (%d Morsels)" % int(s.AD["fruit"]["unlock_cost"]))
	check(s.plant_fruit(s.native_to_ground(Vector2(300, 140)), false) != "", "a Fruit Flower away from the root road is refused")
	var food0: float = s.food
	check(s.plant_fruit(s.native_to_ground(spot), false) == "" and absf(food0 - s.food - float(s.AD["fruit"]["plant_cost"])) < 0.01, "a Fruit Flower along the road costs %d Morsels once" % int(s.AD["fruit"]["plant_cost"]))
	var fl0: Dictionary = f["plants"][-1]
	fl0["grow"] = 1.0
	# porter delivers prey while the medic harvests
	var body: Dictionary = s.add_body("rat", Vector2(110, 184))
	var got_fruit: bool = run_until(s, 30.0, func() -> bool: return s.logi_log.any(func(x): return x["what"] == "credited"))
	check(got_fruit and s.reserve > 0.0, "the medic harvests and delivers fruit: reserve %.0f" % s.reserve)
	var swallowed: bool = run_until(s, 25.0, func() -> bool: return s.stats["paid_ids"].has(int(body["id"])))
	check(swallowed and s.ant_log.any(func(x): return x["what"] == "drop" and int(x["body"]) == int(body["id"])), "the porter delivers the rat to Albi's rootvine and it is eaten")
	s.ant_bill_left = 0.01
	var b0: Dictionary = s.ant_bill()
	var food1: float = s.food
	s.step(DT)
	var up: Dictionary = s.logi_log.filter(func(x): return x["what"] == "ant_upkeep")[-1]
	check(int(up["fruit"]) > 0 and int(up["morsels"]) < int(up["bill"]) and absf(food1 - s.food - float(up["morsels"])) < 0.01, "ant upkeep: bill %d, fruit covers %d, Morsels due %d (readout said %d / %d / %d)" % [int(up["bill"]), int(up["fruit"]), int(up["morsels"]), int(b0["bill"]), int(b0["cover"]), int(b0["due"])])
	# next delivery: the road is damaged mid-delivery -> drop, repair, recover, credit once
	var carrying: bool = run_until(s, 30.0, func() -> bool: return s.medics[0]["state"] == "carry")
	var carried_id: int = int(s.medics[0]["carry"])
	check(carrying and carried_id >= 0, "the medic is carrying its next fruit (item %d)" % carried_id)
	s.damage_road(rid, float(s.RD["roads"]["hp"]) * 0.7)
	run_until(s, 1.0, func() -> bool: return s.logi_log.any(func(x): return x["what"] == "dropped" and int(x["id"]) == carried_id))
	var dropped: Dictionary = s.item_by_id(carried_id)
	check(String(dropped.get("state", "")) == "dropped" and s.medics[0]["job"].get("kind", "") == "repair", "the road goes critical: the medic drops the fruit where it is and goes to repair")
	var fixed: bool = run_until(s, 20.0, func() -> bool: return float(s.roads[rid]["hp"]) >= float(s.RD["roads"]["hp"]))
	check(fixed, "the medic repairs the road to full")
	var again: bool = run_until(s, 30.0, func() -> bool: return s.credited.has(carried_id))
	var n_credit: int = s.logi_log.filter(func(x): return x["what"] == "credited" and int(x["id"]) == carried_id).size()
	check(again and n_credit == 1 and not s.logi_log.any(func(x): return x["what"] == "double_credit_blocked"), "the dropped fruit is recovered and credits upkeep exactly once")
	# severed road needs reconnecting
	s.damage_road(rid, 99.0)
	run_until(s, 10.0, func() -> bool: return s.logi_log.any(func(x): return x["what"] == "needs_reconnect"))
	check(not s.road_live(rid), "a severed road is not repaired by medics: it still needs Reconnect")
	check(s.reconnect_road(rid) == "" and s.road_live(rid), "Reconnect restores it")
	# Lock protects the earmark
	var s2 := world()
	s2.food = 25.0
	s2.earmark = 20.0
	s2.lock_on = true
	check(s2.plant_special("root_node", s2.native_to_ground(Vector2(300, 186))) != "" and s2.food == 25.0, "Lock on: a 14-Morsel Root Node can't spend the 20 reserved (5 spendable)")
	s2.lock_on = false
	check(s2.plant_special("root_node", s2.native_to_ground(Vector2(300, 186))) == "", "Lock off: the same purchase goes through")
	# Auto-plant uses designated spots only
	var s3 := world()
	s3.unlock_fruiting()
	s3.earmark = 30.0
	var rid3: StringName = s3.roads.keys()[0]
	var d1: Vector2 = s3._road_point(rid3) + Vector2(0, 10)
	var n0: int = s3.fl()["plants"].size()
	s3.auto_plant = true
	s3.step(DT)
	check(s3.fl()["plants"].size() == n0, "Auto-plant with no designated spot plants nothing")
	s3.designate(d1)
	s3.step(DT)
	var newp: Dictionary = s3.fl()["plants"][-1]
	check(s3.fl()["plants"].size() == n0 + 1 and String(newp["species"]) == "flower_fruit" and s3.anchor_n(newp).distance_to(d1) < 1.5 and s3.earmark == 30.0 - float(s3.AD["fruit"]["plant_cost"]), "Auto-plant fills only the designated spot, paid from the flower budget")
	# direct order overrides the slider
	var s4 := world()
	s4.unlock_fruiting()
	var rid4: StringName = s4.roads.keys()[0]
	s4.plant_fruit(s4.native_to_ground(s4._road_point(rid4) + Vector2(0, 10)), false)
	s4.fl()["plants"][-1]["grow"] = 1.0
	run_until(s4, 12.0, func() -> bool: return s4.items.any(func(it): return it["state"] == "ripe"))
	var hurt: Dictionary = MealScenario.put(s4, "sprout", Vector2(200, 150))
	hurt["hp"] = float(hurt["max_hp"]) * 0.8
	s4.medic_focus = 1.0
	s4.medics[0]["job"] = {}
	s4.medics[0]["state"] = "idle"
	var aj: Dictionary = s4.auto_job(s4.medics[0])
	check(String(aj.get("kind", "")) == "harvest", "slider at Harvest: Auto picks the ripe fruit over routine healing")
	check(s4.order("plant", int(hurt["id"])) == "" and String(s4.medics[0]["job"]["kind"]) == "heal" and bool(s4.medics[0]["direct"]), "a direct order on the plant overrides the slider")
	# leaves: scarce, richer with Leafy Roots, different per type
	var s5 := world()
	var v0: float = s5.leaf_value("leaf_heart")
	var w0: float = s5.leaf_value("leaf_willow")
	var e0: float = float(s5.AD["leaves"]["drop_every_s_by_rank"][0])
	s5.food = 200
	for k in 3:
		s5.buy_leafy()
	check(s5.leafy_rank == 3 and float(s5.AD["leaves"]["drop_every_s_by_rank"][3]) < e0 and s5.leaf_value("leaf_heart") > v0, "Leafy Roots: leaves fall every %.0f s instead of %.0f s and are worth more (heart leaf %.1f -> %.1f)" % [float(s5.AD["leaves"]["drop_every_s_by_rank"][3]), e0, v0, s5.leaf_value("leaf_heart")])
	check(v0 != w0, "leaf types feed ants differently (heart %.1f, willow %.1f)" % [v0, w0])
	print("ants_checks: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
