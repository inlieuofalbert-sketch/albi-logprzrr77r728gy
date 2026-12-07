extends SceneTree
## 77.70 full-run bots, B1F -> B4F by the real rules (hands-off stability check, descend), headless.
##   godot --headless --path . -s res://tools/rt/v11/run_bot.gd -- <config> <profile> <out.json> [seeds]
## config:  base   = 77.69 rules (single upkeep queue, no starter seed, Rivet Runners from minute 0)
##          new    = 77.70 rules (per-floor upkeep, starter seed, Rivet Runners from 120 s)
##          g45    = new + 45 s Sproutlings with a Young stage at 27 s (half damage)
## profile: plant_first  = a Sprout is the first purchase on every floor (the starter seed when there is one)
##          damage_first = Sharpen Bite 3 before the first Sprout
## after the opening both play the same: keep Sharpen Bite at 2 + floor depth, fill and replace plant slots,
## then unit ranks, then other Albi ranks.
## Both use Nature Heal under 70% HP outside a check and start a check when allowed at >= 65% HP (15 s apart).
## Bots don't evolve plants (evolution is paid in Sun / Dungeon energy); every plant is a Common Sprout.
const DT := 1.0 / 30.0
const FLOOR_CAP := 720.0  # 12 min per floor, then the run stops
const ORDER := ["b1f", "b2f", "b3f", "b4f"]

var config := "new"
var profile := "plant_first"


func earned(s: RtSim7) -> float:
	return float(s.stats["food_swallowed"]) + float(s.stats["food_digested"]) + float(s.stats.get("food_garden", 0.0))


func apply_config(s: RtSim7) -> void:
	if config == "base":
		s.cfg["upkeep"]["per_floor"] = false
		s.cfg["starter_seed"]["enabled"] = false
		for r: Array in s.cfg["arrivals"]["b4f"]["mix"]:
			if String(r[0]) == "rivet_roach":
				r[1] = 0.0
	if config == "g45":
		s.cfg["growth_stages"]["grow_mult"] = 45.0 / 8.0
		s.cfg["growth_stages"]["young_at"] = 0.6
		s._apply_upgrades(false)


func try_plant(s: RtSim7, reserve: float) -> bool:
	var f: Dictionary = s.fl()
	if s.why_not_plant("sprout") != "" or s.food < s.price("sprout") + (0.0 if s.has_free_seed() else reserve):
		return false
	var h: Vector2 = Vector2(f["heart"])
	for ring: float in [150.0, 210.0, 270.0]:
		for k in 12:
			var p: Vector2 = h + Vector2.from_angle(k * TAU / 12.0 + ring) * Vector2(ring, ring * 0.6)
			if s.why_not_spot(f, p) == "" and s.plant("sprout", p) == "":
				return true
	return false


func buy_cheapest(s: RtSim7, ids: Array, reserve: float) -> bool:
	var best: String = ""
	var bc: float = 1e12
	for id: String in ids:
		if not s.upg.has(id):
			continue
		if String(s.buy_state(id)["kind"]) == "ok" and s.upgrade_cost(id) < bc and s.food - s.upgrade_cost(id) >= reserve:
			bc = s.upgrade_cost(id)
			best = id
	return best != "" and s.buy_upgrade(best) == ""


func buy_micro(s: RtSim7, reserve: float) -> bool:
	var best: Array = []
	var bc: float = 1e12
	for c: Dictionary in s.fl()["plants"]:
		if String(c["species"]) != "sprout" or float(c["grow"]) < 1.0:
			continue
		for id: String in s.micro_ids(c):
			var st: Dictionary = s.micro_state(c, id)
			if String(st["kind"]) == "ok" and float(st["cost"]) < bc and s.food - float(st["cost"]) >= reserve:
				bc = float(st["cost"])
				best = [c, id]
	return not best.is_empty() and s.buy_micro(int(best[0]["id"]), best[1]) == ""


func bot(s: RtSim7, st: Dictionary) -> void:
	var f: Dictionary = s.fl()
	var stab: Dictionary = f["stability"]
	if not stab.is_empty() and String(stab.get("result", "")) == "":
		return
	if bool(f["cleared"]) and s.next_floor_id() != "":
		s.descend()
		return
	if float(s.albi["hp"]) / float(s.albi["max_hp"]) < 0.7 and s.why_not_heal() == "":
		s.nature_heal()
		return
	if not bool(f["cleared"]) and s.can_start_stability() == "" and float(s.albi["hp"]) / float(s.albi["max_hp"]) >= 0.65 and s.t - float(st["last_check"]) >= 15.0:
		s.start_stability()
		st["last_check"] = s.t
		return
	var reserve: float = float(s.upkeep_total()) + 1.0
	var sprouts: int = f["plants"].size()
	var albi_ids: Array = ["sharpen_bite", "deep_core", "thicken_rind", "quick_jaws", "long_vine", "vine_capacity", "quick_pull", "keen_eye"]
	# opening: plant_first buys a Sprout before anything else; damage_first buys Sharpen Bite 3 first
	if profile == "damage_first" and s.rank("sharpen_bite") < 3 and not (s.has_free_seed() and sprouts == 0):
		buy_cheapest(s, ["sharpen_bite", "quick_jaws"], 0.0)
		return
	if sprouts == 0 and try_plant(s, 0.0):
		return
	# then the same balanced play for both: keep Albi's bite a step ahead of the floor, fill / replace plant slots,
	# then unit ranks, then anything else for Albi
	var depth: int = ORDER.find(String(f["id"]))
	if s.rank("sharpen_bite") < 2 + depth and buy_cheapest(s, ["sharpen_bite"], reserve):
		return
	if sprouts < s.capacity(f) and try_plant(s, reserve):
		return
	if buy_micro(s, reserve + 4.0):
		return
	buy_cheapest(s, albi_ids + ["steady_aim"], reserve)


func one(seed: int) -> Dictionary:
	var s := RtSim7.new({}, seed)
	apply_config(s)
	var st: Dictionary = {"last_check": -99.0}
	var floors: Dictionary = {}
	var cur_id: String = ""
	var fr: Dictionary = {}
	var grow_of: Dictionary = {}  # plant id -> last grow seen
	var floor_of: Dictionary = {}
	var nsteps: int = int(FLOOR_CAP * 4.0 / DT)
	var dead_t: float = -1.0
	for i in nsteps:
		var f: Dictionary = s.fl()
		if String(f["id"]) != cur_id:
			cur_id = String(f["id"])
			fr = {"enter_t": s.t, "clear_t": -1.0, "checks": 0, "fails": [], "earned0": earned(s), "spent0": float(s.stats["food_spent"]), "upk0": int(s.stats["upkeep_paid"]), "upkeep3": null,
					"net3": null, "gross3": null, "seed_id": -1, "seed_matured": false, "seed_alive_at_clear": false, "seed_lost_young": false,
					"pre_mature_losses": 0, "losses": 0, "first_plant_hit_t": -1.0, "first_check_t": -1.0, "first_plant_id": -1,
					"first_heavy": "", "sluice_before_120": false, "kinds_seen": {}}
			floors[cur_id] = fr
		var ev0: int = s.events.size()
		if i % 3 == 0:
			var stab0: Dictionary = f["stability"]
			var was_running: bool = not stab0.is_empty() and String(stab0.get("result", "")) == ""
			bot(s, st)
			var stab1: Dictionary = s.fl()["stability"]
			if not was_running and not stab1.is_empty() and String(stab1.get("result", "")) == "" and s.fl() == f:
				fr["checks"] = int(fr["checks"]) + 1
				if float(fr["first_check_t"]) < 0.0:
					fr["first_check_t"] = s.t - float(fr["enter_t"])
		s.step(DT)
		var at: float = s.t - float(fr["enter_t"])
		for c: Dictionary in s.fl()["plants"]:
			grow_of[int(c["id"])] = float(c["grow"])
			floor_of[int(c["id"])] = String(s.fl()["id"])
			if bool(c.get("starter_seed", false)) and int(fr["seed_id"]) < 0:
				fr["seed_id"] = int(c["id"])
			if int(fr["first_plant_id"]) < 0:
				fr["first_plant_id"] = int(c["id"])
			if int(c["id"]) == int(fr["seed_id"]) and float(c["grow"]) >= 1.0:
				fr["seed_matured"] = true
		for e: Dictionary in s.fl()["enemies"]:
			var k: String = String(e["kind"])
			if not (fr["kinds_seen"] as Dictionary).has(k):
				fr["kinds_seen"][k] = snappedf(at, 0.1)
				if String(fr["first_heavy"]) == "" and (k == "sluice_beetle" or k == "rivet_roach"):
					fr["first_heavy"] = k
				if k == "sluice_beetle" and at < 120.0:
					fr["sluice_before_120"] = true
		for k2 in range(ev0, s.events.size()):
			var ev: Dictionary = s.events[k2]
			var fx: String = String(ev["fx"])
			if fx == "plant_dead" and String(ev.get("floor", "")) == cur_id:
				fr["losses"] = int(fr["losses"]) + 1
				if float(grow_of.get(int(ev["id"]), 1.0)) < 1.0:
					fr["pre_mature_losses"] = int(fr["pre_mature_losses"]) + 1
				if int(ev["id"]) == int(fr["seed_id"]) and not bool(fr["seed_matured"]):
					fr["seed_lost_young"] = true
			elif (fx == "plant_bite" or fx.begins_with("strike") or fx == "shot") and int(ev.get("id", -1)) == int(fr["first_plant_id"]) and float(fr["first_plant_hit_t"]) < 0.0:
				fr["first_plant_hit_t"] = snappedf(at, 0.1)
			elif fx == "stability_done":
				if bool(ev.get("ok", false)):
					fr["clear_t"] = snappedf(at, 0.1)
					var seed_alive: bool = false
					for c2: Dictionary in s.fl()["plants"]:
						if int(c2["id"]) == int(fr["seed_id"]):
							seed_alive = true
					fr["seed_alive_at_clear"] = seed_alive
				else:
					(fr["fails"] as Array).append(String(ev.get("why", "?")))
		if s.events.size() > 3000:
			s.events.clear()
		# net Morsels in the 3 minutes after arriving on a floor (the window keeps running if the bot descends again)
		for wid: String in floors:
			var w: Dictionary = floors[wid]
			if w["net3"] == null and s.t - float(w["enter_t"]) >= 180.0:
				w["gross3"] = snappedf(earned(s) - float(w["earned0"]), 0.1)
				w["net3"] = snappedf(earned(s) - float(w["earned0"]) - (float(s.stats["food_spent"]) - float(w["spent0"])), 0.1)
				w["upkeep3"] = int(s.stats["upkeep_paid"]) - int(w["upk0"])
		if s.phase != "play":
			dead_t = s.t
			break
		if at >= FLOOR_CAP and not bool(s.fl()["cleared"]):
			break
		if String(s.fl()["id"]) == "b4f" and bool(s.fl()["cleared"]):
			break
	for id: String in floors:
		(floors[id] as Dictionary).erase("earned0")
		(floors[id] as Dictionary).erase("spent0")
		(floors[id] as Dictionary).erase("upk0")
	var reached: String = String(s.fl()["id"])
	var res: Dictionary = {"config": config, "profile": profile, "seed": seed, "dead_t": dead_t, "reached": reached, "cleared_last": bool(s.fl()["cleared"]), "floors": floors, "t": s.t}
	var line: Array = []
	for id2: String in ORDER:
		if floors.has(id2):
			var q: Dictionary = floors[id2]
			line.append("%s clear=%.0f checks=%d fails=%d net3=%s seed=%s" % [id2, float(q["clear_t"]), int(q["checks"]), (q["fails"] as Array).size(), str(q["net3"]), ("young-lost" if bool(q["seed_lost_young"]) else ("matured" if bool(q["seed_matured"]) else ("-" if int(q["seed_id"]) < 0 else "growing")))])
	print("%s %s %d dead=%.0f | %s" % [config, profile, seed, dead_t, " | ".join(line)])
	return res


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	config = a[0]
	profile = a[1]
	var out: String = a[2]
	var seeds: Array = [11, 22, 33, 101, 202, 303]
	if a.size() > 3:
		seeds = []
		for x: String in a[3].split(","):
			seeds.append(int(x))
	var all: Array = []
	for sd: int in seeds:
		all.append(one(sd))
	var fo := FileAccess.open(out, FileAccess.WRITE)
	fo.store_string(JSON.stringify(all, " "))
	quit()
