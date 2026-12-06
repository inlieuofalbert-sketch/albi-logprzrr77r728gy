extends SceneTree
## 77.67 pilot phase B: measured kill times and miss streaks at equal spend (Cheap curve, both paths).
## One Needle (or Albi) against a stream of still targets, one at a time; real sim (shots, rolls, cooldowns, whole HP).
##   godot --headless --path . -s res://tools/rt/v10/equal_spend.gd   -> docs/rt/v10/equal_spend.json
const DT := 1.0 / 60.0
const KILLS := 150


func setup(seed: int) -> RtSimPilot:
	var s := RtSimPilot.new({}, seed)
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["hold_first"] = false
	f["next_arrival"] = 1e12
	s.albi["hp"] = 1e9
	s.albi["max_hp"] = 1e9
	s.food = 1e9
	return s


func buy_path(s: RtSimPilot, c: Dictionary, id: String, n: int) -> void:
	while s.micro_rank(c, id) < n:
		var k: String = s.micro_state(c, id)["kind"]
		if k.begins_with("confirm"):
			s.buy_micro_confirmed(int(c["id"]), id)
		else:
			s.buy_micro(int(c["id"]), id)


func buy_macro(s: RtSimPilot, id: String, n: int) -> void:
	while s.rank(id) < n:
		if String(s.buy_state(id)["kind"]).begins_with("confirm"):
			s.buy_upgrade_confirmed(id)
		else:
			s.buy_upgrade(id)


## Duel: spawn one still target at a time; time from the first attack roll at it to its death.
func duel(s: RtSimPilot, who: String, kind: String, dodge: float, evasive: bool, hp: float, at: Vector2) -> Dictionary:
	var ttk: Array = []
	var landed: int = 0
	var rolls0: int = s.roll_log.size()
	var t_cap: float = s.t + KILLS * 20.0
	while ttk.size() < KILLS and s.t < t_cap:
		var e: Dictionary = s.spawn_at(kind, at)
		e["dodge_override"] = dodge
		e["evasive_override"] = evasive
		e["hp"] = hp
		e["max_hp"] = hp
		e["speed"] = 0.0
		e["aware"] = true
		var first: float = -1.0
		var n0: int = s.roll_log.size()
		while s.fl()["enemies"].has(e) and s.t < t_cap:
			s.step(DT)
			if first < 0.0 and s.roll_log.size() > n0:
				first = float(s.roll_log[n0]["t"])
		if first >= 0.0:
			ttk.append(s.t - first)
		for b: Dictionary in s.fl()["bodies"].duplicate():
			s.fl()["bodies"].erase(b)
	var rl: Array = s.roll_log.slice(rolls0)
	var mine: Array = rl.filter(func(x: Dictionary) -> bool: return String(x["who"]) == who)
	var streak: int = 0
	var worst: int = 0
	for x: Dictionary in mine:
		if bool(x["hit"]):
			landed += 1
			streak = 0
		else:
			streak += 1
			worst = maxi(worst, streak)
	ttk.sort()
	var mean: float = 0.0
	for v: float in ttk:
		mean += v
	mean /= maxf(1.0, ttk.size())
	return {"kills": ttk.size(), "mean_ttk": mean, "median_ttk": ttk[ttk.size() / 2] if not ttk.is_empty() else -1.0,
			"p90_ttk": ttk[int(ttk.size() * 0.9)] if not ttk.is_empty() else -1.0, "rolls": mine.size(),
			"hit_rate": float(landed) / maxf(1.0, mine.size()), "worst_miss_streak": worst}


func _initialize() -> void:
	var out: Array = []
	var targets: Array = [["rat", 0.05, false, 3.0], ["roach", 0.20, true, 3.0], ["drain_beetle", 0.03, false, 6.0], ["stress (35% evasive)", 0.35, true, 3.0]]
	# Needle: same Morsels on Deadeye (accuracy) or Pin Cushion (damage + rate). Cheap curve: 57 = R10, 109 = R15, 266 = R25
	for rk: int in [10, 15, 25]:
		for path: String in ["p_pin_cushion", "p_deadeye"]:
			for tg: Array in targets:
				var s: RtSimPilot = setup(700 + rk)
				s.albi["reach"] = 0.0
				s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-160, 40))
				var c: Dictionary = s.fl()["plants"][-1]
				c["grow"] = 1.0
				s._become(s.fl(), c, "needle")
				c["evolve_left"] = 0.0
				s.step(2.0)
				buy_path(s, c, path, rk)
				var spent: int = s.curve_total("Cheap", rk)
				var r: Dictionary = duel(s, "p%d" % int(c["id"]), String(tg[0]).get_slice(" ", 0) if String(tg[0]).begins_with("stress") == false else "roach", float(tg[1]), bool(tg[2]), float(tg[3]), Vector2(c["pos"]) + Vector2(220, 0))
				r["unit"] = "Needle"
				r["path"] = path
				r["rank"] = rk
				r["morsels"] = spent
				r["target"] = tg[0]
				out.append(r)
				print(r)
	# Albi: same Morsels on Sharpen Bite (anchored live ranks, then long curve) or Hunter's Focus (Cheap)
	for budget: int in [25, 57, 109]:
		for track: String in ["sharpen_bite", "hunters_focus"]:
			for tg2: Array in targets:
				var s2: RtSimPilot = setup(900 + budget)
				var spent2: int = 0
				while true:
					var cst: int = s2.upgrade_cost(track)
					if spent2 + cst > budget or s2.rank(track) >= 100:
						break
					spent2 += cst
					buy_macro(s2, track, s2.rank(track) + 1)
				var r2: Dictionary = duel(s2, "albi", String(tg2[0]).get_slice(" ", 0) if not String(tg2[0]).begins_with("stress") else "roach", float(tg2[1]), bool(tg2[2]), float(tg2[3]), Vector2(s2.fl()["heart"]) + Vector2(70, 0))
				r2["unit"] = "Albi"
				r2["path"] = track
				r2["rank"] = s2.rank(track)
				r2["morsels"] = spent2
				r2["target"] = tg2[0]
				out.append(r2)
				print(r2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/rt/v10"))
	var fa := FileAccess.open("res://docs/rt/v10/equal_spend.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(out, " "))
	quit()
