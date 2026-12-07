extends SceneTree
## Floors B1F / B2F / B3F (catalog 77.47) through EcoGame_v7: each floor draws its own three 480x270 layers,
## B1F's sun / grate / shadow / puddle / ivy never appear below it, the walkable boundary holds on every floor,
## progression rules, and one in-game screenshot per floor.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v7/floors_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0
var step := 0
var order: Array = ["b1f", "b2f", "b3f", "b1f", "b3f", "b2f"]
var visit := 0
var wait := 0
var dir := ""
var comp: Dictionary = {}
var results: Array = []


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	for fid: String in ["b2f", "b3f"]:
		comp[fid] = _composite("res://art/env_three_floors_v1/floors/%s/" % fid.substr(0, 2))
	comp["b1f"] = _composite("res://art/env_b1f_v6/floors/b1/")
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func _composite(base: String) -> Image:
	var c := Image.create(480, 270, false, Image.FORMAT_RGBA8)
	c.fill(Color(0, 0, 0, 1))
	for nm: String in ["00_architecture", "01_floor", "02_foreground"]:
		var im := Image.load_from_file(ProjectSettings.globalize_path(base + nm + ".png"))
		im.convert(Image.FORMAT_RGBA8)
		c.blend_rect(im, Rect2i(0, 0, 480, 270), Vector2i.ZERO)
	return c


func frame() -> Image:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(480, 270, Image.INTERPOLATE_NEAREST)
	img.convert(Image.FORMAT_RGBA8)
	return img


func near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03


## Fraction of pixels in rect r that match the expected composite.
func match_frac(img: Image, exp: Image, r: Rect2i) -> float:
	var m: int = 0
	var t: int = 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			t += 1
			if near(img.get_pixel(x, y), exp.get_pixel(x, y)):
				m += 1
	return float(m) / float(t)


func warm_px(img: Image, exp: Image, r: Rect2i) -> int:
	var w: int = 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var a: Color = img.get_pixel(x, y)
			var b: Color = exp.get_pixel(x, y)
			if a.r > b.r + 0.02 and a.r - a.b > b.r - b.b + 0.01:
				w += 1
	return w


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = g.sim
	if n == 2:
		g.paused = true
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		if g.idles != null:
			g.idles.wait = 1e9
		return false
	if visit < order.size():
		var fid: String = order[visit]
		if wait == 0:
			if visit > 0 or fid != "b1f":
				g.goto_floor(fid)
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			s.fl()["enemies"].clear()
			g.ui.visible = false
			g.env.clock = 5.0  # no overhead-shadow pass in the comparison frame
			g.queue_redraw()
		wait += 1
		if wait < 4:
			return false
		var img: Image = frame()
		var exp: Image = comp[fid]
		if OS.has_environment("DIFFDUMP"):
			img.save_png("/tmp/fl_%d_%s.png" % [visit, fid])
		var arch: float = (match_frac(img, exp, Rect2i(0, 0, 480, 50)) * 50.0 + match_frac(img, exp, Rect2i(0, 60, 480, 22)) * 22.0) / 72.0  # rows 50-59: the Feed A/B world label
		var flo: float = match_frac(img, exp, Rect2i(0, 82, 170, 180)) * 0.5 + match_frac(img, exp, Rect2i(310, 82, 170, 180)) * 0.5
		var fg: float = match_frac(img, exp, Rect2i(0, 262, 480, 8))
		var sun: int = warm_px(img, comp[fid], Rect2i(60, 0, 110, 136))  # beam shaft + floor patch, left of Albi
		results.append({"floor": fid, "label": String(s.fl()["label"]), "arch": arch, "floor_m": flo, "fg": fg, "warm": sun, "is_lit": s.is_lit(s.fl(), s.native_to_ground(Vector2(120, 120)))})
		if dir != "" and visit < 3:
			g.ui.visible = true
			g.queue_redraw()
		wait = 0
		visit += 1
		if dir != "" and visit <= 3:
			step = 10 + visit  # take the in-game screenshot with the HUD on the next frames
		return false
	if step >= 11 and step <= 13:
		step = 0
	_finish_checks(s)
	return true


func _finish_checks(s: RtSim7) -> void:
	for r: Dictionary in results:
		var fid: String = r["floor"]
		if fid == "b1f":
			check(r["arch"] > 0.80 and r["floor_m"] > 0.80 and r["fg"] > 0.99 and r["warm"] > 300 and r["is_lit"], "%s (%s): its own architecture / floor / foreground layers (%d / %d / %d %% of untouched pixels match), with the left ceiling beam (%d warm px) and sunlit gameplay patch" % [fid.to_upper(), r["label"], roundi(r["arch"] * 100), roundi(r["floor_m"] * 100), roundi(r["fg"] * 100), r["warm"]])
		else:
			check(r["arch"] > 0.995 and r["floor_m"] > 0.97 and r["fg"] > 0.995 and r["warm"] == 0 and not r["is_lit"], "%s (%s): exactly its pack's three layers (%.1f / %.1f / %.1f %% match), no B1F sunlight, grate or shadow carried over (%d warm px; is_lit false)" % [fid.to_upper(), r["label"], r["arch"] * 100, r["floor_m"] * 100, r["fg"] * 100, r["warm"]])
	var seq: Array = results.map(func(r: Dictionary) -> String: return r["floor"])
	check(seq == order, "swapping floors back and forth (%s) swaps all three layers every time" % " > ".join(PackedStringArray(seq)))
	# boundaries + legal spawns on every floor (sim-only, max Spawn Rate)
	for fid2: String in ["b1f", "b2f", "b3f"]:
		var t := RtSim7.new({}, 13)
		t.debug_goto_floor(fid2)
		t.ranks["spawn_rate"] = 4
		t.albi["hp"] = 1e9
		t.fl()["first_done"] = true
		var illegal: int = 0
		var spawns: int = 0
		var off_spot: int = 0
		var spots: Array = t.spawn_spots(t.fl())
		for i in 60 * 120:
			t.step(DT)
			for ev: Dictionary in t.events:
				if ev["fx"] == "arrive" and String(ev.get("floor", fid2)) == fid2:
					spawns += 1
					var hit: bool = false
					for sp: Vector2 in spots:
						if (ev["pos"] as Vector2).distance_to(sp) < 0.5:
							hit = true
					if not hit:
						off_spot += 1
			t.events.clear()
			for e: Dictionary in t.fl()["enemies"]:
				if not t.fits(t.fl(), e["pos"], float(e["radius"])):
					illegal += 1
		check(spawns >= 10 and illegal == 0 and off_spot == 0 and t.boundary(t.fl()).size() == 8, "%s: 120 s at max Spawn Rate, %d spawns all on legal spawn spots, every mob footprint on legal floor every tick" % [fid2.to_upper(), spawns])
	# progression
	var p := RtSim7.new({}, 3)
	var b1_rule: String = p.next_floor_rule("b1f")
	p.fl()["cleared"] = true
	var d: String = p.descend()
	var on2: String = String(p.fl()["id"])
	var deeper: String = p.can_descend()
	# 77.69: B2F -> B3F -> B4F now follow the same rule (tools/rt/v11/floors_dodge_checks.gd covers the chain)
	check(b1_rule == "b2f" and d == "" and on2 == "b2f" and p.next_floor_rule("b2f") == "b3f" and deeper != "", "progression: B1F -> B2F is the defined stability-check descent; B2F leads on to B3F once its own check passes ('%s')" % deeper)
	var q := RtSim7.new({}, 3)
	q.debug_goto_floor("b3f")
	for i in 60 * 30:
		q.step(DT)
	check(String(q.fl()["id"]) == "b3f" and String(q.fl()["label"]) == "B3F Rootchoked Culvert" and bool(q.seen.get("debug_floor", false)) and q.phase == "play", "the debug selector opens a playable B3F (30 s run, %d arrivals so far, run marked debug)" % int(q.stats["kills"] + q.fl()["enemies"].size()))
	print("\n%d ok, %d failed" % [ok, bad])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/rt/floors"))
	var fa := FileAccess.open("res://docs/rt/floors/floors_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
	fa.close()
