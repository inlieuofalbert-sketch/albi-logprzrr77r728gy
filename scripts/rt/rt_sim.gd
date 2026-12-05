class_name RtSim
extends RefCounted
## Albi Must Eat, real-time rebuild (prototype v1). The whole game state and rules, with no drawing,
## so it can be stepped headless. Numbers: res://data/rt_balance_v1.json (all provisional).
##
## Loop: prey walk in from off-screen -> Albi and planted offspring fight automatically -> kills leave
## bodies -> creep digests unattended bodies slowly, a swallow (Albi or a Gulper) pays more -> food buys
## Albi upgrades, new plants or a graft (a paid relocation) at any time -> a marked trial wave run
## unattended earns the floor -> Albi descends, a rooted clone keeps the garden producing food ->
## Albi's death loses the run; one preserved seed carries a visible trait into the next run.

const DATA_PATH: String = "res://data/rt_balance_v1.json"

var cfg: Dictionary
var rng := RandomNumberGenerator.new()  # names and traits
var spawn_rng := RandomNumberGenerator.new()  # prey only, so different choices face identical prey
var t: float = 0.0
var food: float = 0.0
var phase: String = "play"  # play | dead
var floors: Array = []  # [{id, label, plants, enemies, bodies, shots, heart, wave_no, wave_state, ...}]
var cur: int = 0  # floor Albi is on
var albi: Dictionary = {}
var events: Array = []  # presentation cues, cleared by the view
var log_lines: Array[String] = []
var stats: Dictionary = {}
var lineage: Dictionary = {}  # seed inherited from the last run ({} if none)
var inherited_pending: bool = false
var materials: int = 0
var cuttings: Array = []  # specimens collected in a garden, plantable for free below
var _next_id: int = 1
var sun_test: bool = false  # isolated sunlight-specialist test; off in the normal game (nothing below runs)
const SUN_DATA_PATH: String = "res://data/rt_sunlight_test_v1.json"


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	cfg = balance if not balance.is_empty() else _load(DATA_PATH)
	rng.seed = seed
	spawn_rng.seed = seed * 7919 + 13
	lineage = inherited.duplicate(true)
	food = float(cfg["food"]["start"])
	var a: Dictionary = cfg["albi"]
	albi = {"hp": float(a["hp"]), "max_hp": float(a["hp"]), "damage": float(a["damage"]), "reach": float(a["reach"]),
			"cooldown": float(a["cooldown"]), "timer": 0.0, "bite": 0, "rind": 0, "swallowing": -1, "swallow_left": 0.0,
			"target": -1}
	stats = {"kills": 0, "albi_kills": 0, "albi_bites": 0, "albi_hits_taken": 0, "reached_albi": 0, "reached_ids": [],
			"food_swallowed": 0.0, "food_digested": 0.0, "food_garden": 0.0, "food_spent": 0.0, "bodies": 0, "bodies_paid": 0,
			"bodies_rotted": 0, "paid_ids": [], "grafts": 0, "graft_charges": 0, "commands": 0, "plants_lost": 0}
	floors.append(_new_floor("b1f", "B1F Sewer"))
	inherited_pending = not lineage.is_empty()
	if inherited_pending:
		say("The System notes a preserved %s seed in the pot: %s. It will sprout for free wherever you plant it." % [_species_label(lineage["species"]), trait_label(lineage["trait"])])
	say("Albi is hungry. Something is coming.")


static func _load(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func _new_floor(id: String, label: String) -> Dictionary:
	var w: Dictionary = cfg["world"]
	return {"id": id, "label": label, "plants": [], "enemies": [], "bodies": [], "shots": [],
			"heart": Vector2(w["heart"][0], w["heart"][1]), "wave_no": 0, "wave_state": "calm",
			"calm_left": float(cfg["waves"]["first_calm"]), "queue": [], "spawn_left": 0.0, "wave_trial": false,
			"trial": {}, "cleared": false, "garden": false, "garden_rate": 0.0, "material_left": 0.0,
			"waves_cleared": 0}


func fl() -> Dictionary:
	return floors[cur]


func say(s: String) -> void:
	log_lines.append(s)
	if log_lines.size() > 40:
		log_lines.pop_front()
	events.append({"fx": "say", "text": s})


func _species_label(sp: String) -> String:
	return String(cfg["plants"][sp]["label"])


func trait_label(tr: String) -> String:
	return String(cfg["traits"].get(tr, {}).get("label", tr))


# ======================= stepping =======================

func step(dt: float) -> void:
	if phase != "play":
		return
	t += dt
	var f: Dictionary = fl()
	_waves(f, dt)
	_move_enemies(f, dt)
	_albi_act(f, dt)
	_plants_act(f, dt)
	if sun_test:
		_sun(dt)
	_shots(f, dt)
	_bodies(f, dt)
	_grafts(f, dt)
	_gardens(dt)
	if albi["hp"] <= 0.0:
		albi["hp"] = 0.0
		phase = "dead"
		events.append({"fx": "albi_dead"})
		say("Albi has been eaten. The System regrets to inform you that the gardens die with him.")


# ---------- waves ----------

func _wave_list(f: Dictionary, n: int) -> Array:
	var w: Dictionary = cfg["waves"]
	if f["id"] == "b1f":
		if n < w["b1f"].size():
			return w["b1f"][n].duplicate()
		var e: Dictionary = w["b1f_endless"]
		var count: int = int(e["base"]) + int(e["per_wave"]) * (n - w["b1f"].size())
		var out: Array = []
		for i: int in count:
			out.append("roach" if spawn_rng.randf() < float(e["roach_share"]) else "rat")
		return out
	var lst: Array = w["b2f"]
	return lst[mini(n, lst.size() - 1)].duplicate()


func _waves(f: Dictionary, dt: float) -> void:
	match String(f["wave_state"]):
		"calm":
			f["calm_left"] = float(f["calm_left"]) - dt
			if f["calm_left"] <= 0.0:
				_start_wave(f, false)
		"wave":
			if not f["queue"].is_empty():
				f["spawn_left"] = float(f["spawn_left"]) - dt
				if f["spawn_left"] <= 0.0:
					_spawn(f, String(f["queue"].pop_front()))
					f["spawn_left"] = float(cfg["trial"]["spawn_interval"]) if f["wave_trial"] else float(cfg["waves"]["spawn_interval"])
			elif f["enemies"].is_empty():
				_wave_cleared(f)


func _start_wave(f: Dictionary, trial: bool) -> void:
	f["wave_state"] = "wave"
	f["wave_trial"] = trial
	f["queue"] = (cfg["trial"]["wave"] as Array).duplicate() if trial else _wave_list(f, int(f["wave_no"]))
	f["spawn_left"] = 0.0
	if trial:
		f["trial"] = {"start_t": t, "attended": false, "albi_hp_start": albi["hp"], "albi_bites": int(stats["albi_bites"]),
				"albi_hits": int(stats["albi_hits_taken"]), "plants_lost": int(stats["plants_lost"]),
				"food": _food_harvested(), "result": ""}
		say("Marked trial wave. Hands off: the colony must hold on its own. Any command now forfeits the trial.")
	else:
		say("Wave %d: %d prey incoming." % [int(f["wave_no"]) + 1, f["queue"].size()])
	events.append({"fx": "wave_start", "trial": trial})


func _wave_cleared(f: Dictionary) -> void:
	f["wave_state"] = "calm"
	f["calm_left"] = float(cfg["waves"]["calm"])
	if f["wave_trial"]:
		_finish_trial(f)
		f["wave_trial"] = false
		return
	f["wave_no"] = int(f["wave_no"]) + 1
	f["waves_cleared"] = int(f["waves_cleared"]) + 1
	events.append({"fx": "wave_clear"})
	if f["id"] == "b2f" and int(f["waves_cleared"]) == int(cfg["b2f"]["waves_to_clear"]) and not f["cleared"]:
		f["cleared"] = true
		say("B2F's first encounter is eaten. This is as deep as the prototype goes; the drain keeps sending prey.")
	elif f["id"] == "b1f" and int(f["waves_cleared"]) == int(cfg["trial"]["unlock_after_wave"]) and not f["cleared"]:
		say("The colony looks ready to be tested. Start the marked trial wave when you dare.")


func _spawn(f: Dictionary, kind: String) -> void:
	var p: Dictionary = cfg["prey"][kind]
	var w: Dictionary = cfg["world"]
	var off: float = float(w["spawn_offscreen"])
	var side: int = spawn_rng.randi() % 3
	var pos: Vector2
	match side:
		0:
			pos = Vector2(-off, spawn_rng.randf_range(float(w["wall_y"]) + 60.0, float(w.get("side_max_y", float(w["h"]) - 60.0))))
		1:
			pos = Vector2(float(w["w"]) + off, spawn_rng.randf_range(float(w["wall_y"]) + 60.0, float(w.get("side_max_y", float(w["h"]) - 60.0))))
		_:
			pos = Vector2(spawn_rng.randf_range(100.0, float(w["w"]) - 100.0), float(w["h"]) + off)
	var e: Dictionary = {"id": _id(), "kind": kind, "pos": pos, "hp": float(p["hp"]), "max_hp": float(p["hp"]),
			"speed": float(p["speed"]), "damage": float(p["damage"]), "cooldown": float(p["cooldown"]), "timer": 0.0,
			"radius": float(p["radius"]), "target": String(p["target"]), "trial": bool(f["wave_trial"]), "reached": false,
			"facing": 1.0}
	f["enemies"].append(e)


## Spawns one prey at an exact spot (headless checks use this for identical incoming prey).
func spawn_at(kind: String, pos: Vector2) -> Dictionary:
	var f: Dictionary = fl()
	_spawn(f, kind)
	var e: Dictionary = f["enemies"][-1]
	e["pos"] = pos
	return e


func _id() -> int:
	_next_id += 1
	return _next_id


# ---------- enemies ----------

func _target_of(f: Dictionary, e: Dictionary) -> Dictionary:
	## {kind: "heart"|"plant", pos, radius, plant?}
	if e["target"] == "plant":
		var best: Dictionary = {}
		var bd: float = INF
		for c: Dictionary in f["plants"]:
			for end: Dictionary in plant_ends(c):
				var d: float = e["pos"].distance_to(end["pos"])
				if d < bd:
					bd = d
					best = {"kind": "plant", "pos": end["pos"], "radius": float(cfg["creep"]["footprint"]), "plant": c}
		if not best.is_empty():
			return best
	return {"kind": "heart", "pos": f["heart"], "radius": float(cfg["albi"]["radius"])}


func _move_enemies(f: Dictionary, dt: float) -> void:
	for e: Dictionary in f["enemies"]:
		if e.has("path_to"):  # scripted lane (test captures only): walk there, then behave normally
			var d: Vector2 = Vector2(e["path_to"]) - e["pos"]
			if d.length() <= float(e["speed"]) * dt:
				e["pos"] = e["path_to"]
				e.erase("path_to")
			else:
				e["pos"] += d.normalized() * float(e["speed"]) * dt
				e["facing"] = signf(d.x) if absf(d.x) > 0.5 else e["facing"]
			continue
		var tg: Dictionary = _target_of(f, e)
		var to: Vector2 = tg["pos"] - e["pos"]
		var stop: float = float(tg["radius"]) + float(e["radius"]) * 0.6
		if to.length() > stop:
			var stepv: Vector2 = to.normalized() * float(e["speed"]) * dt
			if stepv.length() > to.length() - stop:
				stepv = to.normalized() * (to.length() - stop)
			e["pos"] += stepv
			if absf(to.x) > 1.0:
				e["facing"] = signf(to.x)
			e["timer"] = minf(float(e["timer"]), 0.3)
			continue
		# in contact: bite on cooldown
		if tg["kind"] == "heart" and not e["reached"]:
			e["reached"] = true
			stats["reached_albi"] += 1
			stats["reached_ids"].append(e["id"])
		e["timer"] = float(e["timer"]) - dt
		if e["timer"] > 0.0:
			continue
		e["timer"] = float(e["cooldown"])
		if tg["kind"] == "heart":
			if f["id"] == fl()["id"]:
				albi["hp"] = float(albi["hp"]) - float(e["damage"])
				stats["albi_hits_taken"] += 1
				events.append({"fx": "hit_albi", "pos": e["pos"]})
		else:
			var c: Dictionary = tg["plant"]
			c["hp"] = float(c["hp"]) - float(e["damage"])
			events.append({"fx": "hit_plant", "pos": tg["pos"], "id": c["id"]})
			if c["hp"] <= 0.0:
				_plant_dies(f, c)


func _plant_dies(f: Dictionary, c: Dictionary) -> void:
	f["plants"].erase(c)
	stats["plants_lost"] += 1
	events.append({"fx": "plant_dead", "pos": c["pos"]})
	say("%s the %s has been chewed down." % [c["name"], _species_label(c["species"])])


func _hurt(f: Dictionary, e: Dictionary, dmg: float, by: String) -> void:
	if dmg <= 0.0 or not f["enemies"].has(e):
		return
	e["hp"] = float(e["hp"]) - dmg
	events.append({"fx": "hit", "pos": e["pos"], "by": by})
	if e["hp"] <= 0.0:
		_kill(f, e, by)


func _kill(f: Dictionary, e: Dictionary, by: String) -> Dictionary:
	f["enemies"].erase(e)
	stats["kills"] += 1
	var p: Dictionary = cfg["prey"][e["kind"]]
	var b: Dictionary = {"id": _id(), "kind": e["kind"], "pos": e["pos"], "swallow": float(p["swallow"]), "digest": float(p["digest"]),
			"age": 0.0, "digest_p": 0.0, "claimed": false, "killed_by": by, "trial": e["trial"]}
	f["bodies"].append(b)
	stats["bodies"] += 1
	events.append({"fx": "kill", "pos": e["pos"], "by": by, "kind": e["kind"]})
	return b


# ---------- Albi ----------

func _nearest_enemy(f: Dictionary, at: Vector2, reach: float, exclude: int = -1) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	for e: Dictionary in f["enemies"]:
		if int(e["id"]) == exclude:
			continue
		var d: float = at.distance_to(e["pos"]) - float(e["radius"]) * 0.5
		if d <= reach and d < bd:
			bd = d
			best = e
	return best


func _nearest_body(f: Dictionary, at: Vector2, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	for b: Dictionary in f["bodies"]:
		if b["claimed"]:
			continue
		var d: float = at.distance_to(b["pos"])
		if d <= reach and d < bd:
			bd = d
			best = b
	return best


func _albi_act(f: Dictionary, dt: float) -> void:
	albi["timer"] = maxf(0.0, float(albi["timer"]) - dt)
	var heart: Vector2 = f["heart"]
	var e: Dictionary = _nearest_enemy(f, heart, float(albi["reach"]))
	if not e.is_empty():
		albi["target"] = e["id"]
		if albi["timer"] <= 0.0:
			albi["timer"] = float(albi["cooldown"])
			stats["albi_bites"] += 1
			events.append({"fx": "albi_bite", "pos": e["pos"]})
			var was: bool = f["enemies"].has(e)
			_hurt(f, e, float(albi["damage"]), "albi")
			if was and not f["enemies"].has(e):
				stats["albi_kills"] += 1
		return
	albi["target"] = -1
	# nothing to bite: swallow a body within reach
	if int(albi["swallowing"]) < 0:
		var b: Dictionary = _nearest_body(f, heart, float(albi["reach"]))
		if not b.is_empty():
			b["claimed"] = true
			albi["swallowing"] = b["id"]
			albi["swallow_left"] = float(cfg["albi"]["swallow_time"])
			events.append({"fx": "swallow_start", "pos": b["pos"], "who": "albi"})
	else:
		albi["swallow_left"] = float(albi["swallow_left"]) - dt
		if albi["swallow_left"] <= 0.0:
			var body: Dictionary = _body_by_id(f, int(albi["swallowing"]))
			albi["swallowing"] = -1
			if not body.is_empty():
				_pay_swallow(f, body, float(cfg["albi"]["swallow_mult"]), 0.0, "albi")


func _body_by_id(f: Dictionary, id: int) -> Dictionary:
	for b: Dictionary in f["bodies"]:
		if int(b["id"]) == id:
			return b
	return {}


func _pay_swallow(f: Dictionary, b: Dictionary, mult: float, bonus: float, who: String) -> float:
	## The only place a swallowed body pays. Removing it also stops its passive digestion.
	var got: float = float(b["swallow"]) * mult + bonus
	_pay(b, got, "swallow")
	f["bodies"].erase(b)
	events.append({"fx": "swallow", "pos": b["pos"], "who": who, "food": got})
	return got


func _pay(b: Dictionary, amount: float, how: String) -> void:
	if stats["paid_ids"].has(b["id"]):
		push_error("body %d paid twice" % b["id"])
		return
	stats["paid_ids"].append(b["id"])
	stats["bodies_paid"] += 1
	food += amount
	stats["food_swallowed" if how == "swallow" else "food_digested"] += amount


# ---------- plants ----------

## A plant has one end, or two while grafting: [{pos, strength, end: "source"|"dest"}].
func plant_ends(c: Dictionary) -> Array:
	if c["graft"].is_empty():
		return [{"pos": c["pos"], "strength": float(c["grow"]), "end": "only"}]
	var p: float = float(c["graft"]["p"])
	var w: float = float(cfg["graft"]["overlap_power"])
	return [{"pos": c["pos"], "strength": (1.0 - p) * w, "end": "source"}, {"pos": c["graft"]["to"], "strength": p * w, "end": "dest"}]


func plant_stat(c: Dictionary, key: String) -> float:
	var base: float = float(cfg["plants"][c["species"]].get(key, 0.0))
	var tr: Dictionary = cfg["traits"].get(c["trait"], {})
	match key:
		"range":
			return base * float(tr.get("range_mult", 1.0))
		"reach":
			return base * float(tr.get("reach_mult", 1.0))
		"cooldown":
			return base * float(tr.get("cooldown_mult", 1.0))
	return base


func _plants_act(f: Dictionary, dt: float) -> void:
	for c: Dictionary in f["plants"].duplicate():
		if float(c["grow"]) < 1.0:
			c["grow"] = minf(1.0, float(c["grow"]) + dt / float(c["grow_time"]))
			if c["grow"] >= 1.0:
				events.append({"fx": "grown", "pos": c["pos"], "id": c["id"]})
			continue
		if c["species"] == "sprout" or c["species"] == "sunfan":
			continue  # sunlight test plants never attack or swallow
		var ends: Array = plant_ends(c)
		if c["timers"].size() != ends.size():
			c["timers"] = [0.0, 0.0].slice(0, ends.size())
			c["targets"] = [-1, -1].slice(0, ends.size())
		var taken: int = -1
		for i: int in ends.size():
			var end: Dictionary = ends[i]
			c["timers"][i] = maxf(0.0, float(c["timers"][i]) - dt)
			c["targets"][i] = -1
			if float(end["strength"]) < float(cfg["graft"]["min_strength_to_fire"]) and end["end"] != "only":
				continue
			var power: float = float(end["strength"]) if end["end"] != "only" else 1.0
			if c["species"] == "spitter":
				var e: Dictionary = _nearest_enemy(f, end["pos"], plant_stat(c, "range"), taken)
				if e.is_empty():
					continue
				taken = e["id"]
				c["targets"][i] = e["id"]
				if c["timers"][i] <= 0.0:
					c["timers"][i] = plant_stat(c, "cooldown")
					var d: float = end["pos"].distance_to(e["pos"])
					f["shots"].append({"from": end["pos"], "target": e["id"], "dmg": plant_stat(c, "damage") * power,
							"eta": d / plant_stat(c, "shot_speed"), "plant": c["id"], "end": end["end"], "to": e["pos"]})
					events.append({"fx": "spit", "pos": end["pos"], "to": e["pos"], "end": end["end"], "power": power})
			else:
				_gulper_end(f, c, i, end, power, dt)


func _gulper_end(f: Dictionary, c: Dictionary, i: int, end: Dictionary, power: float, dt: float) -> void:
	var reach: float = plant_stat(c, "reach")
	# busy swallowing?
	if int(c["swallowing"]) >= 0 and i == 0:
		c["swallow_left"] = float(c["swallow_left"]) - dt
		if c["swallow_left"] <= 0.0:
			var b: Dictionary = _body_by_id(f, int(c["swallowing"]))
			c["swallowing"] = -1
			if not b.is_empty():
				var bonus: float = float(cfg["traits"].get(c["trait"], {}).get("swallow_bonus", 0))
				var got: float = _pay_swallow(f, b, plant_stat(c, "swallow_mult"), bonus, "gulper")
				c["meals"] = int(c["meals"]) + 1
				c["food"] = float(c["food"]) + got
		return
	if int(c["swallowing"]) >= 0:
		return
	# finish and swallow a weakened prey whole
	var e: Dictionary = _nearest_enemy(f, end["pos"], reach)
	if not e.is_empty() and float(e["hp"]) <= plant_stat(c, "gulp_live_hp") * maxf(power, 0.0001) and c["timers"][i] <= 0.0:
		c["timers"][i] = plant_stat(c, "cooldown")
		var b: Dictionary = _kill(f, e, "gulper")
		c["kills"] = int(c["kills"]) + 1
		_start_swallow(c, b)
		return
	# otherwise swallow a body in reach
	var body: Dictionary = _nearest_body(f, end["pos"], reach)
	if not body.is_empty() and i == 0:
		_start_swallow(c, body)
		return
	if not e.is_empty():
		c["targets"][i] = e["id"]
		if c["timers"][i] <= 0.0:
			c["timers"][i] = plant_stat(c, "cooldown")
			events.append({"fx": "gulper_bite", "pos": e["pos"], "end": end["end"]})
			var was: bool = f["enemies"].has(e)
			_hurt(f, e, plant_stat(c, "damage") * power, "gulper")
			if was and not f["enemies"].has(e):
				c["kills"] = int(c["kills"]) + 1


func _start_swallow(c: Dictionary, b: Dictionary) -> void:
	b["claimed"] = true
	c["swallowing"] = b["id"]
	c["swallow_left"] = float(cfg["plants"]["gulper"]["swallow_time"])
	events.append({"fx": "swallow_start", "pos": b["pos"], "who": "gulper", "plant": c["id"]})


func _shots(f: Dictionary, dt: float) -> void:
	for s: Dictionary in f["shots"].duplicate():
		s["eta"] = float(s["eta"]) - dt
		if s["eta"] > 0.0:
			continue
		f["shots"].erase(s)
		for e: Dictionary in f["enemies"]:
			if int(e["id"]) == int(s["target"]):
				var was: bool = true
				_hurt(f, e, float(s["dmg"]), "spitter")
				if was and not f["enemies"].has(e):
					var c: Dictionary = plant_by_id(f, int(s["plant"]))
					if not c.is_empty():
						c["kills"] = int(c["kills"]) + 1
					events.append({"fx": "spitter_kill", "pos": e["pos"], "end": s["end"]})
				break


func plant_by_id(f: Dictionary, id: int) -> Dictionary:
	for c: Dictionary in f["plants"]:
		if int(c["id"]) == id:
			return c
	return {}


# ---------- bodies and creep ----------

func _bodies(f: Dictionary, dt: float) -> void:
	var bc: Dictionary = cfg["bodies"]
	for b: Dictionary in f["bodies"].duplicate():
		if b["claimed"]:
			continue
		b["age"] = float(b["age"]) + dt
		if in_creep(f, b["pos"]):
			b["digest_p"] = float(b["digest_p"]) + dt / float(bc["digest_time"])
			if b["digest_p"] >= 1.0:
				_pay(b, float(b["digest"]), "digest")
				f["bodies"].erase(b)
				events.append({"fx": "digested", "pos": b["pos"], "food": float(b["digest"])})
		elif float(b["age"]) >= float(bc["rot_time"]):
			f["bodies"].erase(b)
			stats["bodies_rotted"] += 1
			events.append({"fx": "rotted", "pos": b["pos"]})


## Creep: Albi's continuous area of influence, the union of a disc round the heart and a disc round
## every grown plant end that sits inside it.
func creep_discs(f: Dictionary) -> Array:
	var out: Array = [[f["heart"], float(cfg["creep"]["heart_radius"])]]
	for c: Dictionary in f["plants"]:
		for end: Dictionary in plant_ends(c):
			var s: float = float(c["grow"]) if end["end"] == "only" else clampf(float(end["strength"]) / float(cfg["graft"]["overlap_power"]), 0.0, 1.0)
			if s > 0.05:
				out.append([end["pos"], float(cfg["creep"]["plant_radius"]) * s])
	return out


func in_creep(f: Dictionary, p: Vector2) -> bool:
	for d: Array in creep_discs(f):
		if p.distance_to(d[0]) <= float(d[1]):
			return true
	return false


## Why a plant (or a graft's new end) can't go at p; "" when it can.
func why_not_spot(f: Dictionary, p: Vector2, ignore_id: int = -1) -> String:
	var w: Dictionary = cfg["world"]
	var fp: float = float(cfg["creep"]["footprint"])
	if p.x < float(w["margin"]) or p.x > float(w["w"]) - float(w["margin"]) or p.y > float(w["h"]) - float(w["margin"]):
		return "Too close to the edge."
	if p.y < float(w["wall_y"]) + fp:
		return "That's wall and water."
	if not in_creep(f, p):
		return "Outside Albi's creep."
	var gap: float = float(cfg["creep"]["spacing"])
	if p.distance_to(f["heart"]) < float(cfg["albi"]["radius"]) + fp:
		return "Too close to Albi."
	for c: Dictionary in f["plants"]:
		if int(c["id"]) == ignore_id:
			continue
		for end: Dictionary in plant_ends(c):
			if p.distance_to(end["pos"]) < gap:
				return "Crowding another plant."
	return ""


# ---------- grafts ----------

func _grafts(f: Dictionary, dt: float) -> void:
	for c: Dictionary in f["plants"]:
		if c["graft"].is_empty():
			continue
		c["graft"]["p"] = minf(1.0, float(c["graft"]["p"]) + dt / float(cfg["graft"]["duration"]))
		if c["graft"]["p"] >= 1.0:
			var from: Vector2 = c["pos"]
			c["pos"] = c["graft"]["to"]
			c["graft"] = {}
			c["timers"] = [0.0]
			c["targets"] = [-1]
			events.append({"fx": "graft_done", "pos": c["pos"], "from": from, "id": c["id"]})
			say("%s has finished moving. The old stem is compost." % c["name"])


# ---------- gardens (cleared floors) ----------

func _gardens(dt: float) -> void:
	for i: int in floors.size():
		var g: Dictionary = floors[i]
		if not g["garden"]:
			continue
		var add: float = float(g["garden_rate"]) * dt
		food += add
		stats["food_garden"] += add
		g["garden_food"] = float(g.get("garden_food", 0.0)) + add
		g["material_left"] = float(g["material_left"]) - dt
		if g["material_left"] <= 0.0:
			g["material_left"] = float(cfg["garden"]["material_every"])
			g["materials_ready"] = int(g.get("materials_ready", 0)) + 1


# ======================= player commands =======================
## Every command returns "" on success or a reason. Commands during a marked trial forfeit it.

func _command(f: Dictionary) -> void:
	stats["commands"] += 1
	if f["wave_trial"] and not f["trial"].get("attended", false):
		f["trial"]["attended"] = true
		say("You stepped in. The trial no longer counts as unattended.")


func price(what: String) -> int:
	match what:
		"bite", "rind":
			var u: Dictionary = cfg["albi"]["upgrades"][what]
			return int(u["cost"]) + int(u["cost_step"]) * int(albi[what])
		"spitter", "gulper":
			var n: int = 0
			for c: Dictionary in fl()["plants"]:
				if c["species"] == what:
					n += 1
			return int(cfg["plants"][what]["cost"]) + int(cfg["plants"][what]["cost_step"]) * n
		"graft":
			return int(cfg["graft"]["cost"])
		"sprout":
			if not sun_test:
				return 999
			var ns: int = 0
			for c: Dictionary in fl()["plants"]:
				if c["species"] == "sprout" or c["species"] == "sunfan":
					ns += 1
			return int(cfg["plants"]["sprout"]["cost"]) + int(cfg["plants"]["sprout"]["cost_step"]) * ns
		"evolve_sunfan":
			return int(cfg["plants"]["sunfan"]["evolve_cost"]) if sun_test else 999
	return 999


func _spend(n: int) -> void:
	food -= n
	stats["food_spent"] += n


func upgrade_albi(what: String) -> String:
	if phase != "play":
		return "Albi is gone."
	var cost: int = price(what)
	if food < cost:
		return "Not enough food (%d needed)." % cost
	_command(fl())
	_spend(cost)
	var u: Dictionary = cfg["albi"]["upgrades"][what]
	albi[what] = int(albi[what]) + 1
	if what == "bite":
		albi["damage"] = float(albi["damage"]) + float(u["damage"])
	else:
		albi["max_hp"] = float(albi["max_hp"]) + float(u["max_hp"])
		albi["hp"] = minf(float(albi["max_hp"]), float(albi["hp"]) + float(u["heal"]))
	events.append({"fx": "albi_up", "what": what})
	say("Albi eats it himself. %s %d." % [String(u["label"]), int(albi[what])])
	return ""


## species: "spitter" | "gulper". source: "buy" | "inherited" | "cutting:<index>".
func plant(species: String, p: Vector2, source: String = "buy") -> String:
	if phase != "play":
		return "Albi is gone."
	var f: Dictionary = fl()
	var why: String = why_not_spot(f, p)
	if why != "":
		return why
	var trait_id: String = ""
	var name: String = ""
	var grow_mult: float = 1.0
	var history: Dictionary = {}
	if source == "inherited":
		if not inherited_pending or lineage["species"] != species:
			return "No preserved seed of that kind."
		trait_id = lineage["trait"]
		name = String(lineage["name"]) + " II"
		grow_mult = float(cfg["inherited_seed"]["grow_time_mult"])
		history = {"inherited_from": lineage["name"]}
	elif source.begins_with("cutting:"):
		var idx: int = int(source.split(":")[1])
		if idx < 0 or idx >= cuttings.size():
			return "No such cutting."
		var cut: Dictionary = cuttings[idx]
		species = cut["species"]
		trait_id = cut["trait"]
		name = String(cut["name"]) + " (cutting)"
		history = {"cutting_of": cut["name"]}
	else:
		var cost: int = price(species)
		if food < cost:
			return "Not enough food (%d needed)." % cost
		_command(f)
		_spend(cost)
	if source != "buy":
		_command(f)
	if trait_id == "":
		var opts: Array = cfg["plants"][species]["traits"]
		if not opts.is_empty():  # sunlight-test plants have no traits (and draw no random number)
			trait_id = String(opts[rng.randi() % opts.size()])
	if name == "":
		name = _new_name(species)
	var pc: Dictionary = cfg["plants"][species]
	var c: Dictionary = {"id": _id(), "species": species, "name": name, "trait": trait_id, "pos": p,
			"hp": float(pc["hp"]), "max_hp": float(pc["hp"]), "grow": 0.0, "grow_time": float(pc["grow_time"]) * grow_mult,
			"timers": [0.0], "targets": [-1], "kills": 0, "meals": 0, "food": 0.0, "graft": {}, "swallowing": -1,
			"swallow_left": 0.0, "born_t": t, "history": history, "floor": f["id"]}
	f["plants"].append(c)
	if source == "inherited":
		inherited_pending = false
	elif source.begins_with("cutting:"):
		cuttings.remove_at(int(source.split(":")[1]))
	events.append({"fx": "planted", "pos": p, "id": c["id"]})
	if trait_id == "":
		say("%s sprouts: a %s." % [name, String(pc["label"])])
	else:
		say("%s sprouts: a %s with %s (%s)." % [name, String(pc["label"]), trait_label(trait_id), String(cfg["traits"][trait_id]["text"])])
	return ""


const NAMES: Array[String] = ["Pip", "Nib", "Sprig", "Thistle", "Burr", "Moss", "Fern", "Tansy", "Clove", "Bramble", "Nettle", "Sorrel", "Yarrow", "Bean"]


func _new_name(species: String) -> String:
	var base: String = NAMES[rng.randi() % NAMES.size()]
	return "%s %s" % [base, "Needle" if species == "spitter" else "Gulp"]


## One relocating specimen, one charge: the source withers while the destination grows.
func graft(id: int, to: Vector2) -> String:
	if phase != "play":
		return "Albi is gone."
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if c.is_empty():
		return "No such plant."
	if not c["graft"].is_empty():
		return "Already grafting."
	if float(c["grow"]) < 1.0:
		return "Let it finish growing first."
	var why: String = why_not_spot(f, to, id)
	if why != "":
		return why
	var cost: int = price("graft")
	if food < cost:
		return "Not enough food (%d needed)." % cost
	_command(f)
	_spend(cost)
	stats["graft_charges"] += 1
	stats["grafts"] += 1
	c["graft"] = {"to": to, "p": 0.0}
	c["timers"] = [c["timers"][0], 0.0]
	c["targets"] = [-1, -1]
	events.append({"fx": "graft_start", "pos": c["pos"], "to": to, "id": c["id"]})
	say("%s sends a shoot across the creep. The old stem starts to droop." % c["name"])
	return ""


# ---------- trial, descent, garden ----------

func can_start_trial() -> String:
	var f: Dictionary = fl()
	if f["id"] != "b1f" or f["cleared"]:
		return "No trial here."
	if int(f["waves_cleared"]) < int(cfg["trial"]["unlock_after_wave"]):
		return "Survive %d waves first." % int(cfg["trial"]["unlock_after_wave"])
	if f["wave_state"] != "calm":
		return "Wait for the current wave to end."
	return ""


func start_trial() -> String:
	var why: String = can_start_trial()
	if why != "":
		return why
	_start_wave(fl(), true)
	return ""


func _food_harvested() -> float:
	return float(stats["food_swallowed"]) + float(stats["food_digested"])


func _finish_trial(f: Dictionary) -> void:
	var tr: Dictionary = f["trial"]
	var tc: Dictionary = cfg["trial"]
	var dur: float = maxf(1.0, t - float(tr["start_t"]))
	tr["duration"] = dur
	tr["albi_hp_end"] = albi["hp"]
	tr["albi_hp_frac"] = float(albi["hp"]) / float(albi["max_hp"])
	tr["albi_bites"] = int(stats["albi_bites"]) - int(tr["albi_bites"])
	tr["albi_hits"] = int(stats["albi_hits_taken"]) - int(tr["albi_hits"])
	tr["plants_lost"] = int(stats["plants_lost"]) - int(tr["plants_lost"])
	tr["food"] = _food_harvested() - float(tr["food"])
	var reasons: Array[String] = []
	if tr["attended"]:
		reasons.append("you gave a command during it")
	if float(tr["albi_hp_frac"]) < float(tc["min_albi_hp_frac"]):
		reasons.append("Albi ended at %d%% HP (needs %d%%)" % [roundi(float(tr["albi_hp_frac"]) * 100.0), roundi(float(tc["min_albi_hp_frac"]) * 100.0)])
	if int(tr["plants_lost"]) > int(tc["max_plants_lost"]):
		reasons.append("%d plant(s) died" % int(tr["plants_lost"]))
	tr["stable"] = reasons.is_empty()
	tr["reasons"] = reasons
	f["trial_rate"] = float(tr["food"]) / dur
	if tr["stable"]:
		f["cleared"] = true
		say("Trial held: Albi bit %d times, took %d hits, ended at %d%% HP; the colony harvested %.1f food in %ds. B1F is yours. Descend when ready." % [
				tr["albi_bites"], tr["albi_hits"], roundi(float(tr["albi_hp_frac"]) * 100.0), tr["food"], roundi(dur)])
	else:
		say("Trial failed: %s. Try again after the next calm." % ", ".join(PackedStringArray(reasons)))
	events.append({"fx": "trial_done", "stable": tr["stable"]})


func can_descend() -> String:
	var f: Dictionary = fl()
	if f["id"] != "b1f":
		return "Already below."
	if not f["cleared"]:
		return "Earn this floor with a stable marked trial first."
	if f["wave_state"] != "calm":
		return "Wait for the calm."
	return ""


func descend() -> String:
	var why: String = can_descend()
	if why != "":
		return why
	var g: Dictionary = fl()
	g["garden"] = true
	g["enemies"].clear()
	g["shots"].clear()
	g["bodies"].clear()
	g["garden_rate"] = float(g.get("trial_rate", 0.0)) * float(cfg["garden"]["efficiency"]) + float(cfg["garden"]["clone_base_rate"])
	g["material_left"] = float(cfg["garden"]["material_every"])
	g["clone"] = {"name": "Albi's clone", "since": t}
	floors.append(_new_floor("b2f", String(cfg["b2f"]["label"])))
	cur = floors.size() - 1
	albi["hp"] = float(albi["max_hp"])
	events.append({"fx": "descend"})
	say("Albi buds a rooted clone to mind the B1F garden (%.2f food/s) and climbs down alone." % float(g["garden_rate"]))
	return ""


## Garden actions. The view pauses the floor below while you look.
func garden() -> Dictionary:
	for g: Dictionary in floors:
		if g["garden"]:
			return g
	return {}


func collect_materials() -> int:
	var g: Dictionary = garden()
	if g.is_empty():
		return 0
	var n: int = int(g.get("materials_ready", 0))
	g["materials_ready"] = 0
	materials += n
	if n > 0:
		say("Collected %d %s." % [n, String(cfg["garden"]["material_label"])])
	return n


func take_cutting(id: int) -> String:
	var g: Dictionary = garden()
	var c: Dictionary = plant_by_id(g, id) if not g.is_empty() else {}
	if c.is_empty():
		return "No such garden plant."
	if c.get("cut", false):
		return "Already cut this visit."
	c["cut"] = true
	cuttings.append({"species": c["species"], "trait": c["trait"], "name": c["name"]})
	say("Took a cutting of %s (%s). Plant it below for free." % [c["name"], trait_label(c["trait"])])
	return ""


func use_material() -> String:
	if materials <= 0:
		return "No knots."
	_command(fl())
	materials -= 1
	albi["max_hp"] = float(albi["max_hp"]) + float(cfg["garden"]["knot_max_hp"])
	albi["hp"] = minf(float(albi["max_hp"]), float(albi["hp"]) + float(cfg["garden"]["knot_heal"]))
	say("Albi chews a golden root knot: +%d max HP." % int(cfg["garden"]["knot_max_hp"]))
	return ""


# ---------- death and lineage ----------

## Every specimen this run, for the preserve-one-seed screen.
func specimens() -> Array:
	var out: Array = []
	for f: Dictionary in floors:
		for c: Dictionary in f["plants"]:
			out.append({"species": c["species"], "trait": c["trait"], "name": c["name"], "kills": c["kills"], "meals": c["meals"], "floor": f["label"]})
	for cut: Dictionary in cuttings:
		out.append({"species": cut["species"], "trait": cut["trait"], "name": cut["name"], "kills": 0, "meals": 0, "floor": "cutting"})
	return out


# ======================= sunlight-specialist test (isolated, experimental) =======================
## Catalog 77.14/77.15. Only B1F has overhead sunlight. A common Sprout planted in a lit patch can evolve
## into a Sunfan, which turns sunlight into food (option A, Will, Dec 5 2026) while it is grown, inside a
## lit patch and connected to Albi through the creep. Darkness never harms anything. Nothing here runs
## unless enable_sun_test() was called, so the normal game is unchanged.

func enable_sun_test() -> void:
	sun_test = true
	var d: Dictionary = _load(SUN_DATA_PATH)
	cfg = cfg.duplicate(true)
	cfg["sunlight"] = d
	for k: String in d["plants"]:
		cfg["plants"][k] = d["plants"][k]
	stats["food_sun"] = 0.0


func sun_patches(f: Dictionary) -> Array:
	if not sun_test:
		return []
	return cfg["sunlight"]["patches"].get(String(f["id"]), [])


func is_lit(f: Dictionary, p: Vector2) -> bool:
	for pa: Dictionary in sun_patches(f):
		if p.distance_to(Vector2(pa["pos"][0], pa["pos"][1])) <= float(pa["r"]):
			return true
	return false


## Connected: the plant's creep disc belongs to the chain of overlapping creep discs that starts at the
## heart (Albi, or the rooted clone on a garden floor). Its own disc alone does not count.
func is_connected_to_heart(f: Dictionary, c: Dictionary) -> bool:
	var discs: Array = [[f["heart"], float(cfg["creep"]["heart_radius"]), -1]]
	for o: Dictionary in f["plants"]:
		if float(o["grow"]) > 0.05:
			discs.append([o["pos"], float(cfg["creep"]["plant_radius"]) * float(o["grow"]), int(o["id"])])
	var reached: Array = [0]
	var frontier: Array = [0]
	while not frontier.is_empty():
		var i: int = frontier.pop_back()
		for j: int in discs.size():
			if reached.has(j):
				continue
			if int(discs[j][2]) == int(c["id"]):
				# the plant itself is connected if its position lies inside a reached disc
				if c["pos"].distance_to(discs[i][0]) <= float(discs[i][1]):
					return true
				continue
			if (discs[i][0] as Vector2).distance_to(discs[j][0]) <= float(discs[i][1]) + float(discs[j][1]):
				reached.append(j)
				frontier.append(j)
	return false


## Why the selected plant cannot evolve into a Sunfan ("" when it can). The option stays visible.
func why_not_evolve(c: Dictionary, to: String = "sunfan") -> String:
	if not sun_test or to != "sunfan":
		return "Not available."
	if c.get("species", "") != "sprout":
		return "Only a Sprout can evolve."
	if float(c["grow"]) < 1.0:
		return "Still growing."
	var f: Dictionary = _floor_of(c)
	if not is_lit(f, c["pos"]):
		return "Requires sunlight"
	if food < price("evolve_sunfan"):
		return "Not enough food (%d needed)." % price("evolve_sunfan")
	return ""


func _floor_of(c: Dictionary) -> Dictionary:
	for g: Dictionary in floors:
		if String(g["id"]) == String(c.get("floor", "")):
			return g
	return fl()


func evolve(id: int, to: String = "sunfan") -> String:
	if phase != "play":
		return "Albi is gone."
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if c.is_empty():
		return "No such plant here."
	var why: String = why_not_evolve(c, to)
	if why != "":
		return why
	_command(f)
	_spend(price("evolve_sunfan"))
	var pc: Dictionary = cfg["plants"]["sunfan"]
	c["species"] = "sunfan"
	c["hp"] = float(pc["hp"])
	c["max_hp"] = float(pc["hp"])
	c["grow"] = 0.0
	c["grow_time"] = float(pc["grow_time"])
	c["sun_food"] = 0.0
	events.append({"fx": "evolved", "pos": c["pos"], "id": c["id"], "to": "sunfan"})
	say("%s turns its leaves to the light: a Sunfan." % c["name"])
	return ""


## Sunfans on every floor that has them (the active floor and garden floors) turn sunlight into food.
func _sun(dt: float) -> void:
	var rate: float = float(cfg["plants"]["sunfan"]["sun_rate"])
	for g: Dictionary in floors:
		if g != fl() and not g["garden"]:
			continue
		for c: Dictionary in g["plants"]:
			if c["species"] != "sunfan":
				continue
			var on: bool = float(c["grow"]) >= 1.0 and c["graft"].is_empty() and is_lit(g, c["pos"]) and is_connected_to_heart(g, c)
			c["producing"] = on
			if on:
				var add: float = rate * dt
				food += add
				stats["food_sun"] = float(stats["food_sun"]) + add
				c["sun_food"] = float(c.get("sun_food", 0.0)) + add
				c["food"] = float(c["food"]) + add
