extends SceneTree
## 77.63 sprout team pass, in the playable B1F scene (EcoGame_v7, default FieldHud), sim-driven:
##  I  idle loops: both plants, all 8 facings animate; idle anchors = attack anchors; the evolution's last frame and
##     the idle's frame 0 line up pixel for pixel (no jump), and in play the handoff lands on idle frame 0
##  G  Move during an active wave (rats on both ends): the destination grows in while the origin is still drawn,
##     then the origin withers; both ends strike under the graft rules (power = that end's strength, gated at
##     min_strength_to_fire); every strike applies once; same plant (id, species, HP, lineage) after
##  C  Compost each plant: the refund is paid once at the transaction; the receipt (flash, +N, Albi's grin) follows
##     it once, after the nutrients reach Albi
##  A  Albi's reactions: watches an evolution and grins on its first confirmed hit; follows a Move; grins at a
##     compost receipt
##  F  shared fight: Albi bites the rat reaching him while the Needle and Wide Maw strike other rats; a sprout
##     reaction never shows while Albi bites, feeds or is hit
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/sprout_team_checks.gd

var g: Node
var ok := 0
var bad := 0
var out_dir: String = "res://docs/rt/v8/sprout_team_captures"
const DIRS: Array = ["east", "north_east", "north", "north_west", "west", "south_west", "south", "south_east"]


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "21")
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


## one sim tick plus the per-frame presentation upkeep the game does in _process
func tick() -> void:
	collect()
	g.sim_tick()
	g._compost8_step()
	g._react_step()


## events seen since the last collect() (robust to the frame loop clearing sim.events during awaits)
var ev_idx: int = 0
var ev_log: Array = []


func collect() -> void:
	var evs: Array = s7().events
	if evs.size() < ev_idx:
		ev_idx = 0
	ev_log.append_array(evs.slice(ev_idx))
	ev_idx = evs.size()


func ticks(n: int) -> void:
	for i in n:
		tick()


func clear_floor() -> void:
	var s: RtSim7 = s7()
	g.selected = -1
	g.mode = ""
	for c: Dictionary in s.fl()["plants"].duplicate():
		s.fl()["plants"].erase(c)
	s.fl()["enemies"].clear()
	s.fl()["shots"].clear()
	s.fl()["bodies"].clear()
	s.fetches.clear()
	s.meal = {}
	g.plant_deaths.clear()
	g.fx.clear()
	g.compost_fx.clear()
	g._compost8_clear()
	g.recoils.clear()
	g._p8_events()
	s.events.clear()
	g.react = {}
	g.p8 = Plant8DView.new()
	ev_idx = 0
	ev_log.clear()


func evolved(sp: String, off: Vector2) -> Dictionary:
	var s: RtSim7 = s7()
	s.food = 300.0
	s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	s._become(s.fl(), c, sp)
	c["evolve_left"] = 0.0
	return c


func rat(at: Vector2, hp: float = 999.0, speed: float = 0.0) -> Dictionary:
	var e: Dictionary = s7().spawn_at("rat", at)
	e["hp"] = hp
	e["max_hp"] = hp
	e["speed"] = speed
	e["pos"] = at
	return e


func ground_dir(k: int, dist: float) -> Vector2:
	var a: float = k * PI / 4.0
	return Vector2(cos(a), -sin(a) / float(s7().cfg["strike8d"]["cam_s"])) * dist


func shot(name: String, center: Vector2, half: Vector2 = Vector2(150, 90)) -> void:
	await frames(2)
	var img: Image = root.get_viewport().get_texture().get_image()
	var c: Vector2 = (g.get_canvas_transform() * center) / Vector2(1920, 1080) * Vector2(img.get_size())
	var rect := Rect2i(Vector2i(c - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop: Image = img.get_region(rect)
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
	crop.save_png(ProjectSettings.globalize_path(out_dir + "/" + name + ".png"))


func _run() -> void:
	await frames(4)
	var s: RtSim7 = s7()
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	g.idles.wait = 1e9
	g.paused = true
	s.seen["tank"] = true
	part_i()
	await part_i_play()
	await part_g()
	await part_c()
	await part_a()
	await part_f()
	print("%d ok, %d failed" % [ok, bad])
	print("DONE")
	quit(1 if bad > 0 else 0)


# ---------------- I: idle loops ----------------

func opaque(tex: Texture2D) -> Dictionary:
	var img: Image = tex.get_image()
	var px: Dictionary = {}
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				px[Vector2i(x, y)] = c
	return px


## fraction of differing opaque pixels between two frames placed by their anchors (root at 0,0)
func diff(a: Texture2D, aa: Vector2, b: Texture2D, ba: Vector2) -> float:
	var pa: Dictionary = opaque(a)
	var pb: Dictionary = opaque(b)
	var keys: Dictionary = {}
	var sa: Dictionary = {}
	for k: Vector2i in pa:
		sa[k - Vector2i(aa)] = pa[k]
		keys[k - Vector2i(aa)] = true
	var sb: Dictionary = {}
	for k2: Vector2i in pb:
		sb[k2 - Vector2i(ba)] = pb[k2]
		keys[k2 - Vector2i(ba)] = true
	var n: int = 0
	for k3: Vector2i in keys:
		if not sa.has(k3) or not sb.has(k3) or (sa[k3] as Color).to_rgba32() != (sb[k3] as Color).to_rgba32():
			n += 1
	return float(n) / maxf(1.0, float(keys.size()))


func part_i() -> void:
	var v: Plant8DView = Plant8DView.new()
	for sp: String in ["needle", "wide_maw"]:
		var r: Dictionary = v.res[sp]
		var worst_evo: float = 0.0
		var worst_atk: float = 0.0
		var anchors_ok: bool = true
		var frames_ok: bool = true
		for k in 8:
			var d: String = DIRS[k]
			var idle_sf: SpriteFrames = r["idle"]
			anchors_ok = anchors_ok and v.idle_anchor(sp, k) == (r["main_anchor"][k] as Vector2)
			frames_ok = frames_ok and idle_sf.get_frame_count("idle_" + d) >= 6 and idle_sf.get_animation_loop("idle_" + d)
			var en: String = "%s_%s" % [r["evolve_name"], d]
			var evo_last: Texture2D = (r["evolve"] as SpriteFrames).get_frame_texture(en, (r["evolve"] as SpriteFrames).get_frame_count(en) - 1)
			worst_evo = maxf(worst_evo, diff(evo_last, r["evolve_anchor"][k], idle_sf.get_frame_texture("idle_" + d, 0), v.idle_anchor(sp, k)))
			var an: String = "%s_%s" % [r["attack"], d]
			var main: SpriteFrames = r["main"]
			worst_atk = maxf(worst_atk, diff(main.get_frame_texture("idle_" + d, 0), r["main_anchor"][k], idle_sf.get_frame_texture("idle_" + d, 0), v.idle_anchor(sp, k)))
		check(anchors_ok and frames_ok, "I %s: an animated idle loop for all 8 facings, anchored like the attack pack" % sp)
		print("   %s: evolution end vs idle frame 0, worst %.1f%% pixels differ; attack-pack neutral vs loop frame 0, worst %.1f%%" % [sp, worst_evo * 100.0, worst_atk * 100.0])
		check(worst_evo <= 0.02, "I %s: evolution's last frame = idle frame 0 in every facing (no jump; worst %.1f%%)" % [sp, worst_evo * 100.0])


func part_i_play() -> void:
	var s: RtSim7 = s7()
	for sp: String in ["needle", "wide_maw"]:
		clear_floor()
		s.food = 300.0
		s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-220, 80))
		var c: Dictionary = s.fl()["plants"][-1]
		c["grow"] = 1.0
		s.sun = 30.0
		s.mana = 30.0
		s.evolve_option(int(c["id"]), {"kind": "branch", "id": sp})
		g._p8_events()
		var seen_idle_frames: Dictionary = {}
		var first_idle: int = -1
		var was_evolve: bool = false
		for i in 60 * 5:
			tick()
			var sp8: Dictionary = g._plant_sprite(c, {"pos": c["pos"], "end": "only"})["p8"]
			if String(sp8["clip"]) == "evolve":
				was_evolve = true
			elif was_evolve and first_idle < 0:
				first_idle = int(sp8["frame"])
			if String(sp8["clip"]) == "idle":
				seen_idle_frames[int(sp8["frame"])] = true
		check(was_evolve and first_idle == 0 and seen_idle_frames.size() >= 6, "I %s in play: evolution hands off on idle frame 0 and the idle animates (%d frames seen)" % [sp, seen_idle_frames.size()])


# ---------------- G: Move during a wave ----------------

func part_g() -> void:
	var s: RtSim7 = s7()
	var min_str: float = float(s.cfg["graft"]["min_strength_to_fire"])
	var ow: float = float(s.cfg["graft"]["overlap_power"])
	for sp: String in ["needle", "wide_maw"]:
		clear_floor()
		var c: Dictionary = evolved(sp, Vector2(-240, 70))
		c["hp"] = 30.0
		c["max_hp"] = 30.0
		var dist: float = 160.0 if sp == "needle" else 70.0
		var to: Vector2 = Vector2.INF
		for q: Vector2 in s.move_spots(c):
			if q.distance_to(c["pos"]) > 150.0 and q.distance_to(c["pos"]) < 260.0 and q.distance_to(s.fl()["heart"]) > 200.0:
				to = q
				break
		# a wave on both ends: tough stationary rats near the origin and near the destination
		rat(Vector2(c["pos"]) + ground_dir(4, dist))
		rat(to + ground_dir(0, dist))
		ticks(40)  # the origin is fighting
		var id0: int = int(c["id"])
		var hp0: float = float(c["hp"])
		var lin0: Array = (c["lineage"] as Array).duplicate()
		s.food = 100.0
		var why: String = s.graft(id0, to)
		var starts: Array = []
		var effects: Array = []
		var overlap_both: bool = false
		var wither_done: bool = false
		var power_ok: bool = true
		var shot_mid: bool = false
		collect()
		var l0: int = ev_log.size()
		for i in 60 * 4:
			tick()
			if not c["graft"].is_empty():
				var p: float = float(c["graft"]["p"])
				var src: Dictionary = g._plant_sprite(c, {"pos": c["pos"], "end": "source"})
				var dst: Dictionary = g._plant_sprite(c, {"pos": c["graft"]["to"], "end": "dest"})
				var sa: float = (src["mod"] as Color).a
				var da: float = (dst["mod"] as Color).a
				if sa > 0.2 and da > 0.2:
					overlap_both = true
					if not shot_mid and p > 0.5:
						shot_mid = true
						collect()
						await shot("graft_overlap_%s" % sp, g.P(Vector2(c["pos"]).lerp(to, 0.5)) + Vector2(0, -60), Vector2(200, 100))
				if p > 0.94 and sa <= 0.001:
					wither_done = true
		collect()
		for ev: Dictionary in ev_log.slice(l0):
			if int(ev.get("id", -1)) != id0:
				continue
			if ev["fx"] == "strike_start":
				starts.append(ev)
			elif (ev["fx"] == "spit" and ev.has("muzzle")) or (ev["fx"] == "plant_bite" and ev.has("contact")):
				effects.append(ev)
		var src_n: int = 0
		var dst_n: int = 0
		for st: Dictionary in starts:
			var e2: String = String(st["end"])
			if e2 == "source":
				src_n += 1
			elif e2 == "dest":
				dst_n += 1
			if e2 != "only":
				power_ok = power_ok and float(st["power"]) >= min_str - 0.001 and float(st["power"]) <= ow + 0.001
		var nos: Array = effects.map(func(x: Dictionary) -> int: return x["no"])
		var once: bool = true
		for no in nos:
			once = once and nos.count(no) == 1
		print("   %s Move: strikes from origin %d, destination %d, after %d; effects %d" % [sp, src_n, dst_n, starts.size() - src_n - dst_n, effects.size()])
		check(why == "" and src_n >= 1 and dst_n >= 1 and power_ok, "G %s: both ends strike during the Move at reduced strength (origin %d, destination %d)" % [sp, src_n, dst_n])
		check(once, "G %s: every strike applies once (%d effects)" % [sp, effects.size()])
		check(overlap_both and wither_done, "G %s: the destination grows in while the origin is still shown, then the origin withers away" % sp)
		check(s.fl()["plants"].has(c) and int(c["id"]) == id0 and String(c["species"]) == sp and float(c["hp"]) <= hp0 and c["lineage"] == lin0 and c["graft"].is_empty() and (c.get("strike_src", {}) as Dictionary).is_empty() and Vector2(c["pos"]).distance_to(to) < 1.0,
				"G %s: same plant after the Move (id, species, lineage, HP carried; origin strike cleared)" % sp)


# ---------------- C: compost each plant ----------------

func part_c() -> void:
	var s: RtSim7 = s7()
	for sp: String in ["needle", "wide_maw"]:
		clear_floor()
		var c: Dictionary = evolved(sp, Vector2(-240, 70))
		ticks(10)
		g._plant_sprite(c, {"pos": c["pos"], "end": "only"})  # the last drawn sprite (what the game caches)
		var ret: int = s.compost_return(c)
		var f0: float = s.food
		var l0: int = g.cue_log.size()
		var fx0: int = g.fx.size()
		var n0: int = s.events.size()
		var why: String = s.compost(int(c["id"]))
		var paid_at_event: float = s.food - f0
		g._consume_events()
		var t_event: float = s.t
		var receipt_t: float = -1.0
		var mid_shot: bool = false
		for i in 60 * 3:
			tick()
			g._consume_events()
			if not mid_shot and s.t - t_event > 1.95:
				mid_shot = true
				await shot("compost_receipt_%s" % sp, g.P(s.fl()["heart"]) + Vector2(-200, -40), Vector2(240, 110))
		var receipts: Array = g.cue_log.slice(l0).filter(func(l: Dictionary) -> bool: return l["what"] == "compost_receipt")
		if not receipts.is_empty():
			receipt_t = float(receipts[0]["t"])
		var composted: Array = s.events.slice(n0).filter(func(e: Dictionary) -> bool: return e["fx"] == "composted")
		var floats: Array = g.fx.slice(fx0).filter(func(e: Dictionary) -> bool: return e["kind"] == "text" and String(e["text"]) == "+%d" % ret)
		check(why == "" and absf(paid_at_event - ret) < 0.01 and absf(s.food - f0 - ret) < 1.01, "C %s: refund %d paid once, at the transaction (Morsels +%.0f)" % [sp, ret, s.food - f0])
		check(receipts.size() == 1 and receipt_t >= t_event + float(g.COMPOST8_RECEIPT) - 0.02 and g.compost8.is_empty(), "C %s: one receipt, %.2f s after payment (nutrients reached Albi), visual cleaned up" % [sp, receipt_t - t_event])
		print("   %s compost: composted events %d, receipt floats %d" % [sp, composted.size(), floats.size()])


# ---------------- A: Albi's reactions ----------------

func part_a() -> void:
	var s: RtSim7 = s7()
	# evolution -> first confirmed hit
	clear_floor()
	s.food = 300.0
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-220, 80))
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	s.sun = 30.0
	s.mana = 30.0
	var l0: int = g.react_log.size()
	s.evolve_option(int(c["id"]), {"kind": "branch", "id": "wide_maw"})
	g._p8_events()
	var watched: bool = false
	for i in 60:
		tick()
		watched = watched or g.react_ok()
	await shot("albi_watches_evolution", g.P(Vector2(s.fl()["heart"]).lerp(c["pos"], 0.5)) + Vector2(0, -60), Vector2(220, 100))
	rat(Vector2(c["pos"]) + ground_dir(0, 70.0), 999.0)
	var hit_seen: bool = false
	var grin_shot: bool = false
	for i2 in 60 * 4:
		tick()
		if not g.react.is_empty() and float(g.react.get("hit_t", -1.0)) >= 0.0:
			hit_seen = true
			if not grin_shot and s.t - float(g.react["hit_t"]) > 0.3:
				grin_shot = true
				await shot("albi_grins_first_hit", g.P(s.fl()["heart"]) + Vector2(-120, -60), Vector2(220, 100))
	var log: Array = g.react_log.slice(l0).map(func(l: Dictionary) -> String: return l["what"])
	check(watched and log.has("start_evolution") and log.has("first_hit") and hit_seen, "A Albi watches the evolution, then reacts to its first confirmed hit (%s)" % ", ".join(log))
	# graft
	clear_floor()
	var c2: Dictionary = evolved("needle", Vector2(-240, 70))
	var to: Vector2 = s.move_spots(c2)[0]
	for q: Vector2 in s.move_spots(c2):
		if q.distance_to(c2["pos"]) > 150.0:
			to = q
			break
	l0 = g.react_log.size()
	s.food = 100.0
	s.graft(int(c2["id"]), to)
	g._consume_events()
	var nod_ok: bool = false
	for i3 in 60 * 4:
		tick()
		g._consume_events()
		if not c2["graft"].is_empty() and float(c2["graft"]["p"]) > 0.85:
			nod_ok = nod_ok or g.react_ok()
	var log2: Array = g.react_log.slice(l0).map(func(l: Dictionary) -> String: return l["what"])
	check(log2.has("start_graft") and log2.has("end_graft") and nod_ok, "A Albi follows the Move and nods as it completes (%s)" % ", ".join(log2))
	# compost receipt -> grin
	l0 = g.react_log.size()
	s.compost(int(c2["id"]))
	g._consume_events()
	var grin_at_receipt: bool = false
	for i4 in 60 * 3:
		tick()
		if not g.react.is_empty() and String(g.react["kind"]) == "compost" and s.t >= float(g.react["receipt_at"]):
			grin_at_receipt = grin_at_receipt or g.react_ok()
	var log3: Array = g.react_log.slice(l0).map(func(l: Dictionary) -> String: return l["what"])
	check(log3.has("start_compost") and grin_at_receipt, "A Albi grins when the compost receipt arrives (%s)" % ", ".join(log3))


# ---------------- F: shared fight ----------------

func part_f() -> void:
	var s: RtSim7 = s7()
	clear_floor()
	var nd: Dictionary = evolved("needle", Vector2(-260, 60))
	var mw: Dictionary = evolved("wide_maw", Vector2(230, 90))
	# a fresh evolution reaction is running when the fight starts (worst case for priority)
	s.food = 300.0
	s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-60, 170))
	var sp3: Dictionary = s.fl()["plants"][-1]
	sp3["grow"] = 1.0
	s.sun = 30.0
	s.evolve_option(int(sp3["id"]), {"kind": "branch", "id": "tank"})
	g._p8_events()
	var heart: Vector2 = s.fl()["heart"]
	var r_albi: Dictionary = rat(heart + Vector2(60, -20), 999.0, 40.0)
	r_albi["aware"] = true
	r_albi["tgt"] = {"kind": "heart", "pos": heart, "radius": float(s.cfg["albi"]["radius"])}
	var r_nd: Dictionary = rat(Vector2(nd["pos"]) + ground_dir(3, 180.0), 999.0)
	var r_mw: Dictionary = rat(Vector2(mw["pos"]) + ground_dir(1, 70.0), 999.0)
	var n0: int = s.events.size()
	var bite_frames: int = 0
	var react_while_busy: int = 0
	var react_free_frames: int = 0
	var shot_done: bool = false
	for i in 60 * 6:
		s.albi["hp"] = float(s.albi["max_hp"])
		tick()
		var busy: bool = (g.bridge as FeedV5Bridge).biting() or not s.meal.is_empty() or g.rv_state()["mode"] != "" or s.t - g.last_hit_albi < 0.35
		if (g.bridge as FeedV5Bridge).biting():
			bite_frames += 1
			if not shot_done and s.t > 1.0:
				shot_done = true
				await shot("shared_fight_albi_bites", g.P(heart) + Vector2(0, -40), Vector2(330, 120))
		if busy and g.react_ok():
			react_while_busy += 1
		if not busy and g.react_ok():
			react_free_frames += 1
	var evs: Array = s.events.slice(n0)
	var albi_bites: int = evs.filter(func(e: Dictionary) -> bool: return e["fx"] == "albi_bite").size()
	var nd_tgts: Dictionary = {}
	var mw_tgts: Dictionary = {}
	for e: Dictionary in evs:
		if e["fx"] == "strike_start" and int(e["id"]) == int(nd["id"]):
			nd_tgts[int(e["target"])] = true
		if e["fx"] == "strike_start" and int(e["id"]) == int(mw["id"]):
			mw_tgts[int(e["target"])] = true
	print("   shared fight: Albi bites %d (bite frames %d), Needle targets %s, Wide Maw targets %s, reaction frames free %d / while busy %d" % [albi_bites, bite_frames, nd_tgts.keys(), mw_tgts.keys(), react_free_frames, react_while_busy])
	check(albi_bites >= 2 and bite_frames > 0, "F Albi bites the rat reaching him (%d bites, his existing bite clip shown)" % albi_bites)
	check(nd_tgts.has(int(r_nd["id"])) and not nd_tgts.has(int(r_albi["id"])) and mw_tgts.has(int(r_mw["id"])) and not mw_tgts.has(int(r_albi["id"])), "F the Needle and Wide Maw handle their own rats meanwhile")
	check(react_while_busy == 0, "F a sprout reaction never takes Albi's body while he bites, feeds or is hit (%d frames)" % react_while_busy)
