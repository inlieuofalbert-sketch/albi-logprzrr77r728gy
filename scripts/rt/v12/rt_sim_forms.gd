class_name RtSimForms
extends RtSim7
## 77.81 PROPOSAL: shooter, tank and healer evolutions of the grown cactus sprout (Will, 2026-12-07).
## Data: data/rt_forms_v12.json, merged over rt_balance_v7.json (every number tunable there).
##   Shooters (Needle, Thorn, Seed, Fan Needle, Sap Lobber, Piercing Burr): the existing committed-strike path
##     (cooldown commits, effect once on the release frame). Each plant has ONE fire interval and alternates its
##     left / right hand cannon strike by strike. accuracy = chance the shot lands (own RNG stream, so spawns and
##     the pilot's dodge rolls are untouched); a miss flies past to a scattered point. Needle keeps its unlock (any
##     Cactus Tank) and its 0.14 s release frame.
##     Fan Needle: one volley of `fan` needles at the nearest pests in its short range.
##     Sap Lobber: slow lob; on landing damages every pest within `splash` and slows them (slow x speed, slow_time s).
##     Piercing Burr: resolves at release along the lane muzzle -> target -> full range; hits every pest within
##     `lane`, each next one for pierce_falloff x the damage.
##   Tanks (Bristle, Shield, Anchor): melee + taunt under the existing aggro rules (Albi / Heartbud scoring untouched).
##     Bristle returns `thorns` damage to each pest that bites it. Shield guards one ally within guard_radius (the
##     one most pests are biting, then the lowest %) and takes guard_share of every bite that ally suffers. Anchor
##     takes (1 - armor) of each bite and slows pests within root_radius (root_slow x speed).
##   Healer (Mender Bloom): one charge. Ready + a wounded ally (plant or Albi) within heal_radius below
##     wounded_below of max -> casts on the lowest %; the heal lands ONCE at `release` s; then the charge refills
##     over `recharge` s. With nobody wounded it waits, charge full. Nature Heal (player, H) is unchanged.

const DATA_FORMS: String = "res://data/rt_forms_v12.json"
const SHOOTERS: Array = ["needle", "thorn", "seed", "fan_needle", "sap_lobber", "piercing_burr"]
const TANKS: Array = ["bristle", "shield", "anchor"]

var form_rng := RandomNumberGenerator.new()
var cuteness := 0   # 77.82 Albi's never-ending upgrade rank
var heal_log: Array = []   # tests: {t, id, what, target, pct}
var shot_log: Array = []   # tests: {t, id, species, hand, hit}


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	var c: Dictionary = balance if not balance.is_empty() else _load(DATA_V7)
	_merge_forms(c)
	super._init(c, seed, inherited)
	form_rng.seed = seed * 7919 + 17
	_stretch_upgrades()
	_apply_upgrades(false)


static func _merge_forms(c: Dictionary) -> void:
	var fd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_FORMS))
	for sp: String in fd["plants"]:
		if c["plants"].has(sp):
			for k: String in fd["plants"][sp]:
				c["plants"][sp][k] = fd["plants"][sp][k]
		else:
			c["plants"][sp] = fd["plants"][sp]
	for br: String in fd["branches"]:
		c["branches"][br] = fd["branches"][br]
	c["forms"] = fd["forms"]
	c["calm"] = fd["calm"]
	c["cuteness"] = fd["cuteness"]
	c["mukbang"] = fd["mukbang"]
	c["ants"] = fd["ants"]
	for k2: String in fd["strike8d"]:
		if k2 != "_note":
			c["strike8d"][k2] = fd["strike8d"][k2]


func pc_of(sp: String) -> Dictionary:
	return cfg["plants"].get(sp, {})


# ======================= evolutions =======================

func form_options_for(sp: String) -> Array:
	return (cfg["forms"].get(sp, []) as Array)


func why_not_form(c: Dictionary, form: String) -> String:
	if not form_options_for(String(c["species"])).has(form):
		return "Not a form of this plant."
	if not c["graft"].is_empty():
		return "Finish the graft first."
	if float(c["grow"]) < 1.0:
		return "Still growing."
	var cost: float = float(cfg["forms"]["cost"])
	if sun + mana < cost - 0.0001:
		return "Needs %.0f energy (%.1f banked)." % [cost, sun + mana]
	return ""


func evolve_form(id: int, form: String) -> String:
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if c.is_empty():
		return "No such plant."
	var why: String = why_not_form(c, form)
	if why != "":
		return why
	_command(f)
	var cost: float = float(cfg["forms"]["cost"])
	var from_sun: float = minf(sun, cost)
	sun -= from_sun
	mana -= cost - from_sun
	c["energy_mix"].append({"to": form, "sun": from_sun, "mana": cost - from_sun})
	_become(f, c, form)
	return ""


func evolve_options(c: Dictionary) -> Array:
	var out: Array = super.evolve_options(c)
	if c.is_empty() or float(c["grow"]) < 1.0:
		return out
	var sp: String = String(c["species"])
	if sp == "sprout" and cfg["branches"].has("ant_nursery"):
		out.append({"id": "ant_nursery", "label": String(pc_of("ant_nursery")["label"]), "cost": "%d ENERGY" % int(cfg["branches"]["ant_nursery"]["cost"]),
				"sub": "HAULERS", "why": why_not_branch(c, "ant_nursery"), "kind": "branch"})
	if sp == "sprout" and cfg["branches"].has("mender"):
		out.append({"id": "mender", "label": String(pc_of("mender")["label"]), "cost": "%d ENERGY" % int(cfg["branches"]["mender"]["cost"]),
				"sub": "HEALER", "why": why_not_branch(c, "mender"), "kind": "branch"})
	for form: String in form_options_for(sp):
		out.append({"id": form, "label": String(pc_of(form)["label"]), "cost": "%d ENERGY" % int(cfg["forms"]["cost"]),
				"sub": String(cfg["forms"]["sub"].get(form, "")), "why": why_not_form(c, form), "kind": "form"})
	return out


func evolve_option(id: int, opt: Dictionary) -> String:
	if String(opt.get("kind", "")) == "form":
		return evolve_form(id, String(opt["id"]))
	return super.evolve_option(id, opt)


func _relevant_branch(c: Dictionary, br: String) -> bool:
	return true if br == "mender" or br == "ant_nursery" else super._relevant_branch(c, br)


func _become(f: Dictionary, c: Dictionary, species: String) -> void:
	super._become(f, c, species)
	c["hand"] = 0
	if species == "mender":
		c["charge"] = 1.0
		c["cast"] = {}


# ======================= shooters =======================

## Muzzle for this strike: alternate hands, one shared interval (the cooldown) per plant.
func _muzzle(c: Dictionary, at: Vector2, facing: int) -> Vector2:
	var sp: String = String(c["species"])
	var hand: int = int(c.get("hand", 0))
	c["hand"] = 1 - hand
	var sc: Dictionary = strike_cfg(sp)
	if sc.has("hands_ground"):
		var h: Array = sc["hands_ground"][hand]
		return at + Vector2(float(h[0]), float(h[1]))
	var mz: Array = sc["muzzles_ground"][facing]
	var side: float = (-1.0 if hand == 0 else 1.0) * float(cfg["strike8d"].get("needle_hand_spread", 10))
	return at + Vector2(float(mz[0]), float(mz[1])) + Vector2(side, 0.0)


func _resolve_strike(f: Dictionary, c: Dictionary, st: Dictionary) -> void:
	var sp: String = String(c["species"])
	if not SHOOTERS.has(sp):
		super._resolve_strike(f, c, st)
		return
	var pc: Dictionary = unit_pc(c)
	var at: Vector2 = strike_pos(c, st)
	var cand: Array = _strike_targets(f, c, at)
	var e: Dictionary = {}
	for e2: Dictionary in cand:
		if int(e2["id"]) == int(st["target"]):
			e = e2
	if e.is_empty() and not cand.is_empty():
		e = cand[0]
	stats["strike_effects"] = int(stats.get("strike_effects", 0)) + 1
	if e.is_empty():
		stats["strike_misses"] = int(stats.get("strike_misses", 0)) + 1
		events.append({"fx": "strike_miss", "id": c["id"], "floor": f["id"], "species": sp, "facing": int(st["facing"]), "no": int(st["no"])})
		return
	var hand: int = int(c.get("hand", 0))
	var from: Vector2 = _muzzle(c, at, int(st["facing"]))
	var power: float = float(st["power"])
	match sp:
		"fan_needle":
			var near: Array = []
			for e3: Dictionary in f["enemies"]:
				if at.distance_to(e3["pos"]) <= float(pc["range"]):
					near.append(e3)
			near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_to(a["pos"]) < at.distance_to(b["pos"]))
			for k in int(pc.get("fan", 3)):
				var tgt: Dictionary = near[k % near.size()] if not near.is_empty() else e
				_fire(f, c, st, from, tgt, power, hand, {"fan": k})
		"piercing_burr":
			_pierce(f, c, st, from, e, power, hand)
		"sap_lobber":
			_fire(f, c, st, from, e, power, hand, {"splash": float(pc["splash"]), "slow": float(pc["slow"]), "slow_time": float(pc["slow_time"]), "lob": true})
		_:
			_fire(f, c, st, from, e, power, hand, {})


func _fire(f: Dictionary, c: Dictionary, st: Dictionary, from: Vector2, e: Dictionary, power: float, hand: int, extra: Dictionary) -> void:
	var pc: Dictionary = unit_pc(c)
	var lands: bool = form_rng.randf() < float(pc.get("accuracy", 1.0)) and hit_check(f, e, c)
	var to: Vector2 = e["pos"]
	if not lands:
		var sc: float = float(pc.get("scatter", 30))
		to += Vector2(form_rng.randf_range(-1, 1), form_rng.randf_range(-1, 1)).normalized() * sc * form_rng.randf_range(0.6, 1.4) + Vector2(sc, 0).rotated(form_rng.randf() * TAU) * 0.5
	var d: float = from.distance_to(to)
	var sh: Dictionary = {"from": from, "target": e["id"], "dmg": float(pc["damage"]) * power * attack_mult(c, e), "eta": d / float(pc["shot_speed"]),
			"plant": c["id"], "end": String(st.get("end", "only")), "to": to, "no": int(st["no"]), "hit": lands}
	sh.merge(extra)
	f["shots"].append(sh)
	shot_log.append({"t": t, "id": c["id"], "species": c["species"], "hand": hand, "hit": lands})
	events.append({"fx": "spit", "pos": from, "to": to, "end": String(st.get("end", "only")), "power": power, "id": c["id"], "floor": f["id"], "muzzle": true,
			"facing": int(st["facing"]), "no": int(st["no"]), "root": strike_pos(c, st), "hand": hand, "species": c["species"], "hit": lands, "lob": extra.get("lob", false)})


func _pierce(f: Dictionary, c: Dictionary, st: Dictionary, from: Vector2, e: Dictionary, power: float, hand: int) -> void:
	var pc: Dictionary = unit_pc(c)
	var root: Vector2 = strike_pos(c, st)  # the lane runs from the plant (a hand can sit past a pest pressed close)
	var dir: Vector2 = (Vector2(e["pos"]) - root).normalized()
	var end: Vector2 = root + dir * float(pc["range"])
	var hits: Array = []
	for e2: Dictionary in f["enemies"]:
		var p: Vector2 = e2["pos"]
		var u: float = (p - root).dot(dir)
		if u < 0.0 or u > float(pc["range"]):
			continue
		if p.distance_to(root + dir * u) <= float(pc["lane"]) + float(e2["radius"]) * 0.5:
			hits.append([u, e2])
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var dmg: float = float(pc["damage"]) * power
	var n: int = 0
	for h: Array in hits:
		var e3: Dictionary = h[1]
		if not hit_check(f, e3, c):
			continue
		var was: bool = f["enemies"].has(e3)
		_hurt(f, e3, dmg * attack_mult(c, e3), "plant")
		if was and not f["enemies"].has(e3):
			c["kills"] = int(c["kills"]) + 1
		dmg *= float(pc["pierce_falloff"])
		n += 1
	shot_log.append({"t": t, "id": c["id"], "species": c["species"], "hand": hand, "hit": n > 0, "pierced": n})
	events.append({"fx": "pierce", "pos": from, "to": end, "id": c["id"], "floor": f["id"], "hits": n, "hand": hand, "species": c["species"], "root": strike_pos(c, st)})


## Sap lands as a splash (damage + slow around the landing point); everything else uses the existing shot logic.
func _shots(f: Dictionary, dt: float) -> void:
	for sh: Dictionary in f["shots"].duplicate():
		if not sh.has("splash"):
			continue
		sh["eta"] = float(sh["eta"]) - dt
		if float(sh["eta"]) > 0.0:
			continue
		f["shots"].erase(sh)
		var at: Vector2 = sh["to"]
		if bool(sh["hit"]):
			for e0: Dictionary in f["enemies"]:
				if int(e0["id"]) == int(sh["target"]):
					at = e0["pos"]
		var c: Dictionary = plant_by_id(f, int(sh["plant"]))
		var n: int = 0
		for e: Dictionary in f["enemies"].duplicate():
			if (e["pos"] as Vector2).distance_to(at) <= float(sh["splash"]) + float(e["radius"]) * 0.5:
				e["sap"] = float(sh["slow_time"])
				e["sap_mult"] = float(sh["slow"])
				var was: bool = f["enemies"].has(e)
				_hurt(f, e, float(sh["dmg"]), "spitter")
				n += 1
				if was and not f["enemies"].has(e) and not c.is_empty():
					c["kills"] = int(c["kills"]) + 1
		events.append({"fx": "sap_splash", "pos": at, "floor": f["id"], "id": sh["plant"], "hits": n, "radius": float(sh["splash"])})
	super._shots(f, dt)


# ======================= tanks =======================

func _guard_for(f: Dictionary, victim: Dictionary) -> Dictionary:
	for s: Dictionary in f["plants"]:
		if String(s["species"]) == "shield" and int(s.get("ward", -1)) == int(victim["id"]) and s != victim and not is_dormant(s):
			return s
	return {}


func _engaged_step(f: Dictionary, e: Dictionary, dt: float) -> void:
	var tg0: Dictionary = e.get("tgt", {})
	var victim: Dictionary = plant_by_id(f, int(tg0["id"])) if tg0.get("kind", "") == "plant" else {}
	var dmg0: float = float(e["damage"])
	var mult: float = 1.0
	var guard: Dictionary = {}
	var share: float = 0.0
	if not victim.is_empty():
		if String(victim["species"]) == "anchor":
			mult *= 1.0 - float(pc_of("anchor")["armor"])
		guard = _guard_for(f, victim)
		if not guard.is_empty():
			share = float(pc_of("shield")["guard_share"])
	var hp0: float = float(victim.get("hp", 0.0))
	e["damage"] = dmg0 * mult * (1.0 - share)
	super._engaged_step(f, e, dt)
	if not f["enemies"].has(e):
		return
	e["damage"] = dmg0
	if victim.is_empty() or not (bool(e.get("bit", false)) and (e.get("tgt", {}) as Dictionary).get("id", -1) == victim["id"]):
		return
	if float(victim["hp"]) >= hp0 - 0.0001 and f["plants"].has(victim):
		return  # no bite landed on it this tick
	if String(victim["species"]) == "bristle":
		events.append({"fx": "thorns", "pos": e["pos"], "id": victim["id"], "floor": f["id"]})
		_hurt(f, e, float(pc_of("bristle")["thorns"]), "plant")
	if share > 0.0 and f["plants"].has(guard):
		var took: float = dmg0 * mult * share
		guard["hp"] = float(guard["hp"]) - took
		events.append({"fx": "guarded", "pos": victim["pos"], "id": guard["id"], "ward": victim["id"], "floor": f["id"], "dmg": took})
		if float(guard["hp"]) <= 0.0:
			_plant_dies(f, guard)


func _form_tick(f: Dictionary, dt: float) -> void:
	# slows: sap (Sap Lobber) and roots (Anchor), never stacking below the strongest one
	for e: Dictionary in f["enemies"]:
		if not e.has("base_speed"):
			e["base_speed"] = float(e["speed"])
		var m: float = 1.0
		if float(e.get("sap", 0.0)) > 0.0:
			e["sap"] = float(e["sap"]) - dt
			m = minf(m, float(e.get("sap_mult", 1.0)))
		for c: Dictionary in f["plants"]:
			if String(c["species"]) == "anchor" and float(c["grow"]) >= 1.0 and not is_dormant(c):
				if (e["pos"] as Vector2).distance_to(c["pos"]) <= float(pc_of("anchor")["root_radius"]):
					m = minf(m, float(pc_of("anchor")["root_slow"]))
		e["slowed"] = m < 0.999
		e["speed"] = float(e["base_speed"]) * m
	for c2: Dictionary in f["plants"]:
		match String(c2["species"]):
			"shield":
				_pick_ward(f, c2, dt)
			"mender":
				_mender(f, c2, dt)


func _pick_ward(f: Dictionary, s: Dictionary, dt: float) -> void:
	s["ward_t"] = float(s.get("ward_t", 0.0)) - dt
	if float(s["ward_t"]) > 0.0 and not plant_by_id(f, int(s.get("ward", -1))).is_empty():
		return
	s["ward_t"] = float(pc_of("shield")["guard_every"])
	var best: Dictionary = {}
	var bs: Array = [-1, 2.0]
	for c: Dictionary in f["plants"]:
		if c == s or String(c["species"]) == "shield" or (c["pos"] as Vector2).distance_to(s["pos"]) > float(pc_of("shield")["guard_radius"]):
			continue
		var biters: int = 0
		for e: Dictionary in f["enemies"]:
			if (e.get("tgt", {}) as Dictionary).get("id", -2) == c["id"]:
				biters += 1
		var pct: float = float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
		if biters > int(bs[0]) or (biters == int(bs[0]) and pct < float(bs[1])):
			bs = [biters, pct]
			best = c
	var was: int = int(s.get("ward", -1))
	s["ward"] = int(best["id"]) if not best.is_empty() else -1
	if int(s["ward"]) != was:
		events.append({"fx": "ward", "id": s["id"], "ward": s["ward"], "floor": f["id"]})


# ======================= healer =======================

## Wounded allies within reach, lowest % first: [{kind plant|albi, id, pct}].
func heal_candidates(f: Dictionary, m: Dictionary) -> Array:
	var pc: Dictionary = pc_of("mender")
	var out: Array = []
	for c: Dictionary in f["plants"]:
		if c == m or float(c["grow"]) < 1.0:
			continue
		var pct: float = float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
		if pct < float(pc["wounded_below"]) and (c["pos"] as Vector2).distance_to(m["pos"]) <= float(pc["heal_radius"]):
			out.append({"kind": "plant", "id": int(c["id"]), "pct": pct})
	if bool(pc.get("heal_albi", true)) and f == fl():
		var ap: float = float(albi["hp"]) / maxf(1.0, float(albi["max_hp"]))
		if ap < float(pc["wounded_below"]) and (f["heart"] as Vector2).distance_to(m["pos"]) <= float(pc["heal_radius"]):
			out.append({"kind": "albi", "id": -1, "pct": ap})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["pct"]) < float(b["pct"]))
	return out


func mender_state(m: Dictionary) -> String:
	if not (m.get("cast", {}) as Dictionary).is_empty():
		return "casting"
	return "ready" if float(m.get("charge", 1.0)) >= 1.0 else "recharging"


func _mender(f: Dictionary, m: Dictionary, dt: float) -> void:
	if float(m["grow"]) < 1.0 or is_dormant(m) or float(m.get("evolve_left", 0.0)) > 0.0:
		return
	var pc: Dictionary = pc_of("mender")
	if not m.has("charge"):
		m["charge"] = 1.0
		m["cast"] = {}
	var cast: Dictionary = m["cast"]
	if not cast.is_empty():
		cast["t"] = float(cast["t"]) + dt
		if not bool(cast["done"]) and float(cast["t"]) >= float(pc["release"]):
			cast["done"] = true  # latched: the heal lands exactly once
			var cand: Array = heal_candidates(f, m)
			var tgt: Dictionary = {}
			for c in cand:
				if c["kind"] == cast["kind"] and int(c["id"]) == int(cast["id"]):
					tgt = c
			if tgt.is_empty() and not cand.is_empty():
				tgt = cand[0]  # its pick was healed meanwhile or died: the next lowest
			var amt: float = float(pc["heal_hp"])
			var pos: Vector2 = f["heart"]
			if not tgt.is_empty():
				if tgt["kind"] == "albi":
					albi["hp"] = minf(float(albi["max_hp"]), float(albi["hp"]) + amt)
				else:
					var c2: Dictionary = plant_by_id(f, int(tgt["id"]))
					c2["hp"] = minf(float(c2["max_hp"]), float(c2["hp"]) + amt)
					pos = c2["pos"]
			heal_log.append({"t": t, "id": m["id"], "what": "release", "target": tgt.get("id", -99), "kind": tgt.get("kind", "none")})
			events.append({"fx": "mender_heal", "id": m["id"], "floor": f["id"], "pos": pos, "target": tgt.get("id", -99), "kind": tgt.get("kind", "none"), "amount": amt})
		if float(cast["t"]) >= float(pc["cast_length"]):
			m["cast"] = {}
		return
	if float(m["charge"]) < 1.0:
		var was: float = float(m["charge"])
		m["charge"] = minf(1.0, was + dt / float(pc["recharge"]))
		if float(m["charge"]) >= 1.0:
			heal_log.append({"t": t, "id": m["id"], "what": "ready"})
			events.append({"fx": "mender_ready", "id": m["id"], "floor": f["id"]})
		return
	var cand2: Array = heal_candidates(f, m)
	if cand2.is_empty():
		m["waiting"] = true
		return  # everyone nearby is healthy: hold the charge
	m["waiting"] = false
	var pick: Dictionary = cand2[0]
	m["charge"] = 0.0
	m["cast"] = {"t": 0.0, "done": false, "kind": pick["kind"], "id": pick["id"]}
	heal_log.append({"t": t, "id": m["id"], "what": "cast", "target": pick["id"], "kind": pick["kind"], "pct": pick["pct"]})
	events.append({"fx": "mender_cast", "id": m["id"], "floor": f["id"], "target": pick["id"], "kind": pick["kind"]})


func _plants_act2_live(f: Dictionary, dt: float) -> void:
	super._plants_act2_live(f, dt)
	_form_tick(f, dt)
	_ants_tick(f, dt)


# ======================= 77.82 aggro control: Calm Leaves (per plant), Cuteness (Albi, never-ending) =======================
## Same scoring as RtSim2._choose_target (distance minus bonuses, lowest wins; heart bonus + aggro level, plant
## bonus, tank taunt), plus: each plant's Calm rank adds calm.per_rank to its score, and Albi's Cuteness lowers the
## heart's score. Garden Heartbuds keep the original rule (Cuteness is Albi's).

func cute_sum(key: String, r: int = -1) -> float:
	var cc: Dictionary = cfg["cuteness"]
	var n: int = cuteness if r < 0 else r
	var out: float = 0.0
	for i in n:
		out += float(cc[key]) * pow(float(cc["falloff"]), i)
	return out


func cuteness_cost(r: int = -1) -> int:
	var cc: Dictionary = cfg["cuteness"]
	return int(ceil(float(cc["base_cost"]) * pow(float(cc["cost_growth"]), cuteness if r < 0 else r)))


func buy_cuteness() -> String:
	var c: int = cuteness_cost()
	if food < c:
		return "Needs %d food." % c
	food -= c
	cuteness += 1
	events.append({"fx": "cuteness", "rank": cuteness})
	return ""


func calm_rank(c: Dictionary) -> int:
	return int(c.get("calm", 0))


func calm_cost(c: Dictionary) -> int:
	var r: int = calm_rank(c)
	var costs: Array = cfg["calm"]["cost"]
	return -1 if r >= int(cfg["calm"]["max_rank"]) else int(costs[mini(r, costs.size() - 1)])


func buy_calm(id: int) -> String:
	var c: Dictionary = plant_by_id(fl(), id)
	if c.is_empty():
		return "No such plant."
	var cost: int = calm_cost(c)
	if cost < 0:
		return "Calm Leaves is maxed."
	if food < cost:
		return "Needs %d food." % cost
	food -= cost
	c["calm"] = calm_rank(c) + 1
	events.append({"fx": "calm", "id": id, "rank": c["calm"]})
	return ""


func attraction_radius(r: int = -1) -> float:
	return super.attraction_radius(r) + cute_sum("range_per_rank")


func _choose_target(f: Dictionary, e: Dictionary) -> Dictionary:
	var ag: Dictionary = cfg["aggro"]
	var kind: String = e["kind"]
	var best: Dictionary = {}
	var bs: float = INF
	var h: Dictionary = local_heart(f)
	if not h.is_empty():
		var s: float = e["pos"].distance_to(h["pos"]) - float(ag["heart_bonus"].get(kind, 0)) - float(ag["per_level"]) * aggro_level
		if String(h["kind"]) == "heart":
			s -= cute_sum("pull_per_rank")
		best = h
		bs = s
	for c: Dictionary in f["plants"]:
		for end: Dictionary in plant_ends(c):
			var s2: float = e["pos"].distance_to(end["pos"]) - float(ag["plant_bonus"].get(kind, 0))
			if bool(cfg["plants"][c["species"]].get("taunt", false)) and float(c["grow"]) >= 1.0:
				s2 -= float(ag["tank_taunt"])
			s2 += float(cfg["calm"]["per_rank"]) * calm_rank(c)
			if s2 < bs:
				bs = s2
				best = {"kind": "plant", "pos": end["pos"], "radius": float(cfg["creep"]["footprint"]), "id": c["id"], "end": end["end"]}
	return best


# ======================= 77.83 Mukbang Mode (Albi's limit break) =======================
var muk_meter := 0.0
var muk_left := 0.0
var _kills_seen := 0
var muk_log: Array = []   # tests: {t, what, ...}


func mukbang_on() -> bool:
	return muk_left > 0.0


func mk() -> Dictionary:
	return cfg["mukbang"]


func start_mukbang() -> String:
	if mukbang_on():
		return "Already in Mukbang Mode."
	if muk_meter < 0.999:
		return "Mukbang meter %d%%." % int(muk_meter * 100.0)
	muk_meter = 0.0
	muk_left = float(mk()["duration"])
	muk_log.append({"t": t, "what": "start"})
	events.append({"fx": "mukbang_start", "time": muk_left})
	say("MUKBANG MODE! Albi opens wide.")
	return ""


func vine_range() -> float:
	return INF if mukbang_on() and bool(mk().get("map_wide", true)) else super.vine_range()


func drag_speed() -> float:
	return super.drag_speed() * (float(mk().get("drag_mult", 1.0)) if mukbang_on() else 1.0)


func vine_capacity() -> int:
	return SOCKETS.size() if mukbang_on() else super.vine_capacity()


func step(dt: float) -> void:
	var k: int = int(stats["kills"])
	if k > _kills_seen and not mukbang_on():
		muk_meter = minf(1.0, muk_meter + float(mk()["fill_per_kill"]) * (k - _kills_seen))
	_kills_seen = k
	if mukbang_on():
		muk_left = maxf(0.0, muk_left - dt)
		if muk_left <= 0.0:
			muk_log.append({"t": t, "what": "end"})
			events.append({"fx": "mukbang_end"})
	super.step(dt)


func _albi_act(f: Dictionary, dt: float) -> void:
	if mukbang_on():
		digest_left = minf(digest_left, float(mk()["digest_cap"]))
	super._albi_act(f, dt)
	if not mukbang_on() or int(albi["target"]) >= 0:
		return
	# every vine fetches, mouth busy or not (the mouth eats from the parked stacks)
	if _socks_in_use().size() < SOCKETS.size():
		_claim_fetch(f)
		_advance_fetches(f, 0.0)  # sweep the new vine's bundle now, before the next vine claims
	# chew faster: the local / chew / gulp ticks run chew_speed x
	for i in int(mk()["chew_speed"]) - 1:
		if not meal.is_empty() and String(meal["phase"]) in ["local", "chew", "gulp"]:
			_advance_meal(f, dt)


func _try_claim(f: Dictionary) -> void:
	if mukbang_on():
		for fe: Dictionary in fetches:
			if String(fe["phase"]) == "wait":
				_promote(f, fe)
				return
		return  # in Mukbang Mode the mouth does not send its own vine: all three fetch stacks
	super._try_claim(f)


## A vine that starts dragging in Mukbang Mode sweeps up to per_vine - 1 more bodies near its grip.
func _advance_fetches(f: Dictionary, dt: float) -> void:
	var before: Array = fetches.duplicate()
	super._advance_fetches(f, dt)
	for fe0: Dictionary in before:
		if not fetches.has(fe0):
			for rid in fe0.get("riders", []):
				var rb: Dictionary = _body_by_id(f, int(rid))
				if not rb.is_empty() and fe0.get("promoted", false) == false:
					rb["claimed"] = false
	for fe: Dictionary in fetches:
		var ph: String = String(fe["phase"])
		if mukbang_on() and not fe.has("riders"):
			fe["riders"] = []
			var head: Dictionary = _body_by_id(f, int(fe["id"]))
			var cand: Array = []
			for b: Dictionary in f["bodies"]:
				if b["claimed"] or head.is_empty():
					continue
				var d: float = (b["pos"] as Vector2).distance_to(head["pos"])
				if d <= float(mk()["sweep_radius"]):
					cand.append([d, b])
			cand.sort_custom(func(a: Array, b2: Array) -> bool: return a[0] < b2[0])
			for i in mini(int(mk()["per_vine"]) - 1, cand.size()):
				var rb2: Dictionary = cand[i][1]
				rb2["claimed"] = true
				fe["riders"].append(int(rb2["id"]))
			muk_log.append({"t": t, "what": "sweep", "sock": fe["sock"], "bundle": 1 + fe["riders"].size()})
			events.append({"fx": "mukbang_sweep", "sock": fe["sock"], "bundle": 1 + fe["riders"].size()})
		# riders trail the gripped body along the vine, then stack at the socket
		var head2: Dictionary = _body_by_id(f, int(fe["id"]))
		if head2.is_empty():
			continue
		var k: int = 0
		for rid2 in fe.get("riders", []):
			k += 1
			var r3: Dictionary = _body_by_id(f, int(rid2))
			if r3.is_empty():
				continue
			if ph == "drag" or ph == "wait":
				var off := Vector2(-18.0 * k if String(fe["sock"]) != "left" else 18.0 * k, 10.0 * (k % 2))
				r3["pos"] = (r3["pos"] as Vector2).lerp(Vector2(head2["pos"]) + off, 0.25 if ph == "drag" else 1.0)


func bundle_count() -> int:
	var n: int = 0
	for fe: Dictionary in fetches:
		n += 1 + (fe.get("riders", []) as Array).size()
	return n


## The mouth takes the head of a parked stack; the next rider becomes that vine's new head, still parked.
func _promote(f: Dictionary, fe: Dictionary) -> void:
	var riders: Array = (fe.get("riders", []) as Array).duplicate()
	fe["promoted"] = true
	super._promote(f, fe)
	if riders.is_empty():
		return
	var nfe: Dictionary = fe.duplicate(true)
	nfe.erase("promoted")
	nfe["id"] = int(riders[0])
	var nb: Dictionary = _body_by_id(f, int(riders[0]))
	nfe["kind"] = nb.get("kind", fe["kind"])
	nfe["riders"] = riders.slice(1)
	nfe["phase"] = "wait"
	if not nb.is_empty():
		nb["pos"] = native_to_ground(stage_native(String(fe["sock"])))
	fetches.append(nfe)


func release_fetches(why: String) -> int:
	for fe: Dictionary in fetches:
		for rid in fe.get("riders", []):
			var rb: Dictionary = _body_by_id(fl(), int(rid))
			if not rb.is_empty():
				rb["claimed"] = false
	return super.release_fetches(why)


# ======================= 77.83 ant workers =======================
var ants: Array = []   # {id, home, pos, state idle|to|drag, body, think}
var ant_log: Array = []


func _vine_reaches(f: Dictionary, b: Dictionary) -> bool:
	var keep: Array = _busy_socks
	_busy_socks = []
	var r: Dictionary = best_route(f, b)
	_busy_socks = keep
	return not r.is_empty()


func _ants_tick(f: Dictionary, dt: float) -> void:
	if f != fl():
		return
	var A: Dictionary = cfg["ants"]
	for c: Dictionary in f["plants"]:
		if String(c["species"]) != "ant_nursery" or float(c["grow"]) < 1.0 or is_dormant(c):
			continue
		c["breed_t"] = float(c.get("breed_t", 0.0)) + dt
		var mine: int = ants.filter(func(a: Dictionary) -> bool: return int(a["home"]) == int(c["id"])).size()
		if mine < int(pc_of("ant_nursery")["ants"]) and float(c["breed_t"]) >= float(pc_of("ant_nursery")["breed_every"]):
			c["breed_t"] = 0.0
			ants.append({"id": _id(), "home": int(c["id"]), "pos": c["pos"], "state": "idle", "body": -1, "think": 0.0})
	for a: Dictionary in ants.duplicate():
		var home: Dictionary = plant_by_id(f, int(a["home"]))
		if home.is_empty():
			var b0: Dictionary = _body_by_id(f, int(a["body"]))
			if not b0.is_empty():
				b0["claimed"] = false
			ants.erase(a)
			continue
		match String(a["state"]):
			"idle":
				a["think"] = float(a["think"]) - dt
				if float(a["think"]) > 0.0:
					continue
				a["think"] = float(A["think_every"])
				var best: Dictionary = {}
				var bd: float = INF
				for b: Dictionary in f["bodies"]:
					if b["claimed"] or not in_creep(f, b["pos"]):
						continue
					var d: float = (b["pos"] as Vector2).distance_to(a["pos"])
					if d < bd and not _vine_reaches(f, b):
						bd = d
						best = b
				if not best.is_empty():
					best["claimed"] = true
					a["body"] = int(best["id"])
					a["state"] = "to"
			"to":
				var b1: Dictionary = _body_by_id(f, int(a["body"]))
				if b1.is_empty():
					a["state"] = "idle"
					continue
				if _ant_step(f, a, b1["pos"], float(A["speed"]) * dt):
					a["state"] = "drag"
					ant_log.append({"t": t, "what": "grab", "ant": a["id"], "body": a["body"]})
			"drag":
				var b2: Dictionary = _body_by_id(f, int(a["body"]))
				if b2.is_empty():
					a["state"] = "idle"
					continue
				_ant_step(f, a, f["heart"], float(A["drag_speed"]) * dt)
				b2["pos"] = (a["pos"] as Vector2) + ((f["heart"] as Vector2) - (a["pos"] as Vector2)).normalized() * -10.0
				b2["claimed"] = false
				var ok: bool = _vine_reaches(f, b2)
				b2["claimed"] = true
				if ok or (a["pos"] as Vector2).distance_to(f["heart"]) < 140.0:
					b2["claimed"] = false   # dropped at the edge of vine reach: the vines take it from here
					a["state"] = "idle"
					a["body"] = -1
					ant_log.append({"t": t, "what": "drop", "ant": a["id"], "body": int(b2["id"]), "reach": ok})
					events.append({"fx": "ant_drop", "pos": b2["pos"], "floor": f["id"]})


## One step toward `to`, only while the next spot is on creep. True when it arrived.
func _ant_step(f: Dictionary, a: Dictionary, to: Vector2, step_len: float) -> bool:
	var p: Vector2 = a["pos"]
	var d: Vector2 = to - p
	if d.length() <= step_len + float(cfg["ants"]["radius"]):
		if in_creep(f, to):
			a["pos"] = to
		return true
	var np: Vector2 = p + d.normalized() * step_len
	if in_creep(f, np):
		a["pos"] = np
	else:
		# slide along the creep edge
		for ang: float in [0.6, -0.6, 1.2, -1.2]:
			var np2: Vector2 = p + d.normalized().rotated(ang) * step_len
			if in_creep(f, np2):
				a["pos"] = np2
				break
	return false


# ======================= 77.85 upgrade overhaul: 50-100 ranks, sunlight pays upkeep, maintenance variety =======================
const UPG_V12: String = "res://data/rt_upgrades_v12.json"
var U12: Dictionary = {}
var sun_spent_upkeep := 0.0


static func curve(start: float, cap: float, n: int, bend: float, as_int: bool) -> Array:
	var out: Array = []
	var den: float = 1.0 - exp(-bend)
	for r in n + 1:
		var v: float = start + (cap - start) * (1.0 - exp(-bend * float(r) / float(n))) / den
		out.append(int(round(v)) if as_int else snappedf(v, 0.001))
	return out


static func costs_for(base: float, growth: float, n: int) -> Array:
	var out: Array = []
	for r in n:
		out.append(int(ceil(base * pow(growth, r))))
	return out


func _cfg_set(path: String, v: Variant) -> void:
	var parts: PackedStringArray = path.split(".")
	var d: Dictionary = cfg
	for i in parts.size() - 1:
		d = d[parts[i]]
	d[parts[-1]] = v


func _stretch_upgrades() -> void:
	U12 = JSON.parse_string(FileAccess.get_file_as_string(UPG_V12))
	var D: Dictionary = U12["defaults"]
	for id: String in U12["stretch"]:
		if not upg.has(id) or id.begins_with("_"):
			continue
		var st: Dictionary = U12["stretch"][id]
		var n: int = int(st["max"])
		var bend: float = float(st.get("bend", D["bend"]))
		var v0: float = float(upg[id]["values"][0])
		upg[id]["values"] = curve(v0, float(st.get("values_cap", st["cap"])), n, bend, bool(st.get("int", false)))
		var c0: float = float((upg[id]["costs"] as Array)[0]) if not (upg[id]["costs"] as Array).is_empty() else 4.0
		upg[id]["costs"] = costs_for(maxf(1.0, ceil(c0 * float(D["cost_scale"]))), float(st.get("cost_growth", D["cost_growth"])), n)
		upg[id]["max"] = n
		if st.has("cfg_array"):
			_cfg_set(String(st["cfg_array"]), curve(float(st["cfg_start"]), float(st["cap"]), n, bend, false))
	for tab: String in U12["new_tracks"]:
		if not grid.has(tab):
			grid[tab] = []
		for tr: Dictionary in U12["new_tracks"][tab]:
			var id2: String = tr["id"]
			var n2: int = int(tr["max"])
			upg[id2] = {"live": true, "max": n2, "fmt": tr.get("fmt", ""), "icon": id2, "why": "", "target": tr["target"],
					"values": curve(float(tr["start"]), float(tr["cap"]), n2, float(tr.get("bend", D["bend"])), bool(tr.get("int", false))),
					"costs": costs_for(float(tr.get("cost_base", 2)), float(tr.get("cost_growth", D["cost_growth"])), n2)}
			grid[tab].append({"id": id2, "label": tr["label"], "description": tr["description"], "requires": tr.get("requires", [])})
			if not ranks.has(id2):
				ranks[id2] = 0
	var su: Dictionary = U12["sun_upkeep"]
	cfg["upkeep"]["sun_value"] = float(su["sun_value"])
	cfg["upkeep"]["keep_sun"] = float(su["keep_sun"])
	cfg["upkeep"]["sun_pays"] = bool(su["enabled"])
	cfg["upkeep"]["free_per_floor"] = 0
	cfg["upkeep"]["owed_mult"] = 1.0


func _apply_upgrades(on_buy: bool, bought: String = "") -> void:
	super._apply_upgrades(on_buy, bought)
	if U12.is_empty():
		return
	for tab: String in U12["new_tracks"]:
		for tr: Dictionary in U12["new_tracks"][tab]:
			_cfg_set(String(tr["target"]), sheet(String(tr["id"]), rank(String(tr["id"]))))


func unlocked(req: String) -> bool:
	if req.begins_with("species:"):
		var sp: String = req.substr(8)
		for f: Dictionary in floors:
			for c: Dictionary in f["plants"]:
				if String(c["species"]) == sp:
					return true
		return false
	return super.unlocked(req)


func upkeep_list() -> Array:
	var rows: Array = super.upkeep_list()
	var free: int = int(cfg["upkeep"].get("free_per_floor", 0))
	if free <= 0:
		return rows
	var seen_n: Dictionary = {}
	for row: Dictionary in rows:   # oldest first within each floor
		var fid: String = String(row.get("floor", "all"))
		seen_n[fid] = int(seen_n.get(fid, 0)) + 1
		if int(seen_n[fid]) <= free:
			row["cost"] = 0
	return rows


## Upkeep paid with banked sunlight first (1 sun = sun_value Morsels, keeping keep_sun banked), then Morsels.
func _upkeep(dt: float) -> void:
	_wake_paid()
	upkeep_left -= dt
	if upkeep_left > 0.0:
		return
	upkeep_left += float(cfg["upkeep"]["period"])
	var paid: int = 0
	var missed: int = 0
	var sv: float = float(cfg["upkeep"].get("sun_value", 2.0))
	for row: Dictionary in upkeep_list():
		var c: Dictionary = row["plant"]
		var cost: int = int(row["cost"])
		var by_sun: int = 0
		if bool(cfg["upkeep"].get("sun_pays", false)) and cost > 0:
			var spare: float = maxf(0.0, sun - float(cfg["upkeep"].get("keep_sun", 0.0)))
			by_sun = mini(cost, int(floor(spare * sv)))
			sun -= float(by_sun) / sv
			sun_spent_upkeep += float(by_sun) / sv
		var rest: int = cost - by_sun
		if food >= rest:
			food -= rest
			stats["food_spent"] = float(stats["food_spent"]) + rest
			c["upkeep_paid"] = int(c.get("upkeep_paid", 0)) + cost
			c["invested"] = int(c.get("invested", 0)) + rest
			paid += cost
		else:
			c["dormant"] = true
			c["owed"] = int(ceil(float(rest) * float(cfg["upkeep"].get("owed_mult", 1.0))))
			missed += 1
			events.append({"fx": "dormant", "id": c["id"], "pos": c["pos"], "owed": c["owed"]})
	stats["upkeep_paid"] = int(stats["upkeep_paid"]) + paid
	stats["upkeep_missed"] = int(stats["upkeep_missed"]) + missed
	events.append({"fx": "upkeep", "paid": paid, "missed": missed})
