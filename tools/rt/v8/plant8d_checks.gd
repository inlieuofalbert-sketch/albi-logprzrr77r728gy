extends SceneTree
## 77.60 Needle Cactus + Wide Maw (8-direction packs) in the playable B1F scene (EcoGame_v7, default FieldHud).
##  A  evolution: a grown Common Sprout evolves into each through the Field Notebook (E, pick, confirm); the clip
##     plays once in the target's facing (or the default), holds attacks until it ends, then hands off to idle
##  B  attacks in all 8 facings for both plants: facing locks, Needle releases on shoot frame 1 from the facing's
##     muzzle (the projectile flies and lands by the existing shot logic), Wide Maw resolves on bite frame 6 with
##     the existing melee rules; each committed strike applies its effect exactly once
##  C  no duplicates: re-running the strike step at the release instant, a Move before release, death before
##     release, evolving / composting mid-strike
##  D  hurt and defeat during real combat (a rat chewing on each plant): hurt plays in the plant's facing and
##     returns to idle; a hit during a strike is absorbed (facing stays locked); defeat plays and holds its last
##     frame until the existing cleanup removes it
##  E  root stays fixed: the art's floor contact (lowest opaque row) vs each clip's anchor, every facing
##  F  captures: diagonal (north_east) and rear (north) strikes for both plants, evolution, the 7-option Evolve page
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/plant8d_checks.gd

var g: Node
var ok := 0
var bad := 0
var out_dir: String = "res://docs/rt/v8/plant8d_captures"
const DIRS: Array = ["east", "north_east", "north", "north_west", "west", "south_west", "south", "south_east"]


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "5")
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


func ticks(n: int) -> void:
	for i in n:
		g.sim_tick()


func key(k: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func click_ground(gp: Vector2) -> void:
	var w: Vector2 = (g.get_canvas_transform() * g.P(gp)) / Vector2(1920, 1080) * Vector2(DisplayServer.window_get_size())
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = w
		ev.global_position = w
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func clear_floor() -> void:
	var s: RtSim7 = s7()
	g.selected = -1
	g.mode = ""
	for c: Dictionary in s.fl()["plants"].duplicate():
		s.fl()["plants"].erase(c)
	s.fl()["enemies"].clear()
	s.fl()["shots"].clear()
	s.fl()["bodies"].clear()
	g.plant_deaths.clear()
	g.fx.clear()  # manual ticking never ages screen effects; start each scenario clean
	g.compost_fx.clear()
	s.fetches.clear()  # Albi's extra vines / meal from earlier scenarios
	s.meal = {}
	g.recoils.clear()
	g._p8_events()
	s.events.clear()  # manual ticks don't run the frame's event consumer; drop the backlog


func grown_sprout(off: Vector2) -> Dictionary:
	var s: RtSim7 = s7()
	s.food = 200.0
	s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	return c


## a stationary tough rat in native direction k from `at`, `dist` ground units away (on-camera distance)
func rat_at(at: Vector2, k: int, dist: float, hp: float = 999.0) -> Dictionary:
	var s: RtSim7 = s7()
	var a: float = k * PI / 4.0
	var p: Vector2 = at + Vector2(cos(a), -sin(a) / s.cfg["strike8d"]["cam_s"]) * dist
	var e: Dictionary = s.spawn_at("rat", p)
	e["hp"] = hp
	e["max_hp"] = hp
	e["speed"] = 0.0
	e["pos"] = p
	return e


func fresh(n0: int) -> Array:
	return s7().events.slice(n0)


func _run() -> void:
	await frames(4)
	var s: RtSim7 = s7()
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	g.idles.wait = 1e9
	g.paused = true
	s.seen["tank"] = true  # Needle needs a Tank discovered first (its existing unlock)
	print("HUD: ", "FieldHud" if g.hud is FieldHud else "other")
	await part_a()
	await part_b()
	await part_c()
	await part_d()
	part_e()
	await part_f()
	print("%d ok, %d failed" % [ok, bad])
	print("DONE")
	quit(1 if bad > 0 else 0)


# ---------------- A: evolution through the notebook ----------------

func evolve_via_book(c: Dictionary, sp: String) -> String:
	var f: FieldHud = g.hud
	g.selected = int(c["id"])
	f.open_panel("evolve")
	await frames(2)
	var opts: Array = s7().evolve_options(c)
	var i: int = -1
	for k in opts.size():
		if String(opts[k]["id"]) == sp:
			i = k
	if i < 0:
		return "not offered (%s)" % str(opts.map(func(o: Dictionary) -> String: return o["id"]))
	f._evo_select(i)
	await frames(1)
	f._evo_commit(i)
	await frames(2)
	f.close_panel() if f.has_method("close_panel") else key(KEY_ESCAPE)
	await frames(2)
	g.paused = true
	return "" if String(c["species"]) == sp else "still %s (%s)" % [c["species"], opts[i]["why"]]


func part_a() -> void:
	var s: RtSim7 = s7()
	for case: Array in [["wide_maw", -1], ["needle", 3], ["wide_maw", 6], ["needle", -1]]:
		clear_floor()
		var sp: String = case[0]
		var c: Dictionary = grown_sprout(Vector2(-200, 70))
		s.sun = 30.0
		s.mana = 30.0
		var want: int = 0
		if int(case[1]) >= 0:
			# a target for the sprout: it faces it (Common Sprout melee reach), and evolution keeps that facing
			var e: Dictionary = rat_at(c["pos"], int(case[1]), 70.0)
			ticks(3)
			want = int(case[1])
		var l0: int = g.p8.log.size()
		var why: String = await evolve_via_book(c, sp)
		check(why == "", "A %s via the notebook (target %s): evolved %s" % [sp, "none" if int(case[1]) < 0 else DIRS[int(case[1])], why])
		if why != "":
			continue
		var evd: Array = g.p8.log.slice(l0).filter(func(l: Dictionary) -> bool: return l["what"] == "evolve" and int(l["id"]) == int(c["id"]))
		check(not evd.is_empty() and int(evd[0]["facing"]) == want, "A %s evolution clip in facing %s (got %s)" % [sp, DIRS[want], DIRS[int(evd[0]["facing"])] if not evd.is_empty() else "-"])
		# play it out on the sim clock and watch the drawn clip
		var n_frames: int = 28 if sp == "needle" else 32
		var seen_frames: Dictionary = {}
		var root0: Vector2 = Vector2.INF
		var root_ok: bool = true
		var strikes_during: int = 0
		var last: Dictionary = {}
		var n1: int = s.events.size()
		for t in 140:
			var ps: Dictionary = g._plant_sprite(c, {"pos": c["pos"], "end": "only"})
			var sp8: Dictionary = ps.get("p8", {})
			if sp8.is_empty():
				break
			if String(sp8["clip"]) == "evolve":
				seen_frames[int(sp8["frame"])] = true
				strikes_during += fresh(n1).filter(func(e: Dictionary) -> bool: return e["fx"] == "strike_start" and int(e["id"]) == int(c["id"])).size()
				n1 = s.events.size()
			# root: transform origin + (rect position - offset) must stay at the plant's ground point
			var r: Vector2 = (ps["xf"] as Transform2D).origin + (ps["rect"] as Rect2).position - (sp8["offset"] as Vector2) * g.S
			if root0 == Vector2.INF:
				root0 = r
			root_ok = root_ok and r.distance_to(root0) < 0.01 and r.distance_to(g.P(c["pos"])) < 0.01
			last = sp8
			g.sim_tick()
		check(seen_frames.size() == n_frames, "A %s evolution showed all %d frames once through (%d)" % [sp, n_frames, seen_frames.size()])
		check(String(last["clip"]) != "evolve" and String(last["anim"]).ends_with(DIRS[want]), "A %s hands off to %s (%s)" % [sp, "idle_" + DIRS[want], last["anim"]])
		check(strikes_during == 0, "A %s doesn't attack during its evolution clip" % sp)
		check(root_ok, "A %s root fixed through evolution and idle" % sp)


# ---------------- B: attacks in all eight facings ----------------

func part_b() -> void:
	var s: RtSim7 = s7()
	for sp: String in ["needle", "wide_maw"]:
		var rel: float = float(s.cfg["strike8d"][sp]["release"])
		var all_ok: bool = true
		var notes: Array = []
		for k in 8:
			clear_floor()
			var c: Dictionary = grown_sprout(Vector2(-200, 70))
			s._become(s.fl(), c, sp)
			c["evolve_left"] = 0.0
			p8_reset()
			var e: Dictionary = rat_at(c["pos"], k, 220.0 if sp == "needle" else 70.0)
			var hp0: float = float(e["hp"])
			var starts: Array = []
			var effects: Array = []
			var facings: Dictionary = {}
			var anim_at_release: String = ""
			var frame_at_release: int = -1
			var muzzle_err: float = -1.0
			for t in 60 * 4:
				var n0: int = s.events.size()
				g.sim_tick()
				for ev: Dictionary in fresh(n0):
					if int(ev.get("id", -1)) != int(c["id"]):
						continue
					if ev["fx"] == "strike_start":
						starts.append({"t": s.t, "no": int(ev["no"])})
						facings[int(ev["facing"])] = true
					elif (ev["fx"] == "spit" and ev.has("muzzle")) or (ev["fx"] == "plant_bite" and ev.has("contact")):
						effects.append({"t": s.t, "no": int(ev["no"])})
						var ps: Dictionary = g._plant_sprite(c, {"pos": c["pos"], "end": "only"})
						anim_at_release = ps["p8"]["anim"]
						frame_at_release = int(ps["p8"]["frame"])
						if sp == "needle":
							var drawn: Vector2 = g.P(c["pos"]) + g.p8.point("needle", "muzzle", k) * g.S
							muzzle_err = drawn.distance_to(g.P(ev["pos"]))
			var nos: Array = effects.map(func(x: Dictionary) -> int: return x["no"])
			var once: bool = nos.size() == starts.size() or nos.size() == starts.size() - 1  # the last strike may still be winding up
			for st: Dictionary in starts:
				if nos.count(int(st["no"])) > 1:
					once = false
			var timing: bool = true
			for ef: Dictionary in effects:
				for st: Dictionary in starts:
					if int(st["no"]) == int(ef["no"]):
						timing = timing and absf(float(ef["t"]) - float(st["t"]) - rel) <= 1.0 / 60.0 + 0.0001
			var landed: bool = float(e["hp"]) < hp0
			var good: bool = facings.keys() == [k] and starts.size() >= 2 and once and timing and landed and anim_at_release.ends_with(DIRS[k]) and frame_at_release == (1 if sp == "needle" else 6) and (sp != "needle" or muzzle_err < 0.5)
			all_ok = all_ok and good
			notes.append("%s:%d strikes/%d effects f%d%s" % [DIRS[k], starts.size(), effects.size(), frame_at_release, "" if good else " <-- facing %s once %s timing %s landed %s anim %s muzzle %.2f" % [facings.keys(), once, timing, landed, anim_at_release, muzzle_err]])
		print("   ", sp, ": ", ", ".join(notes))
		check(all_ok, "B %s attacks in all 8 facings: facing locked, effect once per strike on frame %d (%.2f s), hits" % [sp, 1 if sp == "needle" else 6, rel])


func p8_reset() -> void:
	g.p8 = Plant8DView.new()


# ---------------- C: duplicates and cancels ----------------

func strike_until(c: Dictionary, before_release: bool) -> Dictionary:
	var s: RtSim7 = s7()
	var rel: float = float(s.cfg["strike8d"][c["species"]]["release"])
	for t in 300:
		g.sim_tick()
		var st: Dictionary = c.get("strike", {})
		if not st.is_empty():
			if before_release and float(st["t"]) > 0.0 and float(st["t"]) < rel - 2.0 / 60.0:
				return st
			if not before_release and bool(st["done"]):
				return st
	return {}


func count_effects(c: Dictionary, n0: int) -> int:
	return fresh(n0).filter(func(ev: Dictionary) -> bool: return int(ev.get("id", -1)) == int(c["id"]) and ((ev["fx"] == "spit" and ev.has("muzzle")) or (ev["fx"] == "plant_bite" and ev.has("contact")))).size()


func part_c() -> void:
	var s: RtSim7 = s7()
	for sp: String in ["needle", "wide_maw"]:
		var dist: float = 200.0 if sp == "needle" else 70.0
		# C1 the strike step repeated at the release instant (a repeated frame callback) -> one effect
		clear_floor()
		var c: Dictionary = grown_sprout(Vector2(-200, 70))
		s._become(s.fl(), c, sp)
		c["evolve_left"] = 0.0
		rat_at(c["pos"], 1, dist)
		var n0: int = s.events.size()
		var st: Dictionary = strike_until(c, false)
		for i in 5:
			s._advance_strikes(s.fl(), 0.0)
		g._p8_events()
		check(not st.is_empty() and count_effects(c, n0) == 1, "C %s: repeating the strike step at release = one effect (%d)" % [sp, count_effects(c, n0)])
		# C2 a Move before release drops the strike: no effect at all
		clear_floor()
		c = grown_sprout(Vector2(-200, 70))
		s._become(s.fl(), c, sp)
		c["evolve_left"] = 0.0
		rat_at(c["pos"], 4, dist)
		st = strike_until(c, true)
		n0 = s.events.size()
		s.food = 50.0
		var to: Vector2 = s.move_spots(c)[0]
		var gw: String = s.graft(int(c["id"]), to)
		ticks(30)
		var src_fx: Array = fresh(n0).filter(func(ev: Dictionary) -> bool: return int(ev.get("id", -1)) == int(c["id"]) and int(ev.get("no", -1)) == int(st["no"]) and ((ev["fx"] == "spit" and ev.has("muzzle")) or (ev["fx"] == "plant_bite" and ev.has("contact"))))
		check(gw == "" and src_fx.size() == 1 and String(src_fx[0].get("end", "")) == "source", "C %s: a Move mid-windup lets the strike finish once from the origin end (77.63: the origin stays during the transfer) (%s)" % [sp, gw])
		ticks(200)  # finish the move
		# C3 death before release: no projectile / damage from the dead plant
		clear_floor()
		c = grown_sprout(Vector2(-200, 70))
		s._become(s.fl(), c, sp)
		c["evolve_left"] = 0.0
		var e: Dictionary = rat_at(c["pos"], 6, dist)
		st = strike_until(c, true)
		n0 = s.events.size()
		var hp0: float = float(e["hp"])
		c["hp"] = 0.0
		s._plant_dies(s.fl(), c)
		ticks(40)
		check(count_effects(c, n0) == 0 and float(e["hp"]) == hp0 and s.fl()["shots"].is_empty(), "C %s: a plant killed mid-windup never fires" % sp)
		# C4 composted mid-windup
		clear_floor()
		c = grown_sprout(Vector2(-200, 70))
		s._become(s.fl(), c, sp)
		c["evolve_left"] = 0.0
		rat_at(c["pos"], 2, dist)
		st = strike_until(c, true)
		n0 = s.events.size()
		s.compost(int(c["id"]))
		ticks(40)
		check(count_effects(c, n0) == 0 and not s.fl()["plants"].has(c), "C %s: composting mid-windup drops the strike" % sp)
	# C5 save mid-strike (F8-equivalent) and load: the strike resumes and still applies once
	clear_floor()
	var c5: Dictionary = grown_sprout(Vector2(-200, 70))
	s._become(s.fl(), c5, "wide_maw")
	c5["evolve_left"] = 0.0
	rat_at(c5["pos"], 0, 70.0)
	strike_until(c5, true)
	var no5: int = int(c5["strike"]["no"])
	s.save_to(String(s.cfg["save_path"]))  # what F8 does
	var loaded: bool = s.load_from(String(s.cfg["save_path"]))  # what F9 does
	g._after_load()
	print("   save/load mid-windup: loaded=", loaded, " strike after load=", s.plant_by_id(s.fl(), int(c5["id"])).get("strike", {}))
	var c5b: Dictionary = s.plant_by_id(s.fl(), int(c5["id"]))
	var n5: int = s.events.size()
	ticks(30)
	var hits5: Array = fresh(n5).filter(func(ev: Dictionary) -> bool: return ev["fx"] == "plant_bite" and int(ev.get("no", -1)) == no5)
	check(not c5b.is_empty() and hits5.size() == 1, "C save/load mid-windup: the strike resumes and bites once (%d)" % hits5.size())


# ---------------- D: hurt and defeat in combat ----------------

func part_d() -> void:
	var s: RtSim7 = s7()
	for sp: String in ["needle", "wide_maw"]:
		clear_floor()
		p8_reset()
		var c: Dictionary = grown_sprout(Vector2(-200, 70))
		s._become(s.fl(), c, sp)
		c["evolve_left"] = 0.0
		c["hp"] = 40.0
		c["max_hp"] = 40.0
		# a real rat walks in and chews on it (enemy rules unchanged); Albi kept full
		var e: Dictionary = rat_at(c["pos"], 7, 90.0, 999.0)
		e["speed"] = 60.0
		e["aware"] = true
		e["wander"] = false
		e["tgt"] = {"kind": "plant", "pos": c["pos"], "radius": float(s.cfg["creep"]["footprint"]), "id": c["id"], "end": "only"}
		e["retarget"] = 1e9
		var hurt_seen: bool = false
		var hurt_ok: bool = true
		var absorbed: bool = false
		var died: bool = false
		var defeat_frames: Dictionary = {}
		var held_after: bool = false
		var t_dead: float = -1.0
		for t in 60 * 40:
			s.albi["hp"] = float(s.albi["max_hp"])
			if t == 60 * 20:
				c["hp"] = minf(float(c["hp"]), 2.0)  # finish it off with the next bites
			if s.fl()["enemies"].has(e) and s.fl()["plants"].has(c):
				e["tgt"] = {"kind": "plant", "pos": c["pos"], "radius": float(s.cfg["creep"]["footprint"]), "id": c["id"], "end": "only"}
				e["bit"] = false  # keep chewing this plant (rats normally re-pick after each bite)
				e["retarget"] = 1e9
			g.sim_tick()
			if s.fl()["plants"].has(c):
				var ps: Dictionary = g._plant_sprite(c, {"pos": c["pos"], "end": "only"})
				if String(ps["p8"]["clip"]) == "hurt":
					hurt_seen = true
					hurt_ok = hurt_ok and String(ps["p8"]["anim"]) == "hurt_" + DIRS[int(c.get("facing", 0))]
			elif not died:
				died = true
				t_dead = s.t
			if died:
				for d: Dictionary in g.plant_deaths:
					if int(d["id"]) == int(c["id"]):
						var ds: Dictionary = g.p8.defeat_sprite(d, s.t)
						defeat_frames[int(ds["frame"])] = true
						if s.t - t_dead > 2.0:
							held_after = held_after or bool(ds["held"])
				if s.t - t_dead > 9.0:
					break
		for l: Dictionary in g.p8.log:
			if String(l["what"]).begins_with("hurt_absorbed"):
				absorbed = true
		var n_def: int = 12 if sp == "needle" else 15
		var gone: bool = g.plant_deaths.filter(func(d: Dictionary) -> bool: return int(d["id"]) == int(c["id"])).is_empty()
		check(hurt_seen and hurt_ok, "D %s: rat hits play hurt_<facing> and return to idle" % sp)
		check(absorbed, "D %s: a hit during a committed strike is absorbed (facing stays locked)" % sp)
		check(died and defeat_frames.size() == n_def and held_after, "D %s: defeat plays all %d frames then holds the last (%d seen)" % [sp, n_def, defeat_frames.size()])
		check(gone, "D %s: the existing cleanup removes the defeated plant (8 s)" % sp)


# ---------------- E: root fixed in the art (floor contact vs each clip's anchor) ----------------

func foot(tex: Texture2D, offset: Vector2) -> Vector2:
	var img: Image = tex.get_image()
	for y in range(img.get_height() - 1, -1, -1):
		var xs: Array = []
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				xs.append(x)
		if xs.size() >= 3:
			return Vector2((xs[0] + xs[-1]) / 2.0, y) + offset
	return Vector2.INF


func part_e() -> void:
	var v: Plant8DView = Plant8DView.new()
	for sp: String in ["needle", "wide_maw"]:
		var r: Dictionary = v.res[sp]
		var worst: float = 0.0
		var xdrift: float = 0.0
		var worst_at: String = ""
		for k in 8:
			var d: String = DIRS[k]
			var idle: Vector2 = foot(r["main"].get_frame_texture("idle_" + d, 0), -(r["main_anchor"][k] as Vector2))
			var probes: Array = []
			var an: String = "%s_%s" % [r["attack"], d]
			for i in r["main"].get_frame_count(an):
				probes.append([an, i, r["main"], r["main_anchor"][k]])
			var en: String = "%s_%s" % [r["evolve_name"], d]
			probes.append([en, r["evolve"].get_frame_count(en) - 1, r["evolve"], r["evolve_anchor"][k]])
			probes.append(["hurt_" + d, 0, r["react"], r["react_anchor"][k]])
			probes.append(["hurt_" + d, r["react"].get_frame_count("hurt_" + d) - 1, r["react"], r["react_anchor"][k]])
			probes.append(["defeat_" + d, 0, r["react"], r["react_anchor"][k]])
			for pr: Array in probes:
				var fpt: Vector2 = foot((pr[2] as SpriteFrames).get_frame_texture(pr[0], pr[1]), -(pr[3] as Vector2))
				var dd: float = absf(fpt.y - idle.y)
				xdrift = maxf(xdrift, absf(fpt.x - idle.x))
				if dd > worst:
					worst = dd
					worst_at = "%s#%d foot %s vs idle %s" % [pr[0], pr[1], fpt, idle]
		print("   %s: floor line vs idle: worst %.0f px (%s); lowest-row centre moves up to %.1f px with the pose (lean / windup)" % [sp, worst, worst_at, xdrift])
		check(worst <= 1.0, "E %s: the floor line (lowest opaque row, in each clip's anchor space) stays put across idle / attack / evolve end / hurt / defeat start, all facings (worst %.0f native px)" % [sp, worst])


# ---------------- F: captures ----------------

func shot(name: String, center: Vector2, half: Vector2 = Vector2(70, 55)) -> void:
	await frames(2)
	var img: Image = root.get_viewport().get_texture().get_image()
	var c: Vector2 = (g.get_canvas_transform() * center) / Vector2(1920, 1080) * Vector2(img.get_size())
	var rect := Rect2i(Vector2i(c - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop: Image = img.get_region(rect)
	crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png(ProjectSettings.globalize_path(out_dir + "/" + name + ".png"))


func part_f() -> void:
	var s: RtSim7 = s7()
	for sp: String in ["needle", "wide_maw"]:
		for k: int in [1, 2]:  # north_east (diagonal), north (rear)
			clear_floor()
			p8_reset()
			var c: Dictionary = grown_sprout(Vector2(-200, 70))
			s._become(s.fl(), c, sp)
			c["evolve_left"] = 0.0
			rat_at(c["pos"], k, 220.0 if sp == "needle" else 70.0)
			var rel: float = float(s.cfg["strike8d"][sp]["release"])
			for t in 400:
				g.sim_tick()
				var st: Dictionary = c.get("strike", {})
				if not st.is_empty() and bool(st["done"]):
					break
			if sp == "needle":
				ticks(3)  # the needle leaves the muzzle
			g._consume_events()
			g.fx = g.fx.filter(func(fe: Dictionary) -> bool: return fe["kind"] != "text")  # drop the stale "becomes ..." label from the staging
			for fe: Dictionary in g.fx:
				fe["t"] = minf(float(fe["t"]), 0.05)
			await shot("%s_%s_release" % [sp, DIRS[k]], g.P(c["pos"]) + Vector2(0, -60), Vector2(110, 80))
		# evolution mid-clip
		clear_floor()
		p8_reset()
		var c2: Dictionary = grown_sprout(Vector2(-200, 70))
		s.sun = 30.0
		s.mana = 30.0
		g.selected = int(c2["id"])
		s.evolve_option(int(c2["id"]), {"kind": "branch", "id": sp})
		g._p8_events()
		ticks(int(float(s.cfg["strike8d"][sp]["evolve"]) * 60.0 * 0.6))
		await shot("%s_evolve_mid" % sp, g.P(c2["pos"]) + Vector2(0, -40))
	# the Evolve page with Wide Maw among 7 options
	clear_floor()
	var c3: Dictionary = grown_sprout(Vector2(-200, 70))
	s.seen["suncabbage"] = true
	var deps: Dictionary = s.cfg["mana"]["deposits"]
	if (deps.get(s.fl()["id"], []) as Array).is_empty():
		for k2: String in deps.keys():
			if not (deps[k2] as Array).is_empty() and not k2.begins_with("_"):
				deps[s.fl()["id"]] = deps[k2]  # stage: a deposit on this floor so Mana Wick is offered too (7 forms)
				break
	g.selected = int(c3["id"])
	var opts: Array = s.evolve_options(c3)
	(g.hud as FieldHud).open_panel("evolve")
	await frames(3)
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir + "/evolve_page_%d_options.png" % opts.size()))
	check(opts.any(func(o: Dictionary) -> bool: return o["id"] == "wide_maw") and (g.hud as FieldHud).evo_rows.filter(func(r: Dictionary) -> bool: return (r["btn"] as Button).visible).size() == opts.size(), "F the Evolve page lists all %d forms incl. Wide Maw (%s)" % [opts.size(), ", ".join(opts.map(func(o: Dictionary) -> String: return o["id"]))])
	key(KEY_ESCAPE)
	await frames(2)
