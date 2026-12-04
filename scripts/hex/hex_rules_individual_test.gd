extends SceneTree
## Headless acceptance gates for the V3.5 Individual Vermin experiment (HexRulesIndividual).
## Run: godot --headless --path . -s res://scripts/hex/hex_rules_individual_test.gd
## IDs match the V3.5 acceptance-test specification (Google Doc master). Balance evaluations
## (B16, C7-C9, D2-D6, E2-E5) are measured by the separate harness, not asserted here.

var fails: int = 0


func _init() -> void:
	_b_rules()
	_c_instincts()
	_fuzz()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func _new(seed: int = 1) -> HexRulesIndividual:
	var d: Dictionary = DataFile.load_json(HexRulesIndividual.IND_PATH).duplicate(true)
	d["seed"] = seed
	return HexRulesIndividual.new(d)


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + what)


func _put(g: HexRulesIndividual, kind: String, at: Vector2i, wave: bool = false) -> Dictionary:
	var hp: int = int(g.data["vermin"][kind]["hp"])
	var p: Dictionary = {"id": g._next_id, "kind": kind, "count": 1, "born": 1, "hp": hp, "max": hp, "pos": at, "held": false, "wave": wave}
	g._next_id += 1
	g.packs.append(p)
	return p


func _plant(g: HexRulesIndividual, type: String, at: Vector2i) -> Dictionary:
	for h: Vector2i in _line(at):
		g.roots[h] = true
	var hp: int = int(g.data["plants"][type]["hp"])
	var c: Dictionary = {"id": g._next_id, "pos": at, "type": type, "hp": hp, "max": hp, "fed": [], "active": true, "buff": 0}
	g._next_id += 1
	g.plants.append(c)
	return c


## Hexes from the pot out to h (inclusive), so a test plant is joined to the pot.
func _line(h: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cur: Vector2i = Vector2i.ZERO
	while cur != h:
		var best: Vector2i = cur
		for d: Vector2i in HexRules.DIRS:
			if HexRules.dist(cur + d, h) < HexRules.dist(best, h):
				best = cur + d
		cur = best
		out.append(cur)
	return out


# ---------- B: individual vermin, queues, emergence ----------

func _b_rules() -> void:
	var g := _new()
	var pipe: Dictionary = g.pipe_at(Vector2i(3, 0))
	_check(g.offer_of(pipe)["name"] == "Rat pair" and g.energy == 4 and g.nutrition == 4, "B0 start: first pipe is a rat pair, 4 mana, 4 nutrition")
	_check(g.act("open", Vector2i(3, 0)) == "" and g.packs.size() == 2 and g.queued_count() == 0, "B2 opening a rat pair releases two separate rats")
	var ok: bool = true
	for p: Dictionary in g.packs:
		ok = ok and int(p["count"]) == 1 and int(p["hp"]) == 2 and g.emergence_hexes(pipe).has(p["pos"])
	_check(ok, "B3 each rat has 2 HP and stands on the pipe or a hex beside it")
	_check(g.packs[0]["pos"] == Vector2i(3, 0) and g.packs[1]["pos"] == g.emergence_hexes(pipe)[1], "B3 release order is fixed: pipe hex first, then DIRS order")
	_check(g.pack_damage(g.packs[0]) == 1, "B6 a rat bites for 1")
	_check(g.meal_value(g.packs[0], true) == 3 and g.meal_value(g.packs[0], false) == 2 and g.nutrient_value(g.packs[0], false) == 1,
			"B7 a rat is worth 3 swallowed, 2 killed, 1 rat nutrient")
	_check(g.meal_value({"kind": "rat", "wave": true}, true) == 1 and g.nutrient_value({"kind": "rat", "wave": true}, true) == 0,
			"B7 a major-wave creature is worth 1 nutrition and no nutrients")
	# grab and swallow one rat
	var r: Dictionary = g.packs[1]
	g.packs[1]["pos"] = Vector2i(2, 0)
	_check(g.act("grab", Vector2i(2, 0)) == "" and bool(r["held"]), "B10 the root grabs one rat")
	var hp0: int = g.heart_hp
	g.end_turn()
	_check(g.heart_hp <= hp0 - 1, "B10 a held rat bites while being reeled in")
	var n0: int = g.nutrition
	_check(g.act("absorb", Vector2i.ZERO) == "" and g.nutrition == n0 + 3 and int(g.stats["swallowed"]) == 1, "B7 swallowing it gives 3 nutrition")
	# blocked queue waits; capacity = min(free hexes, queue)
	var b := _new()
	var p2: Dictionary = b.pipe_at(Vector2i(3, 0))
	var em: Array[Vector2i] = b.emergence_hexes(p2)
	for i: int in range(0, em.size() - 1):
		_put(b, "rat", em[i])
	b._spawn("rat", 3, Vector2i(3, 0), false)
	_check(b.release_preview(p2).size() == 1, "B11 three queued, one free emergence hex: one would come out")
	var before: int = b.packs.size()
	b._release_all()
	_check(b.packs.size() == before + 1 and b.queued_count() == 2, "B11 release capacity is min(free hexes, queue); the rest wait")
	_check(_no_overlap(b), "B1 no two creatures share a hex after a crowded release")
	# fully blocked queue: nobody teleports
	if b.is_free(em[em.size() - 1]):
		_put(b, "rat", em[em.size() - 1])
	var all_full: bool = b.release_preview(p2).is_empty()
	b._release_all()
	_check(all_full and b.queued_count() == 2, "B4 a fully blocked pipe keeps its queue; nothing appears elsewhere")
	# no planting on pipe hexes
	var c := _new()
	for h: Vector2i in _line(Vector2i(3, 0)):
		c.roots[h] = true
	_check(c.why_not("bud", Vector2i(3, 0)) == "Seedlings cannot grow on a pipe." and c.why_not("bud", Vector2i(2, 0)) == "",
			"B5 seedlings cannot bud on a rooted pipe hex, but can beside it")
	# waves: 8, then 12, then 16, all queued at pipes, and the wave is not over while any are queued
	var w := _new()
	var sizes: Array[int] = []
	for k: int in 3:
		var n: int = 0
		for pk: Array in w.wave_preview():
			n += int(pk[1])
		sizes.append(n)
		w.wave_no += 1
	_check(sizes == [8, 12, 16], "B8 major waves are 8, 12, 16 creatures")
	var w2 := _new()
	_check(w2.call_wave() == "" and w2.phase == "wave", "B8 the wave can be called")
	var on_board: int = 0
	for p: Dictionary in w2.packs:
		if bool(p["wave"]):
			on_board += 1
	_check(on_board + w2.queued_count(true) == 8, "B8 every wave creature is on the board or in a queue (8)")
	var w3 := _new()
	w3._spawn("rat", 1, Vector2i(3, 0), true)
	w3.phase = "wave"
	w3._check_end()
	_check(w3.phase == "wave", "B9 a wave with creatures still queued is not beaten")
	# armour and HP
	var a := _new()
	var s: Dictionary = _plant(a, "blank", Vector2i(1, 0))
	var roach: Dictionary = _put(a, "roach", Vector2i(2, 0))
	a.events.clear()
	a._plants_act()
	_check(int(roach["hp"]) == 2 and a.events.any(func(e: Dictionary) -> bool: return e["fx"] == "block"), "B6 a seedling's 1 damage is fully blocked by a roach shell")
	s["type"] = "brute"
	var rat: Dictionary = _put(a, "rat", Vector2i(0, 1))
	a._plants_act()
	_check(not a.packs.has(rat) or not a.packs.has(roach), "B6 a Brute's 3 damage kills a 2-HP creature in one bite")


# ---------- C: plant instincts and preview ----------

func _c_instincts() -> void:
	# Seedling at (1,0): nearest itself, then nearest the pot, then oldest.
	var g := _new()
	_plant(g, "blank", Vector2i(1, 0))
	var far: Dictionary = _put(g, "rat", Vector2i(2, -1))
	var near_pot: Dictionary = _put(g, "rat", Vector2i(1, -1))
	_check(_first_target(g) == near_pot["id"], "C1 seedling: equal distance, picks the one nearer the pot")
	# Brute: nearest the pot first, then fewest HP
	var b := _new()
	_plant(b, "brute", Vector2i(1, 0))
	var out: Dictionary = _put(b, "rat", Vector2i(2, 0))
	var inner: Dictionary = _put(b, "rat", Vector2i(1, -1))
	_check(_first_target(b) == inner["id"], "C2 brute: guards the pot, hits the creature nearest the pot")
	var b2 := _new()
	_plant(b2, "brute", Vector2i(1, 0))
	_put(b2, "rat", Vector2i(1, -1))
	var hurt: Dictionary = _put(b2, "rat", Vector2i(0, 1))
	hurt["hp"] = 1
	_check(_first_target(b2) == hurt["id"], "C2 brute: equal distance to the pot, picks fewest HP")
	# Spitter: fewest HP first
	var sp := _new()
	_plant(sp, "spitter", Vector2i(-1, 0))
	var healthy: Dictionary = _put(sp, "rat", Vector2i(-1, -1))
	var weak: Dictionary = _put(sp, "rat", Vector2i(-2, 2))
	weak["hp"] = 1
	_check(_first_target(sp) == weak["id"], "C3 spitter: finishes the weakest creature in range, even if farther")
	# Vat splashes everything beside it, ignoring shells
	var v := _new()
	_plant(v, "vat", Vector2i(0, 1))
	_put(v, "roach", Vector2i(1, 1))
	_put(v, "rat", Vector2i(-1, 1))
	var hits: Array = v.plants_preview()[0]["hits"]
	_check(hits.size() == 2 and int(hits[0]["damage"]) == 2 and int(hits[1]["damage"]) == 2, "C4 vat: splashes every creature beside it, ignores the roach shell")
	# retargeting: two plants, one weak rat; the second plant does not waste its shot on the dead rat
	var rt := _new()
	_plant(rt, "brute", Vector2i(1, 0))
	_plant(rt, "spitter", Vector2i(-1, 0))
	var lone: Dictionary = _put(rt, "rat", Vector2i(1, -1))
	var other: Dictionary = _put(rt, "rat", Vector2i(-1, -1))
	var pv: Array = rt.plants_preview()
	_check(pv.size() == 2 and pv[0]["hits"][0]["target"] == lone["id"] and pv[1]["hits"][0]["target"] == other["id"],
			"C6 retargeting: the spitter shoots the rat the brute did not kill")
	# C10 edge cases
	var e := _new()
	var dz: Dictionary = _plant(e, "brute", Vector2i(1, 0))
	_put(e, "rat", Vector2i(2, 0))
	dz["active"] = false
	_check(e.plants_preview().is_empty(), "C10 a dormant plant does nothing")
	dz["active"] = true
	e.roots.erase(Vector2i(1, 0))
	_check(e.plants_preview().is_empty(), "C10 a plant cut off from the pot does nothing")
	var h := _new()
	_plant(h, "brute", Vector2i(1, 0))
	var held: Dictionary = _put(h, "rat", Vector2i(1, -1))
	held["held"] = true
	held["pos"] = HexRules.HELD
	_check(h.plants_preview().is_empty(), "C10 plants never hit the creature in Albie's grip")
	var ar := _new()
	_plant(ar, "blank", Vector2i(1, 0))
	_put(ar, "roach", Vector2i(2, 0))
	var pr: Array = ar.plants_preview()
	_check(pr.size() == 1 and int(pr[0]["hits"][0]["damage"]) == 0, "C10 a fully blocked hit is shown as 0 damage, not hidden")


func _first_target(g: HexRulesIndividual) -> int:
	var pv: Array = g.plants_preview()
	return -1 if pv.is_empty() else int(pv[0]["hits"][0]["target"])


func _no_overlap(g: HexRulesIndividual) -> bool:
	var seen: Dictionary = {}
	for p: Dictionary in g.packs:
		if bool(p["held"]):
			continue
		if seen.has(p["pos"]) or not g.plant_at(p["pos"]).is_empty() or g.walls.has(p["pos"]) or p["pos"] == g.heart_pos or not g.in_board(p["pos"]):
			return false
		seen[p["pos"]] = true
	return true


# ---------- fuzz: invariants, preview accuracy (C5), no permanent queue stall (B12) ----------

func _fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 35
	var states: int = 0
	var mismatches: int = 0
	var overlaps: int = 0
	var bad_emerge: int = 0
	var stalls: int = 0
	var runs: int = 0
	while states < 1000 or runs < 40:
		runs += 1
		var g := _new(runs)
		var waiting: Dictionary = {}  # pipe index -> turns its queue has been non-empty with no release
		var guard: int = 0
		while g.playing() and guard < 60:
			guard += 1
			_random_turn(g, rng)
			if not _no_overlap(g):
				overlaps += 1
			# C5: what the preview says the plants will do is what they do
			var pv: Array = g.plants_preview()
			var want: Array = []
			for step: Dictionary in pv:
				for hit: Dictionary in step["hits"]:
					want.append([step["at"], hit["at"], int(hit["damage"])])
			g.events.clear()
			var qbefore: Array = []
			for pipe: Dictionary in g.pipes:
				qbefore.append(pipe["queue"].size())
			g.end_turn()
			var got: Array = []
			for ev: Dictionary in g.events:
				if got.size() >= want.size():
					break
				if ev["fx"] in ["bite", "acid", "block"] and ev.has("from") and ev["from"] != HexRules.HELD:
					got.append([ev["from"], ev["at"], int(ev.get("lost", 0))])
			if got != want:
				mismatches += 1
			states += 1
			for ev2: Dictionary in g.events:
				if ev2["fx"] == "emerge" and not g.emergence_hexes(g.pipe_at(ev2["from"])).has(ev2["at"]):
					bad_emerge += 1
			if not _no_overlap(g):
				overlaps += 1
			for i: int in g.pipes.size():
				var q: int = g.pipes[i]["queue"].size()
				if q > 0 and q >= int(qbefore[i]):
					waiting[i] = int(waiting.get(i, 0)) + 1
				else:
					waiting[i] = 0
				if int(waiting[i]) >= 60:
					stalls += 1
	_check(mismatches == 0, "C5 plant preview matched the plant phase in all %d sampled states" % states)
	_check(overlaps == 0, "B1 no two creatures ever shared a hex, or stood on a plant, wall or the pot (%d runs)" % runs)
	_check(bad_emerge == 0, "B3 every creature came out on its pipe or a hex beside it")
	_check(stalls == 0, "B12 no queue stayed stuck for 60 turns")


## A random legal turn: tries random actions on random hexes, then sometimes opens a pipe or calls the wave.
func _random_turn(g: HexRulesIndividual, rng: RandomNumberGenerator) -> void:
	var acts: Array[String] = ["grow", "bud", "feed_rat", "feed_roach", "toggle", "grab", "absorb", "hand", "open"]
	for i: int in 12:
		var a: String = acts[rng.randi() % acts.size()]
		var t: Array[Vector2i] = g.targets(a)
		if not t.is_empty():
			g.act(a, t[rng.randi() % t.size()])
		if not g.playing():
			return
	if rng.randf() < 0.05 and g.phase == "hunt":
		g.call_wave()
