class_name RtSimAnts
extends RtSimRoots
## 77.94 ant logistics + fruit upkeep (rules: data/rt_ants_v12.json).
##  - Porters: the meal-delivery ants (RtSimMeals). Medics: heal plants, repair root roads, harvest fruit and leaves.
##    Auto priority: 1 dying plant, 2 critical road, 3 routine heal / repair, 4 harvest (the Care-Harvest slider orders
##    3 vs 4). A direct order (player picks a plant, road or item) goes to the next free medic and overrides its slider.
##    In Auto, an emergency interrupts a delivery: the medic drops what it carries where it stands (recoverable).
##  - Fruit Flowers (unlocked once) are planted along a live road and ripen again and again. Roads shed leaves
##    (Leafy Roots, an Albi upgrade, makes them frequent and richer; each leaf type has its own value).
##  - Only delivered fruit / leaves credit the ant reserve, once per item. The ant bill (per ant, every period) is paid
##    from the reserve first, then Morsels.
##  - Flower funding: an earmarked amount; with Lock on, other purchases can't dip into it; Auto-plant spends it only on
##    spots the player designated.

const ANTS_DATA: String = "res://data/rt_ants_v12.json"
var AD: Dictionary = {}
var medics: Array = []          # {id, home, pos, state idle|go|work|carry, job, carry, t, think, direct}
var items: Array = []           # fruit / leaf items {id, kind fruit|leaf, type, value, pos, state ripe|carried|dropped|delivered, flower}
var reserve: float = 0.0        # delivered ant-upkeep credit
var credited: Dictionary = {}   # item id -> true (pay-once ledger)
var ant_bill_left: float = 0.0
var logi_log: Array = []
var fruiting: bool = false
var leafy_rank: int = 0
var medic_focus: float = 0.5    # 0 = Care, 1 = Harvest
var earmark: float = 0.0
var lock_on: bool = false
var auto_plant: bool = false
var designated: Array = []      # native spots the player marked for Fruit Flowers
var direct: Array = []          # queued direct orders {kind plant|road|item, id}
var leaf_left: float = 0.0
var leaf_rng := RandomNumberGenerator.new()
var _hiding: bool = false


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	AD = JSON.parse_string(FileAccess.get_file_as_string(ANTS_DATA))
	var F: Dictionary = AD["fruit"]
	cfg["plants"]["flower_fruit"] = {"label": "Fruit Flower", "hp": F["hp"], "grow_time": F["grow_time"], "kind": "support", "slot": false, "range": 0, "damage": 0, "cooldown": 99, "flower": true}
	ant_bill_left = float(AD["upkeep"]["period"])
	medic_focus = float(AD["medic_focus_default"])
	leaf_rng.seed = seed * 4099 + 11
	leaf_left = float(AD["leaves"]["drop_every_s_by_rank"][0])


# ======================= spending: the locked earmark =======================

func spendable() -> float:
	return food - (earmark if lock_on else 0.0)


## Run a purchase with the locked earmark hidden from it, so it can't spend into the reserve.
func _guarded(fn: Callable) -> Variant:
	if not lock_on or _hiding or earmark <= 0.0:
		return fn.call()
	_hiding = true
	var hidden: float = minf(earmark, food)
	food -= hidden
	var r: Variant = fn.call()
	food += hidden
	_hiding = false
	return r


func plant(species: String, p: Vector2, source: String = "buy") -> String:
	if source == "garden" or _hiding:
		return super.plant(species, p, source)
	return _guarded(func() -> String: return super.plant(species, p, source))


func plant_special(sp: String, p: Vector2) -> String:
	if sp == "flower_fruit":
		return plant_fruit(p, false)
	return _guarded(func() -> String: return super.plant_special(sp, p))


func buy_petal(plant_id: int, id: String) -> String:
	return _guarded(func() -> String: return super.buy_petal(plant_id, id))


func evolve_option(id: int, opt: Dictionary) -> String:
	return _guarded(func() -> String: return super.evolve_option(id, opt))


func reconnect_road(id: StringName) -> String:
	return _guarded(func() -> String: return super.reconnect_road(id))


# ======================= fruit flowers and leaves =======================

func unlock_fruiting() -> String:
	if fruiting:
		return "Already unlocked."
	var c: int = int(AD["fruit"]["unlock_cost"])
	if spendable() < c:
		return "Needs %d Morsels." % c
	_spend(c)
	fruiting = true
	logi_log.append({"t": t, "what": "fruiting_unlocked"})
	return ""


func near_live_road(n: Vector2) -> bool:
	for id: StringName in roads:
		if road_live(id) and rn.on_exposed(id, n, float(AD["fruit"]["road_reach_native"])):
			return true
	return false


func why_not_fruit(p: Vector2) -> String:
	if not fruiting:
		return "Unlock Fruiting Gardens first."
	if not near_live_road(native_of(p)):
		return "Plant Fruit Flowers along a live root road."
	return why_not_spot(fl(), p)


## Plant a Fruit Flower. from_earmark: paid from the flower budget (Auto-plant or the player spending it).
func plant_fruit(p: Vector2, from_earmark: bool) -> String:
	var why: String = why_not_fruit(p)
	if why != "":
		return why
	var cost: int = int(AD["fruit"]["plant_cost"])
	if from_earmark:
		if earmark < cost or food < cost:
			return "The flower budget is %d (needs %d)." % [int(earmark), cost]
	elif spendable() < cost:
		return "Needs %d Morsels (the rest is reserved)." % cost if lock_on else "Needs %d Morsels." % cost
	var f: Dictionary = fl()
	var before: float = food
	f["bulb_slots"] = int(f["bulb_slots"]) + 1
	var free: int = int(f.get("free_seed", 0))
	f["free_seed"] = 0
	_hiding = true
	why = plant("sprout", p, "garden")
	_hiding = false
	f["bulb_slots"] = int(f["bulb_slots"]) - 1
	f["free_seed"] = free
	if why != "":
		food = before
		return why
	var c: Dictionary = f["plants"][-1]
	_become(f, c, "flower_fruit")
	stats["evolutions"] = int(stats["evolutions"]) - 1
	c["grow"] = 0.0
	c["grow_time"] = float(AD["fruit"]["grow_time"])
	c["ripen"] = 0.0
	food = before - cost
	if from_earmark:
		earmark = maxf(0.0, earmark - cost)
	logi_log.append({"t": t, "what": "fruit_planted", "id": int(c["id"]), "from_earmark": from_earmark, "cost": cost})
	return ""


func designate(n: Vector2) -> void:
	designated.append(n)


func _auto_plant() -> void:
	if not auto_plant:
		return
	for n: Vector2 in designated.duplicate():
		if earmark < float(AD["fruit"]["plant_cost"]):
			return
		if plant_fruit(native_to_ground(n), true) == "":
			designated.erase(n)


func buy_leafy() -> String:
	var costs: Array = AD["leaves"]["rank_costs"]
	if leafy_rank >= costs.size():
		return "Leafy Roots is maxed."
	var c: int = int(costs[leafy_rank])
	if spendable() < c:
		return "Needs %d Morsels." % c
	_spend(c)
	leafy_rank += 1
	return ""


func leaf_value(type: String) -> float:
	return float(AD["leaves"]["types"][type]) * (1.0 + float(AD["leaves"]["value_per_rank"]) * leafy_rank)


func _items_tick(f: Dictionary, dt: float) -> void:
	var F: Dictionary = AD["fruit"]
	for c: Dictionary in f["plants"]:
		if String(c["species"]) != "flower_fruit" or float(c["grow"]) < 1.0:
			continue
		var has: bool = items.any(func(it: Dictionary) -> bool: return int(it.get("flower", -1)) == int(c["id"]) and String(it["state"]) == "ripe")
		if has:
			continue
		c["ripen"] = float(c.get("ripen", 0.0)) + dt
		if float(c["ripen"]) >= float(F["ripen_time"]):
			c["ripen"] = 0.0
			items.append({"id": _id(), "kind": "fruit", "type": "fruit", "value": float(F["value"]), "pos": anchor_n(c) + Vector2(3, -6), "state": "ripe", "flower": int(c["id"])})
			events.append({"fx": "fruit_ripe", "id": items[-1]["id"]})
	# leaves fall from grown, live roads (rare until Leafy Roots)
	var L: Dictionary = AD["leaves"]
	var live: Array = roads.keys().filter(func(id: StringName) -> bool: return road_live(id) and rn.links.has(id) and rn.links[id].grown >= rn.links[id].length)
	leaf_left -= dt
	if leaf_left <= 0.0:
		var every: Array = L["drop_every_s_by_rank"]
		leaf_left = float(every[mini(leafy_rank, every.size() - 1)])
		var on_floor: int = items.filter(func(it: Dictionary) -> bool: return String(it["kind"]) == "leaf" and String(it["state"]) in ["ripe", "dropped"]).size()
		if not live.is_empty() and on_floor < int(L["max_on_floor"]):
			var id2: StringName = live[leaf_rng.randi() % live.size()]
			var sp: PackedVector2Array = rn.spine(id2)
			var at: Vector2 = rn._at(sp, leaf_rng.randf_range(6.0, rn.links[id2].length - 6.0)).round()
			var types: Array = (L["types"] as Dictionary).keys()
			var ty: String = types[leaf_rng.randi() % types.size()]
			items.append({"id": _id(), "kind": "leaf", "type": ty, "value": leaf_value(ty), "pos": at + Vector2(leaf_rng.randf_range(-4, 4), 3), "state": "ripe", "flower": -1})


func item_by_id(id: int) -> Dictionary:
	for it: Dictionary in items:
		if int(it["id"]) == id:
			return it
	return {}


func _credit(it: Dictionary) -> void:
	if credited.has(int(it["id"])):
		logi_log.append({"t": t, "what": "double_credit_blocked", "id": int(it["id"])})
		return
	credited[int(it["id"])] = true
	it["state"] = "delivered"
	reserve += float(it["value"])
	logi_log.append({"t": t, "what": "credited", "id": int(it["id"]), "kind": it["kind"], "value": float(it["value"])})
	events.append({"fx": "credit", "value": float(it["value"]), "kind": it["kind"]})


# ======================= ant upkeep =======================

func ant_count() -> int:
	return ants.size() + medics.size()


func ant_bill() -> Dictionary:
	var bill: int = ant_count() * int(AD["upkeep"]["per_ant"])
	var cover: float = minf(reserve, float(bill))
	return {"bill": bill, "cover": cover, "due": bill - int(floor(cover)), "ripe": items.filter(func(it: Dictionary) -> bool: return String(it["state"]) in ["ripe", "dropped", "carried"]).reduce(func(a, it): return a + float(it["value"]), 0.0)}


func _ant_upkeep(dt: float) -> void:
	ant_bill_left -= dt
	if ant_bill_left > 0.0:
		return
	ant_bill_left += float(AD["upkeep"]["period"])
	var b: Dictionary = ant_bill()
	var cover: float = float(int(floor(float(b["cover"]))))
	reserve -= cover
	var due: int = int(b["bill"]) - int(cover)
	var paid: int = mini(due, int(floor(food)))
	food -= paid
	stats["food_spent"] = float(stats["food_spent"]) + paid
	logi_log.append({"t": t, "what": "ant_upkeep", "bill": int(b["bill"]), "fruit": int(cover), "morsels": paid, "short": due - paid})
	events.append({"fx": "ant_upkeep", "bill": int(b["bill"]), "fruit": int(cover), "morsels": paid})


# ======================= medics =======================

func add_medic(home: Dictionary, at_native: Vector2) -> Dictionary:
	var m: Dictionary = {"id": _id(), "home": int(home.get("id", -1)), "pos": native_to_ground(at_native), "state": "idle", "job": {}, "carry": -1, "t": 0.0, "think": 0.0, "face": 0, "direct": false}
	medics.append(m)
	return m


## A direct order: the next free medic (or the one with the least urgent job) takes it, overriding its slider.
func order(kind: String, id: Variant) -> String:
	if medics.is_empty():
		return "No medic ants."
	var pick: Dictionary = {}
	for m: Dictionary in medics:
		if not bool(m["direct"]) and String(m["state"]) == "idle":
			pick = m
	if pick.is_empty():
		for m2: Dictionary in medics:
			if not bool(m2["direct"]):
				pick = m2
	if pick.is_empty():
		return "Every medic already has a direct order."
	_drop(pick)
	pick["job"] = _job_for(kind, id)
	if pick["job"].is_empty():
		return "Nothing to do there."
	pick["direct"] = true
	pick["state"] = "go"
	logi_log.append({"t": t, "what": "direct_order", "medic": int(pick["id"]), "job": pick["job"]})
	return ""


func _job_for(kind: String, id: Variant) -> Dictionary:
	var f: Dictionary = fl()
	match kind:
		"plant":
			var c: Dictionary = plant_by_id(f, int(id))
			return {} if c.is_empty() else {"kind": "heal", "id": int(id), "pos": anchor_n(c), "prio": 3}
		"road":
			if not roads.has(StringName(id)):
				return {}
			return {"kind": "repair", "id": String(id), "pos": _road_point(StringName(id)), "prio": 3}
		"item":
			var it: Dictionary = item_by_id(int(id))
			return {} if it.is_empty() else {"kind": "harvest", "id": int(id), "pos": it["pos"], "prio": 4}
	return {}


func _road_point(id: StringName) -> Vector2:
	var sp: PackedVector2Array = rn.spine(id)
	var L: float = rn.links[id].length
	# the middle of the first exposed stretch past the start
	var d: float = L * 0.5
	for buried in rn.links[id].dips:
		if d > buried.x - 4.0 and d < buried.y + 4.0:
			d = buried.x - 6.0
	return rn._at(sp, d).round()


## The best Auto job for a medic: emergencies first, then routine vs harvest by the slider.
func auto_job(m: Dictionary) -> Dictionary:
	var f: Dictionary = fl()
	var A: Dictionary = AD["ants"]
	var taken: Array = []
	for o: Dictionary in medics:
		if not is_same(o, m) and not (o["job"] as Dictionary).is_empty():
			taken.append(str(o["job"]["kind"]) + str(o["job"]["id"]))
	var best: Dictionary = {}
	var cands: Array = []
	for c: Dictionary in f["plants"]:
		var frac: float = float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
		if frac < 1.0 and float(c["grow"]) >= 0.0:
			cands.append({"kind": "heal", "id": int(c["id"]), "pos": anchor_n(c), "prio": 1 if frac < float(A["dying_frac"]) else 3})
	for id: StringName in roads:
		var r: Dictionary = roads[id]
		if String(r["state"]) == "live" and float(r["hp"]) < float(RD["roads"]["hp"]):
			var rf: float = float(r["hp"]) / float(RD["roads"]["hp"])
			cands.append({"kind": "repair", "id": String(id), "pos": _road_point(id), "prio": 2 if rf < float(A["critical_road_frac"]) else 3})
	for it: Dictionary in items:
		if String(it["state"]) in ["ripe", "dropped"]:
			cands.append({"kind": "harvest", "id": int(it["id"]), "pos": it["pos"], "prio": 4})
	var mp: Vector2 = native_of(m["pos"])
	var bs: float = INF
	for j: Dictionary in cands:
		if taken.has(str(j["kind"]) + str(j["id"])):
			continue
		var p: float = float(j["prio"])
		if p >= 3.0:
			# routine (3) vs harvest (4) ordered by the Care-Harvest slider
			p = 3.0 + (medic_focus if String(j["kind"]) != "harvest" else 1.0 - medic_focus)
		var s: float = p * 1000.0 + mp.distance_to(j["pos"])
		if s < bs:
			bs = s
			best = j
	return best


func emergency_for(m: Dictionary) -> Dictionary:
	var j: Dictionary = auto_job(m)
	return j if not j.is_empty() and int(j["prio"]) <= 2 else {}


func _drop(m: Dictionary) -> void:
	if int(m["carry"]) < 0:
		return
	var it: Dictionary = item_by_id(int(m["carry"]))
	if not it.is_empty():
		it["state"] = "dropped"
		it["pos"] = native_of(m["pos"]).round()
		logi_log.append({"t": t, "what": "dropped", "id": int(it["id"]), "medic": int(m["id"]), "pos": it["pos"]})
		events.append({"fx": "item_dropped", "id": int(it["id"])})
	m["carry"] = -1


func _medics_tick(f: Dictionary, dt: float) -> void:
	var A: Dictionary = AD["ants"]
	for m: Dictionary in medics:
		m["t"] = float(m["t"]) + dt
		var job: Dictionary = m["job"]
		# Auto: an emergency interrupts a delivery or routine work (direct orders are kept)
		if not bool(m["direct"]):
			m["think"] = float(m["think"]) - dt
			if float(m["think"]) <= 0.0:
				m["think"] = float(A["rethink"])
				var em: Dictionary = emergency_for(m)
				if not em.is_empty() and (job.is_empty() or int(job.get("prio", 9)) > 2):
					if int(m["carry"]) >= 0:
						logi_log.append({"t": t, "what": "interrupted", "medic": int(m["id"]), "for": em})
					_drop(m)
					m["job"] = em
					m["state"] = "go"
					job = em
				elif job.is_empty():
					var nj: Dictionary = auto_job(m)
					if not nj.is_empty():
						m["job"] = nj
						m["state"] = "go"
						job = nj
		if job.is_empty():
			continue
		match String(m["state"]):
			"go":
				var goal: Vector2 = job["pos"]
				if String(job["kind"]) == "harvest":
					var it: Dictionary = item_by_id(int(job["id"]))
					if it.is_empty() or not String(it["state"]) in ["ripe", "dropped"]:
						_finish(m)
						continue
					goal = it["pos"]
				m["face"] = dir8(goal - native_of(m["pos"]))
				if _medic_move(f, m, goal, float(A["medic_speed"]) * dt) or native_of(m["pos"]).distance_to(goal) <= float(A["work_radius_native"]):
					m["state"] = "work"
			"work":
				match String(job["kind"]):
					"heal":
						var c: Dictionary = plant_by_id(f, int(job["id"]))
						if c.is_empty() or float(c["hp"]) >= float(c["max_hp"]):
							_finish(m)
						else:
							c["hp"] = minf(float(c["max_hp"]), float(c["hp"]) + float(A["heal_hp_s"]) * dt)
					"repair":
						var id: StringName = StringName(job["id"])
						if not roads.has(id):
							_finish(m)
						elif String(roads[id]["state"]) == "severed":
							logi_log.append({"t": t, "what": "needs_reconnect", "road": String(id)})
							_finish(m)
						elif float(roads[id]["hp"]) >= float(RD["roads"]["hp"]):
							logi_log.append({"t": t, "what": "repaired", "road": String(id)})
							_finish(m)
						else:
							repair_road(id, float(A["repair_hp_s"]) * dt)
					"harvest":
						var it2: Dictionary = item_by_id(int(job["id"]))
						if it2.is_empty() or not String(it2["state"]) in ["ripe", "dropped"]:
							_finish(m)
						else:
							it2["state"] = "carried"
							m["carry"] = int(it2["id"])
							logi_log.append({"t": t, "what": "picked", "id": int(it2["id"]), "medic": int(m["id"])})
							m["job"] = {"kind": "deliver", "id": int(it2["id"]), "pos": Vector2(240, 172), "prio": 4}
							m["state"] = "carry"
			"carry":
				var to: Vector2 = Vector2(240, 172)
				var itc: Dictionary = item_by_id(int(m["carry"]))
				if itc.is_empty():
					_finish(m)
					continue
				itc["pos"] = native_of(m["pos"]).round() + Vector2(0, -3)
				m["face"] = dir8(native_of(m["pos"]) - to)   # backs toward Albi like a porter
				if _medic_move(f, m, to, float(A["medic_speed"]) * dt):
					_credit(itc)
					m["carry"] = -1
					_finish(m)


func _finish(m: Dictionary) -> void:
	m["job"] = {}
	m["state"] = "idle"
	m["direct"] = false
	m["think"] = 0.0


func _medic_move(f: Dictionary, m: Dictionary, goal_native: Vector2, step_len: float) -> bool:
	var mult: float = ant_speed_mult(native_of(m["pos"]))
	m["road_mult"] = mult
	var to: Vector2 = native_to_ground(goal_native)
	var p: Vector2 = m["pos"]
	var d: Vector2 = to - p
	var sl: float = step_len * mult
	if d.length() <= sl:
		m["pos"] = to
		return true
	m["pos"] = p + d.normalized() * sl
	return false


## Medics react to a road hit at once (not on their next rethink).
func damage_road(id: StringName, dmg: float, why: String = "") -> void:
	super.damage_road(id, dmg, why)
	for m: Dictionary in medics:
		m["think"] = 0.0


# ======================= step =======================

func step(dt: float) -> void:
	super.step(dt)
	if phase != "play":
		return
	var f: Dictionary = fl()
	_items_tick(f, dt)
	_auto_plant()
	_medics_tick(f, dt)
	_ant_upkeep(dt)
