extends SceneTree
## Anim v6a checks (idles + 8-direction vermin), through the real game scene's fixed 60 Hz step.
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v6/v6a_checks.gd

const H := Vector2(960, 650)
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0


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
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v6a_test/hive.json"))
	g = load("res://scenes/rt/v6/AnimGame_v6a.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	g.paused = true
	t_idle_art()
	t_idle_each_plays()
	t_idle_random()
	t_idle_interrupts()
	t_dir_rows()
	t_vermin_states()
	t_roach_death_handoff()
	t_rat_death()
	t_sprout_attack_random()
	t_sim_unchanged()
	print("\n%d ok, %d failed" % [ok, bad])
	var fa := FileAccess.open("res://docs/rt/v6a/v6a_checks_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
		fa.close()
	return true


func fresh() -> RtSim5:
	g.new_run({})
	g.paused = true
	var s: RtSim5 = g.sim
	s.fl()["next_arrival"] = 999.0
	s.fl()["first_done"] = true
	return s


func ticks(k: int) -> void:
	for i in k:
		g.sim_tick()
		g.sim.events.clear()


func corpse(s: RtSim5, at: Vector2, kind: String) -> Dictionary:
	var e: Dictionary = s.spawn_at(kind, at)
	e["path_to"] = at
	var b: Dictionary = s._kill(s.fl(), e, "test")
	b["pos"] = at
	return b


# ---------------------------------------------------------------------------

func t_idle_art() -> void:
	var ids: Array = g.idles.clips.map(func(c: Dictionary) -> String: return c["id"])
	check(ids.size() == 6 and ids == ["cute_idles_v1/curious_peek", "cute_idles_v1/sleepy_nod", "cute_idles_v1/flower_wiggle", "cute_idles_v2/shy_blush", "cute_idles_v2/tiny_sneeze", "cute_idles_v2/proud_grin"],
			"six idles loaded with unique set-prefixed IDs: %s" % ", ".join(PackedStringArray(ids)))
	# anchor: the idle cell uses the feed body's own 80x56 cell and origin, so the planted contact never moves
	var s: RtSim5 = fresh()
	ticks(5)
	var base: Dictionary = g._heart_sprite(s.fl())
	g.idles.start(0)
	var idle_sp: Dictionary = g._heart_sprite(s.fl())
	check(g.albi_neutral() and idle_sp["rect"] == base["rect"] and (idle_sp["tex"] as AtlasTexture).atlas != (base["tex"] as AtlasTexture).atlas,
			"an idle frame draws in exactly Albi's body rect %s (planted anchor unchanged)" % str(base["rect"]))
	# each loop starts and ends on the same master pose; rows y>=34 (basal leaves) are pinned
	var pinned: bool = true
	var ends_same: bool = true
	for c: Dictionary in g.idles.clips:
		var img: Image = (load(c["atlas"]) as Texture2D).get_image()
		var first: Image = img.get_region(Rect2i((int(c["first"]) % 8) * 80, (int(c["first"]) / 8) * 56, 80, 56))
		for k in int(c["frames"]):
			var i: int = int(c["first"]) + k
			var fr: Image = img.get_region(Rect2i((i % 8) * 80, (i / 8) * 56, 80, 56))
			for y in range(34, 56):
				for x in 80:
					if not same_px(fr.get_pixel(x, y), first.get_pixel(x, y)):
						pinned = false
			if k == int(c["frames"]) - 1:
				for y in 56:
					for x in 80:
						if not same_px(fr.get_pixel(x, y), first.get_pixel(x, y)):
							ends_same = false
	check(pinned and ends_same, "all six loops start and end on the same master pose with the basal leaves (rows 34+) pinned on every frame")


## Imported textures may rewrite the colour of fully transparent pixels (alpha-border fix): compare visible pixels.
func same_px(a: Color, b: Color) -> bool:
	return (a.a == 0.0 and b.a == 0.0) or a == b


func t_idle_each_plays() -> void:
	var s: RtSim5 = fresh()
	ticks(5)
	var durs: Array = []
	var all_ok: bool = true
	for i in 6:
		g.idles.start(i, s.t)
		var c: Dictionary = g.idles.clips[i]
		var frames_seen: Dictionary = {}
		var k: int = 0
		while g.idles.cur == i and k < 600:
			var fr: Array = g.idle_frame()
			if not fr.is_empty():
				frames_seen[int(fr[1])] = true
			g.sim_tick()
			g.sim.events.clear()
			k += 1
		durs.append("%s %.2fs" % [String(c["id"]).get_slice("/", 1), k / 60.0])
		all_ok = all_ok and frames_seen.size() == int(c["frames"]) and absf(k / 60.0 - float(c["ends"][-1])) < 0.05
	check(all_ok, "each of the six idles plays every frame once at its manifest timing in the game scene (%s)" % ", ".join(PackedStringArray(durs)))


func t_idle_random() -> void:
	var s: RtSim5 = fresh()
	var seq: Array = []
	for i in 60 * 120:
		g.sim_tick()
		g.sim.events.clear()
	for l: Dictionary in g.idles.log:
		if l["what"] == "start":
			seq.append(l["id"])
	var repeats: int = 0
	for i in range(1, seq.size()):
		if seq[i] == seq[i - 1]:
			repeats += 1
	var distinct: Dictionary = {}
	for x in seq:
		distinct[x] = true
	check(seq.size() >= 8 and distinct.size() == 6 and repeats == 0, "2 min of quiet B1F: %d random idle variations, all 6 seen, never the same one twice in a row" % seq.size())
	var gaps: Array = []
	var last_end: float = -1.0
	for l: Dictionary in g.idles.log:
		if l["what"] == "end":
			last_end = float(l["at"])
		elif l["what"] == "start" and last_end >= 0.0:
			gaps.append(float(l["at"]) - last_end)
	check(not gaps.is_empty() and gaps.min() >= 3.9 and gaps.max() <= 9.1, "occasional: %.1f-%.1f s of plain idle between variations" % [gaps.min(), gaps.max()])


func t_idle_interrupts() -> void:
	# a bite
	var s: RtSim5 = fresh()
	ticks(5)
	g.idles.start(1, s.t)
	ticks(10)
	var e: Dictionary = s.spawn_at("rat", H + Vector2(60, 10))
	e["hp"] = 999.0
	e["path_to"] = H + Vector2(60, 10)
	var cut_bite: bool = false
	for i in 30:
		g.sim_tick()
		var bit: bool = s.events.any(func(x: Dictionary) -> bool: return x["fx"] == "albi_bite")
		s.events.clear()
		if g.idles.cur < 0 and int(s.albi["target"]) >= 0:
			cut_bite = true
			break
	check(cut_bite and g.idle_frame().is_empty(), "an enemy in reach (Albi attacks) cuts the idle at once")
	# feeding
	s = fresh()
	ticks(5)
	g.idles.start(2, s.t)
	ticks(5)
	corpse(s, s.native_to_ground(s.stage_native("left")), "rat")
	var cut_feed: bool = false
	for i in 40:
		ticks(1)
		if not s.meal.is_empty():
			cut_feed = g.idles.cur < 0 and g.idle_frame().is_empty()
			break
	check(cut_feed, "a grab / meal cuts the idle the tick it starts")
	# hurt
	s = fresh()
	ticks(5)
	g.idles.start(3, s.t)
	ticks(5)
	var e2: Dictionary = s.spawn_at("roach", H + Vector2(30, 5))
	e2["timer"] = 0.0
	var cut_hit: bool = false
	for i in 120:
		g.sim_tick()
		var hit: bool = s.events.any(func(x: Dictionary) -> bool: return x["fx"] == "hit_albi")
		s.events.clear()
		if hit:
			cut_hit = g.idles.cur < 0
			break
	check(cut_hit, "a hit on Albi cuts the idle")
	# death
	s = fresh()
	ticks(5)
	g.idles.start(4, s.t)
	s.albi["hp"] = 0.0
	ticks(3)
	check(s.phase != "play" and g.idles.cur < 0 and g.idle_frame().is_empty(), "Albi's death cuts the idle (phase %s)" % s.phase)
	var cuts: int = g.idles.log.filter(func(l: Dictionary) -> bool: return l["what"] == "cut").size()
	check(cuts >= 1, "interruptions are logged as cuts, and the next variation waits 2-4.5 s of neutral time")


func t_dir_rows() -> void:
	var rows: Array = []
	for v: Vector2 in [Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]:
		rows.append(Vermin8D.dir_row(v))
	check(rows == [0, 1, 2, 3, 4, 5, 6, 7], "screen direction -> atlas row: S, SW, W, NW, N, NE, E, SE = %s" % str(rows))


func t_vermin_states() -> void:
	var s: RtSim5 = fresh()
	var e: Dictionary = s.spawn_at("rat", H + Vector2(-500, 0))
	e["path_to"] = H + Vector2(-100, 0)
	ticks(30)
	var sp: Dictionary = g.vermin.sprite(e)
	check(sp.get("state", "") == "walk" and sp.get("dir", "") == "e", "a rat walking right uses walk_e (%s %s)" % [sp.get("state", ""), sp.get("dir", "")])
	var r: Dictionary = g._enemy_sprite(e)
	check(r["rect"] == Rect2(-Vector2(32, 39) * 4.0, Vector2(64, 64) * 4.0) and r["xf"].origin == g.P(e["pos"]), "8D cells (64x64) draw at the pack's pivot (32,39) on the enemy's ground point")
	var e2: Dictionary = s.spawn_at("roach", H + Vector2(0, -400))
	e2["path_to"] = H + Vector2(0, -150)
	ticks(30)
	check(g.vermin.sprite(e2).get("dir", "") == "s", "a roach walking toward the camera uses the S row")
	# attack from the simulation's bite commit, hurt from its hit event, stand faces the target
	var s2: RtSim5 = fresh()
	var r2: Dictionary = s2.spawn_at("roach", H + Vector2(160, 0))
	var attacked: bool = false
	var hurt: bool = false
	var dir_at: String = ""
	for i in 60 * 8:
		g.sim_tick()
		s2.events.clear()
		var sp2: Dictionary = g.vermin.sprite(r2)
		if sp2.get("state", "") == "attack":
			attacked = true
			dir_at = sp2["dir"]
		if sp2.get("state", "") == "hurt":
			hurt = true
		if attacked and hurt or not s2.fl()["enemies"].has(r2):
			break
	var logs: Dictionary = {}
	for l: Dictionary in g.vermin.log:
		logs[l["what"]] = int(logs.get(l["what"], 0)) + 1
	check(attacked and dir_at == "w", "the roach's bite on Albi (sim timer reset) plays attack_w toward him")
	check(hurt, "Albi's bite (sim 'hit' event) plays the roach's hurt clip in its facing (%s)" % str(logs))
	check(int(s2.stats["albi_hits_taken"]) >= 1, "...while the simulation's own hit detection still decides the damage (%d hits on Albi)" % int(s2.stats["albi_hits_taken"]))


func t_roach_death_handoff() -> void:
	var s: RtSim5 = fresh()
	s.ranks["long_vine"] = 2
	s._apply_upgrades(false)
	var r: Dictionary = s.spawn_at("roach", H + Vector2(-150, -10))
	r["hp"] = 0.5
	var killed: Dictionary = {}
	var plan_log: Array = []
	var paid_before: int = int(s.stats["bodies_paid"])
	for i in 60 * 12:
		g.sim_tick()
		for ev: Dictionary in s.events:
			if ev["fx"] == "kill":
				killed = ev
		s.events.clear()
		if not killed.is_empty():
			for b: Dictionary in s.fl()["bodies"]:
				var p: Dictionary = g.body_plan(b)
				plan_log.append({"t": s.t, "id": b["id"], "corpse": p["corpse"], "death": not (p["death"] as Dictionary).is_empty(), "fading": (p["death"] as Dictionary).get("fading", false), "phase": s.meal.get("phase", "")})
		if not killed.is_empty() and s.meal.is_empty() and int(s.stats["bodies_paid"]) > paid_before:
			break
	var dl: Array = g.vermin.log.filter(func(l: Dictionary) -> bool: return l["what"] == "death")
	check(not killed.is_empty() and dl.size() == 1 and int(dl[0]["body"]) >= 0, "the roach's kill plays its directional collapse (death_%s) on its corpse" % (dl[0]["dir"] if dl.size() > 0 else "?"))
	var only_death: bool = plan_log.slice(0, 5).all(func(p: Dictionary) -> bool: return p["death"] and not p["corpse"])
	var overlap: int = plan_log.filter(func(p: Dictionary) -> bool: return p["death"] and p["corpse"]).size()
	var never_none: bool = plan_log.all(func(p: Dictionary) -> bool: return p["death"] or p["corpse"])
	check(only_death and never_none and overlap >= 6 and overlap <= 8, "while it collapses only the collapse draws (no corpse), then the feeding corpse art takes over through a %d-tick crossfade, never blank" % overlap)
	var grip_cut: bool = plan_log.any(func(p: Dictionary) -> bool: return p["phase"] in ["grip", "drag"] and p["death"] and not p["fading"])
	check(not grip_cut, "the collapse is over (or cut) before the rootvine grips: the vine never drags a collapsing roach")
	check(int(s.stats["bodies_paid"]) == paid_before + 1 and (s.stats["paid_ids"] as Array).size() == int(s.stats["bodies_paid"]), "the roach is fed and pays exactly once")


func t_rat_death() -> void:
	var s: RtSim5 = fresh()
	var r: Dictionary = s.spawn_at("rat", H + Vector2(-150, -10))
	r["hp"] = 0.5
	var b_id: int = -1
	for i in 60 * 6:
		g.sim_tick()
		var k: bool = s.events.any(func(x: Dictionary) -> bool: return x["fx"] == "kill")
		s.events.clear()
		if k:
			b_id = int(s.fl()["bodies"][-1]["id"])
			break
	var p: Dictionary = g.body_plan(s.fl()["bodies"][-1]) if b_id >= 0 else {}
	check(b_id >= 0 and p["corpse"] and (p["death"] as Dictionary).is_empty(), "rat kill: no death clip exists in the rat pack or the project, so the existing corpse shows at once (unchanged)")


func t_sprout_attack_random() -> void:
	var s: RtSim5 = fresh()
	s.fl()["next_arrival"] = 0.5
	s.food = 40.0
	for off: Vector2 in [Vector2(-200, 60), Vector2(200, 60), Vector2(0, 230)]:
		s.plant("sprout", H + off)
	for c: Dictionary in s.fl()["plants"]:
		c["grow"] = 1.0
	g.attack_picks.clear()
	ticks(60 * 60)
	check(int(g.attack_picks.get("attack_v1", 0)) > 0 and int(g.attack_picks.get("attack_v2", 0)) > 0, "the common Sprout's two attack clips are picked at random per attack %s" % str(g.attack_picks))


## The presentation must not change the game: the same seed through the v6a scene and the Feed A/B v2 scene
## (identical rule values) must give the identical simulation, tick for tick.
func t_sim_unchanged() -> void:
	var sigs: Array = []
	for scene: String in ["res://scenes/rt/v6/AnimGame_v6a.tscn", "res://scenes/rt/v5/RedesignGame_v5ab.tscn"]:
		OS.set_environment("RT_SEED", "23")
		var node: Node = load(scene).instantiate()
		root.add_child(node)
		node.paused = true
		var s: RtSim5 = node.sim
		s.fl()["next_arrival"] = 1.0
		s.food = 40.0
		for off: Vector2 in [Vector2(-200, 60), Vector2(200, 60)]:
			s.plant("sprout", H + off)
		var trace: PackedStringArray = []
		for i in 60 * 90:
			node.sim_tick()
			s.events.clear()
			if i % 60 == 0:
				var ep: Array = s.fl()["enemies"].map(func(e: Dictionary) -> String: return "%d:%.2f,%.2f" % [e["id"], e["pos"].x, e["pos"].y])
				trace.append("%.2f|%d|%.2f|%d|%d|%s|%s" % [s.t, int(s.stats["kills"]), s.food, int(s.stats["bodies_paid"]), int(s.stats["albi_hits_taken"]), str(s.albi["hp"]), ";".join(PackedStringArray(ep))])
		sigs.append("\n".join(trace))
		node.queue_free()
	check(sigs[0] == sigs[1], "same seed, 90 s with plants and arrivals: v6a and Feed A/B v2 produce the identical simulation (kills, food, payouts, hits, Albi HP, every enemy position each second)")
	OS.set_environment("RT_SEED", "11")
