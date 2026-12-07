class_name RtSim2
extends RtSim
## Albi Must Eat redesign v2 (catalog 77.29-77.31). Headless rules; numbers in res://data/rt_balance_v2.json
## (all provisional test values). Extends RtSim so the existing view, feed runtime and HUD keep working;
## everything wave-based is replaced:
##  - continuous encounters: individual arrivals per floor, interval / mix / active-enemy cap tuned by floor
##    and eased by ACTIVE time on that floor. No wave numbers, countdowns, payouts or clear-all gates.
##  - the common sprout is a real unit: sleeping seedling -> wakes -> weak melee; first branch (Cactus Tank,
##    Suncabbage, Dew Cup, Mana Wick, earned Needle) then a Tank second evolution decided by the energy mix.
##  - food (prey) / evolution energy (sunlight from lit, connected Suncabbages; dungeon energy from Mana Wicks
##    on a deposit) / water (one B1F pipe + puddle budget) have distinct jobs.
##  - plant capacity per floor (3) with a Nursery Bulb (+2 when mature); a graft is still one plant.
##  - aggro: Albi on the expedition floor, Heartbud on garden floors, shared Heart-aggro upgrade.
##  - hands-off stability check -> descend -> Heartbud (10 HP) keeps the floor; all floors keep simulating.
##  - full underground wipe: the Mage replants; shared hive levels, stats and energy persist.

const DATA_V2: String = "res://data/rt_balance_v2.json"

var sun: float = 0.0  # banked sunlight (evolution energy)
var mana: float = 0.0  # banked dungeon energy
var water: float = 0.0
var aggro_level: int = 0
var ledger: Dictionary = {}  # income accounting (each unit credited once)
var seen: Dictionary = {}  # tutorial facts the run has reached
var wiped: bool = false
var hive: Dictionary = {}  # persisted across a Mage replant


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(balance if not balance.is_empty() else _load(DATA_V2), seed, {})
	log_lines.clear()
	events.clear()
	floors.clear()
	ledger = {"sun_accrued": 0.0, "mana_accrued": 0.0, "water_caught": 0, "water_scooped": 0, "drips": 0, "drips_to_puddle": 0,
			"drips_overflow": 0, "food_from_prey": 0.0, "sun_active_s": 0.0}
	seen = {"meals": 0, "planted": 0, "grown": 0, "suncabbage": false, "tank": false, "water_taught": false}
	albi["aggro"] = 0
	stats["engaged"] = 0
	stats["evolutions"] = 0
	hive = inherited.duplicate(true)
	if not hive.is_empty():
		_apply_hive(hive)
	floors.append(_new_floor("b1f", "B1F Sewer"))
	say("Albi is hungry. Something small is coming.")


func _apply_hive(h: Dictionary) -> void:
	## Mage replant: shared hive levels, stats and energy persist; run mutations (plants, floors, food) reset.
	for k: String in ["bite", "rind"]:
		var n: int = int(h.get(k, 0))
		var u: Dictionary = cfg["albi"]["upgrades"][k]
		albi[k] = n
		if k == "bite":
			albi["damage"] = float(cfg["albi"]["damage"]) + float(u["damage"]) * n
		else:
			albi["max_hp"] = float(cfg["albi"]["hp"]) + float(u["max_hp"]) * n
			albi["hp"] = albi["max_hp"]
	aggro_level = int(h.get("aggro", 0))
	albi["aggro"] = aggro_level
	sun = float(h.get("sun", 0.0))
	mana = float(h.get("mana", 0.0))
	water = float(h.get("water", 0.0))
	say("The Mage replants Albi below. Hive retained: bite %d, rind %d, aggro %d, sunlight %.1f, dungeon energy %.1f, water %d. Run mutations reset." % [
			int(albi["bite"]), int(albi["rind"]), aggro_level, sun, mana, int(water)])


func hive_snapshot() -> Dictionary:
	return {"bite": int(albi["bite"]), "rind": int(albi["rind"]), "aggro": aggro_level, "sun": sun, "mana": mana, "water": water}


func _new_floor(id: String, label: String) -> Dictionary:
	var w: Dictionary = cfg["world"]
	var a: Dictionary = cfg["arrivals"][id]
	var f: Dictionary = {"id": id, "label": label, "plants": [], "enemies": [], "bodies": [], "shots": [],
			"heart": Vector2(w["heart"][0], w["heart"][1]), "active_t": 0.0, "next_arrival": float(a["first_at"]),
			"first_done": false, "pair_pending": -1.0, "cleared": false, "garden": false, "heartbud": {},
			"support": true, "stability": {}, "bulb_slots": 0,
			# legacy keys some views still read (kept constant: there are no waves)
			"wave_no": 0, "wave_state": "play", "calm_left": 0.0, "wave_trial": false, "trial": {}, "waves_cleared": 0}
	if id == "b1f":
		f["puddle"] = float(cfg["water"]["puddle_start"])
		f["drip_left"] = float(cfg["water"]["drip_every"])
	return f


# ======================= stepping =======================

func step(dt: float) -> void:
	if phase != "play":
		return
	t += dt
	for i: int in floors.size():
		var f: Dictionary = floors[i]
		var active: bool = i == cur
		if not active and (not f["garden"] or f["heartbud"].is_empty()):
			continue
		var ev0: int = events.size()
		var food0: float = food
		f["active_t"] = float(f["active_t"]) + dt
		_arrivals(f, dt, active)
		_move_enemies2(f, dt, active)
		if active:
			_albi_act(f, dt)
		_plants_act2(f, dt)
		_shots(f, dt)
		_bodies(f, dt)
		_grafts(f, dt)
		_resources(f, dt)
		if food > food0:
			f["earned"] = float(f.get("earned", 0.0)) + (food - food0)  # 77.70: Morsels this floor brought in
		for k: int in range(ev0, events.size()):
			if not events[k].has("floor"):
				events[k]["floor"] = f["id"]  # base-class events (kill, swallow, digested...) carry no floor
	_stability(fl(), dt)
	if albi["hp"] <= 0.0:
		albi["hp"] = 0.0
		phase = "dead"
		wiped = true
		events.append({"fx": "albi_dead"})
		say("Every underground connection goes dark. True Albi is safe upstairs; the Mage will carry a cutting below and replant.")


# ---------- continuous arrivals ----------

func arrival_params(f: Dictionary) -> Dictionary:
	var a: Dictionary = cfg["arrivals"][f["id"]]
	# a held garden floor keeps the pressure it was held at (reduced below), it doesn't keep ramping
	var mins: float = float(f.get("garden_t", f["active_t"]) if f["garden"] else f["active_t"]) / 60.0
	var interval: float = maxf(float(a["interval_min"]), float(a["interval_start"]) - float(a["interval_drop_per_min"]) * mins)
	var cap: int = mini(int(a["max_active_cap"]), int(a["max_active_start"]) + int(floor(float(a["max_active_per_min"]) * mins)))
	if fl() != f:
		interval *= float(cfg["arrivals"]["garden_interval_mult"])
		cap = maxi(1, int(round(cap * float(cfg["arrivals"]["garden_max_active_mult"]))))
	return {"interval": interval, "cap": cap}


func _arrivals(f: Dictionary, dt: float, active: bool) -> void:
	var a: Dictionary = cfg["arrivals"][f["id"]]
	var p: Dictionary = arrival_params(f)
	if float(f["pair_pending"]) >= 0.0:
		f["pair_pending"] = float(f["pair_pending"]) - dt
		if f["pair_pending"] < 0.0 and f["enemies"].size() < int(p["cap"]):
			_spawn2(f, _pick_kind(f), int(f.get("pair_side", -1)))
		if f["pair_pending"] < 0.0:
			f["pair_pending"] = -1.0
	# B1F opening: one readable rat, then wait for that meal (or a time limit) before the next arrival
	if not f["first_done"]:
		f["next_arrival"] = float(f["next_arrival"]) - dt
		if f["next_arrival"] <= 0.0:
			_spawn2(f, String(a["first_kind"]), -1)
			f["first_done"] = true
			f["next_arrival"] = float(a["hold_until_first_meal"]) if float(a["hold_until_first_meal"]) > 0.0 else float(p["interval"])
			f["hold_first"] = float(a["hold_until_first_meal"]) > 0.0
		return
	if f.get("hold_first", false):
		f["next_arrival"] = float(f["next_arrival"]) - dt
		if int(seen["meals"]) >= 1 or f["next_arrival"] <= 0.0:
			f["hold_first"] = false
			f["next_arrival"] = float(p["interval"]) * 0.6
		return
	f["next_arrival"] = float(f["next_arrival"]) - dt
	if f["next_arrival"] > 0.0:
		return
	if f["enemies"].size() >= int(p["cap"]):
		f["next_arrival"] = 0.25  # wait for room under the cap (no clear-all gate: one free slot is enough)
		return
	var side: int = spawn_rng.randi() % 3
	_spawn2(f, _pick_kind(f), side)
	f["next_arrival"] = float(p["interval"]) * spawn_rng.randf_range(0.8, 1.2)
	if spawn_rng.randf() < float(a["pair_chance"]):
		f["pair_pending"] = float(a.get("pair_gap", 0.6))
		f["pair_side"] = (side + 1) % 2 if side < 2 else spawn_rng.randi() % 2  # the opposite approach


func _pick_kind(f: Dictionary) -> String:
	var mix: Array = cfg["arrivals"][f["id"]]["mix"]
	var mins: float = float(f["active_t"]) / 60.0
	var total: float = 0.0
	var ws: Array = []
	for row: Array in mix:
		var w: float = float(row[1]) + float(row[2]) * mins
		if row.size() > 3:  # 77.69: optional limit the ramp stops at
			w = maxf(w, float(row[3])) if float(row[2]) < 0.0 else minf(w, float(row[3]))
		w = maxf(0.0, w)
		ws.append(w)
		total += w
	var r: float = spawn_rng.randf() * total
	for i: int in mix.size():
		r -= float(ws[i])
		if r <= 0.0:
			return String(mix[i][0])
	return String(mix[0][0])


func _spawn2(f: Dictionary, kind: String, side: int) -> Dictionary:
	var p: Dictionary = cfg["prey"][kind]
	var w: Dictionary = cfg["world"]
	var off: float = float(w["spawn_offscreen"])
	if side < 0:
		side = spawn_rng.randi() % 3
	var pos: Vector2
	match side:
		0:
			pos = Vector2(-off, spawn_rng.randf_range(float(w["wall_y"]) + 60.0, float(w["side_max_y"])))
		1:
			pos = Vector2(float(w["w"]) + off, spawn_rng.randf_range(float(w["wall_y"]) + 60.0, float(w["side_max_y"])))
		_:
			pos = Vector2(spawn_rng.randf_range(100.0, float(w["w"]) - 100.0), float(w["h"]) + off)
	var e: Dictionary = {"id": _id(), "kind": kind, "pos": pos, "hp": float(p["hp"]), "max_hp": float(p["hp"]),
			"speed": float(p["speed"]), "damage": float(p["damage"]), "cooldown": float(p["cooldown"]), "timer": 0.0,
			"radius": float(p["radius"]), "target": "heart", "trial": false, "reached": false, "facing": 1.0,
			"tgt": {}, "retarget": 0.0, "pinned": 0.0, "floor": f["id"]}
	f["enemies"].append(e)
	events.append({"fx": "arrive", "floor": f["id"], "kind": kind, "pos": pos})
	return e


## Headless checks and captures: one prey at an exact spot on the current floor.
func spawn_at(kind: String, pos: Vector2) -> Dictionary:
	var e: Dictionary = _spawn2(fl(), kind, 0)
	e["pos"] = pos
	return e


# ---------- aggro and enemies ----------

## The floor's local heart: Albi on the expedition floor, Heartbud on a garden floor ({} when none).
func local_heart(f: Dictionary) -> Dictionary:
	if f == fl():
		return {"kind": "heart", "pos": f["heart"], "radius": float(cfg["albi"]["radius"])}
	if not f["heartbud"].is_empty() and float(f["heartbud"]["hp"]) > 0.0:
		return {"kind": "heartbud", "pos": f["heart"], "radius": 30.0}
	return {}


func _choose_target(f: Dictionary, e: Dictionary) -> Dictionary:
	var ag: Dictionary = cfg["aggro"]
	var kind: String = e["kind"]
	var best: Dictionary = {}
	var bs: float = INF
	var h: Dictionary = local_heart(f)
	if not h.is_empty():
		var s: float = e["pos"].distance_to(h["pos"]) - float(ag["heart_bonus"].get(kind, 0)) - float(ag["per_level"]) * aggro_level
		best = h
		bs = s
	for c: Dictionary in f["plants"]:
		for end: Dictionary in plant_ends(c):
			var s2: float = e["pos"].distance_to(end["pos"]) - float(ag["plant_bonus"].get(kind, 0))
			if bool(cfg["plants"][c["species"]].get("taunt", false)) and float(c["grow"]) >= 1.0:
				s2 -= float(ag["tank_taunt"])
			if s2 < bs:
				bs = s2
				best = {"kind": "plant", "pos": end["pos"], "radius": float(cfg["creep"]["footprint"]), "id": c["id"], "end": end["end"]}
	return best


func _resolve_target(f: Dictionary, tg: Dictionary) -> Dictionary:
	## Re-read a remembered target (positions move with grafts; plants die).
	if tg.is_empty():
		return {}
	if tg["kind"] == "plant":
		var c: Dictionary = plant_by_id(f, int(tg["id"]))
		if c.is_empty():
			return {}
		for end: Dictionary in plant_ends(c):
			if end["end"] == tg["end"] or tg["end"] == "only" or end["end"] == "only":
				return {"kind": "plant", "pos": end["pos"], "radius": tg["radius"], "id": c["id"], "end": end["end"]}
		return {}
	var h: Dictionary = local_heart(f)
	return h if not h.is_empty() and h["kind"] == tg["kind"] else {}


func _move_enemies2(f: Dictionary, dt: float, active: bool) -> void:
	for e: Dictionary in f["enemies"].duplicate():
		if not f["enemies"].has(e):
			continue
		if e.has("path_to"):
			var d: Vector2 = Vector2(e["path_to"]) - e["pos"]
			if d.length() <= float(e["speed"]) * dt:
				e["pos"] = e["path_to"]
				e.erase("path_to")
			else:
				e["pos"] += d.normalized() * float(e["speed"]) * dt
			continue
		var tg: Dictionary = _resolve_target(f, e["tgt"])
		e["retarget"] = float(e["retarget"]) - dt
		var in_contact: bool = not tg.is_empty() and e["pos"].distance_to(tg["pos"]) <= float(tg["radius"]) + float(e["radius"]) * 0.6 + 0.5
		# a targeting decision: on arrival, when the target is gone, every retarget_every while walking,
		# and after each committed bite (the victim is kept through the attack itself)
		if tg.is_empty() or (not in_contact and float(e["retarget"]) <= 0.0) or e.get("bit", false):
			e["bit"] = false
			var nt: Dictionary = _choose_target(f, e)
			e["retarget"] = float(cfg["aggro"]["retarget_every"])
			if not nt.is_empty() and (tg.is_empty() or nt["kind"] != tg["kind"] or nt.get("id", -1) != tg.get("id", -1)):
				if nt["kind"] == "plant":
					events.append({"fx": "threat", "floor": f["id"], "id": nt["id"], "pos": nt["pos"], "enemy": e["id"]})
				elif tg.get("kind", "") == "plant":
					events.append({"fx": "threat_back", "floor": f["id"], "enemy": e["id"], "pos": nt["pos"]})
			tg = nt
			e["tgt"] = nt
		if tg.is_empty():
			continue
		var to: Vector2 = tg["pos"] - e["pos"]
		var stop: float = float(tg["radius"]) + float(e["radius"]) * 0.6
		var spd: float = float(e["speed"]) * (float(cfg["plants"]["tank_hook"]["pin_slow"]) if float(e["pinned"]) > 0.0 else 1.0)
		e["pinned"] = maxf(0.0, float(e["pinned"]) - dt)
		if to.length() > stop:
			var stepv: Vector2 = to.normalized() * spd * dt
			if stepv.length() > to.length() - stop:
				stepv = to.normalized() * (to.length() - stop)
			e["pos"] += stepv
			if absf(to.x) > 1.0:
				e["facing"] = signf(to.x)
			e["timer"] = minf(float(e["timer"]), 0.3)
			continue
		if not e["reached"] and tg["kind"] == "heart":
			e["reached"] = true
			stats["reached_albi"] += 1
		e["timer"] = float(e["timer"]) - dt
		if e["timer"] > 0.0:
			continue
		e["timer"] = float(e["cooldown"])
		e["bit"] = true
		_engage(f)
		match String(tg["kind"]):
			"heart":
				albi["hp"] = float(albi["hp"]) - _albi_damage_from(f, e)
				stats["albi_hits_taken"] += 1
				events.append({"fx": "hit_albi", "pos": e["pos"]})
			"heartbud":
				var hb: Dictionary = f["heartbud"]
				hb["hp"] = maxf(0.0, float(hb["hp"]) - _heartbud_damage_from(f, e))
				events.append({"fx": "hit_heartbud", "floor": f["id"], "pos": f["heart"], "hp": hb["hp"]})
				if float(hb["hp"]) <= 0.0:
					_heartbud_lost(f)
			"plant":
				var c: Dictionary = plant_by_id(f, int(tg["id"]))
				if not c.is_empty():
					c["hp"] = float(c["hp"]) - float(e["damage"])
					events.append({"fx": "hit_plant", "pos": tg["pos"], "id": c["id"], "floor": f["id"]})
					if c["hp"] <= 0.0:
						_plant_dies(f, c)


## Damage hooks (subclasses apply defensive upgrades here).
func _albi_damage_from(_f: Dictionary, e: Dictionary) -> float:
	return float(e["damage"])


func _heartbud_damage_from(_f: Dictionary, e: Dictionary) -> float:
	return float(e["damage"])


func _engage(f: Dictionary) -> void:
	stats["engaged"] = int(stats["engaged"]) + 1
	var st: Dictionary = f["stability"]
	if not st.is_empty() and float(st.get("measure_from", -1.0)) < 0.0:
		st["measure_from"] = t
		say("Contact. The stability check starts counting now.")


func _plant_dies(f: Dictionary, c: Dictionary) -> void:
	f["plants"].erase(c)
	stats["plants_lost"] += 1
	var cst: Dictionary = fl()["stability"]
	if not cst.is_empty() and String(cst.get("result", "")) == "" and not cst.has("lost_plant"):
		# 77.70: the first plant lost during a running check, named for the failure message
		cst["lost_plant"] = "%s the %s%s" % [c["name"], plant_label(c), "" if f == fl() else " (%s garden)" % String(f["id"]).to_upper()]
	if String(c["species"]) == "bulb" and float(c["grow"]) >= 1.0:
		f["bulb_slots"] = maxi(0, int(f["bulb_slots"]) - int(cfg["capacity"]["bulb_bonus"]))
		say("The Nursery Bulb is gone: capacity drops to %d. Existing plants stay; no new planting until there is room." % capacity(f))
	else:
		say("%s the %s has been chewed down." % [c["name"], plant_label(c)])
	events.append({"fx": "plant_dead", "pos": c["pos"], "id": c["id"], "floor": f["id"], "species": c["species"]})


func _heartbud_lost(f: Dictionary) -> void:
	f["support"] = false
	events.append({"fx": "heartbud_dead", "floor": f["id"], "pos": f["heart"]})
	say("%s Heartbud lost: upper supply cut. The expedition below keeps going with what it has." % String(f["id"]).to_upper())


## Albi only acts on the expedition floor (base _albi_act uses fl()); count his engagement for stability.
func _albi_act(f: Dictionary, dt: float) -> void:
	var before: int = int(stats["albi_bites"])
	var swallowing: int = int(albi["swallowing"])
	super._albi_act(f, dt)
	if int(stats["albi_bites"]) > before:
		_engage(f)
	if swallowing >= 0 and int(albi["swallowing"]) < 0:
		seen["meals"] = int(seen["meals"]) + 1


func _pay(b: Dictionary, amount: float, how: String) -> void:
	var before: float = food
	super._pay(b, amount, how)
	ledger["food_from_prey"] = float(ledger["food_from_prey"]) + (food - before)


# ---------- plants ----------

func plant_label(c: Dictionary) -> String:
	return String(cfg["plants"][c["species"]]["label"])


func capacity(f: Dictionary) -> int:
	return int(cfg["capacity"]["base"]) + int(f["bulb_slots"])


## Ordinary offspring slots in use: every plant except Nursery Bulbs; a graft (two ends) is one plant.
func slots_used(f: Dictionary) -> int:
	var n: int = 0
	for c: Dictionary in f["plants"]:
		if bool(cfg["plants"][c["species"]].get("slot", true)):
			n += 1
	return n


func price(what: String) -> int:
	match what:
		"bite", "rind":
			var u: Dictionary = cfg["albi"]["upgrades"][what]
			return int(u["cost"]) + int(u["cost_step"]) * int(albi[what])
		"aggro":
			var u2: Dictionary = cfg["albi"]["upgrades"]["aggro"]
			return int(u2["cost"]) + int(u2["cost_step"]) * aggro_level
		"sprout", "bulb":
			var n: int = 0
			for c: Dictionary in fl()["plants"]:
				if c["species"] == what or (what == "sprout" and bool(cfg["plants"][c["species"]].get("slot", true))):
					n += 1
			return int(cfg["plants"][what]["cost"]) + int(cfg["plants"][what]["cost_step"]) * n
		"graft":
			return int(cfg["graft"]["cost"])
	return 999


func upgrade_albi(what: String) -> String:
	if what != "aggro":
		return super.upgrade_albi(what)
	if phase != "play":
		return "Albi is gone."
	var cost: int = price("aggro")
	if food < cost:
		return "Not enough food (%d needed)." % cost
	_command(fl())
	_spend(cost)
	aggro_level += 1
	albi["aggro"] = aggro_level
	events.append({"fx": "albi_up", "what": "aggro"})
	say("Albi's heart beats louder: aggro level %d. Every Heartbud reads the same level." % aggro_level)
	return ""


func why_not_plant(species: String) -> String:
	var f: Dictionary = fl()
	if species == "sprout" and slots_used(f) >= capacity(f):
		return "No room: %d/%d plants. Grow a Nursery Bulb (it needs no slot) or lose a plant." % [slots_used(f), capacity(f)]
	if food < price(species):
		return "Not enough food (%d needed)." % price(species)
	return ""


## species: "sprout" | "bulb". (Spitter / Gulper are not sold in v2: ranged is earned by evolution.)
func plant(species: String, p: Vector2, source: String = "buy") -> String:
	if phase != "play":
		return "Albi is gone."
	if species != "sprout" and species != "bulb":
		return "Only common sprouts and Nursery Bulbs are planted."
	var f: Dictionary = fl()
	var why: String = why_not_spot(f, p)
	if why != "":
		return why
	why = why_not_plant(species)
	if why != "":
		return why
	_command(f)
	_spend(price(species))
	var pc: Dictionary = cfg["plants"][species]
	var c: Dictionary = {"id": _id(), "species": species, "name": _new_name2(species), "trait": "", "pos": p,
			"hp": float(pc["hp"]), "max_hp": float(pc["hp"]), "grow": 0.0, "grow_time": float(pc["grow_time"]),
			"timers": [0.0], "targets": [-1], "kills": 0, "meals": 0, "food": 0.0, "graft": {}, "swallowing": -1,
			"swallow_left": 0.0, "born_t": t, "history": {}, "floor": f["id"], "absorbed": 0.0, "absorb_kind": "",
			"lineage": [species], "energy_mix": [], "made": 0.0}
	f["plants"].append(c)
	seen["planted"] = int(seen["planted"]) + 1
	events.append({"fx": "planted", "pos": p, "id": c["id"], "floor": f["id"]})
	if species == "bulb":
		say("A Nursery Bulb takes root. It uses no plant slot and adds %d when mature." % int(cfg["capacity"]["bulb_bonus"]))
	else:
		say("%s, a sleeping cactus seedling, takes root (%d/%d plants)." % [c["name"], slots_used(f), capacity(f)])
	return ""


func _new_name2(species: String) -> String:
	if species == "bulb":
		return "Nursery Bulb"
	return "%s %s" % [NAMES[rng.randi() % NAMES.size()], "Sprout"]


func _plants_act2(f: Dictionary, dt: float) -> void:
	var tree: Dictionary = supply_tree(f)
	for c: Dictionary in f["plants"].duplicate():
		if not f["plants"].has(c):
			continue
		if float(c["grow"]) < 1.0:
			c["grow"] = minf(1.0, float(c["grow"]) + dt / float(c["grow_time"]))
			if c["grow"] >= 1.0:
				seen["grown"] = int(seen["grown"]) + 1
				events.append({"fx": "grown", "pos": c["pos"], "id": c["id"], "floor": f["id"]})
				if c["species"] == "bulb":
					f["bulb_slots"] = int(f["bulb_slots"]) + int(cfg["capacity"]["bulb_bonus"])
					say("The Nursery Bulb opens: capacity %d." % capacity(f))
				else:
					say("%s wakes up and bares its spines." % c["name"])
			continue
		var pc: Dictionary = unit_pc(c)
		var ends: Array = plant_ends(c)
		if c["timers"].size() != ends.size():
			c["timers"] = [0.0, 0.0].slice(0, ends.size())
			c["targets"] = [-1, -1].slice(0, ends.size())
		for i: int in ends.size():
			var end: Dictionary = ends[i]
			c["timers"][i] = maxf(0.0, float(c["timers"][i]) - dt)
			c["targets"][i] = -1
			if float(end["strength"]) < float(cfg["graft"]["min_strength_to_fire"]) and end["end"] != "only":
				continue
			var power: float = float(end["strength"]) if end["end"] != "only" else 1.0
			match String(pc.get("kind", "")):
				"melee":
					_melee(f, c, i, end, power)
				"ranged":
					_ranged(f, c, i, end, power)
		_self_charge(f, c, dt, tree)


func _melee(f: Dictionary, c: Dictionary, i: int, end: Dictionary, power: float) -> void:
	var pc: Dictionary = unit_pc(c)
	var reach: float = float(pc["reach"])
	var cand: Array = []
	for e: Dictionary in f["enemies"]:
		var d: float = end["pos"].distance_to(e["pos"]) - float(e["radius"]) * 0.5
		if d <= reach:
			cand.append(e)
	if cand.is_empty():
		return
	if pc.get("heavy_first", false):
		# 77.65: species HP, not a variant's (a Sturdier rat is still a small rat to the Jaws' heavy-first pick)
		cand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("base_max_hp", a["max_hp"])) > float(b.get("base_max_hp", b["max_hp"])))
		var big: Array = cand.filter(func(e: Dictionary) -> bool: return float(e.get("base_max_hp", e["max_hp"])) > float(pc["ignore_small_hp"]))
		if not big.is_empty():
			cand = big
	else:
		cand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return end["pos"].distance_to(a["pos"]) < end["pos"].distance_to(b["pos"]))
	c["targets"][i] = cand[0]["id"]
	if c["timers"][i] > 0.0:
		return
	c["timers"][i] = float(pc["cooldown"])
	var n: int = mini(int(pc.get("targets", 1)), cand.size())
	_engage(f)
	events.append({"fx": "plant_bite", "id": c["id"], "pos": cand[0]["pos"], "floor": f["id"], "end": end["end"], "species": c["species"]})
	for k: int in n:
		var e: Dictionary = cand[k]
		if not hit_check(f, e, c):
			continue  # dodged (pilot only; the live game always lands)
		var dmg: float = float(pc["damage"]) * power * (1.0 if k == 0 else 0.5 if c["species"] == "tank_hook" else 1.0) * attack_mult(c, e)
		if c["species"] == "tank_hook" and k == 0:
			e["pinned"] = float(pc["pin"])
		var was: bool = f["enemies"].has(e)
		_hurt(f, e, dmg, "plant")
		if was and not f["enemies"].has(e):
			c["kills"] = int(c["kills"]) + 1


func _ranged(f: Dictionary, c: Dictionary, i: int, end: Dictionary, power: float) -> void:
	var pc: Dictionary = unit_pc(c)
	var e: Dictionary = _nearest_enemy(f, end["pos"], float(pc["range"]))
	if e.is_empty():
		return
	c["targets"][i] = e["id"]
	if c["timers"][i] > 0.0:
		return
	c["timers"][i] = float(pc["cooldown"])
	var d: float = end["pos"].distance_to(e["pos"])
	f["shots"].append({"from": end["pos"], "target": e["id"], "dmg": float(pc["damage"]) * power * attack_mult(c, e), "eta": d / float(pc["shot_speed"]),
			"plant": c["id"], "end": end["end"], "to": e["pos"], "hit": hit_check(f, e, c)})
	events.append({"fx": "spit", "pos": end["pos"], "to": e["pos"], "end": end["end"], "power": power, "id": c["id"], "floor": f["id"]})
	_engage(f)


## A grown common sprout on the right spot absorbs its own energy toward one resource branch.
func _self_charge(f: Dictionary, c: Dictionary, dt: float, tree: Dictionary) -> void:
	if c["species"] != "sprout" or not c["graft"].is_empty() or not tree.has(int(c["id"])):
		return
	for br: String in ["suncabbage", "manawick"]:
		var b: Dictionary = cfg["branches"][br]
		if branch_spot_ok(f, c, br):
			if c["absorb_kind"] != br:
				c["absorb_kind"] = br
			c["absorbed"] = minf(float(b["cost"]), float(c["absorbed"]) + float(b["self_charge"]) * dt)
			return


# ---------- connectivity, light, deposits, water ----------

## Connected = reachable from the local heart through overlapping creep discs (the visible vine network).
## Returns {plant id: parent id (0 = heart)} for every connected plant on the floor.
func supply_tree(f: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if f["garden"] and not f["support"]:
		return out
	var nodes: Array = []  # [id, pos, radius]
	for c: Dictionary in f["plants"]:
		var s: float = float(c["grow"]) if c["graft"].is_empty() else 1.0
		nodes.append([int(c["id"]), c["pos"] if c["graft"].is_empty() or float(c["graft"]["p"]) < 0.5 else c["graft"]["to"],
				float(cfg["creep"]["plant_radius"]) * maxf(0.15, s)])
	var frontier: Array = [[0, f["heart"], float(cfg["creep"]["heart_radius"])]]
	var left: Array = nodes.duplicate()
	while not frontier.is_empty():
		var cur_n: Array = frontier.pop_front()
		for nd: Array in left.duplicate():
			if Vector2(cur_n[1]).distance_to(nd[1]) <= float(cur_n[2]):
				out[int(nd[0])] = int(cur_n[0])
				left.erase(nd)
				frontier.append(nd)
	return out


func plant_connected(f: Dictionary, c: Dictionary) -> bool:
	return supply_tree(f).has(int(c["id"]))


func native_of(g: Vector2) -> Vector2:
	var h: Vector2 = Vector2(cfg["world"]["heart"][0], cfg["world"]["heart"][1])
	return Vector2(240.0 + (g.x - h.x) / 4.0, 166.0 + (g.y - h.y) * 0.766 / 4.0)


func is_lit(f: Dictionary, g: Vector2) -> bool:
	if f["id"] != "b1f":
		return false  # only B1F has overhead sunlight
	var n: Vector2 = native_of(g)
	for poly: Array in cfg["sun"]["patches_native"]:
		var pts := PackedVector2Array()
		for q: Array in poly:
			pts.append(Vector2(q[0], q[1]))
		if Geometry2D.is_point_in_polygon(n, pts):
			return true
	return false


func on_deposit(f: Dictionary, g: Vector2) -> bool:
	for d: Array in cfg["mana"]["deposits"].get(f["id"], []):
		if g.distance_to(Vector2(d[0], d[1])) <= float(d[2]):
			return true
	return false


func near_water(f: Dictionary, g: Vector2) -> String:
	if f["id"] != "b1f":
		return ""
	var w: Dictionary = cfg["water"]
	var r: float = float(cfg["plants"]["dewcup"]["catch_radius"])
	if g.distance_to(Vector2(w["pipe"][0], w["pipe"][1])) <= r:
		return "pipe"
	if g.distance_to(Vector2(w["puddle"][0], w["puddle"][1])) <= r:
		return "puddle"
	return ""


func branch_spot_ok(f: Dictionary, c: Dictionary, br: String) -> bool:
	match String(cfg["branches"][br].get("needs", "")):
		"lit":
			return is_lit(f, c["pos"])
		"deposit":
			return on_deposit(f, c["pos"])
		"water":
			return near_water(f, c["pos"]) != ""
	return true


## Does this floor's production reach the hive? Expedition floor: yes. Garden floor: only while Heartbud lives.
func floor_supplies(f: Dictionary) -> bool:
	return f == fl() or (f["garden"] and bool(f["support"]))


func _resources(f: Dictionary, dt: float) -> void:
	var tree: Dictionary = supply_tree(f)
	var supplies: bool = floor_supplies(f)
	for c: Dictionary in f["plants"]:
		if float(c["grow"]) < 1.0 or not c["graft"].is_empty():
			continue
		var on: bool = supplies and tree.has(int(c["id"]))
		match String(c["species"]):
			"suncabbage":
				if on and is_lit(f, c["pos"]):
					var add: float = float(cfg["plants"]["suncabbage"]["sun_rate"]) * dt
					sun += add
					ledger["sun_accrued"] = float(ledger["sun_accrued"]) + add
					ledger["sun_active_s"] = float(ledger["sun_active_s"]) + dt
					_transfer_tick(f, c, add, "sun")
			"manawick":
				if on and on_deposit(f, c["pos"]):
					var add2: float = float(unit_pc(c)["mana_rate"]) * dt
					mana += add2
					ledger["mana_accrued"] = float(ledger["mana_accrued"]) + add2
					_transfer_tick(f, c, add2, "mana")
	if f["id"] == "b1f":
		_water(f, dt, tree, supplies)


func _transfer_tick(f: Dictionary, c: Dictionary, add: float, kind: String) -> void:
	c["made"] = float(c["made"]) + add
	var unit: float = float(cfg["sun" if kind == "sun" else "mana"]["transfer_unit"])
	if floor(float(c["made"]) / unit) > floor((float(c["made"]) - add) / unit):
		events.append({"fx": "transfer", "floor": f["id"], "id": c["id"], "kind": kind})


func _water(f: Dictionary, dt: float, tree: Dictionary, supplies: bool) -> void:
	var w: Dictionary = cfg["water"]
	var catchers: Array = []
	var scoopers: Array = []
	for c: Dictionary in f["plants"]:
		if c["species"] == "dewcup" and float(c["grow"]) >= 1.0 and c["graft"].is_empty() and supplies and tree.has(int(c["id"])):
			match near_water(f, c["pos"]):
				"pipe":
					catchers.append(c)
				"puddle":
					scoopers.append(c)
	f["drip_left"] = float(f["drip_left"]) - dt
	if f["drip_left"] <= 0.0:
		f["drip_left"] = float(w["drip_every"])
		ledger["drips"] = int(ledger["drips"]) + 1
		if not catchers.is_empty():
			water += 1.0  # a caught drop enters the plant once and never reaches the puddle
			ledger["water_caught"] = int(ledger["water_caught"]) + 1
			events.append({"fx": "drip_caught", "floor": "b1f", "id": catchers[0]["id"]})
			events.append({"fx": "transfer", "floor": "b1f", "id": catchers[0]["id"], "kind": "water"})
		elif float(f["puddle"]) < float(w["puddle_cap"]):
			f["puddle"] = float(f["puddle"]) + 1.0
			ledger["drips_to_puddle"] = int(ledger["drips_to_puddle"]) + 1
			events.append({"fx": "drip_fall", "floor": "b1f"})
		else:
			ledger["drips_overflow"] = int(ledger["drips_overflow"]) + 1
			events.append({"fx": "drip_fall", "floor": "b1f", "overflow": true})
	for c: Dictionary in scoopers:
		c["scoop_left"] = float(c.get("scoop_left", 0.0)) - dt
		if c["scoop_left"] <= 0.0 and float(f["puddle"]) >= 1.0:
			c["scoop_left"] = float(cfg["plants"]["dewcup"]["scoop_every"])
			f["puddle"] = float(f["puddle"]) - 1.0
			water += 1.0
			ledger["water_scooped"] = int(ledger["water_scooped"]) + 1
			events.append({"fx": "transfer", "floor": "b1f", "id": c["id"], "kind": "water"})


## Water's job: tend the colony (heal every plant on the current floor).
func water_colony() -> String:
	var w: Dictionary = cfg["water"]
	if water < float(w["heal_cost"]):
		return "Not enough water (%d needed)." % int(w["heal_cost"])
	_command(fl())
	water -= float(w["heal_cost"])
	var n: int = 0
	for c: Dictionary in fl()["plants"]:
		if float(c["hp"]) < float(c["max_hp"]):
			c["hp"] = minf(float(c["max_hp"]), float(c["hp"]) + float(w["heal_hp"]))
			n += 1
	say("Potable water soaks the creep: %d plant(s) mend." % n)
	return ""


# ---------- evolution ----------

func branch_unlocked(br: String) -> bool:
	match String(cfg["branches"][br].get("unlock", "")):
		"any_suncabbage":
			return bool(seen["suncabbage"])
		"any_tank":
			return bool(seen["tank"])
	return true


## Why a plant can't take this branch now ("" when it can). Energy: absorbed charge first, then bank (sun, then dungeon).
func why_not_branch(c: Dictionary, br: String) -> String:
	if c["species"] != "sprout":
		return "Only a grown common sprout picks a first branch."
	if float(c["grow"]) < 1.0:
		return "Still a sleeping seedling."
	if not c["graft"].is_empty():
		return "Finish the graft first."
	if not branch_unlocked(br):
		return "Not discovered yet."
	var f: Dictionary = fl()
	if not branch_spot_ok(f, c, br):
		match String(cfg["branches"][br].get("needs", "")):
			"lit":
				return "Requires sunlight (a lit grate patch on B1F)."
			"deposit":
				return "Requires a dungeon-energy deposit."
			"water":
				return "Requires the potable pipe or puddle."
	if not plant_connected(f, c):
		return "Not connected to the heart."
	var cost: float = float(cfg["branches"][br]["cost"])
	var own: float = float(c["absorbed"]) if c["absorb_kind"] == br else 0.0
	if own + sun + mana < cost - 0.0001:
		return "Needs %.0f energy (has %.1f absorbed, %.1f banked)." % [cost, own, sun + mana]
	return ""


func evolve_branch(id: int, br: String) -> String:
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if c.is_empty():
		return "No such plant."
	var why: String = why_not_branch(c, br)
	if why != "":
		return why
	_command(f)
	var cost: float = float(cfg["branches"][br]["cost"])
	var own: float = minf(cost, float(c["absorbed"]) if c["absorb_kind"] == br else 0.0)
	var rest: float = cost - own
	var from_sun: float = minf(sun, rest)
	sun -= from_sun
	rest -= from_sun
	var from_mana: float = minf(mana, rest)
	mana -= from_mana
	var self_kind: String = "sun" if br == "suncabbage" else "mana"
	c["energy_mix"].append({"to": br, "sun": from_sun + (own if self_kind == "sun" else 0.0), "mana": from_mana + (own if self_kind == "mana" else 0.0)})
	_become(f, c, br)
	if br == "suncabbage":
		seen["suncabbage"] = true
		if not seen["water_taught"]:
			seen["water_taught"] = true
			say("The leaking pipe and its puddle are potable. A Dew Cup branch can now collect water.")
	if br == "tank":
		seen["tank"] = true
		say("A Cactus Tank braces itself. Ranged Needle Cactus is now an earned branch.")
	return ""


## Cactus Tank second evolution. sun_amt + mana_amt must equal the cost; the sun share decides the form.
func tank_form_for(sun_amt: float, mana_amt: float) -> String:
	var te: Dictionary = cfg["tank_evolution"]
	var share: float = sun_amt / maxf(0.0001, sun_amt + mana_amt)
	if share >= float(te["pads_min_sun_share"]):
		return "tank_pads"
	if share <= float(te["jaws_max_sun_share"]):
		return "tank_jaws"
	return "tank_hook"


func why_not_tank_evolve(c: Dictionary, sun_amt: float, mana_amt: float) -> String:
	if c["species"] != "tank":
		return "Only a Cactus Tank takes this evolution."
	if not c["graft"].is_empty():
		return "Finish the graft first."
	if absf(sun_amt + mana_amt - float(cfg["tank_evolution"]["cost"])) > 0.001:
		return "The mix must total %d energy." % int(cfg["tank_evolution"]["cost"])
	if sun < sun_amt - 0.0001:
		return "Needs %.0f sunlight (%.1f banked)." % [sun_amt, sun]
	if mana < mana_amt - 0.0001:
		return "Needs %.0f dungeon energy (%.1f banked)." % [mana_amt, mana]
	return ""


func evolve_tank(id: int, sun_amt: float, mana_amt: float) -> String:
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if c.is_empty():
		return "No such plant."
	var why: String = why_not_tank_evolve(c, sun_amt, mana_amt)
	if why != "":
		return why
	_command(f)
	sun -= sun_amt
	mana -= mana_amt
	var form: String = tank_form_for(sun_amt, mana_amt)
	c["energy_mix"].append({"to": form, "sun": sun_amt, "mana": mana_amt})
	_become(f, c, form)
	return ""


## Pilot hooks (progression pilot 77.67): does this attack land against this mob, and a landed-damage multiplier.
## The live game always lands (no roll, no RNG draw), so these change nothing unless a subclass overrides them.
## who: "albi" or the attacking plant's dictionary.
func hit_check(_f: Dictionary, _e: Dictionary, _who: Variant) -> bool:
	return true


func attack_mult(_who: Variant, _e: Dictionary) -> float:
	return 1.0


## 77.66: the stats one plant actually uses (its species row; RtSim7 adds that unit's own upgrades).
func unit_pc(c: Dictionary) -> Dictionary:
	return cfg["plants"][c["species"]]


func _become(f: Dictionary, c: Dictionary, species: String) -> void:
	var old_frac: float = float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
	c["species"] = species
	c["lineage"].append(species)
	c["max_hp"] = float(cfg["plants"][species]["hp"])
	c["hp"] = maxf(1.0, c["max_hp"] * old_frac)
	c["absorbed"] = 0.0
	c["absorb_kind"] = ""
	c["timers"] = [0.0] if c["graft"].is_empty() else [0.0, 0.0]
	stats["evolutions"] = int(stats["evolutions"]) + 1
	events.append({"fx": "evolved", "id": c["id"], "pos": c["pos"], "species": species, "floor": f["id"]})
	say("%s becomes a %s." % [c["name"], plant_label(c)])


# ---------- bodies (garden floors pay only while supplied) ----------

func _bodies(f: Dictionary, dt: float) -> void:
	if floor_supplies(f):
		super._bodies(f, dt)
		return
	var bc: Dictionary = cfg["bodies"]
	for b: Dictionary in f["bodies"].duplicate():
		b["age"] = float(b["age"]) + dt
		if float(b["age"]) >= float(bc["rot_time"]):
			f["bodies"].erase(b)
			stats["bodies_rotted"] += 1


# ---------- grafts (capacity unchanged: both ends are the same plant) ----------

func graft(id: int, to: Vector2) -> String:
	var c: Dictionary = plant_by_id(fl(), id)
	if not c.is_empty() and String(c["species"]) == "bulb":
		return "Nursery Bulbs don't graft."
	return super.graft(id, to)


# ---------- hands-off stability check, descent, Heartbud ----------

func can_start_stability() -> String:
	var f: Dictionary = fl()
	var sc: Dictionary = cfg["stability"]
	if f["cleared"]:
		return "This floor already qualifies."
	if not f["stability"].is_empty() and f["stability"].get("result", "") == "":
		return "A stability check is running."
	if int(seen["meals"]) < int(sc["unlock_meals"]):
		return "Let Albi eat %d meals first." % int(sc["unlock_meals"])
	var grown: int = 0
	for c: Dictionary in f["plants"]:
		if float(c["grow"]) >= 1.0 and c["species"] != "bulb":
			grown += 1
	if grown < int(sc["unlock_grown_plants"]):
		return "Grow at least one plant first."
	return ""


func start_stability() -> String:
	var why: String = can_start_stability()
	if why != "":
		return why
	var f: Dictionary = fl()
	f["stability"] = {"start_t": t, "measure_from": -1.0, "attended": false, "albi_hp_start": albi["hp"],
			"plants_lost": int(stats["plants_lost"]), "result": ""}
	say("Hands-off stability check: the colony must hold under ordinary arrivals. Any command now invalidates it. Counting starts at first contact.")
	events.append({"fx": "stability_start"})
	return ""


func _command(f: Dictionary) -> void:
	stats["commands"] += 1
	var st: Dictionary = f["stability"]
	if not st.is_empty() and st.get("result", "") == "" and not st.get("attended", false):
		st["attended"] = true
		st["result"] = "invalid"
		say("You stepped in: that stability attempt no longer counts. Start another when ready.")


func stability_progress(f: Dictionary) -> float:
	var st: Dictionary = f["stability"]
	if st.is_empty() or float(st.get("measure_from", -1.0)) < 0.0:
		return 0.0
	return clampf((t - float(st["measure_from"])) / float(cfg["stability"]["duration"]), 0.0, 1.0)


func _stability(f: Dictionary, _dt: float) -> void:
	var st: Dictionary = f["stability"]
	if st.is_empty() or st.get("result", "") != "" or float(st.get("measure_from", -1.0)) < 0.0:
		return
	var sc: Dictionary = cfg["stability"]
	var lost: int = int(stats["plants_lost"]) - int(st["plants_lost"])
	if lost > int(sc["max_plants_lost"]):
		st["result"] = "failed"
		st["why"] = "%s died." % String(st.get("lost_plant", "A plant"))
		say("Stability check failed: %s Try again." % String(st["why"]))
		events.append({"fx": "stability_done", "ok": false, "why": st["why"]})
		return
	if t - float(st["measure_from"]) >= float(sc["duration"]):
		var frac: float = float(albi["hp"]) / float(albi["max_hp"])
		if frac < float(sc["min_albi_hp_frac"]):
			st["result"] = "failed"
			var need: int = ceili(float(albi["max_hp"]) * float(sc["min_albi_hp_frac"]) - 0.0001)
			st["why"] = "Albi ended at %d/%d HP (needs %d)." % [ceili(float(albi["hp"])), int(albi["max_hp"]), need]
			say("Stability check failed: %s" % String(st["why"]))
			events.append({"fx": "stability_done", "ok": false, "why": st["why"]})
			return
		st["result"] = "held"
		f["cleared"] = true
		say("The colony held on its own (%d enemies still about). %s qualifies: descend when ready." % [f["enemies"].size(), String(f["id"]).to_upper()])
		events.append({"fx": "stability_done", "ok": true})


## The floor below the current one ("" = none). B1F -> B2F here; RtSim7 reads floor_progression (77.69).
func next_floor_id() -> String:
	return "b2f" if String(fl()["id"]) == "b1f" else ""


func can_descend() -> String:
	var f: Dictionary = fl()
	if next_floor_id() == "":
		return "This is as deep as the prototype goes."
	if not f["cleared"]:
		return "Pass the hands-off stability check first."
	return ""


func descend() -> String:
	var why: String = can_descend()
	if why != "":
		return why
	_command(fl())
	var g: Dictionary = fl()
	g["garden"] = true
	g["garden_t"] = g["active_t"]
	g["heartbud"] = {"hp": float(cfg["heartbud"]["hp"]), "max_hp": float(cfg["heartbud"]["hp"]), "since": t}
	g["support"] = true
	albi["swallowing"] = -1
	var from_id: String = String(g["id"])
	var to_id: String = next_floor_id()
	floors.append(_new_floor(to_id, "B2F Rust Drain" if to_id == "b2f" else to_id.to_upper()))
	cur = floors.size() - 1
	albi["hp"] = float(albi["max_hp"])
	events.append({"fx": "descend", "from": from_id, "to": to_id})
	if from_id == "b1f":
		say("A closed bud stays at Albi's old seam and opens: Heartbud (10 HP) keeps B1F's vines. Albi's expedition climbs down to B2F.")
	else:
		say("A closed bud stays at Albi's old seam and opens: Heartbud (%d HP) keeps %s's vines. Albi's expedition climbs down to %s." % [int(cfg["heartbud"]["hp"]), from_id.to_upper(), to_id.to_upper()])
	return ""


func garden() -> Dictionary:
	for g: Dictionary in floors:
		if g["garden"]:
			return g
	return {}


# ---------- save / load (test save; no offline income) ----------

func save_state() -> Dictionary:
	return {"v": 2, "t": t, "food": food, "sun": sun, "mana": mana, "water": water, "aggro_level": aggro_level,
			"phase": phase, "floors": floors.duplicate(true), "cur": cur, "albi": albi.duplicate(true), "stats": stats.duplicate(true),
			"ledger": ledger.duplicate(true), "seen": seen.duplicate(true), "log": log_lines.duplicate(), "next_id": _next_id,
			"rng": rng.state, "spawn_rng": spawn_rng.state, "hive": hive.duplicate(true), "wiped": wiped}


func load_state(s: Dictionary) -> void:
	t = float(s["t"])
	food = float(s["food"])
	sun = float(s["sun"])
	mana = float(s["mana"])
	water = float(s["water"])
	aggro_level = int(s["aggro_level"])
	phase = String(s["phase"])
	floors = (s["floors"] as Array).duplicate(true)
	cur = int(s["cur"])
	albi = (s["albi"] as Dictionary).duplicate(true)
	stats = (s["stats"] as Dictionary).duplicate(true)
	ledger = (s["ledger"] as Dictionary).duplicate(true)
	seen = (s["seen"] as Dictionary).duplicate(true)
	log_lines.assign(s["log"])
	_next_id = int(s["next_id"])
	rng.state = int(s["rng"])
	spawn_rng.state = int(s["spawn_rng"])
	hive = (s["hive"] as Dictionary).duplicate(true)
	wiped = bool(s["wiped"])
	events.clear()


func save_to(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var fa := FileAccess.open(path, FileAccess.WRITE)
	fa.store_string(var_to_str(save_state()))
	fa.close()


func load_from(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var v: Variant = str_to_var(FileAccess.get_file_as_string(path))
	if not v is Dictionary:
		return false
	load_state(v)
	return true


# ---------- objective text for the HUD ----------

func objective() -> String:
	var f: Dictionary = fl()
	if phase != "play":
		return "The Mage will replant Albi"
	if f["id"] == "b1f":
		if int(seen["meals"]) == 0:
			return "Let Albi eat the rat"
		if int(seen["planted"]) == 0:
			return "Spend food: bite, or plant a sprout"
		if int(seen["grown"]) == 0:
			return "Let the seedling wake"
		if not bool(seen["suncabbage"]):
			return "Grow a sprout in a lit grate patch"
		if not f["stability"].is_empty() and f["stability"].get("result", "") == "":
			if float(f["stability"].get("measure_from", -1.0)) < 0.0:
				return "Hands off: waiting for contact"
			return "Hands off: holding %d%%" % roundi(stability_progress(f) * 100.0)
		if f["cleared"]:
			return "Descend when ready"
		if can_start_stability() == "":
			return "Run the hands-off stability check"
		return "Grow the colony"
	if f["id"] == "b2f":
		var g: Dictionary = garden()
		if not g.is_empty() and not bool(g["support"]):
			return "B1F supply cut: hold out below"
		return "Let plants hold the drain"
	return ""
