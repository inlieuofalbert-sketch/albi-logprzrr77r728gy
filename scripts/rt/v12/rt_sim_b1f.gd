class_name RtSimB1F
extends RtSimGarden
## 77.92 B1F: Albi clones (from a grown Sprout) and the Rat King / Roach Queen war. Rules: data/rt_b1f_v12.json.

const B1F_DATA: String = "res://data/rt_b1f_v12.json"
var BD: Dictionary = {}
var lairs: Array = []           # {id, label, faction, pos (ground), spawn_left, kinds, max_alive, spawned}
var lairs_on: bool = true
var raid_left: float = 0.0
var war_log: Array = []
var raid_rng := RandomNumberGenerator.new()


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	BD = JSON.parse_string(FileAccess.get_file_as_string(B1F_DATA))
	var C: Dictionary = BD["clone"]
	cfg["plants"]["albi_clone"] = {"label": "Albi Clone", "hp": C["hp"], "grow_time": C["grow_time"], "kind": "melee", "slot": false,
			"reach": C["reach"], "damage": float(cfg["albi"]["damage"]) * float(C["damage_mult"]), "cooldown": C["cooldown"]}
	raid_rng.seed = seed * 7741 + 3
	var L: Dictionary = BD["lairs"]
	for key: String in ["rat_king", "roach_queen"]:
		var d: Dictionary = L[key]
		lairs.append({"id": key, "label": d["label"], "faction": d["faction"], "pos": native_to_ground(nv(d["pos_native"])), "spawn_left": float(d["first"]),
				"every": float(d["every"]), "kinds": d["kinds"], "max_alive": int(d["max_alive"]), "spawned": 0})
	raid_left = float(L["first_raid"])


# ======================= Albi clones =======================

func clones_on(f: Dictionary) -> int:
	return f["plants"].filter(func(c: Dictionary) -> bool: return String(c["species"]) == "albi_clone").size()


func clone_cost(f: Dictionary = {}) -> Dictionary:
	var ff: Dictionary = fl() if f.is_empty() else f
	var C: Dictionary = BD["clone"]
	var m: float = pow(float(C["growth"]), clones_on(ff))
	return {"food": int(ceil(float(C["base_food"]) * m)), "energy": snappedf(float(C["base_energy"]) * m, 0.1)}


func why_not_clone(c: Dictionary) -> String:
	if String(c.get("species", "")) != "sprout":
		return "Only a Sprout can become an Albi Clone."
	if float(c["grow"]) < 1.0:
		return "Still growing."
	if not (c.get("graft", {}) as Dictionary).is_empty():
		return "Finish the graft first."
	var k: Dictionary = clone_cost()
	if food < float(k["food"]):
		return "Needs %d Morsels." % int(k["food"])
	if sun + mana < float(k["energy"]) - 0.0001:
		return "Needs %.1f energy." % float(k["energy"])
	return ""


func evolve_options(c: Dictionary) -> Array:
	var out: Array = super.evolve_options(c)
	if not c.is_empty() and String(c.get("species", "")) == "sprout" and float(c["grow"]) >= 1.0:
		var k: Dictionary = clone_cost()
		out.append({"id": "albi_clone", "label": "Albi Clone", "cost": "%d MORSELS + %.0f ENERGY" % [int(k["food"]), float(k["energy"])],
				"sub": "SECOND ALBI", "why": why_not_clone(c), "kind": "clone"})
	return out


func evolve_option(id: int, opt: Dictionary) -> String:
	if String(opt.get("kind", "")) != "clone":
		return super.evolve_option(id, opt)
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if c.is_empty():
		return "No such plant."
	var why: String = why_not_clone(c)
	if why != "":
		return why
	var k: Dictionary = clone_cost(f)
	_command(f)
	_spend(int(k["food"]))
	var e: float = float(k["energy"])
	var from_sun: float = minf(sun, e)
	sun -= from_sun
	mana -= e - from_sun
	_become(f, c, "albi_clone")
	c["grow"] = 0.0
	c["grow_time"] = float(BD["clone"]["grow_time"])
	c["invested"] = int(c.get("invested", 0)) + int(k["food"])
	events.append({"fx": "clone_started", "id": int(c["id"]), "pos": c["pos"], "food": int(k["food"]), "energy": e, "n": clones_on(f)})
	war_log.append({"t": t, "what": "clone", "id": int(c["id"]), "food": int(k["food"]), "energy": e})
	return ""


func charged(c: Dictionary) -> bool:
	if String(c["species"]) == "albi_clone":
		return false   # no upkeep
	return super.charged(c)


## A clone spreads Albi-sized creep (scaled), so it is a forward base or a fallback point.
func creep_discs(f: Dictionary) -> Array:
	var out: Array = super.creep_discs(f)
	var r: float = float(cfg["creep"]["heart_radius"]) * float(BD["clone"]["creep_radius_mult"])
	for c: Dictionary in f["plants"]:
		if String(c["species"]) == "albi_clone" and float(c["grow"]) > 0.05:
			out.append([c["pos"], r * float(c["grow"])])
	return out


## Vermin read a clone the way they read Albi (his heart bonus instead of a plant's).
func _choose_target(f: Dictionary, e: Dictionary) -> Dictionary:
	var best: Dictionary = super._choose_target(f, e)
	if float(e.get("lure_until", -1.0)) > t:
		return best
	var ag: Dictionary = cfg["aggro"]
	var kind: String = e["kind"]
	var bs: float = INF
	var h: Dictionary = local_heart(f)
	if not best.is_empty():
		if String(best.get("kind", "")) == "heart":
			bs = (e["pos"] as Vector2).distance_to(best["pos"]) - float(ag["heart_bonus"].get(kind, 0)) - float(ag["per_level"]) * aggro_level - cute_sum("pull_per_rank")
		else:
			bs = (e["pos"] as Vector2).distance_to(best["pos"]) - float(ag["plant_bonus"].get(kind, 0))
	for c: Dictionary in f["plants"]:
		if String(c["species"]) != "albi_clone" or float(c["grow"]) < 1.0:
			continue
		var s: float = (e["pos"] as Vector2).distance_to(c["pos"]) - float(ag["heart_bonus"].get(kind, 0)) - float(ag["per_level"]) * aggro_level
		if s < bs:
			bs = s
			best = {"kind": "plant", "pos": c["pos"], "radius": 40.0, "id": c["id"], "end": "only"}
	return best


func _plant_dies(f: Dictionary, c: Dictionary) -> void:
	var was_clone: bool = String(c["species"]) == "albi_clone"
	super._plant_dies(f, c)
	if was_clone:
		events.append({"fx": "clone_lost", "id": int(c["id"]), "pos": c["pos"]})


# ======================= the Rat King / Roach Queen war =======================

func faction_of(e: Dictionary) -> String:
	if e.has("faction"):
		return String(e["faction"])
	return "roach" if String(e["kind"]).contains("roach") or String(e["kind"]).contains("beetle") else "rat"


func step(dt: float) -> void:
	super.step(dt)
	if phase != "play" or not lairs_on:
		return
	var f: Dictionary = fl()
	_lairs_tick(f, dt)
	_war_tick(f, dt)


func _lairs_tick(f: Dictionary, dt: float) -> void:
	var L: Dictionary = BD["lairs"]
	for lr: Dictionary in lairs:
		lr["spawn_left"] = float(lr["spawn_left"]) - dt
		if float(lr["spawn_left"]) > 0.0:
			continue
		lr["spawn_left"] = float(lr["every"])
		var alive: int = f["enemies"].filter(func(e: Dictionary) -> bool: return String(e.get("lair", "")) == String(lr["id"])).size()
		if alive >= int(lr["max_alive"]):
			continue
		var kinds: Array = lr["kinds"]
		var kind: String = kinds[int(lr["spawned"]) % kinds.size()]
		_brood(f, lr, kind, false)
	raid_left -= dt
	if raid_left <= 0.0:
		raid_left = float(L["raid_every"])
		if raid_rng.randf() < float(L["raid_chance"]):
			var sz: Array = L["raid_size"]
			for lr2: Dictionary in lairs:
				for k in int(sz[0 if String(lr2["faction"]) == "rat" else 1]):
					var kinds2: Array = lr2["kinds"]
					_brood(f, lr2, kinds2[k % kinds2.size()], true)
			war_log.append({"t": t, "what": "raid"})
			events.append({"fx": "joint_raid"})


func _brood(f: Dictionary, lr: Dictionary, kind: String, raid: bool) -> Dictionary:
	var jitter := Vector2(0, (int(lr["spawned"]) % 5 - 2) * 40.0)
	var e: Dictionary = spawn_at(kind, (lr["pos"] as Vector2) + jitter)
	e["faction"] = lr["faction"]
	e["lair"] = lr["id"]
	lr["spawned"] = int(lr["spawned"]) + 1
	if raid:
		e["raid"] = true
		e["aware"] = true
		e["wander"] = false
		e["noticed"] = "raid"
	else:
		e["aware"] = false
		e["wander"] = true
	war_log.append({"t": t, "what": "brood", "lair": lr["id"], "kind": kind, "raid": raid})
	events.append({"fx": "brood", "lair": lr["id"], "pos": e["pos"], "raid": raid})
	return e


## Two mobs of opposite factions stop to fight, unless they share a raid or both are already close to Albi.
func at_war(a: Dictionary, b: Dictionary) -> bool:
	if faction_of(a) == faction_of(b):
		return false
	if bool(a.get("raid", false)) and bool(b.get("raid", false)):
		return false
	var hn: Vector2 = native_of(fl()["heart"])
	var tr: float = float(BD["lairs"]["truce_radius_native"])
	if native_of(a["pos"]).distance_to(hn) <= tr and native_of(b["pos"]).distance_to(hn) <= tr:
		return false   # they team up to eat Albi
	return true


func _war_tick(f: Dictionary, dt: float) -> void:
	var L: Dictionary = BD["lairs"]
	var list: Array = f["enemies"].duplicate()
	for e: Dictionary in list:
		e["war_t"] = maxf(0.0, float(e.get("war_t", 0.0)) - dt)
		e.erase("fighting")
	for i in list.size():
		var a: Dictionary = list[i]
		if not f["enemies"].has(a):
			continue
		var foe: Dictionary = {}
		var bd: float = float(L["war_radius"])
		for j in list.size():
			var b: Dictionary = list[j]
			if i == j or not f["enemies"].has(b) or not at_war(a, b):
				continue
			var d: float = (a["pos"] as Vector2).distance_to(b["pos"])
			if d <= bd:
				bd = d
				foe = b
		if foe.is_empty():
			continue
		a["fighting"] = int(foe["id"])
		a["aware"] = true
		a.erase("wto")
		a["pause"] = 0.3
		if float(a["war_t"]) <= 0.0:
			a["war_t"] = float(L["war_cooldown"])
			events.append({"fx": "war_bite", "pos": foe["pos"], "by": a["id"], "on": foe["id"]})
			var was: bool = f["enemies"].has(foe)
			_hurt(f, foe, float(L["war_damage"]), "war")
			if was and not f["enemies"].has(foe):
				war_log.append({"t": t, "what": "war_kill", "killer": faction_of(a), "victim": faction_of(foe), "kind": foe["kind"]})


## A fighting mob holds its ground (the war is a scuffle, not a chase).
func _engaged_step(f: Dictionary, e: Dictionary, dt: float) -> void:
	if e.has("fighting"):
		return
	super._engaged_step(f, e, dt)
