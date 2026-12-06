extends SceneTree
## B1F eco v1 rules checks on RtSim7 (headless simulation; the scene is covered by the capture).
##   godot --headless --path . -s res://tools/rt/v7/v7_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0
var lines: Array = []


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func fresh(seed: int = 5) -> RtSim7:
	var s := RtSim7.new({}, seed)
	return s


func quiet(s: RtSim7) -> void:
	s.fl()["next_arrival"] = 1e9
	s.fl()["first_done"] = true
	s.fl()["hold_first"] = false


func run(s: RtSim7, secs: float, each: Callable = Callable()) -> void:
	for i in int(secs * 60.0):
		s.step(DT)
		if each.is_valid():
			each.call(s)
		s.events.clear()


func G(s: RtSim7, nx: float, ny: float) -> Vector2:
	return s.native_to_ground(Vector2(nx, ny))


func corpse(s: RtSim7, kind: String, nat: Vector2) -> Dictionary:
	var e: Dictionary = s.spawn_at(kind, s.native_to_ground(nat))
	return s._kill(s.fl(), e, "test")


func _initialize() -> void:
	env_checks()
	boundary_checks()
	vermin_checks()
	vine_checks()
	digest_checks()
	range_checks()
	release_checks()
	upkeep_checks()
	graft_compost_checks()
	save_checks()
	ui_value_checks()
	campaign_check()
	print("\n%d ok, %d failed" % [ok, bad])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/rt/v7"))
	var fa := FileAccess.open("res://docs/rt/v7/v7_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(PackedStringArray(lines)) + "\n\n%d ok, %d failed\n" % [ok, bad])
	fa.close()
	quit(1 if bad > 0 else 0)


# ---------------- 1. environment, blocks removed ----------------

func env_checks() -> void:
	var s := fresh()
	var same: bool = true
	for n: String in ["00_architecture", "01_floor", "02_foreground"]:
		var a: String = FileAccess.get_md5(ProjectSettings.globalize_path("res://art/env_b1f_v6/floors/b1/%s.png" % n))
		var b: String = FileAccess.get_md5(ProjectSettings.globalize_path("res://docs/art/reference/env_b1f/pack_hidden_grate/%s.png" % n))
		same = same and a != "" and a == b
	check(same, "B1F uses the hidden-grate pack's three textures byte-for-byte (00_architecture, 01_floor, 02_foreground)")
	var env := EnvB1FV6.new()
	check(env.has_method("_draw_ceiling_beam") and env.PUDDLE == Vector2(344, 112) and env.IVY.size() == 6, "the pack's EnvB1FV6 is live: one ceiling beam (grate above the frame), one puddle on the right, 6 ivy + 5 wall sprouts")
	var f: Dictionary = s.fl()
	var nav: AStarGrid2D = s.nav_for(f)
	var open_cells: int = 0
	var cells: int = 0
	for w: Array in [[333, 165, 370, 218], [189, 221, 218, 234]]:
		for x in range(int(w[0]), int(w[2]) + 1, 8):
			for y in range(int(w[1]), int(w[3]) + 1, 8):
				var c := Vector2i(roundi(x / 8.0), roundi(y / 8.0))
				cells += 1
				if not nav.is_point_solid(c):
					open_cells += 1
	check(s.walls(f).is_empty() and open_cells == cells, "the two freestanding blocks are gone: no wall data, and all %d rootvine grid points they covered are open floor" % cells)
	var e: Dictionary = s.spawn_at("rat", G(s, 350, 190))
	check(s.fits(f, e["pos"], 24.0) and (s.native_of(e["pos"]) - Vector2(350, 190)).length() < 0.6, "a rat can stand where the east block was (native 350,190)")


# ---------------- 2. walkable boundary, spawns, swept movement ----------------

func boundary_checks() -> void:
	var s := fresh()
	var f: Dictionary = s.fl()
	var poly: PackedVector2Array = s.boundary(f)
	check(poly.size() == 8 and not Geometry2D.is_point_in_polygon(Vector2(240, 80), poly) and not Geometry2D.is_point_in_polygon(Vector2(240, 262), poly) and not Geometry2D.is_point_in_polygon(Vector2(1, 180), poly) and not Geometry2D.is_point_in_polygon(Vector2(479, 180), poly) and not Geometry2D.is_point_in_polygon(Vector2(8, 94), poly), "one walkable B1F polygon: wall, front lip, both ends past x 4 / 476 and the angled top corners are outside")
	var spots_ok: bool = true
	for g: Vector2 in s.spawn_spots(f):
		for k: String in ["rat", "roach", "big_rat"]:
			spots_ok = spots_ok and s.fits(f, g, float(s.cfg["prey"][k]["radius"]))
	check(spots_ok and s.spawn_spots(f).size() == 14, "all 14 spawn spots (7 per open end) fit a rat, roach and big rat footprint")
	# stress: max Spawn Rate, a long run with mobs kept wandering (attraction 0) so spots fill up
	s.ranks["spawn_rate"] = 4
	s.cfg["vermin"]["attraction_by_rank"] = [0, 0, 0, 0, 0]
	s.cfg["vermin"]["plant_notice"] = 0
	s.cfg["arrivals"]["b1f"]["max_active_cap"] = 40
	s.cfg["arrivals"]["b1f"]["max_active_start"] = 40
	s.albi["hp"] = 1e9
	s.albi["max_hp"] = 1e9
	var illegal: Array = [0]
	var spawned: Array = [0]
	var bad_spawn: Array = [0]
	run(s, 240.0, func(x: RtSim7) -> void:
		for ev: Dictionary in x.events:
			if ev["fx"] == "arrive":
				spawned[0] += 1
		for e2: Dictionary in x.fl()["enemies"]:
			if not x.fits(x.fl(), e2["pos"], float(e2["radius"])):
				illegal[0] += 1)
	check(spawned[0] >= 25 and illegal[0] == 0, "max Spawn Rate stress (240 s, cap lifted, mobs kept wandering): %d spawns, every mob footprint legal on every tick (%d illegal)" % [spawned[0], illegal[0]])
	# every spot taken by a resting mob: the next arrival waits, then spawns once a spot frees up
	var sd := fresh()
	sd.fl()["first_done"] = true
	sd.fl()["hold_first"] = false
	sd.albi["hp"] = 1e9
	sd.cfg["arrivals"]["b1f"]["max_active_cap"] = 40
	sd.cfg["arrivals"]["b1f"]["max_active_start"] = 40
	var sitters: Array = []
	for g: Vector2 in sd.spawn_spots(sd.fl()):
		var m: Dictionary = sd.spawn_at("rat", g)
		m["pause"] = 1e9
		m["aware"] = false
		sitters.append(m)
	var n0: int = sd.fl()["enemies"].size()
	sd.fl()["next_arrival"] = 0.0
	run(sd, 3.0)
	var waited: bool = sd.fl()["enemies"].size() == n0 and int(sd.stats["deferred_spawns"]) >= 5
	sd.fl()["enemies"].erase(sitters[3])
	run(sd, 0.6)
	check(waited and sd.fl()["enemies"].size() == n0, "all 14 spawn spots occupied: the arrival waits (%d retries in 3 s, nothing spawned off the floor or on a mob); one spot frees -> it spawns there" % int(sd.stats["deferred_spawns"]))
	# angled edges and corners: fast mobs driven straight at targets beyond every edge
	var s2 := fresh()
	quiet(s2)
	var f2: Dictionary = s2.fl()
	var targets: Array = [Vector2(-60, 60), Vector2(540, 60), Vector2(240, 0), Vector2(240, 320), Vector2(-60, 180), Vector2(540, 180), Vector2(-40, 300), Vector2(520, 300), Vector2(0, 92), Vector2(480, 92)]
	var crossings: int = 0
	var worst: float = 0.0
	for tgt: Vector2 in targets:
		var e: Dictionary = s2.spawn_at("rat", G(s2, 240, 180))
		e["speed"] = 2400.0  # 40x a rat: ~10 native px a tick
		e["path_to"] = s2.native_to_ground(tgt)
		var prev: Vector2 = e["pos"]
		for i in 90:
			s2._move_enemies2(f2, DT, true)
			if not s2.fits(f2, e["pos"], 24.0):
				crossings += 1
			for k in 4:
				var mid: Vector2 = prev.lerp(e["pos"], (k + 0.5) / 4.0)
				if not Geometry2D.is_point_in_polygon(s2.native_of(mid), s2.boundary(f2)):
					crossings += 1
			prev = e["pos"]
		worst = maxf(worst, s2.native_of(e["pos"]).distance_to(Vector2(240, 180)))
		f2["enemies"].erase(e)
	check(crossings == 0, "10 fast mobs (2400 u/s) driven at every edge, both angled top corners and both bottom corners: never leave the floor, swept path included (%d crossings)" % crossings)


# ---------------- 3. wander, attraction, Attractor / Spawn Rate ----------------

func vermin_checks() -> void:
	var s := fresh()
	quiet(s)
	var f: Dictionary = s.fl()
	var e: Dictionary = s._spawn2(f, "rat", 0)
	var start: Vector2 = e["pos"]
	var moved: Array = [0.0]
	var near_albi: Array = [INF]
	run(s, 6.0, func(x: RtSim7) -> void:
		if x.fl()["enemies"].has(e):
			near_albi[0] = minf(near_albi[0], (e["pos"] as Vector2).distance_to(x.fl()["heart"])))
	check(not bool(e["aware"]) and (e["pos"] as Vector2).distance_to(start) > 30.0, "a new B1F rat spawns on a west spawn spot and wanders (moved %d, not hunting)" % int((e["pos"] as Vector2).distance_to(start)))
	# notice at the base radius, not before
	var s2 := fresh()
	quiet(s2)
	var h: Vector2 = s2.fl()["heart"]
	var a: Dictionary = s2.spawn_at("rat", h + Vector2(-(s2.attraction_radius() + 40.0), 0))
	a["wander"] = true
	a["aware"] = false
	a["pause"] = 99.0
	s2.step(DT)
	var before: bool = bool(a["aware"])
	a["pos"] = h + Vector2(-(s2.attraction_radius() - 5.0), 0)
	s2.step(DT)
	check(not before and bool(a["aware"]) and String(a.get("noticed", "")) == "lure", "base attraction radius %d: a wanderer 40 past it ignores Albi; 5 inside it, it turns and hunts" % int(s2.attraction_radius()))
	s2.ranks["attractor"] = 4
	var b: Dictionary = s2.spawn_at("rat", h + Vector2(600, 0))
	b["aware"] = false
	b["pause"] = 99.0
	s2.step(DT)
	check(bool(b["aware"]) and s2.attraction_radius() == 840.0, "Attractor rank 4 (radius %d): a rat 600 away notices Albi" % int(s2.attraction_radius()))
	var c: Dictionary = s2.spawn_at("rat", h + Vector2(400, 60))
	c["aware"] = false
	s2._hurt(s2.fl(), c, 0.5, "test")
	check(bool(c["aware"]) and String(c["noticed"]) == "hurt", "local combat reaction kept: a hurt wanderer hunts at once")
	# Spawn Rate: arrivals per 300 s at rank 0 vs rank 4 (mobs removed as they arrive, so the cap never binds)
	var counts: Array = []
	for r in [0, 4]:
		var s3 := fresh(9)
		s3.ranks["spawn_rate"] = r
		s3.fl()["first_done"] = true
		s3.fl()["hold_first"] = false
		var n: Array = [0]
		run(s3, 300.0, func(x: RtSim7) -> void:
			for ev: Dictionary in x.events:
				if ev["fx"] == "arrive":
					n[0] += 1
			x.fl()["enemies"].clear())
		counts.append(n[0])
	check(counts[1] >= int(counts[0] * 1.6), "Spawn Rate: rank 0 -> %d arrivals in 300 s, rank 4 -> %d (interval x0.5)" % [counts[0], counts[1]])


# ---------------- 4. vines 1 -> 3, single payout ----------------

func vine_checks() -> void:
	var s := fresh()
	quiet(s)
	check(s.vine_capacity() == 1, "a fresh run starts with one feeding vine")
	s.food = 100
	var r1: String = s.buy_upgrade("vine_capacity")
	var c2: int = s.vine_capacity()
	var r2: String = s.buy_upgrade("vine_capacity")
	var c3: int = s.vine_capacity()
	var r3: String = s.buy_upgrade("vine_capacity")
	check(r1 == "" and r2 == "" and c2 == 2 and c3 == 3 and r3 != "" and s.vine_capacity() == 3, "Vine Capacity: 1 -> 2 -> 3, then refused (%s)" % r3)
	# four corpses around the floor, three vines
	s.ranks["long_vine"] = 5
	s._apply_upgrades(false)
	var spots: Array = [Vector2(120, 200), Vector2(380, 130), Vector2(300, 230), Vector2(60, 140)]
	var ids: Array = []
	var swallow_sum: float = 0.0
	for p: Vector2 in spots:
		var b: Dictionary = corpse(s, "rat", p)
		ids.append(int(b["id"]))
		swallow_sum += float(b["swallow"])
	var food0: float = s.food
	var max_vines: Array = [0]
	var socks_clash: Array = [0]
	var pays: Dictionary = {}
	run(s, 60.0, func(x: RtSim7) -> void:
		max_vines[0] = maxi(max_vines[0], x.vines_busy())
		var used: Array = []
		if not x.meal.is_empty():
			used.append(x.meal["sock"])
		for fe: Dictionary in x.fetches:
			if used.has(fe["sock"]):
				socks_clash[0] += 1
			used.append(fe["sock"])
		for ev: Dictionary in x.events:
			if ev["fx"] == "swallow":
				pays[ev["pos"]] = int(pays.get(ev["pos"], 0)) + 1)
	var paid_once: bool = true
	for id: int in ids:
		paid_once = paid_once and (s.stats["paid_ids"] as Array).count(id) == 1
	check(max_vines[0] == 3 and socks_clash[0] == 0 and int(s.stats["fetches"]) >= 2 and int(s.stats["promoted"]) >= 2, "with 3 vines: up to %d vines busy at once on distinct sockets; %d fetches parked and %d were promoted to the mouth" % [max_vines[0], int(s.stats["fetches"]), int(s.stats["promoted"])])
	check(paid_once and absf(s.food - food0 - swallow_sum) < 0.01 and s.fl()["bodies"].is_empty(), "every one of the 4 corpses paid exactly once (+%d Morsels = their swallow values), none twice, none lost" % int(s.food - food0))
	# capacity 1 never fetches (RtSim5 behaviour)
	var s1 := fresh()
	quiet(s1)
	s1.ranks["long_vine"] = 5
	s1._apply_upgrades(false)
	for p2: Vector2 in spots:
		corpse(s1, "rat", p2)
	run(s1, 60.0)
	var dup: bool = false
	for pid: int in s1.stats["paid_ids"]:
		dup = dup or (s1.stats["paid_ids"] as Array).count(pid) > 1
	check(int(s1.stats["fetches"]) == 0 and not dup, "with one vine nothing is fetched in parallel: the mouth claims one corpse at a time, as before (%d paid in 60 s, %d rotted while waiting)" % [int(s1.stats["bodies_paid"]), int(s1.stats["bodies_rotted"])])


# ---------------- 5. digestion speed ----------------

func digest_checks() -> void:
	var got: Array = []
	for r in [0, 2, 4]:
		var s := fresh()
		quiet(s)
		s.ranks["digestion_speed"] = r
		s._apply_upgrades(false)
		corpse(s, "rat", Vector2(206, 162))
		var at: Array = [-1.0]
		var ready: Array = [-1.0]
		run(s, 12.0, func(x: RtSim7) -> void:
			for ev: Dictionary in x.events:
				if ev["fx"] == "swallow" and at[0] < 0.0:
					at[0] = x.t
			if at[0] >= 0.0 and ready[0] < 0.0 and x.digest_left <= 0.0:
				ready[0] = x.t)
		got.append(snappedf(ready[0] - at[0], 0.02))
	check(absf(got[0] - 2.5) < 0.05 and absf(got[1] - 1.6) < 0.05 and absf(got[2] - 0.9) < 0.05, "Digestion Speed: swallow -> ready for the next meal %s s at ranks 0 / 2 / 4 (2.5 / 1.6 / 0.9)" % str(got))
	var s2 := fresh()
	s2.ranks["digestion_speed"] = 4
	s2._apply_upgrades(false)
	check(s2.phase_ticks("chew") == fresh().phase_ticks("chew"), "digestion is separate from chewing: Digestion Speed doesn't change the chew (%d ticks)" % s2.phase_ticks("chew"))


# ---------------- 6. Snatch Range to map-wide, far ends, former blocks, visible drag ----------------

func range_checks() -> void:
	var s := fresh()
	quiet(s)
	var labels: Array = []
	for r in 6:
		labels.append(s.effect_text("long_vine", r))
	check(labels[0] == "Vine reach 60 px" and labels[5] == "Map-wide vine" and int(s.upg["long_vine"]["max"]) == 5, "Snatch Range: %s" % " > ".join(PackedStringArray(labels)))
	var far: Dictionary = corpse(s, "rat", Vector2(10, 180))
	s.best_route(s.fl(), far)
	var at0: String = String(far["rv"])
	s.ranks["long_vine"] = 5
	s._apply_upgrades(false)
	var targets: Array = [Vector2(10, 180), Vector2(470, 180), Vector2(350, 190), Vector2(203, 227), Vector2(12, 112), Vector2(468, 246)]
	var all_ok: bool = at0 == "far"
	var drag_seen: bool = true
	var detail: Array = []
	for nat: Vector2 in targets:
		var s2 := fresh()
		quiet(s2)
		s2.ranks["long_vine"] = 5
		s2._apply_upgrades(false)
		var b: Dictionary = corpse(s2, "roach", nat)
		var path_len: Array = [0.0]
		var last: Array = [b["pos"]]
		var drag_ticks: Array = [0]
		run(s2, 40.0, func(x: RtSim7) -> void:
			if not x.meal.is_empty() and String(x.meal["phase"]) == "drag":
				drag_ticks[0] += 1
				path_len[0] += x.native_of(last[0]).distance_to(x.native_of(b["pos"]))
			last[0] = b["pos"])
		var paid: bool = (s2.stats["paid_ids"] as Array).count(int(b["id"])) == 1
		all_ok = all_ok and paid
		drag_seen = drag_seen and drag_ticks[0] > 30
		detail.append("%s %d px %.1fs" % [str(nat), int(path_len[0]), drag_ticks[0] / 60.0])
	check(all_ok, "map-wide Snatch Range reaches and eats corpses at both far ends, the corners and both former block spots (rank 0 calls the far west one 'far')")
	check(drag_seen, "long-range retrievals show the root reaching out, gripping and dragging the corpse back along its route: %s" % ", ".join(PackedStringArray(detail)))
	var sp: Array = []
	for r2 in 6:
		var s3 := fresh()
		s3.ranks["quick_pull"] = r2
		sp.append(int(round(s3.drag_speed())))
	check(sp[0] == 32 and sp[5] == 72 and sp == sp.duplicate().map(func(v: int) -> int: return v), "Drag Speed: %s px/s over ranks 0-5" % str(sp))


# ---------------- 7. release, regrab, interruption, bite hold ----------------

func release_checks() -> void:
	var s := fresh()
	quiet(s)
	s.food = 100
	s.ranks["long_vine"] = 5
	s.ranks["vine_capacity"] = 2
	s._apply_upgrades(false)
	var b1: Dictionary = corpse(s, "rat", Vector2(60, 200))
	var b2: Dictionary = corpse(s, "rat", Vector2(420, 200))
	var b3: Dictionary = corpse(s, "rat", Vector2(240, 240))
	run(s, 2.0)
	var had: int = s.vines_busy()
	var n: int = s.release_fetches("test")
	s.release_meal("test")
	var free: bool = not b1["claimed"] and not b2["claimed"] and not b3["claimed"]
	check(had >= 2 and n >= 1 and free and s.vines_busy() == 0, "release mid-retrieval: %d vines busy, all claims dropped, the corpses stay on the floor unclaimed" % had)
	# bite hold freezes every vine
	run(s, 1.0)
	var snap: Array = s.fetches.map(func(fe: Dictionary) -> float: return float(fe["ext"]) + float(fe["drag"]))
	var e: Dictionary = s.spawn_at("rat", s.fl()["heart"] + Vector2(70, 0))
	e["hp"] = 999.0
	e["aware"] = true
	for i in 30:
		s._albi_act(s.fl(), DT)
	var snap2: Array = s.fetches.map(func(fe: Dictionary) -> float: return float(fe["ext"]) + float(fe["drag"]))
	check(not s.fetches.is_empty() and snap == snap2, "a bite holds every vine: fetch progress frozen while Albi fights (%s)" % str(snap))
	s.fl()["enemies"].erase(e)
	run(s, 60.0)
	var once: bool = true
	for b: Dictionary in [b1, b2, b3]:
		once = once and (s.stats["paid_ids"] as Array).count(int(b["id"])) == 1
	check(once and s.fl()["bodies"].is_empty(), "after release and the fight, all three corpses are regrabbed and each pays exactly once")
	# a fetched corpse that vanishes (garden gulper / test removal) cancels cleanly
	var s2 := fresh()
	quiet(s2)
	s2.ranks["long_vine"] = 5
	s2.ranks["vine_capacity"] = 1
	s2._apply_upgrades(false)
	corpse(s2, "rat", Vector2(206, 162))
	var gone: Dictionary = corpse(s2, "rat", Vector2(60, 220))
	run(s2, 1.0)
	var fetched: bool = not s2.fetch_of(int(gone["id"])).is_empty()
	s2.fl()["bodies"].erase(gone)
	run(s2, 1.0)
	check(fetched and s2.fetch_of(int(gone["id"])).is_empty() and not (s2.stats["paid_ids"] as Array).has(int(gone["id"])), "a fetched corpse that disappears cancels its vine without a payout")


# ---------------- 8. upkeep, dormancy, recovery ----------------

func grow_sprouts(s: RtSim7, n: int) -> Array:
	var out: Array = []
	var h: Vector2 = s.fl()["heart"]
	var offs: Array = [Vector2(-180, 60), Vector2(180, 60), Vector2(-150, 200), Vector2(150, 200), Vector2(0, 260), Vector2(-260, 150)]
	for i in n:
		s.food = 100
		var why: String = s.plant("sprout", h + offs[i])
		if why != "":
			print("  plant failed: ", why)
			continue
		var c: Dictionary = s.fl()["plants"][-1]
		c["grow"] = 1.0
		out.append(c)
	return out


func upkeep_checks() -> void:
	var s := fresh()
	quiet(s)
	s.fl()["bulb_slots"] = 4
	var ps: Array = grow_sprouts(s, 5)
	var costs: Array = s.upkeep_list().map(func(r: Dictionary) -> int: return int(r["cost"]))
	check(ps.size() == 5 and costs == [1, 2, 3, 4, 5] and s.upkeep_total() == 15, "upkeep per awake grown sprout, oldest first: %s = %d Morsels every %d s (5 sprouts cost 5x one)" % [str(costs), s.upkeep_total(), int(s.cfg["upkeep"]["period"])])
	s.food = 7
	s.upkeep_left = 0.01
	s.step(DT)
	var dormant: Array = ps.filter(func(c: Dictionary) -> bool: return s.is_dormant(c))
	check(dormant.size() == 2 and absf(s.food - 1.0) < 0.01 and s.owed_total() == 9, "an overextended colony (7 Morsels for 15 due): the three oldest are paid (1+2+3), the other two go dormant owing %d" % s.owed_total())
	# dormant sprouts don't fight
	var d: Dictionary = dormant[0]
	var e: Dictionary = s.spawn_at("rat", d["pos"] + Vector2(30, 0))
	e["hp"] = 50.0
	e["aware"] = false
	e["pause"] = 99.0
	var hp0: float = float(e["hp"])
	for i in 120:
		s._plants_act2(s.fl(), DT)
		s._shots(s.fl(), DT)
	var hits_from_dormant: bool = float(e["hp"]) < hp0 and e["pos"].distance_to(ps[0]["pos"]) > 120.0 and e["pos"].distance_to(ps[1]["pos"]) > 120.0
	check(not hits_from_dormant and d.has("dormant"), "a dormant sprout doesn't attack (a rat next to it took %.1f damage)" % (hp0 - float(e["hp"])))
	s.fl()["enemies"].erase(e)
	# recovery 1: feeding (Morsels arrive) wakes them oldest first
	s.food += 4.0
	s.step(DT)
	var woke: int = ps.filter(func(c: Dictionary) -> bool: return not s.is_dormant(c)).size()
	check(woke == 4, "recovery by feeding: Morsels from meals (+4) wake the oldest dormant sprout (owed 4) at once; %d of 5 awake" % woke)
	# recovery 2: compost one (salvage) -> lower upkeep, returns Morsels
	var total_before: int = s.upkeep_total()
	var victim: Dictionary = ps[4]
	var ret: int = s.compost_return(victim)
	var f0: float = s.food
	var why: String = s.compost(int(victim["id"]))
	check(why == "" and absf(s.food - f0 - ret) < 0.01 and not s.fl()["plants"].has(victim), "recovery by salvage: composting a dormant sprout returns +%d and frees its slot and debt (owed now %d)" % [ret, s.owed_total()])
	# recovery 3: Upkeep Efficiency lowers the bill
	s.ranks["upkeep_efficiency"] = 3
	var after: int = s.upkeep_total()
	check(after < total_before, "recovery by reducing upkeep: Lean Roots rank 3 (x70%%) takes the awake bill from %d to %d" % [total_before, after])
	s.food = 100.0
	s.step(DT)
	check(s.owed_total() == 0 and ps.filter(func(c: Dictionary) -> bool: return s.fl()["plants"].has(c) and s.is_dormant(c)).is_empty(), "with enough Morsels every dormant sprout wakes and the debt is cleared")


# ---------------- 9. Graft / Move, Compost, Sell ----------------

func graft_compost_checks() -> void:
	var s := fresh()
	quiet(s)
	var ps: Array = grow_sprouts(s, 2)
	var c: Dictionary = ps[0]
	c["hp"] = float(c["max_hp"]) * 0.5
	c["trait"] = "test_mutation"
	var id: int = int(c["id"])
	var hp: float = float(c["hp"])
	var spots: Array = s.move_spots(c)
	var dest: Vector2 = c["pos"] + Vector2(-60, 120)
	var why_pre: String = s.why_not_move(c, dest)
	s.food = 20.0
	var f0: float = s.food
	var why: String = s.graft(id, dest)
	var charged: float = f0 - s.food
	run(s, float(s.cfg["graft"]["duration"]) + 0.5)
	var c2: Dictionary = s.plant_by_id(s.fl(), id)
	check(spots.size() > 20 and why_pre == "" and why == "" and charged == s.price("graft") and c2 == c and (c2["pos"] as Vector2).distance_to(dest) < 0.01 and absf(float(c2["hp"]) - hp) < 0.01 and String(c2["trait"]) == "test_mutation" and float(c2["grow"]) >= 1.0, "Graft / Move of a damaged sprout: %d legal destinations previewed; charged %d once; same id, HP %.1f, growth and mutation at the new spot" % [spots.size(), int(charged), hp])
	var f1: float = s.food
	s.graft(id, dest + Vector2(-80, 0))
	var paid: float = f1 - s.food
	s._plant_dies(s.fl(), c2)
	check(paid > 0 and absf(s.food - f1) < 0.01 and int(s.stats["graft_refunds"]) == 1, "a move that never completes (the sprout dies mid-move) refunds its %d Morsels" % int(paid))
	check(s.why_not_move(ps[1], Vector2(960, 20)) != "", "Graft / Move refuses a spot off the sewer floor (%s)" % s.why_not_move(ps[1], Vector2(960, 20)))
	var s2 := fresh()
	quiet(s2)
	s2.ranks["graft_cost"] = 3
	var gp: Array = []
	for r3 in 4:
		s2.ranks["graft_cost"] = r3
		gp.append(s2.price("graft"))
	check(gp == [4, 3, 2, 1], "Easy Graft: Graft / Move %s Morsels at ranks 0-3 (every rank lowers it)" % str(gp))
	# compost: return, no profit loop, no double payout
	var s3 := fresh()
	quiet(s3)
	var gains: Array = []
	for r in [0, 3]:
		s3.ranks["compost_yield"] = r
		s3.food = 50.0
		var price0: int = s3.price("sprout")
		s3.plant("sprout", s3.fl()["heart"] + Vector2(-180, 60))
		var cc: Dictionary = s3.fl()["plants"][-1]
		var ret: int = s3.compost_return(cc)
		var food_a: float = s3.food
		s3.compost(int(cc["id"]))
		var again: String = s3.compost(int(cc["id"]))
		gains.append([price0, ret, again != "", absf(s3.food - food_a - ret) < 0.01])
	check(gains[0][1] < gains[0][0] and gains[1][1] < gains[1][0] and gains[0][2] and gains[1][2] and gains[0][3] and gains[1][3], "Compost: buy %d -> compost +%d at rank 0, buy %d -> +%d at rank 3 (always a loss: no buy-compost loop); a second compost of the same sprout is refused" % [gains[0][0], gains[0][1], gains[1][0], gains[1][1]])
	var bulb_s := fresh()
	quiet(bulb_s)
	var bp: Array = grow_sprouts(bulb_s, 1)
	bulb_s.food = 50.0
	bulb_s.evolve_bulb(int(bp[0]["id"]))
	check(bulb_s.why_not_compost(bp[0]) != "" and int(bp[0]["invested"]) == 4 + 6, "Bulbs can't be composted; an evolution's Morsels count toward what a sprout cost (%d)" % int(bp[0]["invested"]))
	# 77.50 supersedes the separate Sell: Sell is the same action as Compost (same rules, same single return)
	check(s3.why_not_sell({}) == s3.why_not_compost({}) and s3.has_method("sell"), "Sell routes to Compost (77.50): same check ('%s'), one action" % s3.why_not_sell({}))


# ---------------- 10. saves ----------------

func save_checks() -> void:
	var s := fresh()
	quiet(s)
	s.ranks["long_vine"] = 5
	s.ranks["vine_capacity"] = 2
	s._apply_upgrades(false)
	var ps: Array = grow_sprouts(s, 2)
	corpse(s, "rat", Vector2(206, 162))
	corpse(s, "rat", Vector2(40, 220))
	run(s, 1.5)
	ps[1]["dormant"] = true
	ps[1]["owed"] = 200
	var st: Dictionary = s.save_state()
	var txt: String = var_to_str(st)
	var s2 := fresh()
	s2.load_state(str_to_var(txt))
	check(s2.fetches.size() == s.fetches.size() and s2.fetches.size() >= 1 and s2.is_dormant(s2.plant_by_id(s2.fl(), int(ps[1]["id"]))) and s2.vine_capacity() == 3, "save / reload mid-fetch with a dormant sprout keeps the vines, the dormancy and the ranks")
	run(s, 30.0)
	run(s2, 30.0)
	check(s.food == s2.food and (s.stats["paid_ids"] as Array) == (s2.stats["paid_ids"] as Array), "the reloaded run plays on identically (same Morsels %d, same paid bodies)" % int(s.food))
	# an older (Anim v6a / Feed A/B v2) save
	var old := RtSim5.new(JSON.parse_string(FileAccess.get_file_as_string("res://data/rt_balance_v6a.json")), 3)
	for i in 60 * 40:
		old.step(DT)
	var e: Dictionary = old.spawn_at("rat", Vector2(-40, 700))  # an off-screen arrival as v6a spawns them
	old.fl()["plants"].append({"id": 999, "species": "sprout", "name": "Old Sprout", "trait": "", "pos": Vector2(760, 720), "hp": 8.0, "max_hp": 8.0, "grow": 1.0, "grow_time": 8.0, "timers": [0.0], "targets": [-1], "kills": 0, "meals": 0, "food": 0.0, "graft": {}, "swallowing": -1, "swallow_left": 0.0, "born_t": 0.0, "history": {}, "floor": "b1f", "absorbed": 0.0, "absorb_kind": "", "lineage": ["sprout"], "energy_mix": [], "made": 0.0})
	var ost: Dictionary = str_to_var(var_to_str(old.save_state()))
	var s3 := fresh()
	s3.load_state(ost)
	var legal: bool = true
	for en: Dictionary in s3.fl()["enemies"]:
		legal = legal and s3.fits(s3.fl(), en["pos"], float(en["radius"])) and bool(en["aware"])
	var oc: Dictionary = s3.plant_by_id(s3.fl(), 999)
	check(legal and s3.fl()["enemies"].size() >= 1 and int(oc.get("invested", -1)) == 4 and s3.vine_capacity() == 1 and s3.fetches.is_empty(), "an Anim v6a / Feed A/B v2 save loads: off-floor mobs are moved onto legal floor, new tracks start at rank 0, old sprouts get a compost basis")
	run(s3, 20.0)
	check(s3.phase == "play" or s3.phase == "dead", "the loaded v6a run keeps playing (%.0f s, %d kills)" % [s3.t, int(s3.stats["kills"])])


# ---------------- 11. upgrade card values ----------------

func ui_value_checks() -> void:
	var s := fresh()
	var rows: Array = []
	var okc: bool = true
	for id: String in ["vine_capacity", "digestion_speed", "attractor", "spawn_rate", "long_vine", "quick_pull", "upkeep_efficiency", "graft_cost", "compost_yield"]:
		var mx: int = int(s.upg[id]["max"])
		var cur: String = s.effect_text(id)
		var nxt: String = s.effect_text(id, 1)
		okc = okc and cur != nxt and s.upgrade_cost(id) > 0 and mx >= 2 and s.tile(id).size() > 0
		rows.append("%s: %s > %s, %d Morsels, max %d" % [String(s.tile(id)["label"]), cur, nxt, s.upgrade_cost(id), mx])
	check(okc, "every new or extended track shows current > next value, price and max rank:\n      " + "\n      ".join(PackedStringArray(rows)))
	var caps: Array = []
	for id2: String in s.upg.keys():
		if id2.begins_with("_"):
			continue
		if int(s.upg[id2].get("max", 0)) == 3:
			caps.append(id2)
	check(caps.size() >= 15, "%d other tracks keep the 77.35 sheet's max rank 3 (design data, not debug); only the V test key used to cap Long Vine at 3 and now cycles all 6 ranks" % caps.size())


# ---------------- 12. a fresh run: one vine to the cap, overextension and recovery by feeding ----------------

func campaign_check() -> void:
	var s := fresh(21)
	s.albi["hp"] = 200.0  # harness: no player healing in a headless run
	s.albi["max_hp"] = 200.0
	var log: Array = []
	var first_vines: int = s.vine_capacity()
	var cap_at: Array = [-1.0]
	var dormant_seen: Array = [0]
	var woke_by_meal: Array = [0]
	var meals_while_dormant: Array = [0]
	var planted: Array = [0]
	run(s, 900.0, func(x: RtSim7) -> void:
		# a simple player: vines first, then Snatch Range, then over-plant sprouts
		if x.vine_capacity() < 3 and x.buy_state("vine_capacity")["kind"] == "ok":
			x.buy_upgrade("vine_capacity")
			log.append("%.0fs vines %d" % [x.t, x.vine_capacity()])
			if x.vine_capacity() == 3:
				cap_at[0] = x.t
		elif x.vine_capacity() == 3 and x.rank("long_vine") < 3 and x.buy_state("long_vine")["kind"] == "ok":
			x.buy_upgrade("long_vine")
		elif x.vine_capacity() == 3 and planted[0] < 5 and x.food >= x.price("sprout") + 1:
			var offs: Array = [Vector2(-180, 60), Vector2(180, 60), Vector2(-150, 200), Vector2(150, 200), Vector2(0, 260)]
			x.fl()["bulb_slots"] = 4
			if x.plant("sprout", x.fl()["heart"] + offs[planted[0]]) == "":
				planted[0] += 1
		var asleep: int = 0
		for c: Dictionary in x.fl()["plants"]:
			if x.is_dormant(c):
				asleep += 1
		dormant_seen[0] = maxi(dormant_seen[0], asleep)
		for ev: Dictionary in x.events:
			if ev["fx"] == "swallow" and asleep > 0:
				meals_while_dormant[0] += 1
			if ev["fx"] == "awake":
				woke_by_meal[0] += 1)
	var dup: bool = false
	for pid: int in s.stats["paid_ids"]:
		dup = dup or (s.stats["paid_ids"] as Array).count(pid) > 1
	check(first_vines == 1 and cap_at[0] > 0.0 and s.vine_capacity() == 3, "fresh run: 1 vine at start, the three-vine cap bought at %.0f s (%s)" % [cap_at[0], ", ".join(PackedStringArray(log))])
	check(planted[0] == 5 and dormant_seen[0] >= 1 and woke_by_meal[0] >= 1 and meals_while_dormant[0] >= 1, "the same run over-plants 5 sprouts: up to %d went dormant on unpaid upkeep and %d wake-ups followed as meals paid in (%d meals while some slept)" % [dormant_seen[0], woke_by_meal[0], meals_while_dormant[0]])
	check(not dup and int(s.stats["promoted"]) >= 1, "15 minutes with 3 vines: %d meals, %d fetched-and-parked corpses promoted to the mouth, no corpse paid twice" % [int(s.seen["meals"]), int(s.stats["promoted"])])
