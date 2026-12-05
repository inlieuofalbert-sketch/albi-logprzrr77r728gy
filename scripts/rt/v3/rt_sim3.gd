class_name RtSim3
extends RtSim2
## Redesign v3: the 77.34 upgrade grid on top of RtSim2 (continuous encounters, floors, Heartbud).
##  - upgrades: 25 tiles (ui/upgrade_grid/grid_data.json for layout, data/rt_upgrades_v1.json for live
##    ranks, Morsel costs and effects). A tile with live=false never spends.
##  - Morsels are the existing prey income (sim var `food`): the same single payout point as before, at the
##    confirmed swallow. Each corpse pays once (paid_ids guard), across interruption and save/load.
##  - feeding is split into simulation phases: pull -> mouth entry -> chew -> gulp -> confirmed swallow
##    (payout), then a separate simulation-owned digestion cooldown before the next corpse can be claimed.
##    Long Vine: corpse-grab reach (bite reach unchanged). Quick Pull: pull time. Quick Chew: chew only.
##  - interim Mage Mana + Nature Heal (not in the live build before; placeholder rules in balance v3).

const DATA_V3: String = "res://data/rt_balance_v3.json"
const UPG_PATH: String = "res://data/rt_upgrades_v1.json"
const GRID_PATH: String = "res://ui/upgrade_grid/grid_data.json"

var ranks: Dictionary = {}
var upg: Dictionary = {}
var grid: Dictionary = {}
var meal: Dictionary = {}  # {id, phase, left, kind}
var digest_left: float = 0.0
var mage_mana: float = 0.0
var heal_cd: float = 0.0
var cfg0: Dictionary = {}  # unmodified balance (upgrades are re-applied from it)
var feed_log: Array = []  # {t, what, id} phase transitions, for checks


func _init(balance: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	upg = _load(UPG_PATH)
	grid = _load(GRID_PATH)
	for id: String in tile_ids():
		ranks[id] = 0
	super._init(balance if not balance.is_empty() else _load(DATA_V3), seed, inherited)
	cfg0 = cfg.duplicate(true)
	mage_mana = float(cfg["mage"]["mana_start"])
	seen["dewcup"] = false
	seen["bulb"] = false
	if inherited.has("ranks"):
		for id: String in inherited["ranks"]:
			if ranks.has(id):
				ranks[id] = int(inherited["ranks"][id])
	_apply_upgrades(false)


func _apply_hive(h: Dictionary) -> void:
	super._apply_hive(h)  # banked sunlight / dungeon energy / water and the message; ranks are applied after


func hive_snapshot() -> Dictionary:
	var h: Dictionary = super.hive_snapshot()
	h["ranks"] = ranks.duplicate()
	return h


func tile_ids() -> Array:
	var out: Array = []
	for tab: String in ["Hunt", "Hold", "Grow"]:
		for n: Dictionary in grid[tab]:
			out.append(n["id"])
	return out


func tile(id: String) -> Dictionary:
	for tab: String in ["Hunt", "Hold", "Grow"]:
		for n: Dictionary in grid[tab]:
			if n["id"] == id:
				return n
	return {}


func rank(id: String) -> int:
	return int(ranks.get(id, 0))


# ======================= upgrades =======================

func upgrade_cost(id: String) -> int:
	var c: Array = upg[id]["costs"]
	return int(c[mini(rank(id), c.size() - 1)])


func sheet(id: String, r: int) -> float:
	var v: Array = upg[id]["values"]
	return float(v[clampi(r, 0, v.size() - 1)])


func unlocked(req: String) -> bool:
	match req:
		"suncabbage":
			return bool(seen["suncabbage"])
		"water_gatherer":
			return bool(seen["dewcup"])
		"nursery_bulb":
			return bool(seen["bulb"])
	return rank(req) > 0


## "" = can buy now; otherwise the reason (kind is "pending" | "owned" | "locked" | "unaffordable" | "gone").
func buy_state(id: String) -> Dictionary:
	var u: Dictionary = upg[id]
	if not bool(u["live"]):
		return {"kind": "pending", "why": String(u["why"])}
	if rank(id) >= int(u["max"]):
		return {"kind": "owned", "why": "Maxed (rank %d)." % rank(id)}
	var missing: PackedStringArray = []
	for req: String in tile(id)["requires"]:
		if not unlocked(req):
			missing.append(String(upg["_unlocks"].get(req, "Needs %s." % String(tile(req).get("label", req)))))
	if not missing.is_empty():
		return {"kind": "locked", "why": " ".join(missing)}
	if phase != "play":
		return {"kind": "gone", "why": "Albi is gone."}
	if food < upgrade_cost(id):
		return {"kind": "unaffordable", "why": "Needs %d Morsels (have %d)." % [upgrade_cost(id), floori(food)]}
	return {"kind": "ok", "why": ""}


func buy_upgrade(id: String) -> String:
	var st: Dictionary = buy_state(id)
	if st["kind"] != "ok":
		return String(st["why"])
	var cost: int = upgrade_cost(id)
	_command(fl())
	_spend(cost)
	ranks[id] = rank(id) + 1
	stats["upgrades_bought"] = int(stats.get("upgrades_bought", 0)) + 1
	_apply_upgrades(true, id)
	events.append({"fx": "upgrade", "id": id, "rank": rank(id), "cost": cost})
	say("%s rank %d (%d Morsels)." % [String(tile(id)["label"]), rank(id), cost])
	return ""


## Current and next-rank effect text for a tile.
func effect_text(id: String, at_rank: int = -1) -> String:
	var r: int = rank(id) if at_rank < 0 else at_rank
	var u: Dictionary = upg[id]
	if not bool(u["live"]):
		return "-"
	var v: Variant = _effect_value(id, r)
	if id == "heart_scent":
		v = r + 1  # the sheet's rating
	return String(u["fmt"]) % v


func _effect_value(id: String, r: int) -> Variant:
	var a0: Dictionary = cfg0["albi"]
	var v: float = sheet(id, r)
	match id:
		"long_vine":
			return int(float(a0["reach"]) + 4.0 * (v - sheet(id, 0)))
		"quick_chew":
			return chew_ticks_for(r) / 60.0
		"quick_pull":
			return float(cfg0["feed"]["pull_ticks"]) * sheet(id, 0) / v / 60.0
		"sharpen_bite":
			return float(a0["damage"]) + (v - sheet(id, 0))
		"quick_jaws":
			return float(a0["cooldown"]) * v
		"serrated_teeth":
			return int(v)
		"crushing_bite":
			return v
		"thicken_rind", "bristle_rind", "tough_petals", "heart_scent":
			return int(v) - 1 if id == "heart_scent" else int(v)
		"seal_wounds":
			return v
		"deep_core":
			return int(round(float(a0["hp"]) * v / 100.0))
		"fast_germination":
			return v
		"spore_attractor", "root_reach", "feeder_roots", "sap_channels", "cupped_leaves", "deep_graft", "quick_nursery":
			match id:
				"sap_channels":
					return float(cfg0["plants"]["suncabbage"]["sun_rate"]) * v / 100.0
				"cupped_leaves":
					return float(cfg0["plants"]["dewcup"]["scoop_every"]) * 100.0 / v
				"deep_graft":
					return float(cfg0["graft"]["duration"]) * v / 100.0
				"quick_nursery":
					return float(cfg0["plants"]["bulb"]["grow_time"]) * v / 100.0
			return int(v)
	return 0


## Re-derive every upgraded number from the unmodified balance (so save/load and replant can't drift).
func _apply_upgrades(on_buy: bool, bought: String = "") -> void:
	if cfg0.is_empty():
		return
	var a0: Dictionary = cfg0["albi"]
	albi["damage"] = float(_effect_value("sharpen_bite", rank("sharpen_bite")))
	albi["cooldown"] = float(_effect_value("quick_jaws", rank("quick_jaws")))
	albi["bite"] = rank("sharpen_bite")
	albi["rind"] = rank("deep_core")
	var mx: float = float(_effect_value("deep_core", rank("deep_core")))
	albi["max_hp"] = mx  # current HP is preserved at purchase (sheet guardrail)
	albi["hp"] = minf(float(albi["hp"]), mx)
	aggro_level = rank("heart_scent")  # sheet rating = rank + 1; the live aggro level is the rank
	albi["aggro"] = aggro_level
	var rr: float = float(_effect_value("root_reach", rank("root_reach"))) / 100.0
	cfg["creep"]["heart_radius"] = float(cfg0["creep"]["heart_radius"]) * rr
	cfg["creep"]["plant_radius"] = float(cfg0["creep"]["plant_radius"]) * rr
	cfg["graft"]["duration"] = float(_effect_value("deep_graft", rank("deep_graft")))
	cfg["plants"]["sprout"]["grow_time"] = float(_effect_value("fast_germination", rank("fast_germination")))
	cfg["plants"]["bulb"]["grow_time"] = float(_effect_value("quick_nursery", rank("quick_nursery")))
	cfg["plants"]["suncabbage"]["sun_rate"] = float(_effect_value("sap_channels", rank("sap_channels")))
	cfg["plants"]["dewcup"]["scoop_every"] = float(_effect_value("cupped_leaves", rank("cupped_leaves")))


## Retired v2 cells (Bite / Rind / Aggro) now live in the grid; keep the old entry points honest.
func upgrade_albi(what: String) -> String:
	match what:
		"bite":
			return buy_upgrade("sharpen_bite")
		"rind":
			return buy_upgrade("deep_core")
		"aggro":
			return buy_upgrade("heart_scent")
	return "Unknown upgrade."


func grab_reach() -> float:
	return float(_effect_value("long_vine", rank("long_vine")))


func chew_ticks_for(quick_chew_rank: int) -> int:
	var fc: Dictionary = cfg0["feed"] if not cfg0.is_empty() else cfg["feed"]
	return int(fc["chew_cycle_ticks"]) * maxi(1, int(fc["chew_cycles"]) - quick_chew_rank)


func pull_ticks() -> int:
	return maxi(8, int(round(float(cfg["feed"]["pull_ticks"]) * sheet("quick_pull", 0) / sheet("quick_pull", rank("quick_pull")))))


func phase_ticks(ph: String) -> int:
	var fc: Dictionary = cfg["feed"]
	match ph:
		"pull":
			return pull_ticks()
		"entry":
			return int(fc["entry_ticks"])
		"chew":
			return chew_ticks_for(rank("quick_chew"))
		"gulp":
			return int(fc["gulp_ticks"])
	return 0


# ======================= feeding phases =======================

func _albi_act(f: Dictionary, dt: float) -> void:
	albi["timer"] = maxf(0.0, float(albi["timer"]) - dt)
	digest_left = maxf(0.0, digest_left - dt)
	var heart: Vector2 = f["heart"]
	var e: Dictionary = _nearest_enemy(f, heart, float(albi["reach"]))  # bite reach: unchanged by Long Vine
	if not e.is_empty():
		albi["target"] = e["id"]
		if albi["timer"] <= 0.0:
			albi["timer"] = float(albi["cooldown"])
			stats["albi_bites"] += 1
			events.append({"fx": "albi_bite", "pos": e["pos"]})
			_engage(f)
			var dmg: float = float(albi["damage"])
			var cc: float = float(_effect_value("serrated_teeth", rank("serrated_teeth"))) / 100.0  # crit x from Crushing Bite (sheet base 1.5)
			if cc > 0.0 and rng.randf() < cc:
				dmg *= float(_effect_value("crushing_bite", rank("crushing_bite")))
				stats["crits"] = int(stats.get("crits", 0)) + 1
				events.append({"fx": "crit", "pos": e["pos"]})
			var was: bool = f["enemies"].has(e)
			_hurt(f, e, dmg, "albi")
			if was and not f["enemies"].has(e):
				stats["albi_kills"] += 1
		return  # a bite holds the meal where it is (the feed shows a hold)
	albi["target"] = -1
	if meal.is_empty():
		if digest_left > 0.0:
			return
		var b: Dictionary = _nearest_body(f, heart, grab_reach())
		if b.is_empty():
			return
		b["claimed"] = true
		meal = {"id": int(b["id"]), "phase": "pull", "tick": 0, "kind": b["kind"], "dist": heart.distance_to(b["pos"])}
		albi["swallowing"] = int(b["id"])
		albi["swallow_left"] = 1.0
		feed_log.append({"t": t, "what": "claim", "id": meal["id"], "dist": meal["dist"]})
		events.append({"fx": "swallow_start", "pos": b["pos"], "who": "albi"})
		return
	var body: Dictionary = _body_by_id(f, int(meal["id"]))
	if body.is_empty():
		feed_log.append({"t": t, "what": "cancel", "id": meal["id"]})
		meal = {}
		albi["swallowing"] = -1
		return
	meal["tick"] = int(meal["tick"]) + 1
	if int(meal["tick"]) < phase_ticks(String(meal["phase"])):
		return
	match String(meal["phase"]):
		"pull":
			_meal_phase("entry")
		"entry":
			_meal_phase("chew")
		"chew":
			_meal_phase("gulp")
		"gulp":
			# confirmed swallow: the single payout point (unchanged from v2), then digestion starts
			meal = {}
			albi["swallowing"] = -1
			_pay_swallow(f, body, float(cfg["albi"]["swallow_mult"]), 0.0, "albi")
			digest_left = float(cfg["feed"]["digest_time"])
			seen["meals"] = int(seen["meals"]) + 1
			feed_log.append({"t": t, "what": "swallow", "id": int(body["id"])})
			events.append({"fx": "digest_start", "time": digest_left})


func _meal_phase(ph: String) -> void:
	meal["phase"] = ph
	meal["tick"] = 0
	feed_log.append({"t": t, "what": ph, "id": meal["id"]})
	events.append({"fx": "meal_phase", "phase": ph, "id": meal["id"]})


func feed_frame() -> int:
	## Feed-runtime position for the current meal (presentation read-out; -17 .. 54).
	if meal.is_empty():
		return -999
	var k: int = int(meal["tick"])
	match String(meal["phase"]):
		"pull":
			return -17 + int(floor(float(k) * 65.0 / float(pull_ticks()) + 0.0001))
		"entry":
			return 48 + k
		"chew":
			return 51
		"gulp":
			return 52 + k
	return -17


func descend() -> String:
	var why: String = super.descend()
	if why == "":
		meal = {}
		digest_left = 0.0
	return why


# ======================= defence and other upgrade effects =======================

func _albi_damage_from(f: Dictionary, e: Dictionary) -> float:
	var d: float = float(e["damage"])
	var block: float = float(_effect_value("thicken_rind", rank("thicken_rind")))
	if block > 0.0:
		d = maxf(minf(d, float(upg["thicken_rind"]["min_damage"])), d - block)  # clamp to at least 1 (sheet)
	var br: float = float(_effect_value("bristle_rind", rank("bristle_rind")))
	if br > 0.0 and f["enemies"].has(e):
		_hurt(f, e, br, "albi")  # one retaliation per landed hit, never recursive
	return d


func _heartbud_damage_from(f: Dictionary, e: Dictionary) -> float:
	var d: float = float(e["damage"])
	var hb: Dictionary = f["heartbud"]
	var block: float = float(_effect_value("tough_petals", rank("tough_petals")))
	if block > 0.0 and t - float(hb.get("last_hit", -99.0)) >= float(upg["tough_petals"]["quiet"]):
		d = maxf(0.0, d - block)
	hb["last_hit"] = t
	return d


func _pay(b: Dictionary, amount: float, how: String) -> void:
	if how == "digest":
		amount *= float(_effect_value("feeder_roots", rank("feeder_roots"))) / 100.0
	super._pay(b, amount, how)


func arrival_params(f: Dictionary) -> Dictionary:
	var p: Dictionary = super.arrival_params(f)
	if f == fl():
		p["interval"] = float(p["interval"]) * 100.0 / float(_effect_value("spore_attractor", rank("spore_attractor")))
	return p


func step(dt: float) -> void:
	if phase == "play":
		mage_mana = minf(float(cfg["mage"]["mana_max"]), mage_mana + float(cfg["mage"]["mana_regen"]) * dt)
		heal_cd = maxf(0.0, heal_cd - dt)
		var rg: float = float(_effect_value("seal_wounds", rank("seal_wounds")))
		if rg > 0.0 and float(albi["hp"]) > 0.0:
			albi["hp"] = minf(float(albi["max_hp"]), float(albi["hp"]) + rg * dt)
	super.step(dt)


func plant(species: String, p: Vector2, source: String = "buy") -> String:
	var why: String = super.plant(species, p, source)
	if why == "" and species == "bulb":
		seen["bulb"] = true
	return why


func evolve_branch(id: int, br: String) -> String:
	var why: String = super.evolve_branch(id, br)
	if why == "" and br == "dewcup":
		seen["dewcup"] = true
	return why


# ======================= interim Mage Mana / Nature Heal =======================

func nature_heal() -> String:
	var m: Dictionary = cfg["mage"]
	if phase != "play":
		return "Albi is gone."
	if mage_mana < float(m["heal_cost"]):
		return "Not enough Mage Mana (%d needed)." % int(m["heal_cost"])
	if heal_cd > 0.0:
		return "Nature Heal recharging (%.1f s)." % heal_cd
	if float(albi["hp"]) >= float(albi["max_hp"]):
		return "Albi is already at full health."
	_command(fl())
	mage_mana -= float(m["heal_cost"])
	heal_cd = float(m["heal_cooldown"])
	albi["hp"] = minf(float(albi["max_hp"]), float(albi["hp"]) + float(m["heal_hp"]))
	events.append({"fx": "nature_heal"})
	say("The Mage channels Nature Heal (%d Mage Mana): Albi mends." % int(m["heal_cost"]))
	return ""


# ======================= save / load =======================

func save_state() -> Dictionary:
	var s: Dictionary = super.save_state()
	s["v"] = 3
	s["ranks"] = ranks.duplicate()
	s["meal"] = meal.duplicate()
	s["digest_left"] = digest_left
	s["mage_mana"] = mage_mana
	s["heal_cd"] = heal_cd
	return s


func load_state(s: Dictionary) -> void:
	super.load_state(s)
	ranks = (s.get("ranks", {}) as Dictionary).duplicate()
	meal = (s.get("meal", {}) as Dictionary).duplicate()
	digest_left = float(s.get("digest_left", 0.0))
	mage_mana = float(s.get("mage_mana", 0.0))
	heal_cd = float(s.get("heal_cd", 0.0))
	var hp: float = float(albi["hp"])
	_apply_upgrades(false)
	albi["hp"] = minf(hp, float(albi["max_hp"]))


func objective() -> String:
	if phase == "play" and fl()["id"] == "b1f" and int(seen["meals"]) >= 1 and rank("long_vine") == 0 and food >= upgrade_cost("long_vine") and int(seen["planted"]) >= 1:
		return "Try Long Vine in Upgrades (U)"
	return super.objective()
