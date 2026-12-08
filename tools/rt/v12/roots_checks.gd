extends SceneTree
## 77.93 surface roots acceptance checks on RtSimRoots. Headless:
##   godot --headless --path . -s res://tools/rt/v12/roots_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func fresh(sd: int = 4) -> RtSimRoots:
	var s := RtSimRoots.new({}, sd, {})
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	s.upkeep_left = 1e9
	s.food = 800
	s.lairs_on = false
	f["bulb_slots"] = int(f["bulb_slots"]) + 8
	return s


func grow(s: RtSimRoots) -> void:
	for c: Dictionary in s.fl()["plants"]:
		c["grow"] = 1.0


func run(s: RtSimRoots, secs: float) -> void:
	for i in int(secs / DT):
		s.step(DT)


func _initialize() -> void:
	var s := fresh()
	var f: Dictionary = s.fl()
	# ---- 1. three roles connect; ordinary units don't get roads; moss inside a node's AoE
	check(s.plant_special("root_node", s.native_to_ground(Vector2(176, 176))) == "", "Root Node planted west of Albi")
	var node: Dictionary = f["plants"][-1]
	node["grow"] = 1.0
	var mend: Dictionary = MealScenario.put(s, "mender", Vector2(292, 170))
	var spr: Dictionary = MealScenario.put(s, "sprout", Vector2(150, 192))
	grow(s)
	run(s, 0.2)
	var roles: Array = []
	for r: Dictionary in s.root_log:
		if r["what"] == "road":
			roles.append(r["roles"])
	var flat: Array = []
	for rr: Array in roles:
		flat += rr
	check(roles.size() == 2 and flat.has("albi") and flat.has("root_node") and flat.has("mage_healer"), "roads join Albi, the Root Node and the Mage Healer (%s)" % str(roles))
	check(s.try_road(spr, node) != "" and not s.rn.add_link(&"bad", Vector2(150, 192), Vector2(176, 176), 7, false, &"plant", &"root_node"), "an ordinary Sprout is refused a primary road")
	check(s.moss.has(int(spr["id"])) and int(s.moss[int(spr["id"])]["node"]) == int(node["id"]), "the Sprout inside the node's AoE gets a moss attachment to it")
	# ---- 2. outside range; node removal; reassignment
	var far: Dictionary = MealScenario.put(s, "sprout", Vector2(232, 214))
	far["grow"] = 1.0
	run(s, 0.1)
	var dist: float = s.anchor_n(far).distance_to(s.anchor_n(node))
	check(not s.moss.has(int(far["id"])) and String(far.get("attach", "")) == "none", "a Sprout %.0f px from the node (AoE %d) gets no attachment" % [dist, int(s.RD["root_node"]["aoe_native"])])
	check(s.plant_special("root_node", s.native_to_ground(Vector2(130, 170))) == "", "a second Root Node nearby")
	var node2: Dictionary = f["plants"][-1]
	node2["grow"] = 1.0
	run(s, 0.1)
	s._plant_dies(f, node)
	run(s, 0.1)
	var lost: bool = s.root_log.any(func(x): return x["what"] == "moss_lost" and int(x["plant"]) == int(spr["id"]))
	var again: bool = s.moss.has(int(spr["id"])) and int(s.moss[int(spr["id"])]["node"]) == int(node2["id"])
	check(lost and again, "node lost: its moss goes, and the Sprout reassigns to the other node in range")
	check(not s.rn.moss_connectors.values().any(func(m): return String(m.owner) == "node_%d" % int(node["id"])), "no moss connector of the dead node is left")
	# ---- 3. stable seeds: reload grows the same route; buried stretches keep the connection
	var s3 := fresh(9)
	var f3: Dictionary = s3.fl()
	s3.plant_special("root_node", s3.native_to_ground(Vector2(300, 186)))
	grow(s3)
	run(s3, 0.5)
	run(s3, 3.5)
	var id: StringName = s3.roads.keys()[0]
	var spine0: PackedVector2Array = s3.rn.spine(id)
	var dips: Array = s3.rn.links[id].dips
	var saved: Dictionary = s3.save_roots()
	var s4 := fresh(9)
	s4.fl()["plants"] = f3["plants"].duplicate(true)
	s4.load_roots(saved)
	var spine1: PackedVector2Array = s4.rn.spine(id)
	check(spine0 == spine1 and spine0.size() > 2, "reload from the saved seed grows the identical route (%d points)" % spine0.size())
	check(not dips.is_empty(), "the road dives into stone/ground %d time(s): %s" % [dips.size(), str(dips)])
	var mid_buried: Vector2 = s3.rn._at(spine0, (dips[0].x + dips[0].y) * 0.5) if not dips.is_empty() else Vector2.ZERO
	check(s3.road_live(id) and not s3.rn.on_exposed(id, mid_buried, 2.0), "across the buried stretch the gameplay link stays live (exposed = false there)")
	# ---- 4. ant speed: exposed road / buried / moss / stone; Ant Bloom on and off
	var s5 := fresh(9)
	var f5: Dictionary = s5.fl()
	s5.plant_special("root_node", s5.native_to_ground(Vector2(300, 186)))
	s5.fl()["plants"][-1]["grow"] = 1.0
	var sp5: Dictionary = MealScenario.put(s5, "sprout", Vector2(316, 206))
	grow(s5)
	run(s5, 4.0)
	var rid: StringName = s5.roads.keys()[0]
	var sp: PackedVector2Array = s5.rn.spine(rid)
	var dd: Array = s5.rn.links[rid].dips
	var exposed: Vector2 = s5.rn._at(sp, 8.0)
	var buried: Vector2 = s5.rn._at(sp, (dd[0].x + dd[0].y) * 0.5) if not dd.is_empty() else exposed
	var mp: PackedVector2Array = s5.rn.moss_connectors.values()[0].path if not s5.rn.moss_connectors.is_empty() else PackedVector2Array([Vector2(-99, -99)])
	var moss_p: Vector2 = mp[maxi(0, mp.size() - 2)]   # the moss end near the unit, away from any road
	var stone: Vector2 = Vector2(240, 120)
	check(s5.ant_speed_mult(exposed) == 1.0, "no Ant Bloom: exposed road gives no bonus")
	check(s5.plant_special("bloom_ant", s5.native_to_ground(Vector2(300, 220))) == "", "Ant Bloom planted")
	var bloom: Dictionary = f5["plants"][-1]
	bloom["grow"] = 1.0
	run(s5, 0.1)
	var m: Array = [s5.ant_speed_mult(exposed), s5.ant_speed_mult(buried), s5.ant_speed_mult(moss_p), s5.ant_speed_mult(stone)]
	check(absf(m[0] - 1.25) < 0.001 and m[1] == 1.0 and m[2] == 1.0 and m[3] == 1.0, "with the Ant Bloom: exposed road x%.2f, buried x%.2f, moss x%.2f, stone x%.2f" % m)
	check(s5.moss.has(int(bloom["id"])) or String(bloom.get("attach", "")) != "", "the Ant Bloom gets its own moss attachment (%s)" % String(bloom.get("attach", "")))
	s5._plant_dies(f5, bloom)
	check(s5.ant_speed_mult(exposed) == 1.0, "Ant Bloom destroyed: the road bonus is gone")
	s5.damage_road(rid, 99.0)
	check(not s5.road_live(rid) and s5.reconnect_road(rid) == "" and s5.road_live(rid), "a severed road stays broken until reconnected")
	# ---- 5. fog: three states, discovery
	var s6 := fresh(5)
	s6.fog_on = true
	run(s6, 0.1)
	var c0: Array = s6.fog_counts()
	check(c0[0] > 0 and c0[2] > 0, "fog starts: %d undiscovered, %d explored, %d visible samples" % c0)
	var p6: Dictionary = MealScenario.put(s6, "sprout", Vector2(186, 176))
	p6["grow"] = 1.0
	run(s6, 0.1)
	s6.plant_special("root_node", s6.native_to_ground(Vector2(140, 176)))
	s6.fl()["plants"][-1]["grow"] = 1.0
	run(s6, 0.1)
	var west: Vector2 = Vector2(80, 180)
	check(s6.fog_at(west) == 2, "a Root Node further west reveals new ground (visible)")
	s6._plant_dies(s6.fl(), s6.fl()["plants"][-1])
	run(s6, 0.1)
	var c1: Array = s6.fog_counts()
	check(s6.fog_at(west) == 1 and c1[1] > 0 and c1[0] > 0, "when it dies that ground stays explored (dimmed), not undiscovered (%s)" % str(c1))
	print("roots_checks: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
