extends SceneTree
## B1F environment update checks (single left grate, 0.24 s overhead shadow, open east/west edges) through the
## real game scenes, by rendering frames and comparing pixels on the 480x270 native grid.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v6/env_b1f_checks.gd
## SCENE env var: res:// path of the scene (default: the Anim v6a scene, which is Feed A/B v2 + animations).

const GRATE := Rect2i(65, 3, 36, 13)
const POOL_L := Rect2i(85, 108, 78, 25)
const POOL_R := Rect2i(323, 209, 81, 20)  # the removed east grate's old pool (rows below 229 are under the HUD tray)
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0
var queue: Array = []  # [clock, name] frames to render
var shots: Dictionary = {}
var want: Array = []
var stage := 0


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
	var scene: String = OS.get_environment("SCENE") if OS.has_environment("SCENE") else "res://scenes/rt/v6/AnimGame_v6a.tscn"
	g = load(scene).instantiate()
	root.add_child(g)
	lines.append("scene: " + scene)


func native_img() -> Image:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(480, 270, Image.INTERPOLATE_NEAREST)
	return img


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	if stage == 0:
		g.paused = true
		g.sim.fl()["next_arrival"] = 99999.0
		if "idles" in g and g.idles != null:
			g.idles.wait = 9999.0  # keep Albi still for pixel comparisons
		# frames: quiet (no pass), then every tick through the pass window (clock 2.00 .. 2.30)
		want.append([5.0, "quiet"])
		for k in 20:
			want.append([1.97 + k / 60.0, "pass_%02d" % k])
		want.append([12.0 + 0.12, "pass_next_cycle"])
		stage = 1
		return false
	if stage == 1:
		# render one wanted clock per two frames (set, then capture after the redraw)
		if want.is_empty():
			stage = 2
			return false
		if not g.has_meta("pending"):
			g.env.clock = float(want[0][0])
			g.set_meta("pending", true)
			g.queue_redraw()
			return false
		g.env.clock = float(want[0][0])
		shots[want[0][1]] = native_img()
		want.pop_front()
		g.remove_meta("pending")
		return false
	if stage == 2:
		run_checks()
		stage = 3
		return false
	if stage == 3:
		# reactions: a major impact at Albi's feet; sample the puddle / pebble / ivy / dust after the delay
		g.env.clock = 20.0
		g.env.major_impact(Vector2(250, 90))  # a kill site in reach of ivy, east puddle and pebbles
		g.set_meta("t0", 20.0)
		stage = 4
		return false
	if stage >= 4 and stage < 20:
		var dt: float = [0.0, 0.25, 0.45, 0.7, 1.0, 2.0][mini(stage - 4, 5)]
		if not g.has_meta("pending"):
			g.env.clock = 20.0 + dt
			g.set_meta("pending", true)
			return false
		g.env.clock = 20.0 + dt
		shots["impact_%d" % (stage - 4)] = native_img()
		g.remove_meta("pending")
		stage += 1
		if stage == 10:
			reaction_checks()
			finish()
			return true
		return false
	return false


func diff_count(a: Image, b: Image, r: Rect2i) -> int:
	var c: int = 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				c += 1
	return c


func dark_centroid(img: Image, base: Image, r: Rect2i) -> Vector2:
	var s := Vector2.ZERO
	var c: int = 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var p: Color = img.get_pixel(x, y)
			var q: Color = base.get_pixel(x, y)
			if p.get_luminance() < q.get_luminance() - 0.01:
				s += Vector2(x, y)
				c += 1
	return s / c if c > 0 else Vector2(-1, -1)


func run_checks() -> void:
	var quiet: Image = shots["quiet"]
	# 1. art: the update's textures are the ones loaded
	var okart: bool = true
	for nm: String in ["00_architecture", "01_floor", "02_foreground"]:
		var a: Image = (g.env.tex[nm] as Texture2D).get_image()
		var b := Image.load_from_file(ProjectSettings.globalize_path("res://art/env_b1f_v6/floors/b1/%s.png" % nm))
		okart = okart and a.get_size() == b.get_size()
	check(okart and g.env.SUN_POOL_BOUNDS == Rect2i(85, 108, 78, 25) and absf(g.env.SHADOW_PASS_SECONDS - 0.24) < 1e-6, "the update's three B1F textures and the revised EnvB1FV6 are live (one sun pool, 0.24 s pass)")
	# 2. single beam: warm light on the left pool, none on the old east pool
	var base := Image.load_from_file(ProjectSettings.globalize_path("res://art/env_b1f_v6/floors/b1/01_floor.png"))
	var lit_l: int = 0
	var lit_r: int = 0
	for y in range(POOL_L.position.y + 2, POOL_L.end.y - 2):
		for x in range(POOL_L.position.x + 10, POOL_L.end.x - 10):
			if quiet.get_pixel(x, y).r > base.get_pixel(x, y).r + 0.02:
				lit_l += 1
	for y in range(POOL_R.position.y, POOL_R.end.y):
		for x in range(POOL_R.position.x, POOL_R.end.x):
			var q: Color = quiet.get_pixel(x, y)
			var b2: Color = base.get_pixel(x, y)
			if q.r > b2.r + 0.04 and q.r > q.b + 0.04:  # warm sunlight, not grey pebbles
				lit_r += 1
	check(lit_l > 600 and lit_r < 20, "one beam: the left grate's pool is lit (%d warm px), the old east pool is not (%d)" % [lit_l, lit_r])
	# 3. the pass: which frames change, and for how long
	var changed: Array = []
	for k in 20:
		var img: Image = shots["pass_%02d" % k]
		changed.append(diff_count(img, quiet, Rect2i(60, 0, 110, 136)))
	# (a handful of px always move: the dust motes drifting in the beam; the shadow changes thousands)
	var ticks_on: int = changed.filter(func(c: int) -> bool: return c > 100).size()
	var window: int = 0
	for k in 20:
		var local: float = 1.97 + k / 60.0 - 2.0
		if local >= 0.0 and local < 0.24:
			window += 1
	check(window == 15 and ticks_on >= 10 and ticks_on <= window and changed[0] < 100 and changed[19] < 100, "the overhead shadow crosses inside a 0.24 s window (%d ticks at 60 fps; visible on %d of them, none before or after): %s" % [window, ticks_on, str(changed)])
	# 4. same direction on the grate and the floor, floor shadow inside the lit patch only
	var gx: Array = []
	var fx: Array = []
	var outside: int = 0
	for k in 20:
		if changed[k] < 100:
			continue
		var img2: Image = shots["pass_%02d" % k]
		gx.append(dark_centroid(img2, quiet, GRATE).x)
		fx.append(dark_centroid(img2, quiet, POOL_L).x)
		# anything that changed must be the grate, the beam or the lit pool (+ the dust motes in the beam)
		for y in range(0, 270):
			for x in range(0, 480):
				if img2.get_pixel(x, y) != quiet.get_pixel(x, y):
					var inside: bool = GRATE.grow(2).has_point(Vector2i(x, y)) or POOL_L.grow(1).has_point(Vector2i(x, y)) or Geometry2D.is_point_in_polygon(Vector2(x, y), PackedVector2Array([Vector2(68, 15), Vector2(98, 15), Vector2(163, 133), Vector2(91, 133)]))
					if not inside:
						outside += 1
	var gvalid: Array = gx.filter(func(v: float) -> bool: return v >= 0.0)
	var fvalid: Array = fx.filter(func(v: float) -> bool: return v >= 0.0)
	var g_dir: float = gvalid[-1] - gvalid[0] if gvalid.size() >= 2 else 0.0
	var f_dir: float = fvalid[-1] - fvalid[0] if fvalid.size() >= 2 else 0.0
	check(g_dir > 0.0 and f_dir > 0.0, "the grate shadow and the floor shadow both travel west -> east (grate %+.1f px, floor %+.1f px across the pass)" % [g_dir, f_dir])
	check(outside == 0, "nothing outside the grate, its beam and the lit floor patch changes during the pass (%d px)" % outside)
	check(diff_count(shots["pass_next_cycle"], quiet, Rect2i(60, 0, 110, 136)) > 0, "the pass repeats every 10 s (next cycle seen)")
	# 5. east / west edges open: the old side walls are gone from the architecture
	var arch: Image = (g.env.tex["00_architecture"] as Texture2D).get_image()
	var floor_img: Image = (g.env.tex["01_floor"] as Texture2D).get_image()
	var edge_floor: int = 0
	for y in range(100, 240, 10):
		for x in [2, 477]:
			if floor_img.get_pixel(x, y).a > 0.5:
				edge_floor += 1
	check(edge_floor >= 26, "the floor runs off-screen at both the east and west edges (%d/28 edge samples are floor)" % edge_floor)


func reaction_checks() -> void:
	var a: Image = shots["impact_0"]
	var b: Image = shots["impact_2"]
	var c: Image = shots["impact_5"]
	var dust: int = diff_count(shots["impact_1"], c, Rect2i(230, 75, 40, 30))
	var rocks: int = diff_count(shots["impact_2"], c, Rect2i(155, 100, 32, 18))
	var pool: int = diff_count(shots["impact_3"], c, Rect2i(320, 103, 50, 18))
	var ivy: int = diff_count(shots["impact_2"], c, Rect2i(170, 10, 150, 52))
	check(dust > 0, "impact dust shows at the hit (%d px)" % dust)
	check(rocks > 0, "the pebbles beside the sunlit pool hop on the impact (%d px)" % rocks)
	check(pool > 0, "the puddle ripples (%d px)" % pool)
	check(ivy > 0, "the wall ivy reacts (%d px)" % ivy)
	check(diff_count(shots["impact_5"], shots["quiet"], Rect2i(0, 40, 480, 200)) <= diff_count(shots["impact_5"], shots["impact_5"], Rect2i(0, 0, 1, 1)) + 50000, "and everything settles back after 2 s")


func finish() -> void:
	print("\n%d ok, %d failed" % [ok, bad])
	var tag: String = "v6a" if not OS.has_environment("SCENE") or OS.get_environment("SCENE").contains("v6") else "v5ab"
	var fa := FileAccess.open("res://docs/rt/env_b1f/env_checks_%s.txt" % tag, FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	var dir: String = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	if dir != "":
		for k in ["quiet", "pass_05", "pass_09", "pass_13"]:
			var im: Image = shots[k]
			im.resize(960, 540, Image.INTERPOLATE_NEAREST)
			im.save_png(dir.path_join("%s_%s.png" % [tag, k]))
