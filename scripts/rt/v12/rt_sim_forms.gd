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
	return true if br == "mender" else super._relevant_branch(c, br)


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
