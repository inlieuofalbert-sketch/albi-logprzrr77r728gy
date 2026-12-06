extends SceneTree
## 77.67: live build vs progression pilot, headless bots through natural descent (hands-off stability check, descend)
## into B2F. Profiles: no_purchase, mixed (early seed), damage_first, accuracy_first (pilot only: live has no accuracy).
##   godot --headless --path . -s res://tools/rt/v10/compare_runs.gd -- live|pilot out.json [seeds]
const DT := 1.0 / 60.0
const B1F_CAP := 900.0  # 15 min to clear B1F
const B2F_TIME := 300.0  # then up to 5 min on B2F

var build: String = "pilot"


func earned(s) -> float:
	return float(s.stats["food_swallowed"]) + float(s.stats["food_digested"]) + float(s.stats.get("food_garden", 0))


func try_plant(s, reserve: float) -> bool:
	var f: Dictionary = s.fl()
	if s.why_not_plant("sprout") != "" or s.food < s.price("sprout") + reserve:
		return false
	var h: Vector2 = Vector2(f["heart"])
	for ring: float in [110.0, 160.0, 210.0]:
		for k in 12:
			var p: Vector2 = h + Vector2.from_angle(k * TAU / 12.0 + ring) * ring
			if s.why_not_spot(f, p) == "" and s.plant("sprout", p) == "":
				return true
	return false


## Buy the cheapest affordable rank among ids (macro), confirming a path choice when the profile wants it.
func buy_cheapest(s, ids: Array, reserve: float, confirm: Array) -> bool:
	var best: String = ""
	var bc: float = 1e12
	for id: String in ids:
		if not s.upg.has(id):
			continue
		var k: String = String(s.buy_state(id)["kind"])
		var ok: bool = k == "ok" or (k.begins_with("confirm") and id in confirm)
		if ok and s.upgrade_cost(id) < bc and s.food - s.upgrade_cost(id) >= reserve:
			bc = s.upgrade_cost(id)
			best = id
	if best == "":
		return false
	if String(s.buy_state(best)["kind"]).begins_with("confirm"):
		return s.buy_upgrade_confirmed(best) == ""
	return s.buy_upgrade(best) == ""


## Unit upgrades: pilot paths (first Sprout -> Briar Scout primary, others -> Anchor Stem), live 77.66 rows.
func buy_micro(s, reserve: float) -> bool:
	var plants: Array = s.fl()["plants"].filter(func(c: Dictionary) -> bool: return String(c["species"]) == "sprout" and float(c["grow"]) >= 1.0)
	var best: Array = []
	var bc: float = 1e12
	for i in plants.size():
		var c: Dictionary = plants[i]
		for id: String in s.micro_ids(c):
			if build.begins_with("pilot") and id.begins_with("p_"):
				var want: String = "p_briar_scout" if i == 0 else "p_anchor_stem"
				if id != want:
					continue
			var st: Dictionary = s.micro_state(c, id)
			var k: String = st["kind"]
			if (k == "ok" or k.begins_with("confirm")) and float(st["cost"]) < bc and s.food - float(st["cost"]) >= reserve:
				bc = float(st["cost"])
				best = [c, id, k]
	if best.is_empty():
		return false
	if String(best[2]).begins_with("confirm"):
		return s.buy_micro_confirmed(int(best[0]["id"]), best[1]) == ""
	return s.buy_micro(int(best[0]["id"]), best[1]) == ""


func bot(s, prof: String, st: Dictionary) -> void:
	if s.phase != "play":
		return
	var f: Dictionary = s.fl()
	var stab: Dictionary = f["stability"]
	if not stab.is_empty() and String(stab.get("result", "")) == "":
		return  # hands off during the check
	if String(f["id"]) == "b1f" and bool(f["cleared"]) and not st["descended"]:
		if s.descend() == "":
			st["descended"] = true
			st["descend_t"] = s.t
		return
	if prof != "no_purchase" and float(s.albi["hp"]) / float(s.albi["max_hp"]) < 0.7 and s.why_not_heal() == "":
		s.nature_heal()  # every buying profile uses Nature Heal (H) like a player would
		return
	if String(f["id"]) == "b1f" and not bool(f["cleared"]) and s.can_start_stability() == "" and float(s.albi["hp"]) / float(s.albi["max_hp"]) >= 0.65 and s.t - float(st["last_check"]) >= 15.0:
		s.start_stability()
		st["last_check"] = s.t
		st["checks"] = int(st["checks"]) + 1
		return
	if prof == "no_purchase":
		return
	var reserve: float = float(s.upkeep_total()) + 1.0
	var sprouts: int = s.fl()["plants"].filter(func(c: Dictionary) -> bool: return String(c["species"]) == "sprout").size()
	match prof:
		"mixed":
			if sprouts < 1 or (sprouts < 3 and s.rank("sharpen_bite") >= 2):
				if try_plant(s, reserve if sprouts > 0 else 0.0):
					return
			var albi_ids: Array = ["sharpen_bite", "deep_core", "thicken_rind", "quick_jaws", "long_vine", "vine_capacity", "quick_pull"]
			if s.rank("sharpen_bite") >= 3 and buy_micro(s, reserve + 4.0):
				return
			buy_cheapest(s, albi_ids, reserve, [])
		"damage_first":
			if sprouts < 1 and s.rank("sharpen_bite") >= 3:
				if try_plant(s, reserve):
					return
			buy_cheapest(s, ["sharpen_bite", "quick_jaws", "serrated_teeth", "crushing_bite"], reserve, [])
		"accuracy_first":
			if sprouts < 1 and s.rank("hunters_focus") >= 10:
				if try_plant(s, reserve):
					return
			if not buy_cheapest(s, ["hunters_focus"], reserve, ["hunters_focus"]) and s.rank("hunters_focus") >= 13:
				buy_cheapest(s, ["sharpen_bite", "deep_core"], reserve, [])


func run(seed: int, prof: String) -> Dictionary:
	var s = RtSimPilot.new({}, seed) if build.begins_with("pilot") else RtSim7.new({}, seed)
	if build == "pilot_shelter":
		s.P["growth"]["shelter_seeds"] = true
	elif build == "pilot_grow90":
		for r in (s.upg["fast_germination"]["values"] as Array).size():
			s.upg["fast_germination"]["values"][r] = 90.0
		s._apply_upgrades(false)
	var st: Dictionary = {"descended": false, "descend_t": -1.0, "last_check": -99.0, "checks": 0}
	var marks: Array = []
	var first_plant: float = -1.0
	var first_mature: float = -1.0
	var dead: float = -1.0
	var tracked: Dictionary = {}  # enemy id -> {first, kind, floor}
	var ttk: Dictionary = {}  # kind -> [s]
	var end_t: float = B1F_CAP
	var b2f_start_earned: float = 0.0
	var pl_prev: Dictionary = {}
	var deaths: Array = []
	var i: int = 0
	while s.t < end_t:
		s.step(DT)
		i += 1
		if i % 30 == 0:
			bot(s, prof, st)
		var f: Dictionary = s.fl()
		var pl_now: Dictionary = {}
		for c0: Dictionary in f["plants"]:
			pl_now[int(c0["id"])] = [float(c0["grow"]), s.is_dormant(c0), String(c0["species"])]
		for pid: int in pl_prev.keys():
			if not pl_now.has(pid):
				deaths.append({"t": s.t, "grow": pl_prev[pid][0], "dormant": pl_prev[pid][1], "species": pl_prev[pid][2]})
		pl_prev = pl_now
		var alive: Dictionary = {}
		for e: Dictionary in f["enemies"]:
			alive[int(e["id"])] = true
			if not tracked.has(int(e["id"])) and float(e["hp"]) < float(e["max_hp"]):
				tracked[int(e["id"])] = {"first": s.t, "kind": String(e["kind"])}
		for id: int in tracked.keys():
			if not alive.has(id):
				var k: String = tracked[id]["kind"]
				if not ttk.has(k):
					ttk[k] = []
				ttk[k].append(s.t - float(tracked[id]["first"]))
				tracked.erase(id)
		if first_plant < 0.0 and int(s.stats.get("planted", 0)) > 0 or (first_plant < 0.0 and f["plants"].size() > 0):
			first_plant = s.t
		if first_mature < 0.0:
			for c: Dictionary in f["plants"]:
				if String(c["species"]) == "sprout" and float(c["grow"]) >= 1.0:
					first_mature = s.t
		if st["descended"] and end_t == B1F_CAP:
			end_t = s.t + B2F_TIME
			b2f_start_earned = earned(s)
		if s.phase != "play":
			dead = s.t
			break
		if i % 3600 == 0:
			marks.append({"t": int(round(s.t)), "gross": earned(s), "spent": float(s.stats["food_spent"]), "bank": s.food, "floor": String(f["id"]), "albi_hp": float(s.albi["hp"]), "plants": f["plants"].size()})
	var med: Dictionary = {}
	for k2: String in ttk:
		var a: Array = ttk[k2]
		a.sort()
		med[k2] = {"n": a.size(), "median": a[a.size() / 2], "mean": a.reduce(func(x, y): return x + y, 0.0) / a.size()}
	var out: Dictionary = {"build": build, "seed": seed, "profile": prof, "marks": marks, "first_plant": first_plant, "first_mature": first_mature,
			"cleared_b1f": st["descended"], "descend_t": st["descend_t"], "checks": st["checks"], "dead_t": dead, "end_t": s.t,
			"gross": earned(s), "spent": float(s.stats["food_spent"]), "b2f_gross": earned(s) - b2f_start_earned if st["descended"] else 0.0,
			"b2f_minutes": (s.t - float(st["descend_t"])) / 60.0 if st["descended"] else 0.0, "ttk": med,
			"ranks": s.ranks.duplicate(), "plants_lost": int(s.stats.get("plants_lost", 0)), "deaths": deaths, "planted": int(s.seen.get("planted", 0)) if s.seen.has("planted") else -1}
	if build.begins_with("pilot"):
		out["first_fork"] = s.first_fork_t
		out["first_spec"] = s.first_spec_t
		out["rolls"] = int(s.stats["rolls"])
		out["dodges"] = int(s.stats["dodges"])
		out["max_miss_streak"] = int(s.stats["max_miss_streak"])
		out["open_release"] = [s.stats.get("open_release_t", -1.0), s.stats.get("open_release_why", "")]
	return out


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	build = args[0] if args.size() > 0 else "pilot"
	var path: String = args[1] if args.size() > 1 else "/tmp/compare_%s.json" % build
	var seeds: Array = [11, 22, 33, 101, 202, 303]
	if args.size() > 2:
		seeds = Array(args[2].split(",")).map(func(x: String) -> int: return int(x))
	var profs: Array = ["no_purchase", "mixed", "damage_first"] + (["accuracy_first"] if build == "pilot" else [])
	if build in ["pilot_shelter", "pilot_grow90"]:
		profs = ["mixed", "damage_first"]
	var out: Array = []
	for p: String in profs:
		for sd: int in seeds:
			var r: Dictionary = run(sd, p)
			out.append(r)
			print("%s %s %d cleared=%s descend=%.0f dead=%.0f gross=%.0f spent=%.0f plant=%.0f mature=%.0f lost=%d checks=%d" % [build, p, sd, r["cleared_b1f"], r["descend_t"], r["dead_t"], r["gross"], r["spent"], r["first_plant"], r["first_mature"], r["plants_lost"], r["checks"]])
	var fa := FileAccess.open(path, FileAccess.WRITE)
	fa.store_string(JSON.stringify(out, " "))
	quit()
