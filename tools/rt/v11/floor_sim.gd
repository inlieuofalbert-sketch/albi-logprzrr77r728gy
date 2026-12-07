extends SceneTree
## 77.69 B3F / B4F colony sim (headless): three carried colonies from ChatGPT's playtest plan meet each floor's
## arrival plan for 10 active minutes, hands-off except an automatic stability attempt each minute from minute 4.
## Light play outside a check: Nature Heal under 60% HP (REPLANT=1 also replants Sprouts up to 3).
## Reports who leaks where (damage to Albi and to plants by mob kind), plants lost, dodges, income, and when the
## hands-off check first passes.
##   godot --headless --path . -s res://tools/rt/v11/floor_sim.gd -- <out.json> [seeds]
const DT := 1.0 / 30.0
const COLONIES := {
	"A_hookrib_accuracy": {"plants": [["tank_hook", Vector2(-150, 30)], ["needle", Vector2(150, 30)], ["sprout", Vector2(0, 120)]],
			"ranks": {"steady_aim": 6, "keen_eye": 3}},
	"B_padwall_damage": {"plants": [["tank_pads", Vector2(-150, 30)], ["needle", Vector2(150, 30)], ["needle", Vector2(0, 120)]],
			"ranks": {"sharpen_bite": 4}},
	"C_thornjaw_cover": {"plants": [["tank_jaws", Vector2(-150, 30)], ["wide_maw", Vector2(150, 30)], ["sprout", Vector2(0, 120)]],
			"ranks": {}},
}
const BASE_RANKS := {"sharpen_bite": 3, "deep_core": 3, "thicken_rind": 1, "vine_capacity": 2, "digestion_speed": 2, "long_vine": 3}


func earned(s: RtSim7) -> float:
	return float(s.stats["food_swallowed"]) + float(s.stats["food_digested"]) + float(s.stats.get("food_garden", 0.0))


var replant_on: bool = false


func one(fid: String, col: String, seed: int) -> Dictionary:
	var s := RtSim7.new({}, seed)
	var c: Dictionary = COLONIES[col]
	for id: String in BASE_RANKS:
		s.ranks[id] = int(BASE_RANKS[id])
	for id2: String in c["ranks"]:
		s.ranks[id2] = int(c["ranks"][id2])
	s._apply_upgrades(false)
	s.albi["hp"] = float(s.albi["max_hp"])
	s.debug_goto_floor(fid)
	s.seen["meals"] = 2
	var f: Dictionary = s.fl()
	for pl: Array in c["plants"]:
		s.food += 100
		s.plant("sprout", Vector2(f["heart"]) + (pl[1] as Vector2))
		var p: Dictionary = f["plants"][-1]
		p["grow"] = 1.0
		if String(pl[0]) != "sprout":
			s._become(f, p, String(pl[0]))
			p["evolve_left"] = 0.0
		p["hp"] = float(p["max_hp"])
	s.food = 30.0
	var e0: float = earned(s)
	var dmg_albi: Dictionary = {}
	var dmg_plant: Dictionary = {}
	var lost: Array = []
	var marks: Array = []
	var pass_t: float = -1.0
	var tries: int = 0
	var dead_t: float = -1.0
	var r0: int = int(s.stats["rolls"])
	var d0: int = int(s.stats["dodges"])
	var arrivals: Dictionary = {}
	var heals: int = 0
	var replants: int = 0
	var seen_ids: Dictionary = {}
	var nsteps: int = int(600.0 / DT)
	for i in nsteps:
		var ev0: int = s.events.size()
		s.step(DT)
		for k in range(ev0, s.events.size()):
			var ev: Dictionary = s.events[k]
			match String(ev["fx"]):
				"hit_albi":
					dmg_albi[String(ev.get("kind", "?"))] = int(dmg_albi.get(String(ev.get("kind", "?")), 0)) + 1
				"hit_plant":
					if String(ev.get("floor", fid)) == fid:
						dmg_plant[String(ev.get("kind", "?"))] = int(dmg_plant.get(String(ev.get("kind", "?")), 0)) + 1
				"plant_dead":
					if String(ev.get("floor", fid)) == fid:
						lost.append({"t": snappedf(s.t, 0.1), "species": String(ev.get("species", ""))})
		if s.events.size() > 4000:
			s.events.clear()
		for e: Dictionary in f["enemies"]:
			if not seen_ids.has(int(e["id"])):
				seen_ids[int(e["id"])] = true
				arrivals[String(e["kind"])] = int(arrivals.get(String(e["kind"]), 0)) + 1
		if s.phase != "play":
			dead_t = float(f["active_t"])
			break
		var at: float = float(f["active_t"])
		# light upkeep play outside a running check: Nature Heal under 60% HP, replant up to 3 plants
		var running: bool = not f["stability"].is_empty() and String(f["stability"].get("result", "")) == ""
		if not running and i % 15 == 0:
			if float(s.albi["hp"]) < 0.6 * float(s.albi["max_hp"]) and s.why_not_heal() == "":
				s.nature_heal()
				heals += 1
			if replant_on and f["plants"].size() < 3 and s.food >= s.price("sprout") + 4.0:
				var ang: float = float(i % 7) * 0.9
				if s.plant("sprout", Vector2(f["heart"]) + Vector2(cos(ang) * 140.0, 40.0 + sin(ang) * 60.0)) == "":
					replants += 1
		if pass_t < 0.0 and at >= 240.0 and int(at / 60.0) != int((at - DT) / 60.0):
			if s.start_stability() == "":
				tries += 1
		if pass_t < 0.0 and bool(f["cleared"]):
			pass_t = at
		if int(at) % 60 == 0 and int(at / 60.0) != int((at - DT) / 60.0):
			marks.append({"min": int(at / 60.0), "albi_hp": snappedf(float(s.albi["hp"]), 0.1), "plants": f["plants"].size(), "gross": snappedf(earned(s) - e0, 0.1), "alive": f["enemies"].size()})
	var res: Dictionary = {"floor": fid, "colony": col, "seed": seed, "dead_t": dead_t, "pass_t": pass_t, "tries": tries,
			"plants_lost": lost.size(), "lost": lost, "dmg_albi": dmg_albi, "dmg_plant": dmg_plant, "arrivals": arrivals,
			"gross": snappedf(earned(s) - e0, 0.1), "spent": float(s.stats["food_spent"]),
			"heals": heals, "replants": replants, "rolls": int(s.stats["rolls"]) - r0, "dodges": int(s.stats["dodges"]) - d0, "max_miss_streak": int(s.stats["max_miss_streak"]),
			"marks": marks}
	print("%s %s %d heals=%d replants=%d pass=%.0f tries=%d dead=%.0f lost=%d gross=%.0f dodge=%d/%d albi_hits=%s plant_hits=%s" % [fid, col, seed, heals, replants, pass_t, tries, dead_t, lost.size(), float(res["gross"]), int(res["dodges"]), int(res["rolls"]), str(dmg_albi), str(dmg_plant)])
	return res


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = a[0] if a.size() > 0 else "res://docs/rt/v11/floor_sim.json"
	var seeds: Array = [11, 22, 33]
	replant_on = OS.get_environment("REPLANT") == "1"
	if a.size() > 1:
		seeds = []
		for x: String in a[1].split(","):
			seeds.append(int(x))
	var all: Array = []
	for fid: String in ["b2f", "b3f", "b4f"]:
		for col: String in COLONIES:
			for sd: int in seeds:
				all.append(one(fid, col, sd))
	var fo := FileAccess.open(out, FileAccess.WRITE)
	fo.store_string(JSON.stringify(all, " "))
	quit()
