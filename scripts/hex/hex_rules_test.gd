extends SceneTree
## Headless checks for the hex test rules.
## Run: godot --headless --path . -s res://scripts/hex/hex_rules_test.gd

var fails: int = 0


func _init() -> void:
	_units()
	var passive: Dictionary = _play("passive")
	var biter: Dictionary = _play("biter")
	var gardener: Dictionary = _play("gardener")
	print("passive : ", passive)
	print("biter   : ", biter)
	print("gardener: ", gardener)
	_check(passive["result"] == "lost", "doing nothing loses")
	_check(gardener["result"] == "won", "hunting, feeding and planting wins")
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
	_check(g.packs.size() == 1 and g.packs[0]["count"] == 3, "turn 1 spawns Rats x3")
	_check(g.why_not("grow", Vector2i(2, 0)) != "", "cannot grow a root away from the network")
	_check(g.act("grow", Vector2i(1, 0)) == "" and g.ap == 2, "grow next to Albie costs 1 AP")
	_check(g.why_not("bite", Vector2i(3, 0)) != "", "cannot bite at range")
	g = HexRules.new()
	_check(g.act("tongue", Vector2i(3, 0)) == "" and g.packs[0]["pos"] == Vector2i(1, 0), "tongue pulls a pack next to Albie")
	_check(g.act("swallow", Vector2i(1, 0)) == "" and g.meals["rat"] == 2 and g.packs.is_empty(), "swallow at 3 or fewer gives 2 meals")
	_check(g.stats["swallows"] == 1, "swallow counted")
	# feeding and recipes
	g = HexRules.new()
	g.ap = 99
	g.meals = {"rat": 4, "roach": 4}
	for h: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		g.act("grow", h)
		g.act("bud", h)
	g.act("feed_rat", Vector2i(-1, 0)); g.act("feed_rat", Vector2i(-1, 0))
	g.act("feed_roach", Vector2i(0, -1)); g.act("feed_roach", Vector2i(0, -1))
	g.act("feed_roach", Vector2i(0, 1)); g.act("feed_rat", Vector2i(0, 1))
	_check(g.clone_at(Vector2i(-1, 0))["type"] == "brute", "rat + rat grows a Brute")
	_check(g.clone_at(Vector2i(0, -1))["type"] == "vat", "roach + roach grows a Vat")
	_check(g.clone_at(Vector2i(0, 1))["type"] == "spitter", "rat + roach grows a Spitter")
	# too many to swallow
	g = HexRules.new()
	g.packs[0]["count"] = 4
	g.packs[0]["pos"] = Vector2i(1, 0)
	_check(g.why_not("swallow", Vector2i(1, 0)) != "", "cannot swallow 4")
	_check(g.act("bite", Vector2i(1, 0)) == "" and g.packs[0]["count"] == 1, "bite takes 3 off a rat pack")
	# root chewing cuts off a clone
	g = HexRules.new()
	g.ap = 99
	g.act("grow", Vector2i(1, 0)); g.act("grow", Vector2i(2, 0)); g.act("bud", Vector2i(2, 0))
	g.packs[0]["pos"] = Vector2i(2, -1)
	g.packs[0]["count"] = 9
	g.clones[0]["hp"] = 99
	g.roots[Vector2i(1, -1)] = true  # a second root for the rats to step on
	g.packs[0]["pos"] = Vector2i(2, -2)
	g.end_turn()
	var stepped: bool = g.gnawed.size() == 1
	g.end_turn()
	_check(stepped and g.stats["roots_cut"] == 1, "a pack that stays on a root for a turn cuts it")
	# roach armor
	g = HexRules.new()
	g.packs[0]["kind"] = "roach"
	g.packs[0]["pos"] = Vector2i(1, 0)
	g.packs[0]["count"] = 5
	g.act("bite", Vector2i(1, 0))
	_check(g.packs[0]["count"] == 3, "roach armor takes 1 off a bite")


func _play(bot: String) -> Dictionary:
	var g := HexRules.new()
	var guard: int = 0
	while g.playing() and guard < 60:
		guard += 1
		if bot == "biter":
			_bite_all(g)
		elif bot == "gardener":
			_garden(g)
		g.end_turn()
	return g.summary()


func _bite_all(g: HexRules) -> void:
	var safety: int = 0
	while g.playing() and safety < 20:
		safety += 1
		var s: Array[Vector2i] = g.targets("swallow")
		var b: Array[Vector2i] = g.targets("bite")
		if not s.is_empty():
			g.act("swallow", s[0])
		elif not b.is_empty():
			g.act("bite", _biggest(g, b))
		else:
			return


func _biggest(g: HexRules, hs: Array[Vector2i]) -> Vector2i:
	var best: Vector2i = hs[0]
	for h: Vector2i in hs:
		if int(g.pack_at(h)["count"]) > int(g.pack_at(best)["count"]):
			best = h
	return best


func _garden(g: HexRules) -> void:
	var safety: int = 0
	while g.playing() and safety < 30:
		safety += 1
		var s: Array[Vector2i] = g.targets("swallow")
		if not s.is_empty():
			g.act("swallow", s[0])
			continue
		if _feed(g):
			continue
		var b: Array[Vector2i] = g.targets("bite")
		if not b.is_empty():
			g.act("bite", _biggest(g, b))
			continue
		var pulled: bool = false
		for h: Vector2i in g.targets("tongue"):
			if int(g.pack_at(h)["count"]) <= 3 and g.ap >= 2:
				g.act("tongue", h)
				pulled = true
				break
		if pulled:
			continue
		var spots: Array[Vector2i] = g.targets("bud")
		if not spots.is_empty():
			g.act("bud", spots[0])
			continue
		if g.roots.size() < 5:
			var gr: Array[Vector2i] = g.targets("grow")
			var done: bool = false
			for h: Vector2i in gr:
				if HexRules.dist(h, Vector2i.ZERO) == 1:
					g.act("grow", h)
					done = true
					break
			if done:
				continue
		return


func _feed(g: HexRules) -> bool:
	for c: Dictionary in g.clones:
		if c["type"] != "blank":
			continue
		# first a Brute, then a Vat, then whatever is in stock
		var want: String = "rat" if not g.stats["grown"].has("brute") else "roach"
		for kind: String in [want, "rat", "roach"]:
			if g.why_not("feed_" + kind, c["pos"]) == "":
				g.act("feed_" + kind, c["pos"])
				return true
	return false
