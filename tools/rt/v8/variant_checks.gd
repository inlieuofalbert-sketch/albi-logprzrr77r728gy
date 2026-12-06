extends SceneTree
## 77.65 rat / roach variants in playable B1F (EcoGame_v7, default FieldHud).
##  D  data: rows / weights / seed in data/rt_balance_v7.json; suggested mix ~ half standard, rest even
##  R  stable seed: same run seed -> same looks for the same spawns; another seed differs; the gameplay RNG streams
##     (spawn kinds, sides, intervals) are the same with variants on or off
##  S  effective stats per variant (only the listed multiplier changes; cooldown, radius, rewards unchanged), the
##     measured walk speed and bite timing, and the hits-to-kill / hits-to-break table (rounding report)
##  J  the Jaws' heavy-first pick still treats a Sturdier rat as a small rat
##  L  live B1F wave: arrivals run for real; every enemy keeps its look all wave long, through walk / attack / hurt,
##     into its corpse, the rootvine's drag and Albi's mouth; tint + stretch are what gets drawn
##  P  save / load keeps looks, stats and the seed
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/variant_checks.gd

var g: Node
var ok := 0
var bad := 0
var out_dir: String = "res://docs/rt/v8/variant_captures"
var report: Array = []


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	report.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func note(s: String) -> void:
	print("   " + s)
	report.append("   " + s)


func _initialize() -> void:
	OS.set_environment("RT_SEED", "31")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)
	_run.call_deferred()


func s7() -> RtSim7:
	return g.sim


func frames(n: int) -> void:
	for i in n:
		await process_frame


func approx(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func rows(kind: String) -> Array:
	return s7().look_rows(kind)


func shot(name: String, center: Vector2, half: Vector2 = Vector2(260, 140)) -> void:
	await frames(2)
	var img: Image = root.get_viewport().get_texture().get_image()
	var c: Vector2 = (g.get_canvas_transform() * center) / Vector2(1920, 1080) * Vector2(img.get_size())
	var rect := Rect2i(Vector2i(c - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop: Image = img.get_region(rect)
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
	crop.save_png(ProjectSettings.globalize_path(out_dir + "/" + name + ".png"))


func clear_floor() -> void:
	var s: RtSim7 = s7()
	for c: Dictionary in s.fl()["plants"].duplicate():
		s.fl()["plants"].erase(c)
	s.fl()["enemies"].clear()
	s.fl()["bodies"].clear()
	s.fl()["shots"].clear()
	s.fetches.clear()
	s.meal = {}
	s.albi["swallowing"] = -1
	s.albi["target"] = -1
	s.digest_left = 0.0
	g.fx.clear()
	s.events.clear()


func _run() -> void:
	await frames(4)
	g.idles.wait = 1e9
	_data_checks()
	_seed_checks()
	_stat_checks()
	_jaws_check()
	await _staged_lineup()
	await _pixel_checks()
	await _live_wave()
	_save_check()
	var fa := FileAccess.open(ProjectSettings.globalize_path("res://docs/rt/v8/variant_checks_result.txt"), FileAccess.WRITE)
	fa.store_string("\n".join(report) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)


# ---------------- D ----------------

func _data_checks() -> void:
	var s: RtSim7 = s7()
	var vc: Dictionary = s.cfg["vermin_variants"]
	var want: Dictionary = {"rat": [["Sewer Brown", "Standard"], ["Rustback", "Sturdier"], ["Slate", "Faster"], ["Dustcoat", "Stronger"]],
			"roach": [["Sewer Red", "Standard"], ["Amber Shell", "Sturdier"], ["Soot Shell", "Faster"], ["Copper Shell", "Stronger"]]}
	for k: String in want:
		var got: Array = rows(k).map(func(r: Dictionary) -> Array: return [r["name"], r["trait"]])
		check(got == want[k], "%s variants come from data in the brief's order %s" % [k, str(got)])
		for i in 4:
			var p: Dictionary = VerminLooks.profile(k, i)
			check(String(p["name"]) == String(want[k][i][0]), "%s row %d matches the pack's appearance profile (%s)" % [k, i, p["name"]])
	check(rows("drain_rat").is_empty() and rows("drain_beetle").is_empty(), "drain rat / drain beetle have no variants (not in the brief)")
	# suggested mix
	var n: int = 6000
	for k: String in ["rat", "roach"]:
		var cnt: Array = [0, 0, 0, 0]
		for i in n:
			cnt[s.look_index(k, "b1f", i)] += 1
		var fr: Array = cnt.map(func(x: int) -> float: return float(x) / n)
		check(absf(fr[0] - 0.5) < 0.03 and absf(fr[1] - 1.0 / 6) < 0.02 and absf(fr[2] - 1.0 / 6) < 0.02 and absf(fr[3] - 1.0 / 6) < 0.02,
				"%s mix over %d spawns: %.1f%% / %.1f%% / %.1f%% / %.1f%% (weights %s)" % [k, n, fr[0] * 100, fr[1] * 100, fr[2] * 100, fr[3] * 100, str(vc["weights"])])


# ---------------- R ----------------

func _bare_wave(seed: int, enabled: bool, secs: float) -> Array:
	var bal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RtSim7.DATA_V7))
	bal["vermin_variants"]["enabled"] = enabled
	var s := RtSim7.new(bal, seed)
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["hold_first"] = false
	var seen: Dictionary = {}
	var out: Array = []
	for i in int(secs * 60.0):
		s.albi["hp"] = 999.0
		s.step(1.0 / 60.0)
		for e: Dictionary in f["enemies"]:
			if not seen.has(int(e["id"])):
				seen[int(e["id"])] = true
				out.append({"kind": e["kind"], "look": int(e.get("look", -1)), "max_hp": float(e["max_hp"]), "speed": float(e["speed"]), "t": snappedf(s.t, 0.01)})
	return out


func _seed_checks() -> void:
	var a: Array = _bare_wave(5, true, 120.0)
	var b: Array = _bare_wave(5, true, 120.0)
	var c: Array = _bare_wave(6, true, 120.0)
	var off: Array = _bare_wave(5, false, 120.0)
	check(a.size() >= 12 and a == b, "same run seed -> the same %d arrivals with the same looks and stats" % a.size())
	check(a.map(func(x: Dictionary) -> int: return x["look"]) != c.map(func(x: Dictionary) -> int: return x["look"]), "another run seed gives another set of looks")
	var k_on: Array = a.slice(0, 6).map(func(x: Dictionary) -> Array: return [x["kind"], x["t"]])
	var k_off: Array = off.slice(0, 6).map(func(x: Dictionary) -> Array: return [x["kind"], x["t"]])
	check(k_on == k_off, "the gameplay RNG stream is untouched: first arrivals' kinds and times match variants off %s" % str(k_on))
	note("seed 5 looks: " + ", ".join(a.map(func(x: Dictionary) -> String: return "%s:%s" % [x["kind"], rows(x["kind"])[x["look"]]["name"]])))


# ---------------- S ----------------

func _hits(hp: float, dmg: float) -> int:
	var n: int = 0
	while hp > 0.0 and n < 1000:
		hp -= dmg
		n += 1
	return n


func _stat_checks() -> void:
	var s: RtSim7 = s7()
	clear_floor()
	var heart: Vector2 = s.fl()["heart"]
	note("effective stats (base B1F stats x the row's multiplier):")
	note("  %-6s %-13s %-9s %8s %8s %8s %8s %8s %6s %7s" % ["kind", "look", "trait", "max HP", "speed", "damage", "cooldown", "radius", "swallow", "digest"])
	for k: String in ["rat", "roach"]:
		var base: Dictionary = s.cfg["prey"][k]
		for i in 4:
			var r: Dictionary = rows(k)[i]
			var e: Dictionary = s.spawn_at(k, heart + Vector2(-500, 200), i)
			var ok_hp: bool = approx(float(e["max_hp"]), float(base["hp"]) * float(r["hp_mult"])) and approx(float(e["hp"]), float(e["max_hp"]))
			var ok_sp: bool = approx(float(e["speed"]), float(base["speed"]) * float(r["speed_mult"]))
			var ok_dm: bool = approx(float(e["damage"]), float(base["damage"]) * float(r["damage_mult"]))
			var same: bool = approx(float(e["cooldown"]), float(base["cooldown"])) and approx(float(e["radius"]), float(base["radius"]))
			var b: Dictionary = s._kill(s.fl(), e, "test")
			var rew: bool = approx(float(b["swallow"]), float(base["swallow"])) and approx(float(b["digest"]), float(base["digest"])) and int(b.get("look", -1)) == i
			var changed: int = int(not approx(float(r["hp_mult"]), 1.0)) + int(not approx(float(r["speed_mult"]), 1.0)) + int(not approx(float(r["damage_mult"]), 1.0))
			check(ok_hp and ok_sp and ok_dm and same and rew and changed == (0 if i == 0 else 1), "%s %s: only its listed modifier applies; cooldown, radius, rewards unchanged" % [k, r["name"]])
			note("  %-6s %-13s %-9s %8.2f %8.1f %8.2f %8.2f %8.0f %6.0f %7.0f" % [k, r["name"], r["trait"], e["max_hp"], e["speed"], e["damage"], e["cooldown"], e["radius"], b["swallow"], b["digest"]])
	clear_floor()
	# rounding: the sim keeps HP / damage as floats (no rounding); kills happen at hp <= 0, so whole hits decide
	var srcs: Dictionary = {"Albi bite": float(s.cfg["albi"]["damage"])}
	for sp: String in ["sprout", "tank", "tank_pads", "tank_hook", "tank_jaws", "needle", "wide_maw"]:
		srcs[sp] = float(s.cfg["plants"][sp]["damage"])
	note("hits to kill (HP 3 -> 3.36 for Sturdier); the game subtracts floats and kills at <= 0:")
	for nm: String in srcs:
		var d: float = srcs[nm]
		var h0: int = _hits(3.0, d)
		var h1: int = _hits(3.0 * 1.12, d)
		var tag: String = "same (+12% erased)" if h1 == h0 else "+%d%% hits (bigger than +12%%)" % roundi((float(h1) / h0 - 1.0) * 100.0)
		note("  %-10s dmg %.2f: %d -> %d  %s" % [nm, d, h0, h1, tag])
	# the same through the sim's own _hurt, for Albi's bite
	var e1: Dictionary = s.spawn_at("rat", heart + Vector2(-500, 200), 1)
	var n1: int = 0
	while s.fl()["enemies"].has(e1) and n1 < 20:
		s._hurt(s.fl(), e1, float(s.cfg["albi"]["damage"]), "test")
		n1 += 1
	check(n1 == _hits(3.36, float(s.cfg["albi"]["damage"])), "the sim's own damage path agrees: a Rustback takes %d Albi bites" % n1)
	clear_floor()
	note("hits to break (enemy damage 1.0 -> 1.1 for Stronger); Albi / plants keep float HP too:")
	var tgts: Dictionary = {"Albi": float(s.cfg["albi"]["hp"])}
	for sp2: String in ["sprout", "needle", "wide_maw", "bulb", "tank", "tank_jaws", "tank_hook", "tank_pads"]:
		tgts[sp2] = float(s.cfg["plants"][sp2]["hp"])
	for nm2: String in tgts:
		var hp: float = tgts[nm2]
		var a0: int = _hits(hp, 1.0)
		var a1: int = _hits(hp, 1.1)
		note("  %-10s HP %4.0f: %2d -> %2d bites  %s" % [nm2, hp, a0, a1, "same (+10% erased)" if a0 == a1 else "%d%% fewer" % roundi((1.0 - float(a1) / a0) * 100.0)])


# ---------------- J ----------------

func _jaws_check() -> void:
	var s: RtSim7 = s7()
	clear_floor()
	var heart: Vector2 = s.fl()["heart"]
	s.food = 300.0
	s.plant("sprout", heart + Vector2(250, 60))
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	s._become(s.fl(), c, "tank_jaws")
	c["evolve_left"] = 0.0
	var std: Dictionary = s.spawn_at("rat", Vector2(c["pos"]) + Vector2(60, 0), 0)
	var tough: Dictionary = s.spawn_at("rat", Vector2(c["pos"]) + Vector2(-50, 0), 1)
	std["pos"] = Vector2(c["pos"]) + Vector2(40, 0)
	tough["pos"] = Vector2(c["pos"]) + Vector2(-40, 0)
	std["speed"] = 0.0
	tough["speed"] = 0.0
	var end: Dictionary = s.plant_ends(c)[0]
	c["timers"][0] = 0.5
	s._melee(s.fl(), c, 0, end, 1.0)
	check(int(c["targets"][0]) == int(std["id"]), "Jaws' heavy-first pick uses species HP: a Rustback (3.36 HP) is still a small rat (picked #%d, standard #%d)" % [int(c["targets"][0]), int(std["id"])])
	clear_floor()


# ---------------- staged lineup + feeding close-ups ----------------

func _staged_lineup() -> void:
	var s: RtSim7 = s7()
	clear_floor()
	g.paused = true
	var heart: Vector2 = s.fl()["heart"]
	for k: String in ["rat", "roach"]:
		for i in 4:
			var e: Dictionary = s.spawn_at(k, heart + Vector2(-330 + i * 220, -230 if k == "rat" else 260), i)
			e["speed"] = 0.0
			e["aware"] = false
			e["wander"] = false
	for i in 3:
		g.sim_tick()
	for e: Dictionary in s.fl()["enemies"]:
		var want: Color = g._enemy_tint(String(e["kind"])) * VerminLooks.tint(String(e["kind"]), int(e["look"]))
		var xf: Transform2D = g._enemy_sprite(e)["xf"]
		var sc := Vector2(xf.x.length(), xf.y.length())
		var st: Dictionary = g.vermin.st.get(int(e["id"]), {})
		var face: Vector2 = (st["v"] as Vector2) if (st["v"] as Vector2).length() > 0.05 else VerminLooks.row_vec(int(st["dir"]))
		check(g._enemy_mod(e) == want and sc.is_equal_approx(VerminLooks.stretch(String(e["kind"]), int(e["look"]), face)),
				"%s %s draws with its tint %s and stretch %s" % [e["kind"], rows(e["kind"])[int(e["look"])]["name"], want, sc])
	await shot("1_lineup_rats_top_roaches_bottom", heart + Vector2(0, 15), Vector2(300, 170))
	clear_floor()


# ---------------- drawn pixels: the same spot and frame, standard look vs each variant ----------------

func grab() -> Image:
	await frames(3)
	return root.get_viewport().get_texture().get_image()


## Pixels inside `half` (screen px of the 960x540 capture) around ground point `at` that differ between two
## captures: [count, mean colour before, mean colour after].
func diff(a: Image, b: Image, at: Vector2, half: Vector2) -> Array:
	var c: Vector2 = (g.get_canvas_transform() * g.P(at)) / Vector2(1920, 1080) * Vector2(a.get_size())
	var n: int = 0
	var m0 := Color(0, 0, 0, 0)
	var m1 := Color(0, 0, 0, 0)
	for y in range(int(c.y - half.y), int(c.y + half.y)):
		for x in range(int(c.x - half.x), int(c.x + half.x)):
			if x < 0 or y < 0 or x >= a.get_width() or y >= a.get_height():
				continue
			var p0: Color = a.get_pixel(x, y)
			var p1: Color = b.get_pixel(x, y)
			if absf(p0.r - p1.r) + absf(p0.g - p1.g) + absf(p0.b - p1.b) > 0.02:
				n += 1
				m0 += p0
				m1 += p1
	return [n, m0 / maxf(1, n), m1 / maxf(1, n)]


## Mean colour of the prey-coloured pixels (fur / shell: warm, not Albi's green, not his pink petals or cheeks)
## around ground point `at`: [count, mean]. A variant's stretch changes the count; its tint moves the mean.
func prey_px(img: Image, at: Vector2, half: Vector2) -> Array:
	var c: Vector2 = (g.get_canvas_transform() * g.P(at)) / Vector2(1920, 1080) * Vector2(img.get_size())
	var n: int = 0
	var m := Color(0, 0, 0, 0)
	for y in range(int(c.y - half.y), int(c.y + half.y)):
		for x in range(int(c.x - half.x), int(c.x + half.x)):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var p: Color = img.get_pixel(x, y)
			if p.r > p.g + 0.06 and p.r > p.b + 0.06 and p.g >= p.b - 0.01:
				n += 1
				m += p
	return [n, m / maxf(1, n)]


## Per-channel median of after / before over pixels that are prey-coloured in both captures (the overlap of the
## standard and the stretched sprite): how the variant recoloured the same spot of fur / shell.
func ratio(a: Image, b: Image, at: Vector2, half: Vector2, ref: Image = null) -> Array:
	var c: Vector2 = (g.get_canvas_transform() * g.P(at)) / Vector2(1920, 1080) * Vector2(a.get_size())
	var rs: Array = [[], [], []]
	for y in range(int(c.y - half.y), int(c.y + half.y)):
		for x in range(int(c.x - half.x), int(c.x + half.x)):
			if x < 0 or y < 0 or x >= a.get_width() or y >= a.get_height():
				continue
			var p0: Color = a.get_pixel(x, y)
			var p1: Color = b.get_pixel(x, y)
			if ref != null and not ref.get_pixel(x, y).is_equal_approx(p0):
				continue  # animated this frame (vine leaves, dust): not a stable pixel to compare
			var prey0: bool = p0.r > p0.g + 0.06 and p0.r > p0.b + 0.06 and p0.g >= p0.b - 0.01
			var prey1: bool = p1.r > p1.g + 0.04 and p1.r > p1.b + 0.04
			if prey0 and prey1 and p0.g > 0.05 and p0.b > 0.05:
				rs[0].append(p1.r / p0.r)
				rs[1].append(p1.g / p0.g)
				rs[2].append(p1.b / p0.b)
	var med: Array = []
	for ch in 3:
		var arr: Array = rs[ch]
		arr.sort()
		med.append(float(arr[arr.size() / 2]) if not arr.is_empty() else 1.0)
	return [rs[0].size(), Color(med[0], med[1], med[2])]


## The recolouring follows the tint: each channel the profile moves by more than 5% moves the same way (a channel
## that is already near full brightness can only stay).
func follows_ratio(r: Array, tint: Color) -> bool:
	if int(r[0]) < 15:
		return false
	var m: Color = r[1]
	for ch in 3:
		var t: float = [tint.r, tint.g, tint.b][ch]
		var v: float = [m.r, m.g, m.b][ch]
		if t > 1.05 and v < 1.01:
			return false
		if t < 0.95 and v > 0.99:
			return false
	return true


## Does the drawn change follow the tint? Every channel the profile moves by more than 5% moves the same way.
func follows(d: Array, tint: Color) -> bool:
	if int(d[0]) < 20:
		return false
	var a: Color = d[1]
	var b: Color = d[2]
	for ch in 3:
		var t: float = [tint.r, tint.g, tint.b][ch]
		var dv: float = [b.r - a.r, b.g - a.g, b.b - a.b][ch]
		if t > 1.05 and dv <= 0.0:
			return false
		if t < 0.95 and dv >= 0.0:
			return false
	return true


func _centre(img: Image, at: Vector2) -> Vector2:
	var c: Vector2 = (g.get_canvas_transform() * g.P(at)) / Vector2(1920, 1080) * Vector2(img.get_size())
	var sum := Vector2.ZERO
	var n: int = 0
	for y in range(int(c.y - 22), int(c.y + 22)):
		for x in range(int(c.x - 30), int(c.x + 30)):
			var p: Color = img.get_pixel(x, y)
			if p.r > p.g + 0.06 and p.r > p.b + 0.06:
				sum += Vector2(x, y)
				n += 1
	return sum / maxf(1, n)


func _c(c: Color) -> String:
	return "(%.2f %.2f %.2f)" % [c.r, c.g, c.b]


func _pixel_checks() -> void:
	var s: RtSim7 = s7()
	var heart: Vector2 = s.fl()["heart"]
	g.paused = true
	for k: String in ["rat", "roach"]:
		# living: one enemy, same spot / facing, look switched between captures
		clear_floor()
		var at: Vector2 = heart + Vector2(-420, 230)
		var e: Dictionary = s.spawn_at(k, at, 0)
		e["speed"] = 0.0
		e["aware"] = false
		e["wander"] = false
		for i in 3:
			g.sim_tick()
		var base: Image = await grab()
		for i in range(1, 4):
			e["look"] = i
			var d: Array = diff(base, await grab(), at, Vector2(40, 45))
			var tint: Color = VerminLooks.tint(k, i)
			check(follows(d, tint), "%s %s on screen: %d px change, mean %s -> %s follows its tint %s" % [k, rows(k)[i]["name"], d[0], _c(d[1]), _c(d[2]), tint])
		clear_floor()
	# corpse, roach collapse, rootvine drag and Albi's mouth: one real kill and feed; at each moment the same frame
	# is drawn with the standard look and then with the variant's (switched in place while paused). Colour is
	# measured with the stretch off (same pixels); the stretch is checked on its own below.
	VerminLooks.tint_only = true
	for k2: String in ["rat", "roach"]:
		clear_floor()
		s.albi["hp"] = float(s.albi["max_hp"])
		var at2: Vector2 = heart + Vector2(-200, 40)
		var e2: Dictionary = s.spawn_at(k2, at2, 0)
		e2["speed"] = 0.0
		e2["aware"] = false
		e2["wander"] = false
		for i in 2:
			g.sim_tick()
		# the kill goes through the same presentation update a real step uses (snapshot -> sim -> vermin view),
		# so the roach plays its collapse
		var before: Dictionary = g.vermin.snapshot(s.fl())
		var n0: int = s.events.size()
		s._hurt(s.fl(), e2, 99.0, "test")
		g.vermin.update(s.fl(), before, s.events.slice(n0), g.P, 1.0 / 60.0, s.t)
		var b: Dictionary = s.fl()["bodies"][-1]
		s.digest_left = 99.0  # the mouth waits until the corpse has been looked at
		note("   %s killed: collapse clip %s" % [k2, g.vermin.deaths.has(int(b["id"]))])
		var done: Dictionary = {}
		var local_t: int = -1
		for t in 60 * 8:
			g.sim_tick()
			var moment: String = ""
			var where: Vector2 = b["pos"]
			var half := Vector2(28, 20)
			if not done.has("corpse") and t >= 2 and not g.vermin.deaths.has(int(b["id"])):
				moment = "corpse"
			elif not done.has("collapse") and g.vermin.deaths.has(int(b["id"])) and t == 8:
				moment = "roach collapse"
			elif not done.has("drag") and not s.meal.is_empty() and String(s.meal["phase"]) == "drag" and float(s.meal["drag"]) > 0.3:
				moment = "rootvine drag"
			if not s.meal.is_empty() and String(s.meal["phase"]) == "local" and local_t < 0:
				local_t = t
			if not done.has("mouth") and local_t >= 0 and t == local_t + 4:
				moment = "mouth"
				where = heart + Vector2(-110, 10)
				half = Vector2(45, 35)
			if moment == "":
				if done.has("corpse"):
					s.digest_left = minf(s.digest_left, 0.0) if s.digest_left > 50.0 else s.digest_left
				continue
			done[moment.split(" ")[-1]] = true
			if moment == "corpse":
				note("   corpse moment t=%d: meal %s, dp %.3f, sock %s, fetches %d" % [t, str(s.meal.get("phase", "-")), float(b["digest_p"]), str(b.get("rv_sock", "-")), s.fetches.size()])
			var dp0: float = float(b["digest_p"])
			b["digest_p"] = 0.0  # full opacity for the measurement (a rotting corpse fades toward the floor)
			for lk in [1, 3]:
				var tint2: Color = VerminLooks.tint(k2, lk)
				var rr: Array = []
				for attempt in 3:  # real-time dust / vine wiggle can cross the sprite between captures: retry
					var ref0: Image = await grab()
					b["look"] = lk
					if not s.meal.is_empty():
						s.meal["look"] = lk
					var im1: Image = await grab()
					b["look"] = 0
					if not s.meal.is_empty():
						s.meal["look"] = 0
					var im0c: Image = await grab()  # standard again: pixels that changed meanwhile are left out
					rr = ratio(ref0, im1, where, half, im0c)
					if follows_ratio(rr, tint2):
						break
				check(follows_ratio(rr, tint2), "%s %s keeps its look on screen at the %s (%d px; median recolour %s vs tint %s)" % [k2, rows(k2)[lk]["name"], moment, rr[0], _c(rr[1]), _c(tint2)])
			b["look"] = 0
			b["digest_p"] = dp0
			if not s.meal.is_empty():
				s.meal["look"] = 0
			if done.size() == (4 if k2 == "roach" else 3):
				break
		check(done.size() == (4 if k2 == "roach" else 3), "%s: %s were all checked on screen" % [k2, done.keys()])
	VerminLooks.tint_only = false
	# the stretch keeps the corpse on its spot (grip / floor anchor): prey-pixel centre moves < 2 px
	for k3: String in ["rat", "roach"]:
		clear_floor()
		var b3: Dictionary = s._kill(s.fl(), s.spawn_at(k3, heart + Vector2(-200, 40), 0), "test")
		g.sim_tick()
		var c0: Vector2 = _centre(await grab(), b3["pos"])
		for lk3 in [1, 2, 3]:
			b3["look"] = lk3
			var c1: Vector2 = _centre(await grab(), b3["pos"])
			check(c0.distance_to(c1) < 2.0, "%s %s corpse stays on its spot with the stretch (centre moved %.1f px)" % [k3, rows(k3)[lk3]["name"], c0.distance_to(c1)])
	clear_floor()


# ---------------- L ----------------

func _live_wave() -> void:
	var s: RtSim7 = s7()
	clear_floor()
	g.paused = true
	var f: Dictionary = s.fl()
	var heart: Vector2 = f["heart"]
	# a real B1F wave: real arrivals (kinds, sides, pacing, cap) from the floor's clock; Albi kept alive, two
	# sprouts so roaches have targets and the fight has more than one front
	f["first_done"] = true
	f["hold_first"] = false
	f["next_arrival"] = 0.5
	f["active_t"] = 240.0  # four minutes in: the mix already has roaches
	for off: Vector2 in [Vector2(-230, 90), Vector2(230, 80)]:
		s.food = 300.0
		s.plant("sprout", heart + off)
		s.fl()["plants"][-1]["grow"] = 1.0
	s.food = 20.0
	s.ranks["vine_capacity"] = 1  # a second vine: corpses also get fetched and parked while the mouth is busy
	s._apply_upgrades(false)
	var looks: Dictionary = {}  # id -> look
	var kinds: Dictionary = {}
	var body_look: Dictionary = {}  # body id -> look
	var drift: int = 0
	var bad_draw: int = 0
	var states: Dictionary = {}  # "kind:look" -> {state: true}
	var kills: int = 0
	var kill_ok: int = 0
	var fetch_ok: int = 0
	var fetch_n: int = 0
	var meal_ok: int = 0
	var meal_n: int = 0
	var meal_seen: Dictionary = {}
	var death_clips: int = 0
	var death_ok: int = 0
	var shots_taken: Dictionary = {}
	var max_ticks: int = 60 * 260
	for tk in max_ticks:
		s.albi["hp"] = maxf(float(s.albi["hp"]), 12.0)
		for c: Dictionary in f["plants"]:
			c["hp"] = maxf(float(c["hp"]), 4.0)
		var before: Dictionary = {}
		for e: Dictionary in f["enemies"]:
			before[int(e["id"])] = e
		var n0: int = s.events.size()
		g.sim_tick()
		var evs: Array = s.events.slice(n0)
		for e: Dictionary in f["enemies"]:
			var id: int = int(e["id"])
			if not looks.has(id):
				looks[id] = int(e.get("look", -1))
				kinds[id] = String(e["kind"])
			elif int(e.get("look", -1)) != int(looks[id]):
				drift += 1
			if not VerminLooks.has_profiles(String(e["kind"])):
				continue
			var want: Color = g._enemy_tint(String(e["kind"])) * VerminLooks.tint(String(e["kind"]), int(e["look"]))
			if g._enemy_mod(e) != want:
				bad_draw += 1
			var sp: Dictionary = g.vermin.sprite(e)
			if not sp.is_empty():
				var key: String = "%s:%d" % [e["kind"], int(e["look"])]
				if not states.has(key):
					states[key] = {}
				states[key][String(sp["state"])] = true
		# kills: the vanished enemy's look is on the new corpse
		for ev: Dictionary in evs:
			if String(ev["fx"]) != "kill":
				continue
			for id in before.keys():
				if f["enemies"].has(before[id]):
					continue
				var e0: Dictionary = before[id]
				for b: Dictionary in f["bodies"]:
					if (b["pos"] as Vector2).distance_to(e0["pos"]) < 0.01 and not body_look.has(int(b["id"])):
						kills += 1
						body_look[int(b["id"])] = int(b.get("look", -1))
						if int(b.get("look", -1)) == int(e0.get("look", -2)):
							kill_ok += 1
						if g.vermin.deaths.has(int(b["id"])):
							death_clips += 1
							var fx: Array = g.look_fx(b, Vector2.RIGHT)
							if (fx[0] as Color) == VerminLooks.tint(String(b["kind"]), int(b["look"])):
								death_ok += 1
		for fe: Dictionary in s.fetches:
			if body_look.has(int(fe["id"])) and not meal_seen.has("fe%d" % int(fe["id"])):
				meal_seen["fe%d" % int(fe["id"])] = true
				fetch_n += 1
				if int(fe.get("look", -1)) == int(body_look[int(fe["id"])]):
					fetch_ok += 1
		if not s.meal.is_empty() and body_look.has(int(s.meal["id"])) and not meal_seen.has("m%d" % int(s.meal["id"])):
			meal_seen["m%d" % int(s.meal["id"])] = true
			meal_n += 1
			var ml: Dictionary = g.meal_look()
			if int(ml.get("look", -1)) == int(body_look[int(s.meal["id"])]) and g.look_fx(ml)[0] == VerminLooks.tint(String(ml["kind"]), int(ml["look"])):
				meal_ok += 1
		# captures: mid-wave, a variant corpse on the vine, a variant in Albi's mouth
		if tk == 60 * 70 and not shots_taken.has("wave"):
			shots_taken["wave"] = true
			await shot("2_live_wave", heart + Vector2(0, 40), Vector2(470, 260))
		if not shots_taken.has("drag") and not s.meal.is_empty() and String(s.meal["phase"]) == "drag" and int(s.meal.get("look", 0)) > 0 and float(s.meal["drag"]) > 0.3:
			shots_taken["drag"] = true
			await shot("3_vine_drags_%s" % String(rows(String(s.meal["kind"]))[int(s.meal["look"])]["name"]).to_lower().replace(" ", "_"), heart + Vector2(0, 20), Vector2(330, 190))
		if not shots_taken.has("mouth") and not s.meal.is_empty() and String(s.meal["phase"]) == "local" and int(s.meal.get("look", 0)) > 0 and int(s.meal["tick"]) > 20:
			shots_taken["mouth"] = true
			await shot("4_mouth_%s" % String(rows(String(s.meal["kind"]))[int(s.meal["look"])]["name"]).to_lower().replace(" ", "_"), heart + Vector2(0, -20), Vector2(150, 100))
	var per: Dictionary = {}
	for id in looks.keys():
		var key2: String = "%s %s" % [kinds[id], rows(kinds[id])[looks[id]]["name"] if looks[id] >= 0 else "-"]
		per[key2] = int(per.get(key2, 0)) + 1
	note("live B1F wave (%.0f s): %d arrivals %s" % [max_ticks / 60.0, looks.size(), str(per)])
	check(looks.size() >= 25, "the wave brought %d real arrivals" % looks.size())
	var all8: bool = true
	for k: String in ["rat", "roach"]:
		for r: Dictionary in rows(k):
			if not per.has("%s %s" % [k, r["name"]]):
				all8 = false
	check(all8, "all eight looks appeared in the live wave")
	check(drift == 0, "no enemy ever changed look during the wave (%d changes)" % drift)
	check(bad_draw == 0, "every variant was drawn with its own tint every tick (%d mismatches)" % bad_draw)
	var combat: int = 0
	for key3: String in states:
		if states[key3].has("attack") or states[key3].has("hurt"):
			combat += 1
	note("drawn states per look: " + str(states))
	check(combat >= 6, "variants were drawn in attack / hurt clips with their look (%d looks seen in combat)" % combat)
	check(kills >= 10 and kill_ok == kills, "every corpse kept its enemy's look (%d / %d)" % [kill_ok, kills])
	check(death_clips == 0 or death_ok == death_clips, "roach collapse clips used the look's tint (%d / %d)" % [death_ok, death_clips])
	check(fetch_n >= 3 and fetch_ok == fetch_n, "the rootvine's pickup and drag kept the corpse's look (%d / %d)" % [fetch_ok, fetch_n])
	check(meal_n >= 5 and meal_ok == meal_n, "Albi's mouth drew each meal's prey layer in its look (%d / %d)" % [meal_ok, meal_n])
	check(shots_taken.size() == 3, "captured the wave, a vine drag and a mouthful of a variant %s" % str(shots_taken.keys()))
	# measured speed / bite timing in the same scene
	clear_floor()
	var walkers: Array = []
	for i in 4:
		var e: Dictionary = s.spawn_at("rat", heart + Vector2(-700, -120 + i * 80), i)
		e["aware"] = true
		e["wander"] = false
		walkers.append({"e": e, "p0": e["pos"]})
	for i in 60:
		g.sim_tick()
	var d0: float = (walkers[0]["e"]["pos"] as Vector2).distance_to(walkers[0]["p0"])
	var d2: float = (walkers[2]["e"]["pos"] as Vector2).distance_to(walkers[2]["p0"])
	note("measured 1 s walk: Sewer Brown %.1f, Slate %.1f (x%.3f)" % [d0, d2, d2 / maxf(d0, 0.001)])
	check(absf(d2 / d0 - 1.10) < 0.02, "a Slate rat really walks 10%% faster (x%.3f)" % (d2 / d0))
	clear_floor()
	var biters: Array = []
	for i in [0, 2, 3]:
		var e2: Dictionary = s.spawn_at("rat", heart + Vector2(-90 + biters.size() * 90, 70), i)
		e2["aware"] = true
		e2["wander"] = false
		biters.append(e2)
	var bites: Dictionary = {}
	s.albi["timer"] = 1e9
	var hp_prev: float = 999.0
	s.albi["hp"] = 999.0
	for i in 60 * 6:
		s.albi["timer"] = 1e9  # Albi doesn't bite back here
		var tb: Dictionary = {}
		for e3: Dictionary in biters:
			tb[int(e3["id"])] = float(e3["timer"])
		hp_prev = float(s.albi["hp"])
		g.sim_tick()
		var lost: float = hp_prev - float(s.albi["hp"])
		for e4: Dictionary in biters:
			if float(e4["timer"]) > float(tb[int(e4["id"])]) + 0.05:
				if not bites.has(int(e4["id"])):
					bites[int(e4["id"])] = {"t": [], "dmg": []}
				bites[int(e4["id"])]["t"].append(s.t)
				bites[int(e4["id"])]["dmg"].append(lost)
	var gaps: Array = []
	for e5: Dictionary in biters:
		var bt: Array = bites.get(int(e5["id"]), {"t": []})["t"]
		gaps.append(snappedf(float(bt[2]) - float(bt[1]), 0.01) if bt.size() >= 3 else -1.0)
	note("bite gaps (s): Sewer Brown %s, Slate %s, Dustcoat %s (cooldown %.2f)" % [gaps[0], gaps[1], gaps[2], float(s.cfg["prey"]["rat"]["cooldown"])])
	check(gaps.all(func(x: float) -> bool: return absf(x - gaps[0]) < 0.02) and gaps[0] > 0.0, "all three bite on the same timing, the Faster one included %s" % str(gaps))
	s.ranks["vine_capacity"] = 0
	s._apply_upgrades(false)
	clear_floor()
	g.paused = false


# ---------------- P ----------------

func _save_check() -> void:
	var s: RtSim7 = s7()
	clear_floor()
	var heart: Vector2 = s.fl()["heart"]
	var a: Dictionary = s.spawn_at("roach", heart + Vector2(-400, 150), 3)
	var b: Dictionary = s._kill(s.fl(), s.spawn_at("rat", heart + Vector2(400, 150), 1), "test")
	var path: String = "user://rt_v7_test/variant_save.txt"
	s.save_to(path)
	var s2 := RtSim7.new({}, 99)
	s2.load_from(path)
	var a2: Dictionary = s2.fl()["enemies"][0]
	var b2: Dictionary = s2.fl()["bodies"][0]
	check(int(a2["look"]) == 3 and approx(float(a2["damage"]), float(a["damage"])) and approx(float(a2["max_hp"]), float(a["max_hp"])) and int(b2["look"]) == int(b["look"]) and s2.variant_seed == s.variant_seed,
			"save / load keeps each enemy's and corpse's look, its stats and the run's variant seed")
	var e9: Dictionary = {"kind": "rat", "id": 1}
	check(g.look_fx(e9)[0] == Color.WHITE, "an enemy from an older save (no look) draws as the standard look")
	clear_floor()
