class_name RtSimGarden
extends RtSimMeals
## 77.91 Heartblooms (support plants that buff matching units while alive) and Albi's flower garden (cuteness:
## strength / range / persistence for eligible mobs). Rules and numbers: data/rt_garden_v12.json.
##  - Both are real plants (hp, can be bitten, die through _plant_dies) with slot: false and no upkeep.
##  - Heartbloom buffs are applied in unit_pc while the bloom is grown and alive: losing it removes the buff at once.
##  - Flowers have zero passive aggro: enemy target choice ignores them unless the enemy already touches one.

const GARDEN: String = "res://data/rt_garden_v12.json"
var GD: Dictionary = {}
var garden_log: Array = []


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	GD = JSON.parse_string(FileAccess.get_file_as_string(GARDEN))
	for sp: String in GD["heartblooms"]["kinds"]:
		var k: Dictionary = GD["heartblooms"]["kinds"][sp]
		cfg["plants"][sp] = {"label": k["label"], "hp": k["hp"], "grow_time": k["grow_time"], "kind": "support", "slot": false, "range": 0, "damage": 0, "cooldown": 99}
	for sp2: String in GD["garden"]["kinds"]:
		var k2: Dictionary = GD["garden"]["kinds"][sp2]
		cfg["plants"][sp2] = {"label": k2["label"], "hp": k2["hp"], "grow_time": k2["grow_time"], "kind": "support", "slot": false, "range": 0, "damage": 0, "cooldown": 99, "flower": true}


static func is_bloom(sp: String) -> bool:
	return sp.begins_with("bloom_")


static func is_flower(sp: String) -> bool:
	return sp.begins_with("flower_")


func special_cost(sp: String) -> int:
	if is_bloom(sp):
		return int(GD["heartblooms"]["kinds"][sp]["cost"])
	return int(GD["garden"]["kinds"][sp]["cost"])


func why_not_special(sp: String, p: Vector2) -> String:
	var f: Dictionary = fl()
	if not (is_bloom(sp) and GD["heartblooms"]["kinds"].has(sp)) and not (is_flower(sp) and GD["garden"]["kinds"].has(sp)):
		return "Unknown plant."
	if is_bloom(sp):
		var n: int = f["plants"].filter(func(c: Dictionary) -> bool: return String(c["species"]) == sp).size()
		if n >= int(GD["heartblooms"]["max_active"]):
			return "Only %d %s at a time." % [int(GD["heartblooms"]["max_active"]), String(GD["heartblooms"]["kinds"][sp]["label"])]
	if is_flower(sp) and native_of(p).distance_to(native_of(f["heart"])) > float(GD["garden"]["count_radius_native"]):
		return "Plant flowers near Albi."
	if food < special_cost(sp):
		return "Needs %d Morsels." % special_cost(sp)
	return why_not_spot(f, p)


## Grow a Heartbloom or a garden flower (no plant slot, no upkeep). "" on success.
func plant_special(sp: String, p: Vector2) -> String:
	var why: String = why_not_special(sp, p)
	if why != "":
		return why
	var f: Dictionary = fl()
	var before: float = food
	f["bulb_slots"] = int(f["bulb_slots"]) + 1
	var free: int = int(f.get("free_seed", 0))
	f["free_seed"] = 0
	why = plant("sprout", p, "garden")
	f["bulb_slots"] = int(f["bulb_slots"]) - 1
	f["free_seed"] = free
	if why != "":
		food = before
		return why
	var c: Dictionary = f["plants"][-1]
	_become(f, c, sp)
	stats["evolutions"] = int(stats["evolutions"]) - 1
	c["grow"] = 0.0
	c["grow_time"] = float(cfg["plants"][sp]["grow_time"])
	food = before - special_cost(sp)
	c["invested"] = special_cost(sp)
	garden_log.append({"t": t, "what": "planted", "id": int(c["id"]), "species": sp})
	events.append({"fx": "garden_planted", "id": int(c["id"]), "species": sp, "pos": c["pos"]})
	return ""


func charged(c: Dictionary) -> bool:
	var sp: String = String(c["species"])
	if is_bloom(sp) or is_flower(sp):
		return false   # zero upkeep
	return super.charged(c)


## Flowers don't spread creep (they are decoration with a job, not part of the root network).
func creep_discs(f: Dictionary) -> Array:
	var out: Array = super.creep_discs(f)
	var flowers: Array = f["plants"].filter(func(c: Dictionary) -> bool: return is_flower(String(c["species"])))
	if flowers.is_empty():
		return out
	return out.filter(func(d: Array) -> bool: return not flowers.any(func(c: Dictionary) -> bool: return (c["pos"] as Vector2).distance_to(d[0]) < 0.01))


# ---------------- Heartbloom buffs ----------------

func live_bloom(f: Dictionary, sp: String) -> Dictionary:
	for c: Dictionary in f["plants"]:
		if String(c["species"]) == sp and float(c["grow"]) >= 1.0 and float(c["hp"]) > 0.0:
			return c
	return {}


## The bloom kind that buffs this unit ("" if none alive on its floor).
func bloom_for(c: Dictionary) -> String:
	var sp: String = String(c.get("species", ""))
	var f: Dictionary = _floor_of(c)
	for bk: String in GD["heartblooms"]["kinds"]:
		if sp in GD["heartblooms"]["kinds"][bk]["matches"] and not live_bloom(f, bk).is_empty():
			return bk
	return ""


func _floor_of(c: Dictionary) -> Dictionary:
	for f: Dictionary in floors:
		if f["plants"].has(c):
			return f
	return fl()


func affected_count(bk: String) -> int:
	var f: Dictionary = fl()
	var n: int = 0
	for c: Dictionary in f["plants"]:
		if String(c["species"]) in GD["heartblooms"]["kinds"][bk]["matches"]:
			n += 1
	return n


func unit_pc(c: Dictionary) -> Dictionary:
	var pc: Dictionary = super.unit_pc(c)
	var bk: String = bloom_for(c)
	if bk == "":
		return pc
	var m: Dictionary = GD["heartblooms"]["kinds"][bk]["mods"]
	pc = pc.duplicate()
	if m.has("cooldown_mult"):
		pc["cooldown"] = float(pc.get("cooldown", 1.0)) * float(m["cooldown_mult"])
	if m.has("accuracy_add"):
		pc["accuracy"] = minf(0.99, float(pc.get("accuracy", 1.0)) + float(m["accuracy_add"]))
	if m.has("damage_mult"):
		pc["damage"] = float(pc.get("damage", 0.0)) * float(m["damage_mult"])
	if m.has("range_mult"):
		pc["range"] = float(pc.get("range", 0.0)) * float(m["range_mult"])
	if m.has("first_hit_mult") and float(c.get("_first_hit", 0.0)) > 0.0:
		pc["damage"] = float(pc.get("damage", 0.0)) * float(m["first_hit_mult"])
	return pc


func plant_stat(c: Dictionary, key: String) -> float:
	return super.plant_stat(c, key)


## Seed Bloom: the first shot a Seed Cannon fires at a new target hits harder.
func _resolve_strike(f: Dictionary, c: Dictionary, st: Dictionary) -> void:
	if bloom_for(c) == "bloom_seed":
		var seen: Array = c.get("seed_seen", [])
		var tid: int = int(st.get("target", -1))
		if not seen.has(tid):
			c["_first_hit"] = 1.0
			seen.append(tid)
			c["seed_seen"] = seen
	super._resolve_strike(f, c, st)
	c.erase("_first_hit")


## Bark Bloom: armor on tanks, and slow regrowth after a short break from damage.
func _engaged_step(f: Dictionary, e: Dictionary, dt: float) -> void:
	var tg: Dictionary = e.get("tgt", {})
	var victim: Dictionary = plant_by_id(f, int(tg["id"])) if tg.get("kind", "") == "plant" else {}
	var armor: float = 0.0
	if not victim.is_empty() and bloom_for(victim) == "bloom_bark":
		armor = float(GD["heartblooms"]["kinds"]["bloom_bark"]["mods"]["armor"])
	var d0: float = float(e["damage"])
	var hp0: float = float(victim.get("hp", 0.0))
	e["damage"] = d0 * (1.0 - armor)
	super._engaged_step(f, e, dt)
	if f["enemies"].has(e):
		e["damage"] = d0
	if not victim.is_empty() and float(victim["hp"]) < hp0:
		victim["hurt_t"] = t


func _plant_dies(f: Dictionary, c: Dictionary) -> void:
	var sp: String = String(c["species"])
	super._plant_dies(f, c)
	if is_bloom(sp):
		garden_log.append({"t": t, "what": "bloom_lost", "id": int(c["id"]), "species": sp})
		events.append({"fx": "bloom_lost", "id": int(c["id"]), "species": sp, "pos": c["pos"], "label": String(GD["heartblooms"]["kinds"][sp]["label"]),
				"specialty": String(GD["heartblooms"]["kinds"][sp]["specialty"]), "affected": affected_count(sp)})
	elif is_flower(sp):
		garden_log.append({"t": t, "what": "flower_lost", "id": int(c["id"]), "species": sp})
		events.append({"fx": "flower_lost", "id": int(c["id"]), "species": sp, "pos": c["pos"]})


func step(dt: float) -> void:
	super.step(dt)
	if phase != "play":
		return
	var f: Dictionary = fl()
	var bm: Dictionary = GD["heartblooms"]["kinds"]["bloom_bark"]["mods"]
	if live_bloom(f, "bloom_bark").is_empty():
		return
	for c: Dictionary in f["plants"]:
		if String(c["species"]) in GD["heartblooms"]["kinds"]["bloom_bark"]["matches"] and t - float(c.get("hurt_t", -99.0)) >= float(bm["regen_after_s"]):
			c["hp"] = minf(float(c["max_hp"]), float(c["hp"]) + float(bm["regen_hp_s"]) * dt)


# ---------------- Albi's flower garden: cuteness ----------------

## {strength, range, persist, flowers: [{id, species, strength, range, persist}]} after falloff and caps.
func garden_draw() -> Dictionary:
	var G: Dictionary = GD["garden"]
	var f: Dictionary = fl()
	var hn: Vector2 = native_of(f["heart"])
	var seen: Dictionary = {}
	var out: Dictionary = {"strength": 0.0, "range": 0.0, "persist": 0.0, "flowers": []}
	var list: Array = f["plants"].filter(func(c: Dictionary) -> bool: return is_flower(String(c["species"])) and G["kinds"].has(String(c["species"])) and float(c["grow"]) >= 1.0)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	for c: Dictionary in list:
		if native_of(c["pos"]).distance_to(hn) > float(G["count_radius_native"]):
			continue
		var sp: String = c["species"]
		var k: Dictionary = G["kinds"][sp]
		var w: float = pow(float(G["same_type_falloff"]), int(seen.get(sp, 0)))
		seen[sp] = int(seen.get(sp, 0)) + 1
		var row: Dictionary = {"id": int(c["id"]), "species": sp, "strength": float(k["strength"]) * w, "range": float(k["range"]) * w, "persist": float(k["persist"]) * w}
		out["flowers"].append(row)
		for key: String in ["strength", "range", "persist"]:
			out[key] = float(out[key]) + float(row[key])
	for key2: String in ["strength", "range", "persist"]:
		out["raw_" + key2] = out[key2]
		out[key2] = minf(float(out[key2]), float(G["caps"][key2]))
	return out


func eligible(e: Dictionary) -> bool:
	return String(e["kind"]) in GD["garden"]["eligible_kinds"]


## How far this mob notices Albi (ground units): his own radius, plus the garden's range for eligible mobs.
func notice_radius(e: Dictionary) -> float:
	return attraction_radius() + (float(garden_draw()["range"]) if eligible(e) else 0.0)


func _notice(f: Dictionary, e: Dictionary) -> String:
	var h: Dictionary = local_heart(f)
	if not h.is_empty() and eligible(e) and (e["pos"] as Vector2).distance_to(h["pos"]) <= notice_radius(e):
		return "lure"
	# flowers never make a mob notice them (zero passive aggro): hide them from the plant check
	var keep: Array = f["plants"]
	f["plants"] = keep.filter(func(c: Dictionary) -> bool: return not is_flower(String(c["species"])))
	var why: String = super._notice(f, e)
	f["plants"] = keep
	return why


func _choose_target(f: Dictionary, e: Dictionary) -> Dictionary:
	var h: Dictionary = local_heart(f)
	var gd: Dictionary = garden_draw()
	# persistence: a lured mob stays on Albi for a while, through interruptions (hits, cues, being blocked)
	if String(e.get("noticed", "")) == "lure" and not e.has("lure_until") and eligible(e):
		e["lure_until"] = t + float(gd["persist"])
	if not h.is_empty() and float(e.get("lure_until", -1.0)) > t and String(h["kind"]) == "heart":
		return h
	var keep: Array = f["plants"]
	f["plants"] = keep.filter(func(c: Dictionary) -> bool: return not is_flower(String(c["species"])))
	var best: Dictionary = super._choose_target(f, e)
	f["plants"] = keep
	# garden strength: eligible mobs score Albi lower (more likely to pick him)
	if eligible(e) and not h.is_empty() and String(h["kind"]) == "heart" and not best.is_empty() and String(best.get("kind", "")) == "plant":
		var ag: Dictionary = cfg["aggro"]
		var sh: float = (e["pos"] as Vector2).distance_to(h["pos"]) - float(ag["heart_bonus"].get(String(e["kind"]), 0)) - float(ag["per_level"]) * aggro_level - cute_sum("pull_per_rank") - float(gd["strength"])
		var c0: Dictionary = plant_by_id(f, int(best["id"]))
		var sp0: float = (e["pos"] as Vector2).distance_to(best["pos"]) - float(ag["plant_bonus"].get(String(e["kind"]), 0)) + float(cfg["calm"]["per_rank"]) * calm_rank(c0)
		if not c0.is_empty() and bool(cfg["plants"][c0["species"]].get("taunt", false)) and float(c0["grow"]) >= 1.0:
			sp0 -= float(ag["tank_taunt"])
		if sh < sp0:
			best = h
	# a flower is only a target for a mob that is already touching it
	for c: Dictionary in keep:
		if is_flower(String(c["species"])) and (e["pos"] as Vector2).distance_to(c["pos"]) <= float(GD["garden"]["contact_ground"]):
			return {"kind": "plant", "pos": c["pos"], "radius": 10.0, "id": c["id"], "end": "only"}
	return best
