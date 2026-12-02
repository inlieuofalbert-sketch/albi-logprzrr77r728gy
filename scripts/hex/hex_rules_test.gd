extends SceneTree
## Headless checks for the hex test rules (hive version).
## Run: godot --headless --path . -s res://scripts/hex/hex_rules_test.gd

var fails: int = 0


func _init() -> void:
	_units()
	var passive: Dictionary = _play("passive")
	var sleeper: Dictionary = _play("sleeper")
	var gardener: Dictionary = _play("gardener")
	print("passive : ", passive)
	print("sleeper : ", sleeper)
	print("gardener: ", gardener)
	_check(passive["result"] == "lost", "doing nothing loses")
	_check(sleeper["result"] == "lost", "growing plants but never waking them loses")
	_check(gardener["result"] == "won", "feeding, waking and spreading roots wins")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + what)


func _units() -> void:
	var g := HexRules.new()
	_check(HexRules.dist(Vector2i(0, 0), Vector2i(3, -3)) == 3, "hex distance")
	_check(g.cells().size() == 37, "37 cells at radius 3")
	_check(g.coverage()[0] == 1 and g.coverage()[1] == 35, "floor is 35 hexes, heart covers 1")
	_check(g.packs.size() == 1 and g.packs[0]["count"] == 3, "turn 1 spawns Rats x3")
	_check(g.energy == 4 and g.meal_total() == 4, "starts with 4 energy and 4 meals")
	_check(g.why_not("grow", Vector2i(2, 0)) != "", "cannot grow a root away from the network")
	_check(g.act("grow", Vector2i(1, 0)) == "" and g.energy == 4 and g.meal_total() == 3, "a root costs a meal, not energy")
	g.meals = {"rat": 0, "roach": 0}
	_check(g.why_not("grow", Vector2i(0, 1)) != "", "no meals, no roots")
	# budding and waking cost energy; energy comes back next turn; plants fall asleep again
	g = HexRules.new()
	g.act("grow", Vector2i(-1, 0))
	_check(g.act("bud", Vector2i(-1, 0)) == "" and g.energy == 2, "bud costs 2 energy")
	_check(g.act("wake", Vector2i(-1, 0)) == "" and g.energy == 1, "wake costs 1 energy")
	_check(g.why_not("wake", Vector2i(-1, 0)) != "", "cannot wake twice")
	g.end_turn()
	_check(g.energy == 4 and not g.plants[0]["awake"], "next turn: energy refills, plants sleep again")
	# a sleeping plant does nothing; an awake one attacks
	g = HexRules.new()
	g.act("grow", Vector2i(1, 0)); g.act("bud", Vector2i(1, 0))
	g.packs[0]["pos"] = Vector2i(2, 0)
	g.packs[0]["count"] = 9
	g.plants[0]["hp"] = 99
	g.end_turn()
	_check(g.packs[0]["count"] == 9, "a sleeping plant does not attack")
	g.act("wake", Vector2i(1, 0))
	g.end_turn()
	_check(g.packs[0]["count"] == 8, "an awake seedling does 1 damage")
	# grabbing root
	g = HexRules.new()
	_check(g.why_not("grab", Vector2i(3, 0)) != "", "cannot grab beyond 2 hexes")
	g.packs[0]["pos"] = Vector2i(2, 0)
	g.packs[0]["count"] = 4
	_check(g.why_not("grab", Vector2i(2, 0)) != "", "cannot grab 4")
	g.packs[0]["count"] = 3
	_check(g.act("grab", Vector2i(2, 0)) == "" and not g.held().is_empty(), "grab a pack of 3 within 2 hexes")
	_check(g.why_not("absorb", Vector2i.ZERO) != "", "cannot absorb on the turn of the grab")
	g.end_turn()
	_check(g.heart_hp == 11, "the held pack bites the heart")
	_check(g.act("absorb", Vector2i.ZERO) == "" and g.meals["rat"] == 8 and g.heart_hp == 12 and g.held().is_empty(),
			"absorb: 4 meals and 1 HP back")
	# live feed: seedling grows on the spot
	g = HexRules.new()
	g.act("grow", Vector2i(-1, 0)); g.act("bud", Vector2i(-1, 0))
	g.packs[0]["pos"] = Vector2i(1, 0)
	g.act("grab", Vector2i(1, 0))
	g.end_turn()
	_check(g.act("hand", Vector2i(-1, 0)) == "" and g.plants[0]["type"] == "brute", "a seedling fed live rats becomes a Brute")
	# live feed: a grown plant gets its boost
	g.packs.clear()
	g.packs.append({"id": 90, "kind": "rat", "count": 2, "pos": Vector2i(1, 0), "held": false})
	g.energy = 9
	g.act("grab", Vector2i(1, 0))
	g.end_turn()
	g.packs = g.packs.filter(func(p: Dictionary) -> bool: return bool(p["held"]))
	g.act("hand", Vector2i(-1, 0))
	_check(g.plants[0]["buff"] == 2 and g.plant_damage(g.plants[0]) == 6, "a Brute fed live prey does double damage")
	g.end_turn(); g.end_turn()
	_check(g.plants[0]["buff"] == 0 and g.plant_damage(g.plants[0]) == 3, "the boost wears off after 2 turns")
	# recipes from stored meals
	g = HexRules.new()
	g.energy = 99
	g.meals = {"rat": 9, "roach": 9}
	for h: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		g.act("grow", h)
		g.act("bud", h)
	g.act("feed_rat", Vector2i(-1, 0)); g.act("feed_rat", Vector2i(-1, 0))
	g.act("feed_roach", Vector2i(0, -1)); g.act("feed_roach", Vector2i(0, -1))
	g.act("feed_roach", Vector2i(0, 1)); g.act("feed_rat", Vector2i(0, 1))
	_check(g.plant_at(Vector2i(-1, 0))["type"] == "brute", "rat + rat grows a Brute")
	_check(g.plant_at(Vector2i(0, -1))["type"] == "vat", "roach + roach grows a Vat")
	_check(g.plant_at(Vector2i(0, 1))["type"] == "spitter", "rat + roach grows a Spitter")
	# root chewing
	g = HexRules.new()
	g.act("grow", Vector2i(1, 0)); g.act("grow", Vector2i(1, -1)); g.act("grow", Vector2i(2, -1))
	g.packs[0]["pos"] = Vector2i(2, -2)
	g.packs[0]["count"] = 9
	g.end_turn()
	var stepped: bool = g.gnawed.size() == 1
	g.end_turn()
	_check(stepped and g.stats["roots_cut"] == 1, "a pack that stays on a root for a turn cuts it")
	# covering the floor wins
	g = HexRules.new()
	g.packs.clear()
	for h: Vector2i in g.cells():
		if not g.walls.has(h):
			g.roots[h] = true
	g.roots.erase(Vector2i(3, 0))
	g.act("grow", Vector2i(3, 0))
	_check(g.phase == "won", "roots on every open hex wins the floor")
	# the pipes keep dripping after the scripted packs
	g = HexRules.new()
	g.heart_hp = 9999
	g.heart_max = 9999
	var seen: int = 0
	for i: int in range(30):
		g.end_turn()
		if g.turn > 11:
			seen = maxi(seen, g.packs.size())
	_check(g.lines.any(func(l: String) -> bool: return l.contains("crawl out")) and g.turn == 31, "play continues past the scripted spawns")


func _play(bot: String) -> Dictionary:
	var g := HexRules.new()
	var guard: int = 0
	while g.playing() and guard < 80:
		guard += 1
		if bot == "gardener":
			_garden(g, true)
		elif bot == "sleeper":
			_garden(g, false)
		g.end_turn()
	return g.summary()


## A sensible player: use the held pack, feed seedlings, wake plants that have something to hit,
## grab small packs, bud new seedlings, and spend the remaining meals on roots near the heart.
func _garden(g: HexRules, wakes: bool) -> void:
	var safety: int = 0
	while g.playing() and safety < 60:
		safety += 1
		if g.held_ready():
			var fed: bool = false
			for c: Dictionary in g.plants:
				if c["type"] == "blank" and g.why_not("hand", c["pos"]) == "":
					g.act("hand", c["pos"])
					fed = true
					break
			if not fed and g.why_not("absorb", Vector2i.ZERO) == "":
				g.act("absorb", Vector2i.ZERO)
				fed = true
			if fed:
				continue
		if _feed(g):
			continue
		if wakes and _wake(g):
			continue
		var grabs: Array[Vector2i] = g.targets("grab")
		if not grabs.is_empty():
			g.act("grab", grabs[0])
			continue
		var spots: Array[Vector2i] = g.targets("bud")
		if not spots.is_empty() and g.plants.size() < 4:
			g.act("bud", _nearest(spots))
			continue
		var reserve: int = 2 if _has_blank(g) else 0
		var gr: Array[Vector2i] = g.targets("grow")
		if not gr.is_empty() and g.meal_total() > reserve:
			g.act("grow", _nearest(gr))
			continue
		return


func _nearest(hs: Array[Vector2i]) -> Vector2i:
	var best: Vector2i = hs[0]
	for h: Vector2i in hs:
		if HexRules.dist(h, Vector2i.ZERO) < HexRules.dist(best, Vector2i.ZERO):
			best = h
	return best


func _has_blank(g: HexRules) -> bool:
	for c: Dictionary in g.plants:
		if c["type"] == "blank":
			return true
	return false


func _wake(g: HexRules) -> bool:
	for c: Dictionary in g.plants:
		if g.why_not("wake", c["pos"]) != "":
			continue
		for p: Dictionary in g.packs:
			if not bool(p["held"]) and HexRules.dist(p["pos"], c["pos"]) <= g.plant_range(c):
				g.act("wake", c["pos"])
				return true
	return false


func _feed(g: HexRules) -> bool:
	for c: Dictionary in g.plants:
		if c["type"] != "blank":
			continue
		# first a Brute, then a Vat, then whatever is in stock
		var want: String = "rat" if not g.stats["grown"].has("brute") else "roach"
		for kind: String in [want, "rat", "roach"]:
			if g.why_not("feed_" + kind, c["pos"]) == "":
				g.act("feed_" + kind, c["pos"])
				return true
	return false
