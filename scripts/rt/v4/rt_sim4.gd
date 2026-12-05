class_name RtSim4
extends RtSim3
## Sprout-first lineage + in-place Bulb evolution (catalog 77.37) on top of RtSim3 (upgrade grid, phased
## feeding). Plant only creates a common Sprout. A grown Sprout evolves in place into a Bulb:
##  - legal at full capacity; keeps its unit id, position and root links (plant record untouched apart from
##    species / hp / lineage); costs bulb_evolve.cost Morsels, charged once.
##  - while growing (c.bulb_p < 1): keeps the Sprout's slot, keeps its full creep reach (grow stays 1.0, so
##    vines and planting reach through it are unchanged), does NOT attack (decision recorded in
##    docs/rt/v4), can be targeted and killed.
##  - at simulation maturity (bulb_p reaches 1): stops using a slot and adds capacity.bulb_bonus (+2).
##    3 plants / 3 slots -> 3/3 while growing -> 2/5 at maturity. Event "bulb_mature" drives the art.
##  - if the Bulb dies: a mature Bulb removes its bonus; a growing Bulb had none to remove. Other plants live.
## Legacy direct-planted Bulbs from v3 saves (no bulb_p field) keep their v3 rules, so old saves load the same.

const DATA_V4: String = "res://data/rt_balance_v4.json"


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(balance if not balance.is_empty() else _load(DATA_V4), seed, inherited)


func is_growing_bulb(c: Dictionary) -> bool:
	return String(c["species"]) == "bulb" and c.has("bulb_p") and float(c["bulb_p"]) < 1.0


func is_mature_bulb(c: Dictionary) -> bool:
	if String(c["species"]) != "bulb":
		return false
	if c.has("bulb_p"):
		return float(c["bulb_p"]) >= 1.0
	return float(c["grow"]) >= 1.0  # legacy v3 direct-planted Bulb


## A growing in-place Bulb still holds the Sprout's slot; a mature one (or a legacy Bulb) uses none.
func slots_used(f: Dictionary) -> int:
	var n: int = 0
	for c: Dictionary in f["plants"]:
		if is_growing_bulb(c) or bool(cfg["plants"][c["species"]].get("slot", true)):
			n += 1
	return n


func why_not_plant(species: String) -> String:
	if species == "bulb":
		return "Bulbs now grow from a grown Sprout: select it and Evolve."
	var f: Dictionary = fl()
	if species == "sprout" and slots_used(f) >= capacity(f):
		return "At capacity. Evolve a Sprout into a Bulb."
	if food < price(species):
		return "Not enough Morsels (%d needed)." % price(species)
	return super.why_not_plant(species)


func plant(species: String, p: Vector2, source: String = "buy") -> String:
	if species == "bulb":
		return why_not_plant("bulb")
	return super.plant(species, p, source)


func bulb_time() -> float:
	return float(cfg["bulb_evolve"]["time"]) * float(_effect_value("quick_nursery", rank("quick_nursery"))) / float(cfg0["plants"]["bulb"]["grow_time"])


func bulb_cost() -> int:
	return int(cfg["bulb_evolve"]["cost"])


func why_not_bulb(c: Dictionary) -> String:
	if phase != "play":
		return "Albi is gone."
	if String(c["species"]) != "sprout":
		return "Only a grown common Sprout becomes a Bulb."
	if float(c["grow"]) < 1.0:
		return "Still a sleeping seedling."
	if not c["graft"].is_empty():
		return "Finish the graft first."
	if food < bulb_cost():
		return "Needs %d Morsels (have %d)." % [bulb_cost(), floori(food)]
	return ""  # legal at full capacity (77.37)


func evolve_bulb(id: int) -> String:
	var f: Dictionary = fl()
	var c: Dictionary = plant_by_id(f, id)
	if c.is_empty():
		return "No such plant."
	var why: String = why_not_bulb(c)
	if why != "":
		return why
	_command(f)
	_spend(bulb_cost())
	var frac: float = float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
	c["species"] = "bulb"
	c["lineage"].append("bulb")
	c["max_hp"] = float(cfg["plants"]["bulb"]["hp"])
	c["hp"] = maxf(1.0, c["max_hp"] * frac)
	c["bulb_p"] = 0.0
	c["bulb_time"] = bulb_time()
	c["bulb_t0"] = t
	c["absorbed"] = 0.0
	c["absorb_kind"] = ""
	c["timers"] = [0.0]
	c["targets"] = [-1]
	seen["bulb"] = true
	stats["evolutions"] = int(stats["evolutions"]) + 1
	stats["bulb_charges"] = int(stats.get("bulb_charges", 0)) + 1
	events.append({"fx": "evolved", "id": c["id"], "pos": c["pos"], "species": "bulb", "floor": f["id"]})
	events.append({"fx": "bulb_start", "id": c["id"], "floor": f["id"]})
	say("%s curls into a Nursery Bulb (%d Morsels). It keeps its slot until it matures." % [c["name"], bulb_cost()])
	return ""


func _plants_act2(f: Dictionary, dt: float) -> void:
	for c: Dictionary in f["plants"]:
		if is_growing_bulb(c):
			c["bulb_p"] = minf(1.0, float(c["bulb_p"]) + dt / float(c["bulb_time"]))
			if float(c["bulb_p"]) >= 1.0:
				f["bulb_slots"] = int(f["bulb_slots"]) + int(cfg["capacity"]["bulb_bonus"])
				stats["bulb_grants"] = int(stats.get("bulb_grants", 0)) + 1
				events.append({"fx": "bulb_mature", "id": c["id"], "floor": f["id"], "pos": c["pos"]})
				say("The Bulb opens: it frees its slot and adds %d. Plants %d/%d." % [int(cfg["capacity"]["bulb_bonus"]), slots_used(f), capacity(f)])
	super._plants_act2(f, dt)


func _plant_dies(f: Dictionary, c: Dictionary) -> void:
	if String(c["species"]) != "bulb" or not c.has("bulb_p"):
		super._plant_dies(f, c)  # everything else, including legacy v3 Bulbs, keeps the v2 rule
		return
	f["plants"].erase(c)
	stats["plants_lost"] += 1
	if float(c["bulb_p"]) >= 1.0:
		f["bulb_slots"] = maxi(0, int(f["bulb_slots"]) - int(cfg["capacity"]["bulb_bonus"]))
		say("The Bulb is gone: capacity drops to %d. Existing plants stay; no new planting until there is room." % capacity(f))
	else:
		say("The growing Bulb is chewed down before it opened (no capacity was granted).")
	events.append({"fx": "plant_dead", "pos": c["pos"], "id": c["id"], "floor": f["id"], "species": c["species"]})


func graft(id: int, to: Vector2) -> String:
	var c: Dictionary = plant_by_id(fl(), id)
	if not c.is_empty() and String(c["species"]) == "bulb":
		return "Bulbs don't graft."
	return super.graft(id, to)


## What the Evolve tray offers for a plant: [{id, label, cost, why, kind}] with live costs and reasons.
func evolve_options(c: Dictionary) -> Array:
	var out: Array = []
	if c.is_empty() or float(c["grow"]) < 1.0:
		return out  # a sleeping seedling has nothing to choose yet
	match String(c["species"]):
		"sprout":
			out.append({"id": "bulb", "label": "Bulb", "cost": "%d MORSELS" % bulb_cost(), "sub": "+%d CAPACITY" % int(cfg["capacity"]["bulb_bonus"]), "why": why_not_bulb(c), "kind": "bulb"})
			for br: String in ["tank", "suncabbage", "dewcup", "manawick", "needle"]:
				if not _relevant_branch(c, br):
					continue
				out.append({"id": br, "label": String(cfg["plants"][br]["label"]), "cost": "%d ENERGY" % int(cfg["branches"][br]["cost"]), "sub": _branch_sub(br), "why": why_not_branch(c, br), "kind": "branch"})
		"tank":
			for pr: Array in cfg["tank_evolution"]["presets"]:
				var form: String = tank_form_for(float(pr[0]), float(pr[1]))
				out.append({"id": form, "label": String(cfg["plants"][form]["label"]), "cost": ("%d SUN" % int(pr[0]) if pr[0] > 0 else "") + (" + " if pr[0] > 0 and pr[1] > 0 else "") + ("%d DUNGEON" % int(pr[1]) if pr[1] > 0 else ""),
						"sub": "", "why": why_not_tank_evolve(c, float(pr[0]), float(pr[1])), "kind": "tank", "mix": pr})
	return out


## Display only relevant forms (77.37): Bulb, Tank and Suncabbage always on a Sprout; Dew Cup once water is
## discovered or the Sprout sits by a source; Mana Wick on a floor with a deposit; Needle once earned.
func _relevant_branch(c: Dictionary, br: String) -> bool:
	var f: Dictionary = fl()
	match br:
		"tank", "suncabbage":
			return true
		"dewcup":
			return bool(seen["suncabbage"]) or near_water(f, c["pos"]) != ""
		"manawick":
			return not cfg["mana"]["deposits"].get(f["id"], []).is_empty()
		"needle":
			return branch_unlocked("needle")
	return false


func _branch_sub(br: String) -> String:
	match br:
		"tank":
			return "DEFENDER"
		"suncabbage":
			return "SUNLIGHT"
		"dewcup":
			return "WATER"
		"manawick":
			return "DUNGEON ENERGY"
		"needle":
			return "RANGED"
	return ""


func evolve_option(id: int, opt: Dictionary) -> String:
	match String(opt["kind"]):
		"bulb":
			return evolve_bulb(id)
		"branch":
			return evolve_branch(id, String(opt["id"]))
		"tank":
			return evolve_tank(id, float(opt["mix"][0]), float(opt["mix"][1]))
	return "Unknown evolution."


func objective() -> String:
	var f: Dictionary = fl()
	if phase == "play" and slots_used(f) >= capacity(f) and int(f["bulb_slots"]) == 0 and int(seen["grown"]) >= 1:
		for c: Dictionary in f["plants"]:
			if is_growing_bulb(c):
				return "Bulb growing %d%%: capacity at maturity" % roundi(float(c["bulb_p"]) * 100.0)
		return "Full: evolve a grown Sprout into a Bulb (E)"
	return super.objective()
