extends SceneTree
## Headless play checks for the real-time prototype v1 (the four outcomes in the Dec 4 handoff).
## Run: godot --headless --path . -s res://scripts/rt/rt_play_checks.gd
## Each check drives RtSim the way a player would (commands at chosen moments, otherwise hands off)
## and prints measurements plus "ok"/"FAIL" lines for the mechanical guarantees.

const DT: float = 1.0 / 30.0
var fails: int = 0
var report: Dictionary = {}


func _init() -> void:
	_check1_survive()
	_check2_harvest()
	var carry: RtSim = _check3_garden()
	_check4_restart(carry)
	print("REPORT_JSON " + JSON.stringify(report))
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func _ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print(("ok   " if cond else "FAIL ") + what)


func _run(g: RtSim, secs: float, policy: Callable = Callable()) -> void:
	var k: float = 0.0
	while k < secs and g.phase == "play":
		if policy.is_valid():
			policy.call(g)
		g.step(DT)
		k += DT


func _run_until(g: RtSim, cond: Callable, cap: float, policy: Callable = Callable()) -> float:
	var k: float = 0.0
	while k < cap and g.phase == "play" and not cond.call(g):
		if policy.is_valid():
			policy.call(g)
		g.step(DT)
		k += DT
	return k


# ---------- 1. Survive: same pressure, food on Albi vs on an offspring ----------

func _feed_albi(g: RtSim) -> void:
	var what: String = "bite" if int(g.albi["bite"]) <= int(g.albi["rind"]) else "rind"
	if g.food >= g.price(what):
		g.upgrade_albi(what)


const SPOTS: Array[Vector2] = [Vector2(-190, 40), Vector2(190, 60), Vector2(0, 230), Vector2(-150, 240), Vector2(160, 250)]


func _grow_offspring(g: RtSim) -> void:
	var f: Dictionary = g.fl()
	var n: int = f["plants"].size()
	if n >= SPOTS.size():
		return
	var sp: String = "gulper" if n == 1 else "spitter"
	if g.food >= g.price(sp):
		g.plant(sp, f["heart"] + SPOTS[n])


func _check1_survive() -> void:
	print("== 1. Survive: identical early pressure, food spent on Albi vs on offspring")
	var out: Dictionary = {}
	for seed: int in [3, 5, 8]:
		for pol: String in ["none", "albi", "offspring"]:
			var g := RtSim.new({}, seed)
			var cb: Callable = Callable() if pol == "none" else (_feed_albi if pol == "albi" else _grow_offspring)
			_run_until(g, func(x: RtSim) -> bool: return int(x.fl()["waves_cleared"]) >= 5, 400.0, cb)
			var r: Dictionary = {"survived_5_waves": g.phase == "play", "reached_albi": g.stats["reached_albi"], "hits_taken": g.stats["albi_hits_taken"],
					"albi_hp": snappedf(float(g.albi["hp"]), 0.1), "albi_max": g.albi["max_hp"], "albi_kills": g.stats["albi_kills"],
					"plant_kills": int(g.stats["kills"]) - int(g.stats["albi_kills"]), "food_left": floori(g.food), "food_harvested": snappedf(float(g.stats["food_swallowed"]) + float(g.stats["food_digested"]), 0.1),
					"plants": g.fl()["plants"].size(), "commands": g.stats["commands"], "time": roundi(g.t)}
			out["%s_seed%d" % [pol, seed]] = r
			print("  seed %d %-9s survived=%s reached=%d hits=%d hp=%.0f/%.0f albi_kills=%d plant_kills=%d harvested=%.0f plants=%d" % [seed, pol, r["survived_5_waves"], r["reached_albi"], r["hits_taken"], r["albi_hp"], r["albi_max"], r["albi_kills"], r["plant_kills"], r["food_harvested"], r["plants"]])
	report["survive"] = out
	var g0 := RtSim.new({}, 3)
	_run_until(g0, func(x: RtSim) -> bool: return int(x.fl()["waves_cleared"]) >= 1, 60.0)
	_ok(int(g0.stats["commands"]) == 0 and int(g0.stats["albi_kills"]) >= 1, "automatic combat: Albi kills wave 1 with no player command")
	var a: Dictionary = out["albi_seed3"]
	var o: Dictionary = out["offspring_seed3"]
	var ra: int = 0
	var ro: int = 0
	var rn: int = 0
	for sd: int in [3, 5, 8]:
		ra += int(out["albi_seed%d" % sd]["reached_albi"])
		ro += int(out["offspring_seed%d" % sd]["reached_albi"])
		rn += int(out["none_seed%d" % sd]["reached_albi"])
	_ok(ro < ra and ra < rn, "prey reaching Albi over 3 seeds: spend nothing %d, feed Albi %d, grow offspring %d" % [rn, ra, ro])
	_ok(int(a["albi_kills"]) > int(o["albi_kills"]), "feeding Albi makes Albi do more of the killing himself (%d vs %d)" % [a["albi_kills"], o["albi_kills"]])


# ---------- 2. Improve the harvest: identical prey before and after grafting a feeder ----------

func _setup_harvest() -> RtSim:
	var cfg: Dictionary = RtSim._load(RtSim.DATA_PATH).duplicate(true)
	cfg["waves"]["first_calm"] = 100000.0  # no random waves: this check sends its own identical prey
	cfg["food"]["start"] = 40
	var g := RtSim.new(cfg, 2)
	var h: Vector2 = g.fl()["heart"]
	g.plant("spitter", h + Vector2(-200, 0))
	g.plant("gulper", h + Vector2(200, 120))
	_run(g, 8.0)
	return g


## Sends n rats one at a time from the same off-screen spot, waits until every body is paid or rotted.
func _send_rats(g: RtSim, n: int) -> Dictionary:
	var before_food: float = float(g.stats["food_swallowed"]) + float(g.stats["food_digested"])
	var before_bodies: int = int(g.stats["bodies"])
	var sw0: float = float(g.stats["food_swallowed"])
	var rot0: int = int(g.stats["bodies_rotted"])
	var kill_spots: Array = []
	for i: int in n:
		var e: Dictionary = g.spawn_at("rat", Vector2(-40, 650))
		_run_until(g, func(x: RtSim) -> bool: return not x.fl()["enemies"].has(e), 40.0)
		for b: Dictionary in g.fl()["bodies"]:
			if int(b["id"]) > 0 and not kill_spots.has(b["pos"]):
				kill_spots.append(b["pos"])
		_run(g, 1.0)
	_run_until(g, func(x: RtSim) -> bool: return x.fl()["bodies"].is_empty(), 60.0)
	var got: float = float(g.stats["food_swallowed"]) + float(g.stats["food_digested"]) - before_food
	return {"prey": n, "bodies": int(g.stats["bodies"]) - before_bodies, "food": snappedf(got, 0.01), "per_prey": snappedf(got / n, 0.01),
			"swallowed_food": snappedf(float(g.stats["food_swallowed"]) - sw0, 0.01), "rotted": int(g.stats["bodies_rotted"]) - rot0,
			"kill_spot_x": kill_spots.map(func(p: Vector2) -> int: return roundi(p.x))}


func _check2_harvest() -> void:
	print("== 2. Improve the harvest: same 6 rats before and after grafting the Gulper next to the Spitter's kills")
	var g := _setup_harvest()
	var before: Dictionary = _send_rats(g, 6)
	print("  before graft: %s" % str(before))
	# aim: the clock runs while the player picks a destination
	var rat: Dictionary = g.spawn_at("rat", Vector2(-40, 650))
	var p0: Vector2 = rat["pos"]
	_run(g, 1.5)
	_ok(rat["pos"].distance_to(p0) > 40.0, "prey keep moving while the player aims a graft (moved %d px in 1.5 s)" % roundi(rat["pos"].distance_to(p0)))
	_run_until(g, func(x: RtSim) -> bool: return x.fl()["enemies"].is_empty() and x.fl()["bodies"].is_empty(), 40.0)
	var gul: Dictionary = {}
	for c: Dictionary in g.fl()["plants"]:
		if c["species"] == "gulper":
			gul = c
	var spit: Dictionary = {}
	for c2: Dictionary in g.fl()["plants"]:
		if c2["species"] == "spitter":
			spit = c2
	var dest: Vector2 = Vector2(spit["pos"].x - 200, spit["pos"].y + 10)
	var food0: float = g.food
	var why: String = g.graft(gul["id"], dest)
	_ok(why == "", "graft the Gulper beside the Spitter's kill zone (%s)" % (why if why != "" else "accepted"))
	_ok(is_equal_approx(food0 - g.food, float(g.cfg["graft"]["cost"])) and int(g.stats["graft_charges"]) == 1, "graft charged once: %.0f food" % (food0 - g.food))
	var id0: int = gul["id"]
	var name0: String = gul["name"]
	var trait0: String = gul["trait"]
	_run_until(g, func(x: RtSim) -> bool: return x.plant_by_id(x.fl(), id0)["graft"].is_empty(), 20.0)
	var moved: Dictionary = g.plant_by_id(g.fl(), id0)
	_ok(not moved.is_empty() and moved["name"] == name0 and moved["trait"] == trait0 and moved["pos"] == dest and int(g.stats["graft_charges"]) == 1,
			"same specimen after the graft (id, name, trait kept), now at the destination, still one charge")
	var after: Dictionary = _send_rats(g, 6)
	print("  after graft:  %s" % str(after))
	_ok(float(after["food"]) > float(before["food"]), "harvest from identical prey improved: %.1f -> %.1f food" % [before["food"], after["food"]])
	_ok(float(after["swallowed_food"]) > float(before["swallowed_food"]), "more of it now comes from direct swallowing (%.1f -> %.1f)" % [before["swallowed_food"], after["swallowed_food"]])
	var ids: Array = g.stats["paid_ids"]
	var uniq: Dictionary = {}
	for i: int in ids:
		uniq[i] = true
	_ok(uniq.size() == ids.size() and int(g.stats["bodies_paid"]) + int(g.stats["bodies_rotted"]) == int(g.stats["bodies"]),
			"every body paid at most once (%d bodies: %d paid, %d rotted, 0 double)" % [g.stats["bodies"], g.stats["bodies_paid"], g.stats["bodies_rotted"]])
	# a body being digested by creep that is then swallowed pays only the swallow
	var g2 := _setup_harvest()
	var b: Dictionary = {"id": 99999, "kind": "rat", "pos": g2.fl()["heart"] + Vector2(0, 280), "swallow": 3.0, "digest": 1.0, "age": 0.0, "digest_p": 0.0, "claimed": false, "killed_by": "test", "trial": false}
	g2.fl()["bodies"].append(b)
	_run(g2, 5.0)
	var dp: float = float(b["digest_p"])
	var f0: float = g2.food
	var gl: Dictionary = {}
	for c3: Dictionary in g2.fl()["plants"]:
		if c3["species"] == "gulper":
			gl = c3
	g2._start_swallow(gl, b)
	_run(g2, 3.0)
	_ok(dp > 0.2 and not g2.fl()["bodies"].has(b) and g2.stats["paid_ids"].count(99999) == 1 and is_equal_approx(g2.food - f0, 3.0 + float(g2.cfg["traits"][gl["trait"]].get("swallow_bonus", 0))),
			"a body partly digested by creep (%d%%) and then swallowed pays the swallow once; digestion stops" % roundi(dp * 100))
	# Spitter graft: both ends fire weakly at different targets midway
	var g3 := _setup_harvest()
	var sp: Dictionary = {}
	for c4: Dictionary in g3.fl()["plants"]:
		if c4["species"] == "spitter":
			sp = c4
	var to: Vector2 = g3.fl()["heart"] + Vector2(260, 40)
	g3.graft(sp["id"], to)
	_run_until(g3, func(x: RtSim) -> bool: return float(x.plant_by_id(x.fl(), sp["id"])["graft"]["p"]) >= 0.4, 10.0)
	g3.spawn_at("rat", sp["pos"] + Vector2(-300, 0))
	g3.spawn_at("rat", to + Vector2(300, 0))
	var src_shots: Array = []
	var dst_shots: Array = []
	var both_targets: bool = false
	var k: float = 0.0
	while k < 3.0:
		g3.events.clear()
		g3.step(DT)
		k += DT
		var c5: Dictionary = g3.plant_by_id(g3.fl(), sp["id"])
		if c5["graft"].is_empty() or float(c5["graft"]["p"]) > 0.65:
			break
		if c5["targets"].size() == 2 and int(c5["targets"][0]) >= 0 and int(c5["targets"][1]) >= 0 and int(c5["targets"][0]) != int(c5["targets"][1]):
			both_targets = true
		for e: Dictionary in g3.events:
			if e["fx"] == "spit":
				(src_shots if e["end"] == "source" else dst_shots).append(float(e["power"]))
	_ok(not src_shots.is_empty() and not dst_shots.is_empty() and both_targets and src_shots.max() < 1.0 and dst_shots.max() < 1.0,
			"Spitter graft midway: old end fired %d times, new end %d times, at different rats, both below full strength" % [src_shots.size(), dst_shots.size()])
	report["harvest"] = {"before": before, "after": after, "graft_cost": g.cfg["graft"]["cost"], "graft_charges": g.stats["graft_charges"],
			"spitter_graft_midway": {"source_shots": src_shots.size(), "dest_shots": dst_shots.size(), "max_power": [src_shots.max() if not src_shots.is_empty() else 0, dst_shots.max() if not dst_shots.is_empty() else 0]}}


# ---------- 3. Earn and use a garden ----------

func _grow_three(g: RtSim) -> void:
	if g.fl()["plants"].size() < 2:
		_grow_offspring(g)


func _check3_garden() -> RtSim:
	print("== 3. Earn the floor with an unattended trial, descend, spend garden food below, revisit the garden")
	var g := RtSim.new({}, 3)
	_run_until(g, func(x: RtSim) -> bool: return int(x.fl()["waves_cleared"]) >= 3 and x.fl()["wave_state"] == "calm", 300.0, _grow_three)
	# a calm moment to place the Gulper by the Spitter's kills, then hands off
	_run_until(g, func(x: RtSim) -> bool: return x.fl()["wave_state"] == "calm" and x.can_start_trial() == "" and x.fl()["plants"].size() >= 2, 200.0, _grow_three)
	var cmd0: int = int(g.stats["commands"])
	var why: String = g.start_trial()
	_ok(why == "", "marked trial wave starts (%s)" % (why if why != "" else "ok"))
	_run_until(g, func(x: RtSim) -> bool: return not x.fl()["wave_trial"], 200.0)
	var tr: Dictionary = g.fl()["trial"]
	print("  trial: %s" % str(tr))
	_ok(int(g.stats["commands"]) == cmd0, "no player command during the trial")
	_ok(bool(tr.get("stable", false)), "stable finish earns B1F (Albi %d%% HP, %d plants lost)" % [roundi(float(tr.get("albi_hp_frac", 0)) * 100), int(tr.get("plants_lost", -1))])
	_ok(int(tr.get("albi_bites", 0)) > 0 or int(tr.get("albi_hits", 0)) > 0, "Albi bit or was hit during the trial (bites %d, hits %d) and it still counted" % [int(tr.get("albi_bites", 0)), int(tr.get("albi_hits", 0))])
	# a forfeited trial for comparison: one command during it
	var g_bad := RtSim.new({}, 3)
	_run_until(g_bad, func(x: RtSim) -> bool: return int(x.fl()["waves_cleared"]) >= 3 and x.fl()["wave_state"] == "calm", 400.0, _grow_three)
	_run_until(g_bad, func(x: RtSim) -> bool: return x.can_start_trial() == "", 200.0)
	g_bad.start_trial()
	_run(g_bad, 3.0)
	g_bad.food += 10
	g_bad.upgrade_albi("bite")
	_run_until(g_bad, func(x: RtSim) -> bool: return not x.fl()["wave_trial"], 200.0)
	_ok(not bool(g_bad.fl()["trial"].get("stable", true)) and not g_bad.fl()["cleared"], "a trial with a player command during it does not earn the floor")
	var plants_up: Array = g.fl()["plants"].map(func(c: Dictionary) -> String: return "%s (%s)" % [c["name"], c["trait"]])
	_ok(g.descend() == "", "Albi descends and leaves a rooted clone")
	var gd: Dictionary = g.garden()
	_ok(g.cur == 1 and gd["id"] == "b1f" and gd.has("clone") and gd["plants"].size() == plants_up.size(), "B1F is now a garden with its clone and the same %d plants" % plants_up.size())
	var food_at_descent: float = g.food
	var garden0: float = float(g.stats["food_garden"])
	var spent0: float = float(g.stats["food_spent"])
	# fight below; buy with food as it arrives
	var bought: Array = []
	_run(g, 60.0, func(x: RtSim) -> void:
		if x.fl()["plants"].is_empty():
			if x.food >= x.price("spitter") and x.plant("spitter", x.fl()["heart"] + Vector2(-190, 40)) == "":
				bought.append("spitter")
		elif x.food >= x.price("rind") and int(x.albi["rind"]) < 3:
			if x.upgrade_albi("rind") == "":
				bought.append("rind"))
	var from_garden: float = float(g.stats["food_garden"]) - garden0
	var spent_below: float = float(g.stats["food_spent"]) - spent0
	print("  garden rate %.3f/s; food at descent %.1f; garden delivered %.1f in 60 s below; spent below %.0f on %s" % [gd["garden_rate"], food_at_descent, from_garden, spent_below, str(bought)])
	_ok(from_garden > 0.0 and spent_below > food_at_descent, "B2F purchases (%.0f food) exceeded what Albi carried down (%.1f); the difference came from the garden (+%.1f)" % [spent_below, food_at_descent, from_garden])
	# revisit
	_run(g, float(g.cfg["garden"]["material_every"]) - 59.0)
	var knots: int = g.collect_materials()
	var pick: Dictionary = gd["plants"][0]
	var cut: String = g.take_cutting(pick["id"])
	_ok(knots >= 1 and cut == "" and g.cuttings.size() == 1 and g.cuttings[0]["name"] == pick["name"],
			"revisit: collected %d golden root knot(s) and a cutting of %s (%s)" % [knots, pick["name"], pick["trait"]])
	report["garden"] = {"trial": tr, "plants_upstairs": plants_up, "garden_rate": gd["garden_rate"], "food_at_descent": food_at_descent,
			"garden_food_60s": snappedf(from_garden, 0.1), "spent_below": spent_below, "bought_below": bought, "knots": knots, "cutting": pick["name"]}
	return g


# ---------- 4. Lose and start differently ----------

func _check4_restart(g: RtSim) -> void:
	print("== 4. Lose Albi below, preserve one lineage, restart")
	var survived: float = _run_until(g, func(x: RtSim) -> bool: return x.phase == "dead", 900.0)
	_ok(g.phase == "dead", "Albi dies on B2F with no further help (after %ds)" % roundi(survived))
	var specs: Array = g.specimens()
	var keep: Dictionary = {}
	for s: Dictionary in specs:
		if s["species"] == "spitter" and keep.is_empty():
			keep = s
	print("  specimens offered: %s" % str(specs.map(func(s: Dictionary) -> String: return "%s/%s" % [s["name"], s["trait"]])))
	var lineage: Dictionary = {"species": keep["species"], "trait": keep["trait"], "name": keep["name"]}
	# same opening, three ways: no seed (must buy a Spitter), seed (plant it free, spend on Albi)
	var res: Dictionary = {}
	for variant: String in ["no_seed", "seed"]:
		var n := RtSim.new({}, 21, lineage if variant == "seed" else {})
		if variant == "seed":
			_ok(n.floors.size() == 1 and n.fl()["plants"].is_empty() and n.garden().is_empty() and n.cuttings.is_empty() and n.materials == 0,
					"new run: the old garden, plants, cuttings and knots are gone")
			_ok(n.inherited_pending and n.lineage["trait"] == keep["trait"], "new run: preserved %s seed waits in the pot with %s" % [keep["name"], keep["trait"]])
		var first: Array = []
		_run_until(n, func(x: RtSim) -> bool: return int(x.fl()["waves_cleared"]) >= 3, 200.0, func(x: RtSim) -> void:
			if x.inherited_pending and x.plant(x.lineage["species"], x.fl()["heart"] + Vector2(-190, 40), "inherited") == "":
				first.append("plant inherited %s free" % x.lineage["species"])
			elif first.size() < 2 and variant == "no_seed" and x.fl()["plants"].is_empty() and x.food >= x.price("spitter"):
				if x.plant("spitter", x.fl()["heart"] + Vector2(-190, 40)) == "":
					first.append("buy spitter %d" % (x.price("spitter") - 2))
			elif first.size() < 3 and x.food >= x.price("bite") and (variant == "seed" or not x.fl()["plants"].is_empty()):
				if x.upgrade_albi("bite") == "":
					first.append("sharpen bite"))
		var sp: Dictionary = n.fl()["plants"][0] if not n.fl()["plants"].is_empty() else {}
		res[variant] = {"opening_choices": first, "reached_albi": n.stats["reached_albi"], "albi_hp": snappedf(float(n.albi["hp"]), 0.1),
				"albi_bite": n.albi["damage"], "food_left": floori(n.food), "spitter_trait": sp.get("trait", ""), "spitter_range": n.plant_stat(sp, "range") if not sp.is_empty() else 0.0,
				"first_plant_ready_t": 0}
		print("  %-7s opening=%s reached=%d hp=%.0f bite=%.0f spitter=%s range=%.0f" % [variant, str(first), res[variant]["reached_albi"], res[variant]["albi_hp"], res[variant]["albi_bite"], res[variant]["spitter_trait"], res[variant]["spitter_range"]])
	_ok(res["seed"]["opening_choices"] != res["no_seed"]["opening_choices"], "the inherited seed changed the opening decision")
	_ok(res["seed"]["spitter_trait"] == keep["trait"], "the inherited trait is on the new plant (%s)" % keep["trait"])
	report["restart"] = {"preserved": lineage, "runs": res, "albi_died_after_s_on_b2f": roundi(survived)}
