extends SceneTree
## Headless checks for the hex test rules (pipes version).
## Run: godot --headless --path . -s res://scripts/hex/hex_rules_test.gd

var fails: int = 0


func _init() -> void:
	_units()
	var passive: Dictionary = _play("passive", 1)
	print("passive : ", passive)
	_check(passive["result"] == "lost", "doing nothing loses: the tide fills by itself")
	for bot: String in ["glutton", "timid", "gardener"]:
		var wins: int = 0
		var turns: int = 0
		var last: Dictionary = {}
		for seed: int in range(1, 11):
			last = _play(bot, seed)
			if last["result"] == "won":
				wins += 1
				turns += int(last["turn"])
		print("%-8s: %d/10 won%s   last: %s" % [bot, wins, ("" if wins == 0 else ", %d turns on average" % (turns / wins)), last])
		if bot == "glutton":
			_check(wins <= 2, "opening every pipe every turn gets Albie killed")
		elif bot == "timid":
			_check(wins <= 3, "low-risk pipes alone do not grow a hive that survives two waves")
		elif bot == "gardener":
			_check(wins >= 7, "taking the roach and swarm pipes at the right time wins most of the time")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func _new(seed: int = 1) -> HexRules:
	var d: Dictionary = DataFile.load_json(HexRules.DATA_PATH).duplicate(true)
	d["seed"] = seed
	return HexRules.new(d)


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + what)


func _units() -> void:
	var g := _new()
	_check(HexRules.dist(Vector2i(0, 0), Vector2i(3, -3)) == 3, "hex distance")
	_check(g.cells().size() == 37, "37 cells at radius 3")
	_check(g.coverage()[0] == 1 and g.coverage()[1] == 35, "floor is 35 hexes, the pot covers 1")
	_check(g.packs.is_empty() and g.pipes.size() == 6, "nothing spawns by itself; six pipes wait")
	_check(g.energy == 4 and g.meal_total() == 4, "starts with 4 energy and 4 meals")
	# pipes
	_check(g.why_not("open", Vector2i(1, 0)) != "", "only pipes can be opened")
	_check(g.offer_of(g.pipe_at(Vector2i(3, 0)))["risk"] == "Low", "the first pipe offers a small rat pack")
	_check(g.act("open", Vector2i(3, 0)) == "" and g.packs.size() == 1 and g.packs[0]["count"] == 3 and g.energy == 4,
			"opening a pipe is free and lets Rats x3 out")
	_check(g.tide == 1, "opening a low pipe raises the tide by 1")
	_check(g.why_not("open", Vector2i(3, 0)) != "", "cannot open a pipe with vermin standing on it")
	g.act("open", Vector2i(0, 3))
	_check(g.packs.size() == 3 and g.tide == 3, "a mixed swarm is two packs and raises the tide by 2")
	var lows: int = 0
	for p: Dictionary in g.pipes:
		if g.offer_of(p)["risk"] == "Low":
			lows += 1
	_check(lows >= 1, "there is always a low-risk pipe")
	g.end_turn()
	_check(g.tide == 4, "the tide creeps up 1 a turn")
	# roots, energy, waking
	g = _new()
	_check(g.why_not("grow", Vector2i(2, 0)) != "", "cannot grow a root away from the network")
	_check(g.act("grow", Vector2i(1, 0)) == "" and g.energy == 4 and g.meal_total() == 3, "a root costs a meal, not energy")
	g.meals = {"rat": 0, "roach": 0}
	_check(g.why_not("grow", Vector2i(0, 1)) != "", "no meals, no roots")
	g = _new()
	g.act("grow", Vector2i(-1, 0))
	_check(g.act("bud", Vector2i(-1, 0)) == "" and g.energy == 2, "bud costs 2 energy")
	_check(g.act("wake", Vector2i(-1, 0)) == "" and g.energy == 1, "wake costs 1 energy")
	_check(g.why_not("wake", Vector2i(-1, 0)) != "", "cannot wake twice")
	g.end_turn()
	_check(g.energy == 4 and not g.plants[0]["awake"], "next turn: energy refills, plants sleep again")
	g = _new()
	g.act("grow", Vector2i(1, 0)); g.act("bud", Vector2i(1, 0))
	g.act("open", Vector2i(3, 0))
	g.packs[0]["pos"] = Vector2i(2, 0)
	g.packs[0]["count"] = 9
	g.plants[0]["hp"] = 99
	g.end_turn()
	_check(g.packs[0]["count"] == 9, "a sleeping plant does not attack")
	g.act("wake", Vector2i(1, 0))
	g.end_turn()
	_check(g.packs[0]["count"] == 8, "an awake seedling does 1 damage")
	# grabbing root
	g = _new()
	g.act("open", Vector2i(3, 0))
	_check(g.why_not("grab", Vector2i(3, 0)) != "", "cannot grab beyond 2 hexes")
	g.packs[0]["pos"] = Vector2i(2, 0)
	g.packs[0]["count"] = 4
	_check(g.why_not("grab", Vector2i(2, 0)) != "", "cannot grab 4")
	g.packs[0]["count"] = 3
	_check(g.act("grab", Vector2i(2, 0)) == "" and not g.held().is_empty(), "grab a pack of 3 within 2 hexes")
	_check(g.why_not("absorb", Vector2i.ZERO) != "", "cannot absorb on the turn of the grab")
	g.end_turn()
	_check(g.heart_hp == 11, "the held pack bites little Albie")
	_check(g.act("absorb", Vector2i.ZERO) == "" and g.meals["rat"] == 9 and g.heart_hp == 12 and g.held().is_empty(),
			"absorb Rats x3: 5 meals and 1 HP back")
	# bigger packs feed more
	_check(g.meal_value({"count": 2, "born": 7}, true) == 9 and g.meal_value({"count": 2, "born": 7}, false) == 7
			and g.meal_value({"count": 2, "born": 7, "wave": true}, true) == 1,
			"a pack that came out as 7 is worth 9 meals clean, 7 messy; wave vermin are worth 1")
	# live feed
	g = _new()
	g.act("grow", Vector2i(-1, 0)); g.act("bud", Vector2i(-1, 0))
	g.act("open", Vector2i(3, 0))
	g.packs[0]["pos"] = Vector2i(1, 0)
	g.act("grab", Vector2i(1, 0))
	g.end_turn()
	_check(g.act("hand", Vector2i(-1, 0)) == "" and g.plants[0]["type"] == "brute", "a seedling fed live rats becomes a Brute")
	g.packs.append({"id": 90, "kind": "rat", "count": 2, "born": 2, "pos": Vector2i(1, 0), "held": false, "wave": false})
	g.energy = 9
	g.act("grab", Vector2i(1, 0))
	g.end_turn()
	g.act("hand", Vector2i(-1, 0))
	_check(g.plants[0]["buff"] == 2 and g.plant_damage(g.plants[0]) == 6, "a Brute fed live prey does double damage")
	g.end_turn(); g.end_turn()
	_check(g.plants[0]["buff"] == 0 and g.plant_damage(g.plants[0]) == 3, "the boost wears off after 2 turns")
	# recipes from stored meals
	g = _new()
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
	g.act("grow", Vector2i(1, 0)); g.act("bud", Vector2i(1, 0))
	g.act("feed_rat", Vector2i(1, 0)); g.act("feed_rat", Vector2i(1, 0))
	g.act("grow", Vector2i(1, -1)); g.act("bud", Vector2i(1, -1))
	g.act("feed_rat", Vector2i(1, -1))
	_check(g.count_of("brute") == 2 and g.why_not("feed_rat", Vector2i(1, -1)) != "" and g.why_not("feed_roach", Vector2i(1, -1)) == "",
			"no third Brute: at most two plants of a kind, so variety needs varied prey")
	# root chewing
	g = _new()
	g.act("grow", Vector2i(1, 0)); g.act("grow", Vector2i(1, -1)); g.act("grow", Vector2i(2, -1))
	g.act("open", Vector2i(3, 0))
	g.packs[0]["pos"] = Vector2i(2, -2)
	g.packs[0]["count"] = 9
	g.end_turn()
	var stepped: bool = g.gnawed.size() == 1
	g.end_turn()
	_check(stepped and g.stats["roots_cut"] == 1, "a pack that stays on a root for a turn cuts it")
	# the tide and major waves
	g = _new()
	var small: int = 0
	for pk: Variant in g.wave_preview():
		small += int(pk[1])
	g.tide = g.tide_max()
	var big: int = 0
	for pk: Variant in g.wave_preview():
		big += int(pk[1])
	_check(small < big and big == 25, "a wave called on an empty meter is smaller than a full one (25 vermin)")
	g = _new()
	_check(g.call_wave() == "" and g.phase == "wave" and g.packs.size() == 4 and g.tide == 0, "calling the wave brings four packs and empties the meter")
	_check(g.why_not("open", Vector2i(0, 3)) != "" and g.call_wave() != "", "no pipes and no second wave while a major wave is on the board")
	g.packs.clear()
	g.end_turn()
	_check(g.phase == "hunt" and g.waves_beaten == 1, "killing every wave pack beats the wave")
	g = _new()
	for i: int in range(12):
		g.end_turn()
	_check(g.wave_no == 1, "left alone, the tide fills and the wave comes on turn 13")
	# winning needs the floor and a beaten wave
	g = _new()
	for h: Vector2i in g.cells():
		if not g.walls.has(h):
			g.roots[h] = true
	g.roots.erase(Vector2i(3, 0))
	g.act("grow", Vector2i(3, 0))
	_check(g.phase == "hunt", "a covered floor is not won until the major waves are beaten")
	g.call_wave()
	g.packs.clear()
	g.end_turn()
	_check(g.phase == "hunt" and g.waves_beaten == 1, "one beaten wave is not enough")
	g.call_wave()
	g.packs.clear()
	g.end_turn()
	_check(g.phase == "won", "covered floor + two beaten waves wins")


func _play(bot: String, seed: int) -> Dictionary:
	var g := _new(seed)
	var guard: int = 0
	while g.playing() and guard < 120:
		guard += 1
		if bot != "passive":
			_garden(g, bot)
		g.end_turn()
	return g.summary()


## Which pipe this bot opens right now, or (99, 99) for none.
func _pipe_choice(g: HexRules, bot: String) -> Vector2i:
	var open: Array[Vector2i] = g.targets("open")
	if open.is_empty():
		return Vector2i(99, 99)
	if bot == "glutton":
		return open[0]
	# the others wait until the board is nearly clear
	if g.vermin_count() > 3:
		return Vector2i(99, 99)
	var want: Array[String] = ["Low"]
	if bot == "gardener":
		# rats until there are two Brutes, then roaches for Vats, then the big pipes;
		# nothing risky when the major wave is close
		var calm: bool = g.tide <= g.tide_max() - 4
		if g.count_of("brute") >= 2 and g.count_of("vat") < 2 and calm:
			want = ["Medium", "Low"]
		elif g.count_of("brute") >= 2 and g.count_of("vat") >= 1 and calm:
			want = ["High", "Medium", "Low"]
	for risk: String in want:
		for h: Vector2i in open:
			if String(g.offer_of(g.pipe_at(h))["risk"]) == risk:
				return h
	return Vector2i(99, 99)


## A sensible player: use the held pack, feed seedlings, wake plants that have something to hit,
## grab small packs, bud new seedlings, spend spare meals on roots near the pot, and open a pipe
## when there is room for more food.
func _garden(g: HexRules, bot: String) -> void:
	var safety: int = 0
	var opened: bool = false
	while g.playing() and safety < 80:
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
		if _wake(g):
			continue
		var grabs: Array[Vector2i] = g.targets("grab")
		if not grabs.is_empty():
			g.act("grab", grabs[0])
			continue
		var spots: Array[Vector2i] = g.targets("bud")
		if not spots.is_empty() and g.plants.size() < (5 if bot == "gardener" else 4):
			g.act("bud", _nearest(spots))
			continue
		var reserve: int = 2 if _has_blank(g) else 0
		var gr: Array[Vector2i] = g.targets("grow")
		if not gr.is_empty() and g.meal_total() > reserve:
			g.act("grow", _nearest(gr))
			continue
		if bot == "glutton" or not opened:
			var pipe: Vector2i = _pipe_choice(g, bot)
			if g.in_board(pipe):
				g.act("open", pipe)
				opened = true
				continue
		# the floor is covered but no wave has been beaten yet: call it while the meter is low
		if bot != "glutton" and g.coverage()[0] >= g.coverage()[1] and g.phase == "hunt" and g.vermin_count() == 0:
			g.call_wave()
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
			if not bool(p.get("held", false)) and HexRules.dist(p["pos"], c["pos"]) <= g.plant_range(c):
				g.act("wake", c["pos"])
				return true
	return false


func _feed(g: HexRules) -> bool:
	for c: Dictionary in g.plants:
		if c["type"] != "blank":
			continue
		for kind: String in ["rat", "roach"]:
			if g.why_not("feed_" + kind, c["pos"]) == "":
				g.act("feed_" + kind, c["pos"])
				return true
	return false
