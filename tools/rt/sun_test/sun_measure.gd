extends SceneTree
## Hunting vs passive sunlight income (isolated sunlight test, experimental numbers). Headless.
## Same seeds and prey for every strategy; B1F only, 240 s, the trial is never started.
## Writes the table to user://sun_measure.json.
const DT: float = 1.0 / 30.0
const SECS: float = 240.0
const SPOTS: Array[Vector2] = [Vector2(-190, 40), Vector2(190, 60), Vector2(0, 230), Vector2(-150, 240), Vector2(160, 250)]
var report: Array = []


func defenders(g: RtSim) -> int:
	var n: int = 0
	for c: Dictionary in g.fl()["plants"]:
		if c["species"] == "spitter" or c["species"] == "gulper":
			n += 1
	return n


func offspring(g: RtSim) -> bool:
	var f: Dictionary = g.fl()
	var n: int = defenders(g)
	if n >= SPOTS.size():
		return false
	var sp: String = "gulper" if n == 1 else "spitter"
	if g.food < g.price(sp):
		return false
	for o: Vector2 in SPOTS:  # first free legal spot (Sunfans may occupy some)
		if g.why_not_spot(f, f["heart"] + o) == "":
			return g.plant(sp, f["heart"] + o) == ""
	return false


## Build sunfans up to n: near patches A and C first; the far patch B needs the bridge (a plain Sprout).
func suns(g: RtSim, n: int) -> bool:
	var f: Dictionary = g.fl()
	var pats: Array = g.cfg["sunlight"]["patches"]["b1f"]
	var spots: Array = [Vector2(pats[0]["pos"][0], pats[0]["pos"][1]), Vector2(pats[2]["pos"][0], pats[2]["pos"][1]), Vector2(1160, 760), Vector2(pats[1]["pos"][0], pats[1]["pos"][1])]
	var want: Array = spots.slice(0, n + (1 if n >= 3 else 0))
	for c: Dictionary in f["plants"]:
		if c["species"] == "sprout" and float(c["grow"]) >= 1.0 and g.why_not_evolve(c) == "":
			g.evolve(int(c["id"]))
			return true
	for p: Vector2 in want:
		var have: bool = false
		for c: Dictionary in f["plants"]:
			if (c["pos"] as Vector2).distance_to(p) < 1.0:
				have = true
		if not have:
			if g.food >= g.price("sprout"):
				g.plant("sprout", p)
			return true  # still building the sunlight garden: save for it
	return false


func feed_albi(g: RtSim) -> void:
	var what: String = "bite" if int(g.albi["bite"]) <= int(g.albi["rind"]) else "rind"
	if g.food >= g.price(what):
		g.upgrade_albi(what)


func policy(name: String) -> Callable:
	match name:
		"none":
			return Callable()
		"offspring":
			return func(g: RtSim) -> void: offspring(g)
		"sun1_then_offspring", "sun2_then_offspring", "sun3_then_offspring":
			var n: int = int(name.substr(3, 1))
			return func(g: RtSim) -> void:
				if not suns(g, n):
					offspring(g)
		"offspring2_then_sun3":
			return func(g: RtSim) -> void:
				if defenders(g) < 2:
					offspring(g)
				elif not suns(g, 3):
					offspring(g)
		"sun3_only_bank":  # the "waiting" strategy: build 3 Sunfans, then spend nothing
			return func(g: RtSim) -> void: suns(g, 3)
		"sun3_then_albi":
			return func(g: RtSim) -> void:
				if not suns(g, 3):
					feed_albi(g)
	return Callable()


func _init() -> void:
	var names: Array = ["none", "offspring", "sun1_then_offspring", "sun2_then_offspring", "sun3_then_offspring", "offspring2_then_sun3", "sun3_only_bank", "sun3_then_albi"]
	for name: String in names:
		for seed: int in [3, 5, 8, 11, 13]:
			var g := RtSim.new({}, seed)
			g.enable_sun_test()
			var pol: Callable = policy(name)
			var k: float = 0.0
			var ticks: int = 0
			var stalls: float = 0.0
			var minute: Array = []
			var last: Dictionary = {"sun": 0.0, "hunt": 0.0}
			var first_sun_t: float = -1.0
			while k < SECS and g.phase == "play":
				if pol.is_valid():
					pol.call(g)
				g.step(DT)
				k += DT
				ticks += 1
				if g.fl()["wave_state"] == "wave" and g.fl()["queue"].is_empty():
					stalls += DT  # wave fully spawned but not cleared yet
				if first_sun_t < 0.0 and float(g.stats.get("food_sun", 0.0)) > 0.0:
					first_sun_t = g.t
				if ticks % 1800 == 0:
					var hunt: float = float(g.stats["food_swallowed"]) + float(g.stats["food_digested"])
					var sun: float = float(g.stats.get("food_sun", 0.0))
					minute.append([snappedf(hunt - last["hunt"], 0.1), snappedf(sun - last["sun"], 0.1)])
					last = {"sun": sun, "hunt": hunt}
			var hunt_t: float = float(g.stats["food_swallowed"]) + float(g.stats["food_digested"])
			var sunfans: int = g.fl()["plants"].filter(func(c: Dictionary) -> bool: return c["species"] == "sunfan").size()
			report.append({"strategy": name, "seed": seed, "alive_s": snappedf(g.t, 1.0), "survived": g.phase == "play", "waves": g.fl()["waves_cleared"],
					"reached_albi": g.stats["reached_albi"], "albi_hp": snappedf(float(g.albi["hp"]), 0.1), "hunt": snappedf(hunt_t, 0.1),
					"swallowed": snappedf(float(g.stats["food_swallowed"]), 0.1), "digested": snappedf(float(g.stats["food_digested"]), 0.1),
					"sun": snappedf(float(g.stats.get("food_sun", 0.0)), 0.1), "spent": g.stats["food_spent"], "bank": snappedf(g.food, 0.1),
					"sunfans": sunfans, "defenders": defenders(g), "first_sun_t": snappedf(first_sun_t, 0.1), "per_minute_hunt_sun": minute,
					"plants_lost": g.stats["plants_lost"], "kills": g.stats["kills"], "uncleared_wave_s": snappedf(stalls, 1.0), "enemies_left": g.fl()["enemies"].size()})
	var fa := FileAccess.open("user://sun_measure.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(report, " "))
	print("written ", ProjectSettings.globalize_path("user://sun_measure.json"))
	quit()
