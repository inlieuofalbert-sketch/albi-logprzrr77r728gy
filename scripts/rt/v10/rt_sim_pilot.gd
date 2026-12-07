class_name RtSimPilot
extends RtSim7
## 77.67 progression pilot (isolated). The live game keeps RtSim7; this subclass is used only when the pilot is
## switched on (RT_PILOT=1, or the project setting albi/progression_pilot in the pilot build). Settings live in
## data/rt_pilot_v10.json and are pilot values from the balance sheet's Director tabs, not approved balance.
##   Phase A: Sharpen Bite / Deep Core keep their live ranks 1-3 then run to rank 100; 150 s Sproutling growth with a
##            Young stage (90 s) that fights at half damage; opening cap of 2 until first maturity or 165 active s.
##   Phase B: base dodge per mob, one roll per eligible attack at release, Albi accuracy (Hunter's Focus, Cheap).
##   Phase C: Common Sprout and Needle Cactus crosspaths in the unit pop-up (8 / 9 / 15), the macro pair in the
##            notebook (12 / 13 / 25), bulk buying that stops before every confirmation.

const PILOT_DATA: String = "res://data/rt_pilot_v10.json"

var P: Dictionary = {}
var combat_rng := RandomNumberGenerator.new()
var first_mature_t: float = -1.0
var first_fork_t: float = -1.0  # first time any path became primary (unit or macro)
var first_spec_t: float = -1.0
var macro_paths: Dictionary = {"primary": "", "spec": false}
var streaks: Dictionary = {}  # attacker key -> current consecutive dodges
var roll_log: Array = []  # [{t, who, kind, p, hit}] (capped)
var kill_log: Array = []  # [{kind, ttk, by}] time from first hit taken to death
var _confirming: bool = false


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	P = JSON.parse_string(FileAccess.get_file_as_string(PILOT_DATA))
	super._init(balance, seed, inherited)
	combat_rng.seed = hash([seed, "pilot_combat"])
	for k: String in ["rolls", "dodges", "young_strikes"]:
		stats[k] = 0
	stats["max_miss_streak"] = 0
	_apply_upgrades(false)


func phase_on(x: String) -> bool:
	return bool(P["phases"].get(x, false))


# ======================= curves =======================

func curve_cost(curve: String, r: int) -> int:
	var c: Dictionary = P["curves"][curve]
	return int(ceil(float(c["c0"]) * pow(1.0 + float(r - 1) / float(c["k"]), float(c["p"])) - 0.0001))


## Cumulative Morsels to own ranks 1..r on a curve.
func curve_total(curve: String, r: int) -> int:
	var n: int = 0
	for i in range(1, r + 1):
		n += curve_cost(curve, i)
	return n


func _merge_tracks() -> void:
	super._merge_tracks()
	if phase_on("A"):
		for id: String in P["anchored"]:
			if id.begins_with("_"):
				continue
			_anchor(id, P["anchored"][id])
		_fast_germination()
	if phase_on("B") or phase_on("C"):
		var mt: Dictionary = P["macro"]["tracks"]
		grid["Pilot"] = []
		for id: String in mt:
			var d: Dictionary = mt[id]
			var costs: Array = []
			var values: Array = []
			for r in range(0, int(d["max"]) + 1):
				values.append(r)
				if r >= 1:
					costs.append(curve_cost(String(d["curve"]), r))
			upg[id] = {"live": true, "max": int(d["max"]), "costs": costs, "values": values, "fmt": "%d", "icon": d["icon"], "why": ""}
			grid["Pilot"].append({"id": id, "label": d["label"], "description": d["description"], "requires": []})
			if not ranks.has(id):
				ranks[id] = 0


## Ranks 1..n keep the live effect and price; later ranks continue on the curve's shape scaled from the last live
## price, with a small gain per rank and a milestone bonus every N ranks.
func _anchor(id: String, a: Dictionary) -> void:
	var values: Array = (a["values"] as Array).duplicate()
	var costs: Array = (a["costs"] as Array).duplicate()
	var n: int = values.size() - 1
	var cv: Dictionary = P["curves"][a["curve"]]
	var last: float = float(costs[costs.size() - 1])
	var base_shape: float = pow(1.0 + float(n - 1) / float(cv["k"]), float(cv["p"]))
	for r in range(n + 1, int(a["max"]) + 1):
		values.append(float(values[n]) + float(a["per_rank"]) * (r - n) + float(a["milestone_bonus"]) * floor(float(r) / float(a["milestone_every"])))
		costs.append(int(ceil(last * pow(1.0 + float(r - 1) / float(cv["k"]), float(cv["p"])) / base_shape - 0.0001)))
	upg[id]["values"] = values
	upg[id]["costs"] = costs
	upg[id]["max"] = int(a["max"])


## Fast Germination: the growth time a newly planted Sproutling gets (snapshotted at planting), 150 s down to 120 s.
func _fast_germination() -> void:
	var g: Dictionary = P["growth"]
	var fg: Dictionary = g["fast_germination"]
	var base: float = float(g["sprout_seconds"])
	var lo: float = float(fg["floor_seconds"])
	var values: Array = []
	var costs: Array = []
	for r in range(0, int(fg["max"]) + 1):
		values.append(maxf(lo, base - (base - lo) * (1.0 - exp(-float(r) / float(fg["k"])))))
		if r >= 1:
			costs.append(curve_cost(String(fg["curve"]), r))
	upg["fast_germination"]["values"] = values
	upg["fast_germination"]["costs"] = costs
	upg["fast_germination"]["max"] = int(fg["max"])
	upg["fast_germination"]["fmt"] = "Growth %.0f s"


func effect_text(id: String, at_rank: int = -1) -> String:
	var r: int = rank(id) if at_rank < 0 else at_rank
	match id:
		"hunters_focus":
			return "Dodge removed %d%%" % roundi(albi_accuracy(r) * 100.0)
		"root_network":
			return "Creep +%d%%" % roundi((root_network_mult(r) - 1.0) * 100.0)
		"fast_germination":
			if phase_on("A"):
				return "Growth %.0f s" % sheet(id, r)
	return super.effect_text(id, at_rank)


func albi_accuracy(r: int = -1) -> float:
	if not upg.has("hunters_focus"):
		return 0.0
	var rr: int = rank("hunters_focus") if r < 0 else r
	return float(P["accuracy"]["limit"]) * (1.0 - exp(-float(rr) / float(P["accuracy"]["k"])))


func root_network_mult(r: int = -1) -> float:
	if not upg.has("root_network"):
		return 1.0
	var d: Dictionary = P["macro"]["tracks"]["root_network"]
	var rr: int = rank("root_network") if r < 0 else r
	return 1.0 + float(d["limit"]) * (1.0 - exp(-float(rr) / float(d["k"])))


func _apply_upgrades(on_buy: bool, bought: String = "") -> void:
	super._apply_upgrades(on_buy, bought)
	if P.is_empty() or cfg0.is_empty() or not cfg.has("creep"):
		return
	var m: float = root_network_mult()
	cfg["creep"]["heart_radius"] = float(cfg["creep"]["heart_radius"]) * m
	cfg["creep"]["plant_radius"] = float(cfg["creep"]["plant_radius"]) * m


# ======================= growth: Young stage, maturity =======================

## Young Sproutlings (60%+ grown) fight at half damage; everything else about growth is the live rule. The growing
## fraction is advanced here so a Young plant still matures on time (and only maturity starts upkeep, evolution and
## production, as live).
func _plants_act2(f: Dictionary, dt: float) -> void:
	if not phase_on("A"):
		super._plants_act2(f, dt)
		return
	var young_at: float = float(P["growth"]["young_at"])
	var young: Array = []
	for c: Dictionary in f["plants"]:
		var g: float = float(c["grow"])
		if g < 1.0 and g >= young_at and String(c["species"]) == "sprout" and (c["graft"] as Dictionary).is_empty() and not is_dormant(c):
			young.append([c, g])
			c["grow"] = 1.0
			c["_young"] = true
	super._plants_act2(f, dt)
	for pair: Array in young:
		var c2: Dictionary = pair[0]
		c2.erase("_young")
		var g2: float = minf(1.0, float(pair[1]) + dt / float(c2["grow_time"]))
		c2["grow"] = g2
		if g2 >= 1.0:
			_matured(f, c2)
	if first_mature_t < 0.0:
		for c3: Dictionary in f["plants"]:
			if String(c3["species"]) == "sprout" and float(c3["grow"]) >= 1.0:
				first_mature_t = t


func _matured(f: Dictionary, c: Dictionary) -> void:
	seen["grown"] = int(seen["grown"]) + 1
	events.append({"fx": "grown", "pos": c["pos"], "id": c["id"], "floor": f["id"]})
	say("%s wakes up and bares its spines." % c["name"])
	if first_mature_t < 0.0:
		first_mature_t = t


## Diagnostic knob only (growth.shelter_seeds, off in the pilot data): vermin skip Seeds and Sprouts until Young.
## Used to measure how much of the seed-loss problem is targeting; not a proposed rule.
func _choose_target(f: Dictionary, e: Dictionary) -> Dictionary:
	if not bool(P["growth"].get("shelter_seeds", false)):
		return super._choose_target(f, e)
	var all: Array = f["plants"]
	var ya: float = float(P["growth"]["young_at"])
	f["plants"] = all.filter(func(c: Dictionary) -> bool: return float(c["grow"]) >= ya or String(c["species"]) != "sprout")
	var out: Dictionary = super._choose_target(f, e)
	f["plants"] = all
	return out


func _self_charge(f: Dictionary, c: Dictionary, dt: float, tree: Dictionary) -> void:
	if c.get("_young", false):
		return  # production starts at maturity
	super._self_charge(f, c, dt, tree)


## "Young · 1:00 left" for the care card (Seed / Sprout / Young / Mature).
func growth_label(c: Dictionary) -> String:
	var g: float = float(c["grow"])
	if g >= 1.0:
		return "MATURE"
	var name: String = "SEED"
	for s: Array in P["growth"]["stages"]:
		if g >= float(s[1]):
			name = String(s[0]).to_upper()
	var left: int = ceili((1.0 - g) * float(c["grow_time"]))
	return "%s · %d:%02d LEFT" % [name, left / 60, left % 60]


# ======================= opening pressure =======================

## B1F: at most 2 enemies at once until the first Sproutling matures or 165 active seconds pass; then +1 per 30 s
## up to the live ramp. Arrivals keep their own interval, so the release never spawns a catch-up wave.
func arrival_params(f: Dictionary) -> Dictionary:
	var p: Dictionary = super.arrival_params(f)
	if not phase_on("A") or f.get("garden", false) or not (String(f["id"]) in (P["opening"]["floors"] as Array)) or fl() != f:
		return p
	var o: Dictionary = P["opening"]
	var at: float = float(f["active_t"])
	if float(f.get("open_release", -1.0)) < 0.0 and (first_mature_t >= 0.0 or at >= float(o["release_active_s"])):
		f["open_release"] = at
		stats["open_release_t"] = at
		stats["open_release_why"] = "maturity" if first_mature_t >= 0.0 else "time"
	var rel: float = float(f.get("open_release", -1.0))
	var cap: int = int(o["cap"]) if rel < 0.0 else int(o["cap"]) + int(floor((at - rel) / float(o["ramp_step_s"])))
	p["cap"] = mini(int(p["cap"]), cap)
	return p


# ======================= dodge and accuracy =======================

func dodge_of(e: Dictionary) -> float:
	if e.has("dodge_override"):
		return float(e["dodge_override"])
	var k: String = String(e["kind"])
	if not P["dodge"]["prey"].has(k):
		return base_dodge(k)  # 77.69: kinds the pilot table doesn't list use the live base
	return float(P["dodge"]["prey"][k].get("dodge", 0.0))


func is_evasive(e: Dictionary) -> bool:
	if e.has("evasive_override"):
		return bool(e["evasive_override"])
	var k: String = String(e["kind"])
	if not P["dodge"]["prey"].has(k):
		return is_evasive_kind(k)
	return bool(P["dodge"]["prey"][k].get("evasive", false))


func accuracy_of(who: Variant) -> float:
	var a: float = albi_accuracy() if who is String else float(unit_pc(who).get("accuracy", 0.0))
	return 1.0 - (1.0 - a) * (1.0 - live_accuracy(who))  # 77.69: the live Keen Eye / Steady Aim stack with it


func hit_chance(e: Dictionary, who: Variant) -> float:
	var d: float = dodge_of(e)
	if d <= 0.0:
		return 1.0
	return maxf(float(P["dodge"]["hit_floor"]), 1.0 - d * (1.0 - accuracy_of(who)))


## Exactly one roll per eligible attack (called once at release by the sim's attack code).
func hit_check(f: Dictionary, e: Dictionary, who: Variant) -> bool:
	if not phase_on("B"):
		return true
	var d: float = dodge_of(e)
	var key: String = "albi" if who is String else "p%d" % int((who as Dictionary)["id"])
	if d <= 0.0:
		return true
	var p: float = hit_chance(e, who)
	var hit: bool = combat_rng.randf() < p
	stats["rolls"] = int(stats["rolls"]) + 1
	if roll_log.size() < 50000:
		roll_log.append({"t": t, "who": key, "kind": String(e["kind"]), "e": int(e["id"]), "p": p, "hit": hit})
	if hit:
		streaks[key] = 0
	else:
		stats["dodges"] = int(stats["dodges"]) + 1
		streaks[key] = int(streaks.get(key, 0)) + 1
		stats["max_miss_streak"] = maxi(int(stats["max_miss_streak"]), int(streaks[key]))
		events.append({"fx": "dodged", "pos": e["pos"], "floor": f["id"], "who": key})
	return hit


## Deadeye: +30% landed damage vs Evasive mobs once specialized (rank 15), +50% total from rank 25. No extra roll.
func attack_mult(who: Variant, e: Dictionary) -> float:
	if not phase_on("C") or who is String:
		return 1.0
	var c: Dictionary = who
	if not ("p_deadeye" in micro_ids(c)) or not is_evasive(e):
		return 1.0
	var ps: Dictionary = path_state(c, "needle")
	if not bool(ps.get("spec", false)) or String(ps.get("primary", "")) != "p_deadeye":
		return 1.0
	var pd: Dictionary = P["micro"]["paths"]["p_deadeye"]
	var b: float = float(pd["spec2"]["evasive_bonus"]) if micro_rank(c, "p_deadeye") >= int(pd["spec2_at"]) else float(pd["spec"]["evasive_bonus"])
	return 1.0 + b


func _hurt(f: Dictionary, e: Dictionary, dmg: float, by: String) -> void:
	if dmg > 0.0 and not e.has("first_hit_t"):
		e["first_hit_t"] = t
	var was: bool = f["enemies"].has(e)
	super._hurt(f, e, dmg, by)
	if was and not f["enemies"].has(e) and kill_log.size() < 20000:
		kill_log.append({"kind": String(e["kind"]), "ttk": t - float(e.get("first_hit_t", t)), "by": by, "t": t, "floor": String(f["id"])})


# ======================= unit (micro) crosspaths =======================

func family_of(species: String) -> String:
	for fam: String in P["micro"]["families"]:
		if species in (P["micro"]["families"][fam] as Array):
			return fam
	return ""


func is_path(id: String) -> bool:
	return P["micro"]["paths"].has(id)


func path_def(id: String) -> Dictionary:
	return P["micro"]["paths"].get(id, {})


func path_state(c: Dictionary, fam: String) -> Dictionary:
	return (c.get("paths", {}) as Dictionary).get(fam, {})


func micro_ids(c: Dictionary) -> Array:
	if phase_on("C") and P["micro"]["forms"].has(String(c.get("species", ""))):
		return P["micro"]["forms"][String(c["species"])]
	return super.micro_ids(c)


func micro_def(id: String) -> Dictionary:
	if is_path(id):
		var d: Dictionary = path_def(id)
		return {"label": d["label"], "status": "pilot", "max": int(d["max"]), "stat": "path"}
	return super.micro_def(id)


## Ranks this unit owns on rows its current form doesn't list (kept, inactive): [{id, label, rank}].
func parked(c: Dictionary) -> Array:
	var out: Array = []
	var now: Array = micro_ids(c)
	for id: String in (c.get("micro", {}) as Dictionary):
		var r: int = int(c["micro"][id])
		if r > 0 and not (id in now):
			var lbl: String = String(path_def(id).get("label", "")) if is_path(id) else String(micro.get("upgrades", {}).get(id, {}).get("label", id))
			out.append({"id": id, "label": lbl, "rank": r})
	return out


func _path_add(ef: Dictionary, r: int) -> float:
	if ef.has("per_rank"):
		return float(ef["per_rank"]) * r + float(ef.get("bonus", 0.0)) * floor(float(r) / float(ef.get("every", 10)))
	if ef.has("limit"):
		return float(ef["limit"]) * (1.0 - exp(-float(r) / float(ef["k"])))
	return 0.0


func unit_pc(c: Dictionary) -> Dictionary:
	var pc: Dictionary = super.unit_pc(c)
	var young: bool = c.get("_young", false)
	var paths: Array = []
	if phase_on("C"):
		for id: String in micro_ids(c):
			if is_path(id) and micro_rank(c, id) > 0:
				paths.append(id)
	if not young and paths.is_empty():
		return pc
	pc = pc.duplicate()
	for id2: String in paths:
		var d: Dictionary = path_def(id2)
		var r: int = micro_rank(c, id2)
		for ef: Dictionary in d["effects"]:
			var stat: String = ef["stat"]
			if stat == "hp":
				continue  # max HP lives on the unit (raised at purchase)
			if ef.has("mult_limit"):
				var m: float = 1.0 - (1.0 - float(ef["mult_limit"])) * (1.0 - exp(-float(r) / float(ef["k"])))
				pc[stat] = float(pc.get(stat, 0.0)) * m
			else:
				pc[stat] = float(pc.get(stat, 0.0)) + _path_add(ef, r)
		var ps: Dictionary = path_state(c, String(d["family"]))
		var sp: Dictionary = d.get("spec", {})
		if bool(ps.get("spec", false)) and String(ps.get("primary", "")) == id2 and sp.has("mul") and String(sp["stat"]) != "hp":
			pc[String(sp["stat"])] = float(pc.get(String(sp["stat"]), 0.0)) * float(sp["mul"])
	if young:
		pc["damage"] = float(pc.get("damage", 0.0)) * float(P["growth"]["young_damage_mult"])
	return pc


func micro_hp_bonus(c: Dictionary) -> float:
	var out: float = super.micro_hp_bonus(c)
	if not phase_on("C"):
		return out
	for id: String in micro_ids(c):
		if not is_path(id):
			continue
		var d: Dictionary = path_def(id)
		var r: int = micro_rank(c, id)
		for ef: Dictionary in d["effects"]:
			if String(ef["stat"]) == "hp":
				out += _path_add(ef, r)
		var ps: Dictionary = path_state(c, String(d["family"]))
		var sp: Dictionary = d.get("spec", {})
		if bool(ps.get("spec", false)) and String(ps.get("primary", "")) == id and String(sp.get("stat", "")) == "hp":
			out += float(cfg["plants"][c["species"]]["hp"]) * (float(sp["mul"]) - 1.0)
	return out


## Short text for a path at a rank (what the pop-up shows as "now -> next").
func path_text(c: Dictionary, id: String, r: int) -> String:
	var d: Dictionary = path_def(id)
	var parts: PackedStringArray = []
	var base: Dictionary = cfg["plants"][c["species"]]
	for ef: Dictionary in d["effects"]:
		var stat: String = ef["stat"]
		match stat:
			"damage":
				parts.append("Dmg %.2f" % (float(base.get("damage", 0.0)) + _path_add(ef, r)))
			"reach":
				parts.append("Reach %d" % roundi(float(base.get("reach", 0.0)) + _path_add(ef, r)))
			"hp":
				parts.append("HP %d" % roundi(float(base.get("hp", 0.0)) + _path_add(ef, r)))
			"accuracy":
				var rd: float = float(P["dodge"]["prey"]["roach"]["dodge"])
				parts.append("Roach hit %d%%" % roundi(maxf(float(P["dodge"]["hit_floor"]), 1.0 - rd * (1.0 - _path_add(ef, r))) * 100.0))
			"cooldown":
				var m: float = 1.0 - (1.0 - float(ef["mult_limit"])) * (1.0 - exp(-float(r) / float(ef["k"])))
				parts.append("%.2fs" % (float(base.get("cooldown", 1.0)) * m))
	return " · ".join(parts)


func micro_state(c: Dictionary, id: String) -> Dictionary:
	if not is_path(id) or not phase_on("C"):
		return super.micro_state(c, id)
	var d: Dictionary = path_def(id)
	var mc: Dictionary = P["micro"]
	var r: int = micro_rank(c, id)
	var out: Dictionary = {"kind": "locked", "why": "", "cost": 0, "rank": r, "max": int(d["max"]), "now": path_text(c, id, r), "next": ""}
	if not (id in micro_ids(c)):
		out["why"] = "Not an upgrade for this form."
		return out
	if r >= int(d["max"]):
		out["kind"] = "max"
		out["why"] = "Max rank"
		return out
	var nx: int = r + 1
	out["cost"] = curve_cost(String(d["curve"]), nx)
	out["next"] = path_text(c, id, nx)
	var ps: Dictionary = path_state(c, String(d["family"]))
	var prim: String = String(ps.get("primary", ""))
	var rival: String = String(path_def(String(d["rival"])).get("label", ""))
	var conf: String = ""
	if prim != "" and prim != id and nx > int(mc["support_cap"]):
		out["why"] = "Capped at %d: primary is %s" % [int(mc["support_cap"]), String(path_def(prim)["label"])]
		return out
	if prim == "" and nx >= int(mc["primary_at"]):
		conf = "confirm_primary"
		out["confirm"] = "Make %s primary. %s stops at rank %d; its ranks stay." % [String(d["label"]), rival, int(mc["support_cap"])]
		out["short"] = "Choice: %s stops at %d" % [rival, int(mc["support_cap"])]
	elif nx == int(mc["spec_at"]) and not bool(ps.get("spec", false)):
		conf = "confirm_spec"
		out["confirm"] = "Specialize at rank %d: %s" % [nx, String(d["spec_text"])]
		out["short"] = "Specialize at rank %d" % nx
	var why: String = ""
	if float(c["grow"]) < 1.0:
		why = "Still growing"
	elif float(c.get("evolve_left", 0.0)) > 0.0:
		why = "Evolving"
	elif not (c.get("graft", {}) as Dictionary).is_empty():
		why = "Moving"
	elif is_dormant(c):
		why = "Asleep: pay its upkeep first"
	if why != "":
		out["why"] = why
		return out
	if food < float(out["cost"]):
		out["kind"] = "unaffordable"
		out["why"] = "Need %d Morsels" % int(out["cost"])
		return out
	out["kind"] = conf if conf != "" else "ok"
	out["why"] = String(out.get("confirm", ""))
	return out


func buy_micro(plant_id: int, id: String) -> String:
	if not is_path(id) or not phase_on("C"):
		return super.buy_micro(plant_id, id)
	var c: Dictionary = plant_anywhere(plant_id)
	if c.is_empty():
		return "That plant is gone."
	var st: Dictionary = micro_state(c, id)
	if String(st["kind"]).begins_with("confirm"):
		return "Needs confirmation: " + String(st["why"])
	if String(st["kind"]) != "ok":
		return String(st["why"])
	_buy_path_rank(c, id, st)
	return ""


## The explicit confirmation for rank 9 (primary) or rank 15 (specialization). Revalidates and charges once.
func buy_micro_confirmed(plant_id: int, id: String) -> String:
	var c: Dictionary = plant_anywhere(plant_id)
	if c.is_empty():
		return "That plant is gone."
	var st: Dictionary = micro_state(c, id)
	var k: String = st["kind"]
	if k == "ok":
		_buy_path_rank(c, id, st)
		return ""
	if not k.begins_with("confirm"):
		return String(st["why"])
	var d: Dictionary = path_def(id)
	var fam: String = d["family"]
	if not c.has("paths"):
		c["paths"] = {}
	if not (c["paths"] as Dictionary).has(fam):
		c["paths"][fam] = {"primary": "", "spec": false}
	if k == "confirm_primary":
		c["paths"][fam]["primary"] = id
		if first_fork_t < 0.0:
			first_fork_t = t
		events.append({"fx": "path_primary", "id": int(c["id"]), "path": id})
	else:
		c["paths"][fam]["spec"] = true
		if first_spec_t < 0.0:
			first_spec_t = t
		events.append({"fx": "path_spec", "id": int(c["id"]), "path": id})
	_buy_path_rank(c, id, st)
	return ""


func _buy_path_rank(c: Dictionary, id: String, st: Dictionary) -> void:
	var cost: int = int(st["cost"])
	var hp0: float = micro_hp_bonus(c)
	_command(fl())
	_spend(cost)
	if not c.has("micro"):
		c["micro"] = {}
	var r1: int = micro_rank(c, id) + 1
	c["micro"][id] = r1
	var gain: float = micro_hp_bonus(c) - hp0
	if gain != 0.0:
		c["max_hp"] = float(c["max_hp"]) + gain
		c["hp"] = clampf(float(c["hp"]) + maxf(0.0, gain), 1.0, float(c["max_hp"]))
	c["invested"] = int(c.get("invested", 0)) + cost
	stats["micro_bought"] = int(stats.get("micro_bought", 0)) + 1
	events.append({"fx": "micro_upgrade", "id": int(c["id"]), "upgrade": id, "rank": r1, "cost": cost, "pos": c["pos"]})


## Buy up to n ranks (n < 0: as many as affordable) on one row. Stops before any rank that needs a confirmation and
## never chooses a path. Each rank is revalidated and charged once. {bought, stop}
func buy_micro_bulk(plant_id: int, id: String, n: int) -> Dictionary:
	var bought: int = 0
	var stop: String = ""
	while n < 0 or bought < n:
		var c: Dictionary = plant_anywhere(plant_id)
		if c.is_empty():
			stop = "That plant is gone."
			break
		var st: Dictionary = micro_state(c, id)
		if String(st["kind"]).begins_with("confirm"):
			stop = "Stopped before a choice: " + String(st["why"])
			break
		if String(st["kind"]) != "ok":
			stop = String(st["why"])
			break
		if is_path(id):
			_buy_path_rank(c, id, st)
		elif buy_micro(plant_id, id) != "":
			break
		bought += 1
	return {"bought": bought, "stop": stop}


# ======================= macro crosspath (notebook) =======================

func is_macro_path(id: String) -> bool:
	return (phase_on("B") or phase_on("C")) and P["macro"]["tracks"].has(id)


func buy_state(id: String) -> Dictionary:
	var st: Dictionary = super.buy_state(id)
	if not is_macro_path(id) or not phase_on("C") or _confirming:
		return st
	if not (String(st["kind"]) in ["ok", "unaffordable"]):
		return st
	var m: Dictionary = P["macro"]
	var nx: int = rank(id) + 1
	var prim: String = String(macro_paths.get("primary", ""))
	var d: Dictionary = m["tracks"][id]
	var rival: String = String(m["tracks"][String(d["rival"])]["label"])
	if prim != "" and prim != id and nx > int(m["support_cap"]):
		return {"kind": "locked", "why": "Capped at %d: Albi chose %s." % [int(m["support_cap"]), String(m["tracks"][prim]["label"])]}
	var conf: String = ""
	var why: String = ""
	if prim == "" and nx >= int(m["primary_at"]):
		conf = "confirm_primary"
		why = "Make %s primary. %s stops at rank %d; its ranks stay." % [String(d["label"]), rival, int(m["support_cap"])]
	elif nx == int(m["spec_at"]) and not bool(macro_paths.get("spec", false)):
		conf = "confirm_spec"
		why = "Specialize at rank %d: %s" % [nx, String(d["spec_text"])]
	if conf == "" or String(st["kind"]) != "ok":
		return st
	return {"kind": conf, "why": why}


func buy_upgrade(id: String) -> String:
	var st: Dictionary = buy_state(id)
	if String(st["kind"]).begins_with("confirm"):
		return "Needs confirmation: " + String(st["why"])
	return super.buy_upgrade(id)


func buy_upgrade_confirmed(id: String) -> String:
	var st: Dictionary = buy_state(id)
	var k: String = st["kind"]
	if k == "ok":
		return super.buy_upgrade(id)
	if not k.begins_with("confirm"):
		return String(st["why"])
	_confirming = true
	var why: String = super.buy_upgrade(id)
	_confirming = false
	if why != "":
		return why
	if k == "confirm_primary":
		macro_paths["primary"] = id
		if first_fork_t < 0.0:
			first_fork_t = t
	else:
		macro_paths["spec"] = true
		if first_spec_t < 0.0:
			first_spec_t = t
	events.append({"fx": "path_" + ("primary" if k == "confirm_primary" else "spec"), "id": -1, "path": id})
	return ""


func buy_upgrade_bulk(id: String, n: int) -> Dictionary:
	var bought: int = 0
	var stop: String = ""
	while n < 0 or bought < n:
		var st: Dictionary = buy_state(id)
		if String(st["kind"]).begins_with("confirm"):
			stop = "Stopped before a choice: " + String(st["why"])
			break
		if String(st["kind"]) != "ok":
			stop = String(st["why"])
			break
		if super.buy_upgrade(id) != "":
			break
		bought += 1
	return {"bought": bought, "stop": stop}


## Extra notebook rows for the pilot: list -> [ids], and each id's scope line.
func pilot_lists() -> Dictionary:
	var out: Dictionary = {}
	if not (phase_on("B") or phase_on("C")):
		return out
	for id: String in P["macro"]["tracks"]:
		var l: String = P["macro"]["tracks"][id]["list"]
		if not out.has(l):
			out[l] = []
		out[l].append(id)
	return out


func pilot_scope(id: String) -> String:
	return String(P["macro"]["tracks"].get(id, {}).get("scope", ""))


# ======================= save / load =======================

func save_state() -> Dictionary:
	var st: Dictionary = super.save_state()
	st["pilot"] = {"version": P["version"], "first_mature_t": first_mature_t, "first_fork_t": first_fork_t, "first_spec_t": first_spec_t,
			"macro_paths": macro_paths.duplicate(true), "combat_rng": combat_rng.state, "streaks": streaks.duplicate()}
	return st


func load_state(st: Dictionary) -> void:
	super.load_state(st)
	var p: Dictionary = st.get("pilot", {})
	if p.is_empty():
		stats["legacy_save"] = true  # an old-mode save loads as it is; migration is a separate, dry-run tool
		return
	first_mature_t = float(p.get("first_mature_t", -1.0))
	first_fork_t = float(p.get("first_fork_t", -1.0))
	first_spec_t = float(p.get("first_spec_t", -1.0))
	macro_paths = (p.get("macro_paths", {"primary": "", "spec": false}) as Dictionary).duplicate(true)
	combat_rng.state = int(p.get("combat_rng", combat_rng.state))
	streaks = (p.get("streaks", {}) as Dictionary).duplicate()
