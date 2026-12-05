extends SceneTree
## Headless checks for the isolated sunlight-specialist test. Run:
##   godot --headless --path . -s res://tools/rt/sun_test/sun_checks.gd
const DT: float = 1.0 / 30.0
var fails: int = 0
var oks: int = 0
var report: Dictionary = {}


func ok(c: bool, what: String) -> void:
	if c:
		oks += 1
	else:
		fails += 1
	print(("ok   " if c else "FAIL ") + what)


func run(g: RtSim, secs: float, policy: Callable = Callable()) -> void:
	var k: float = 0.0
	while k < secs and g.phase == "play":
		if policy.is_valid():
			policy.call(g)
		g.step(DT)
		k += DT


func snap(g: RtSim) -> Dictionary:
	return {"t": snappedf(g.t, 0.001), "food": snappedf(g.food, 0.0001), "kills": g.stats["kills"], "paid": g.stats["paid_ids"].duplicate(),
			"hp": g.albi["hp"], "swallowed": g.stats["food_swallowed"], "digested": g.stats["food_digested"], "reached": g.stats["reached_albi"], "phase": g.phase}


const SPOTS: Array[Vector2] = [Vector2(-190, 40), Vector2(190, 60), Vector2(0, 230), Vector2(-150, 240), Vector2(160, 250)]


func offspring(g: RtSim) -> void:
	var f: Dictionary = g.fl()
	var n: int = 0
	for c: Dictionary in f["plants"]:
		if c["species"] == "spitter" or c["species"] == "gulper":
			n += 1
	if n >= SPOTS.size():
		return
	var sp: String = "gulper" if n == 1 else "spitter"
	if g.food >= g.price(sp):
		g.plant(sp, f["heart"] + SPOTS[n])


func _init() -> void:
	# 1. switched on but unused: identical to the normal game
	var same: bool = true
	for seed: int in [3, 5, 8, 11]:
		for pol in [Callable(), offspring]:
			var a := RtSim.new({}, seed)
			var b := RtSim.new({}, seed)
			b.enable_sun_test()
			run(a, 240.0, pol)
			run(b, 240.0, pol)
			if snap(a) != snap(b):
				same = false
				print("   differs seed %d: %s vs %s" % [seed, snap(a), snap(b)])
	ok(same, "sun test switched on but no Sprout planted: food, kills, paid bodies, Albi HP and swallow/digest totals identical to the normal game (4 seeds x 2 policies x 240 s)")
	# 2. geography
	var g := RtSim.new({}, 3)
	g.enable_sun_test()
	var f: Dictionary = g.fl()
	var heart_lit: bool = g.is_lit(f, f["heart"])
	var albi_edge_lit: bool = false
	for i in 36:
		if g.is_lit(f, f["heart"] + Vector2.from_angle(TAU * i / 36.0) * float(g.cfg["albi"]["radius"])):
			albi_edge_lit = true
	ok(not heart_lit and not albi_edge_lit and g.sun_patches(f).size() == 3, "B1F has 3 sunlit patches and Albi (heart and his whole body radius) is in shade")
	ok(g.sun_patches(g._new_floor("b2f", "B2F")).is_empty(), "B2F has no sunlit patches (enclosed)")
	# 3. evolution is discoverable and gated by light
	g.food = 50.0
	var shade_p: Vector2 = f["heart"] + Vector2(-190, 40)
	ok(g.plant("sprout", shade_p) == "", "a Sprout can be bought and planted in shade")
	var sp: Dictionary = f["plants"][0]
	ok(g.why_not_evolve(sp) == "Still growing.", "a growing Sprout shows why it cannot evolve yet")
	run(g, 6.0)
	var before: float = g.food
	var spent_before: float = float(g.stats["food_spent"])
	ok(g.why_not_evolve(sp) == "Requires sunlight" and g.evolve(int(sp["id"])) == "Requires sunlight" and g.food == before and float(g.stats["food_spent"]) == spent_before, "in shade the Sunfan option is shown as unavailable: \"Requires sunlight\" (no food spent)")
	ok(sp["species"] == "sprout", "the shaded Sprout stays a Sprout")
	var pA: Dictionary = g.cfg["sunlight"]["patches"]["b1f"][0]
	var lit_p: Vector2 = Vector2(pA["pos"][0], pA["pos"][1])
	ok(g.plant("sprout", lit_p) == "", "a Sprout can be planted inside a sunlit patch")
	var sl: Dictionary = f["plants"][1]
	run(g, 6.0)
	var spent0: float = float(g.stats["food_spent"])
	var cost: int = g.price("evolve_sunfan")
	ok(g.evolve(int(sl["id"])) == "" and sl["species"] == "sunfan" and float(g.stats["food_spent"]) == spent0 + cost, "the sunlit Sprout evolves into a Sunfan for %d food, charged once" % cost)
	var sun0: float = float(g.stats["food_sun"])
	run(g, 3.0)
	ok(float(g.stats["food_sun"]) == sun0, "a Sunfan still growing makes no food")
	run(g, 4.0)
	var s1: float = float(g.stats["food_sun"])
	run(g, 10.0)
	var made: float = float(g.stats["food_sun"]) - s1
	ok(absf(made - 1.0) < 0.02 and sl.get("producing", false), "a grown, lit, connected Sunfan makes %.3f food in 10 s (0.1/s experimental)" % made)
	# 4. connection: Sunfan in the far patch through a bridge plant; remove the bridge
	var g2 := RtSim.new({}, 3)
	g2.enable_sun_test()
	g2.food = 100.0
	var f2: Dictionary = g2.fl()
	var pB: Dictionary = g2.cfg["sunlight"]["patches"]["b1f"][1]
	var farp: Vector2 = Vector2(pB["pos"][0], pB["pos"][1])
	ok(g2.plant("sprout", farp) == "Outside Albi's creep.", "the far patch is outside Albi's own creep")
	ok(g2.plant("sprout", Vector2(1160, 760)) == "", "a bridge Sprout extends the creep toward it")
	run(g2, 6.0)
	ok(g2.plant("sprout", farp) == "", "then a Sprout can grow in the far patch")
	var far: Dictionary = f2["plants"][1]
	run(g2, 6.0)
	g2.evolve(int(far["id"]))
	run(g2, 7.0)
	ok(far.get("producing", false) and g2.is_connected_to_heart(f2, far), "the far Sunfan is connected through the bridge and produces")
	f2["plants"].erase(f2["plants"][0])  # the bridge is eaten
	var sb: float = float(g2.stats["food_sun"])
	run(g2, 5.0)
	ok(not g2.is_connected_to_heart(f2, far) and not far.get("producing", true) and float(g2.stats["food_sun"]) == sb, "when the bridge plant is gone the far Sunfan is disconnected: it stays alive and makes nothing")
	ok(float(far["hp"]) == float(far["max_hp"]), "disconnection does not hurt the Sunfan (no wither)")
	# 5. darkness never harms: B2F, no enemies, a long time
	var g3 := RtSim.new({}, 3)
	g3.enable_sun_test()
	var b2: Dictionary = g3._new_floor("b2f", "B2F")
	g3.floors.append(b2)
	g3.cur = 1
	g3.food = 20.0
	b2["calm_left"] = 9999.0
	g3.plant("sprout", b2["heart"] + Vector2(-190, 40))
	var hp0: float = float(g3.albi["hp"])
	run(g3, 120.0)
	var dsp: Dictionary = b2["plants"][0]
	ok(float(g3.albi["hp"]) == hp0 and float(dsp["hp"]) == float(dsp["max_hp"]) and g3.why_not_evolve(dsp) == "Requires sunlight", "in the dark on B2F nothing withers: Albi and a Sprout keep full HP for 120 s; the Sprout simply cannot become a Sunfan there")
	# 6. food ledger and feeding untouched
	var g4 := RtSim.new({}, 5)
	g4.enable_sun_test()
	run(g4, 240.0, func(x: RtSim) -> void: _sun_first(x, 2))
	var ledger: float = float(g4.cfg["food"]["start"]) + float(g4.stats["food_swallowed"]) + float(g4.stats["food_digested"]) + float(g4.stats["food_sun"]) + float(g4.stats["food_garden"]) - float(g4.stats["food_spent"])
	ok(absf(ledger - g4.food) < 0.01, "food ledger balances with Sunfans: start + swallowed + digested + sunlight + garden - spent = bank (%.2f vs %.2f); sunlight never touches bodies, swallows or digestion" % [ledger, g4.food])
	var paid_unique: bool = true
	var seen: Dictionary = {}
	for id in g4.stats["paid_ids"]:
		if seen.has(id):
			paid_unique = false
		seen[id] = true
	ok(paid_unique, "every body still pays at most once with Sunfans planted")
	print("\n%d ok, FAILS: %d" % [oks, fails])
	quit(1 if fails > 0 else 0)


## policy used by the ledger check: n Sunfans in the two near patches/bridge, then offspring
func _sun_first(g: RtSim, n: int) -> void:
	var f: Dictionary = g.fl()
	var pats: Array = g.cfg["sunlight"]["patches"]["b1f"]
	var want: Array = [Vector2(pats[0]["pos"][0], pats[0]["pos"][1]), Vector2(pats[2]["pos"][0], pats[2]["pos"][1])]
	var suns: Array = f["plants"].filter(func(c: Dictionary) -> bool: return c["species"] == "sprout" or c["species"] == "sunfan")
	if suns.size() < mini(n, 2):
		if g.food >= g.price("sprout"):
			g.plant("sprout", want[suns.size()])
		return
	for c: Dictionary in suns:
		if c["species"] == "sprout" and float(c["grow"]) >= 1.0 and g.why_not_evolve(c) == "":
			g.evolve(int(c["id"]))
			return
	offspring(g)
