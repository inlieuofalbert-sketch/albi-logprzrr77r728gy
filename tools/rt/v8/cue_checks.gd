extends SceneTree
## 77.50 animation cues on live gameplay events, through EcoGame_v7 (rendered, one sim tick per frame while staged):
##   A release mid-drag + regrab   B digestion idle at Digestion Speed ranks 0 / 2 / 4   C Graft / Move of a damaged,
##   mutated sprout   D dormancy (unpaid upkeep, recovery, save/load)   E Compost = Sell (one confirmation, one payout,
##   replay/skip safe)   F rat attraction cue (rank 0 and 4 radius)   G rat / roach entrances at max Spawn Rate.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/cue_checks.gd
const DT := 1.0 / 60.0
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0
var stage := ""
var k := 0
var m: Dictionary = {}  # scratch for the running stage
var queue: Array = ["release", "digest0", "digest2", "digest4", "graft", "dormant", "compost", "detect0", "detect4", "entry_view", "heal", "sim_only"]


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
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func s7() -> RtSim7:
	return g.sim


func corpse(kind: String, nat: Vector2) -> Dictionary:
	var s: RtSim7 = s7()
	var e: Dictionary = s.spawn_at(kind, s.native_to_ground(nat))
	return s._kill(s.fl(), e, "test")


## Reset the live scene to a quiet B1F: no arrivals, no mobs, no bodies, no plants, Albi immortal.
func reset_scene() -> void:
	g.new_run({})
	g.paused = true
	var s: RtSim7 = s7()
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	s.fl()["hold_first"] = false
	s.albi["hp"] = 1e9
	s.albi["max_hp"] = 1e9
	s.upkeep_left = 1e9
	if g.idles != null:
		g.idles.wait = 1e9
	g.recoils.clear()
	g.cue_log.clear()
	g.compost_fx.clear()
	g.dorm_view.clear()
	g._seen_awake.clear()
	g.digest_from = 0.0


func grow_sprout(off: Vector2) -> Dictionary:
	var s: RtSim7 = s7()
	s.food = 100
	var why: String = s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	if why != "":
		print("  plant failed: ", why)
		return {}
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	return c


func tick(times: int = 1) -> void:
	for i in times:
		g.sim_tick()
	g._consume_events()


func paid_count(id: int) -> int:
	var c := 0
	for x in s7().stats["paid_ids"]:
		if int(x) == id:
			c += 1
	return c


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n < 3:
		return false
	if stage == "":
		if queue.is_empty():
			var f := FileAccess.open("user://cue_checks.txt", FileAccess.WRITE)
			f.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
			print("%d ok, %d failed" % [ok, bad])
			quit(1 if bad > 0 else 0)
			return false
		stage = queue.pop_front()
		k = 0
		m = {}
		reset_scene()
		call("start_" + stage.rstrip("0123456789") if stage.begins_with("digest") or stage.begins_with("detect") else "start_" + stage)
		return false
	k += 1
	var done: bool = call("step_" + (stage.rstrip("0123456789") if stage.begins_with("digest") or stage.begins_with("detect") else stage))
	if done or k > 60 * 60:
		if not done:
			check(false, "%s: timed out" % stage)
		stage = ""
	return false


# ---------------- A: release mid-drag and regrab ----------------

func start_release() -> void:
	var s: RtSim7 = s7()
	s.ranks["long_vine"] = 5
	s.ranks["vine_capacity"] = 0
	s._apply_upgrades(false)
	var b: Dictionary = corpse("rat", Vector2(46, 205))
	m["id"] = int(b["id"])
	m["b"] = b
	m["food0"] = s.food


func step_release() -> bool:
	var s: RtSim7 = s7()
	tick()
	var b: Dictionary = m["b"]
	var ph: String = String(s.meal.get("phase", ""))
	if not m.has("dropped"):
		if ph == "drag" and int(s.meal["id"]) == int(m["id"]) and float(s.meal["drag"]) >= 48.0:
			m["dropped"] = b["pos"]
			m["food_rel"] = s.food
			m["paid_rel"] = paid_count(int(m["id"]))
			m["vine_drawn"] = g._vine_cache.has(int(m["id"]))
			s.release_meal("test: mid-drag")
			g._consume_events()
			m["recoil_started"] = g.recoils.any(func(x: Dictionary) -> bool: return int(x["id"]) == int(m["id"]))
			m["t_rel"] = s.t
			m["still"] = true
		return false
	if not m.has("regrab_t"):
		if not s.meal.is_empty() and int(s.meal["id"]) == int(m["id"]):
			m["regrab_t"] = s.t
			m["regrab_pos"] = b["pos"]
			var tr: RootvineTravel = s.meal_travel()
			m["route_end"] = tr.points[-1]
			check(m["vine_drawn"] and m["recoil_started"], "release mid-drag: the drawn leafy vine (cached when it let go) plays the recoil")
		else:
			m["still"] = m["still"] and (b["pos"] as Vector2).is_equal_approx(m["dropped"])
			if s.t - float(m["t_rel"]) > 0.3 and s.t - float(m["t_rel"]) < 0.32:
				var r: Array = g.recoils.filter(func(x: Dictionary) -> bool: return int(x["id"]) == int(m["id"]))
				var path: PackedVector2Array = r[0]["path"] if not r.is_empty() else PackedVector2Array()
				check(not r.is_empty() and path[0].is_equal_approx(r[0]["hole"]) and path[-1].distance_to(s.native_of(m["dropped"])) < 0.6, "the recoil runs along the visible leafy path from its soil hole (the socket stretch stays underground) to the drop point")
		return false
	if not m.has("paid_t"):
		if paid_count(int(m["id"])) > 0:
			m["paid_t"] = s.t
			m["food_paid"] = s.food
		return false
	if s.meal.is_empty() and s.t - float(m["paid_t"]) > 1.0:
		check(float(m["food_rel"]) == float(m["food0"]) and int(m["paid_rel"]) == 0, "release awards nothing (food %.1f -> %.1f, paid 0)" % [float(m["food0"]), float(m["food_rel"])])
		check(m["still"] and (m["regrab_pos"] as Vector2).is_equal_approx(m["dropped"]), "the corpse stays exactly where it was dropped until the regrab (%s)" % str(m["dropped"]))
		check((m["route_end"] as Vector2).distance_to(s.native_of(m["dropped"])) < 0.01, "the regrab route ends on that exact position (%s native)" % str((m["route_end"] as Vector2).round()))
		check(g.recoils.is_empty(), "the recoil clip ended (%.2f s) and left nothing behind" % g.RECOIL_LEN)
		check(paid_count(int(m["id"])) == 1 and float(m["food_paid"]) > float(m["food_rel"]), "the completed meal paid once (+%.1f)" % (float(m["food_paid"]) - float(m["food_rel"])))
		return true
	return false


# ---------------- B: digestion idle ----------------

func start_digest() -> void:
	var s: RtSim7 = s7()
	var r: int = int(stage.substr(6))
	s.ranks["digestion_speed"] = r
	s._apply_upgrades(false)
	m["r"] = r
	m["dt"] = s.digest_time(r)
	s.ranks["long_vine"] = 5
	s._apply_upgrades(false)
	var b: Dictionary = corpse("rat", Vector2(150, 190))
	m["id"] = int(b["id"])
	m["pose"] = 0
	m["neutral_in_pose"] = false


func step_digest() -> bool:
	var s: RtSim7 = s7()
	tick()
	if not m.has("pay_t") and paid_count(int(m["id"])) > 0:
		m["pay_t"] = s.t
		m["dl_at_pay"] = s.digest_left
	if m.has("pay_t") and not m.has("meal_end_t") and s.meal.is_empty():
		m["meal_end_t"] = s.t
	if g.digest_pose():
		m["pose"] = int(m["pose"]) + 1
		if not m.has("pose_t"):
			m["pose_t"] = s.t
			m["pose_left"] = s.digest_left
			m["pose_meal_empty"] = s.meal.is_empty() and g.settle_t < 0
		m["neutral_in_pose"] = m["neutral_in_pose"] or g.albi_neutral()
		if not m.has("stretch"):
			var hs: Dictionary = g._heart_sprite(s.fl())
			var a: Dictionary = g.digest_amount()
			if float(a["pulse"]) > 0.9:
				m["stretch"] = (hs["rect"] as Rect2).size
	if m.has("pose_t") and not m.has("pose_end") and not g.digest_pose():
		m["pose_end"] = s.t
		m["dl_end"] = s.digest_left
	if m.has("pose_end") or (m.has("meal_end_t") and s.t - float(m["meal_end_t"]) > 4.0):
		var r: int = int(m["r"])
		if not m.has("pose_t"):
			check(float(m["dl_at_pay"]) - (float(m["meal_end_t"]) - float(m["pay_t"])) <= 0.0, "rank %d: digestion (%.1f s) is shorter than chew + swallow (%.2f s), so Albi is ready right after the swallow and no digestion idle plays" % [r, float(m["dt"]), float(m["meal_end_t"]) - float(m["pay_t"])])
			return true
		var dur: float = float(m["pose_end"]) - float(m["pose_t"])
		check(absf(float(m["dl_at_pay"]) - float(m["dt"])) < 0.02 and m["pose_meal_empty"] and float(m["pose_t"]) >= float(m["meal_end_t"]) - 0.001, "rank %d: the timer starts at the swallow (%.2f s = Digestion Speed %.2f s); the idle starts only after chew + swallow finish (%.2f s later)" % [r, float(m["dl_at_pay"]), float(m["dt"]), float(m["pose_t"]) - float(m["pay_t"])])
		check(absf(dur - float(m["pose_left"])) < 2.5 * DT and float(m["dl_end"]) <= 0.0, "rank %d: the idle runs for exactly the remaining digestion (%.2f s of %.2f s) and ends when Albi can feed" % [r, dur, float(m["dt"])])
		check(not m["neutral_in_pose"] and m.has("stretch"), "rank %d: no random idle clips during it; the breath stretches Albi by whole pixels (%s)" % [r, str(m.get("stretch", "-"))])
		return true
	return false


# ---------------- C: Graft / Move of a damaged sprout ----------------

func start_graft() -> void:
	var s: RtSim7 = s7()
	var c: Dictionary = grow_sprout(Vector2(-180, 60))
	c["hp"] = float(c["max_hp"]) * 0.45
	c["trait"] = "sharp" if s.cfg["traits"].has("sharp") else c.get("trait", "")
	c["mutations"] = ["test_mutation"]
	m["c"] = c
	m["snap"] = c.duplicate(true)
	var spots: Array = s.move_spots(c)
	var best: Vector2 = spots[0]
	for sp: Vector2 in spots:
		if absf(sp.distance_to(c["pos"]) - 260.0) < absf(best.distance_to(c["pos"]) - 260.0):
			best = sp
	m["to"] = best
	m["from"] = c["pos"]
	s.food = 30
	m["food0"] = s.food
	m["charges0"] = int(s.stats["graft_charges"])
	var why: String = s.graft(int(c["id"]), best)
	check(why == "" and float(m["food0"]) - s.food == float(s.price("graft")), "confirmed move charges once at confirmation: %d Morsels (%s)" % [int(float(m["food0"]) - s.food), why])
	m["food1"] = s.food
	# destination reserved: another sprout can't be planted on it while the move runs
	s.food = 100
	var other: String = s.why_not_spot(s.fl(), best, -1)
	s.food = float(m["food1"])
	check(other != "", "the destination is reserved through the handoff ('%s')" % other)
	m["phases"] = {}


func step_graft() -> bool:
	var s: RtSim7 = s7()
	tick()
	var c: Dictionary = m["c"]
	if not c["graft"].is_empty():
		var ends: Array = s.plant_ends(c)
		var src: Dictionary = g._plant_sprite(c, ends[0])
		var dst: Dictionary = g._plant_sprite(c, ends[1])
		var el: float = float(c["graft"]["p"]) * float(s.cfg["graft"]["duration"])
		var ph: String = "fold" if el < g.FOLD_LEN else ("travel" if el < float(s.cfg["graft"]["duration"]) - g.UNFOLD_LEN else "unfold")
		var ph_ok: bool
		match ph:
			"fold":
				ph_ok = (src["mod"] as Color).a > 0.0 and (dst["mod"] as Color).a == 0.0
			"travel":
				ph_ok = (src["mod"] as Color).a == 0.0 and (dst["mod"] as Color).a == 0.0
			_:
				ph_ok = (src["mod"] as Color).a == 0.0
		m["phases"][ph] = bool(m["phases"].get(ph, true)) and ph_ok
		return false
	if not m.has("done_t"):
		m["done_t"] = s.t
		return false
	if s.t - float(m["done_t"]) < 0.2:
		return false
	var snap: Dictionary = m["snap"]
	var same: bool = true
	for key: String in ["id", "name", "species", "grow", "hp", "max_hp", "trait", "mutations", "branch", "lineage", "invested"]:
		if snap.has(key):
			same = same and str(snap[key]) == str(c[key])
	check(m["phases"].size() == 3 and m["phases"].values().all(func(x: bool) -> bool: return x), "fold at the origin, hidden while the ripple travels, unfold at the destination (%s)" % str(m["phases"]))
	check(s.fl()["plants"].has(c) and (c["pos"] as Vector2).is_equal_approx(m["to"]) and same, "the same sprout (id %d, HP %.0f/%.0f, trait '%s', mutations) arrives at the real destination" % [int(c["id"]), float(c["hp"]), float(c["max_hp"]), str(c.get("trait", ""))])
	var key2: String = "g%d|%s|%s" % [int(c["id"]), s.native_of(m["from"]).round(), s.native_of(m["to"]).round()]
	var route: PackedVector2Array = g._routes.get(key2, PackedVector2Array())
	check(route.size() >= 2 and route[0].is_equal_approx(s.native_of(m["from"])) and route[-1].is_equal_approx(s.native_of(m["to"])), "the ripple followed a floor route from the real origin to the real destination (%d points)" % route.size())
	check(s.food == float(m["food1"]) and int(s.stats["graft_charges"]) == int(m["charges0"]) + 1, "no second charge when the move completes")
	return true


# ---------------- D: dormancy and recovery ----------------

func start_dormant() -> void:
	var s: RtSim7 = s7()
	var c: Dictionary = grow_sprout(Vector2(180, 60))
	m["c"] = c
	tick(2)
	s.food = 0
	s.upkeep_left = 0.01
	m["seen"] = {}


func step_dormant() -> bool:
	var s: RtSim7 = s7()
	var c: Dictionary = m["c"]
	tick()
	var rec: Dictionary = g.dorm_view.get(int(c["id"]), {})
	var st: String = String(rec.get("state", "active"))
	if not m["seen"].has(st):
		m["seen"][st] = s.t
	if st == "sleep" and not m.has("asleep_t"):
		m["asleep_t"] = s.t
		var ps: Dictionary = g._plant_sprite(c, s.plant_ends(c)[0])
		m["sleep_tex"] = (ps["tex"] as AtlasTexture).atlas.resource_path if ps["tex"] is AtlasTexture else ""
	if m.has("asleep_t") and not m.has("paid") and s.t - float(m["asleep_t"]) >= 3.0:
		check(s.is_dormant(c) and st == "sleep" and String(m["sleep_tex"]).contains("stage4_sleep"), "unpaid: it drooped (%.2f s) into the muted dormant pose and holds it while unpaid" % (float(m["asleep_t"]) - float(m["seen"]["droop"])))
		s.food = 20
		m["paid"] = s.t
	if m.has("paid") and st == "active" and m["seen"].has("wake") and not m.has("woke"):
		m["woke"] = s.t
		var wakes: int = g.cue_log.filter(func(x: Dictionary) -> bool: return x["what"] == "wake" and int(x["id"]) == int(c["id"])).size()
		check(not s.is_dormant(c) and wakes == 1 and absf(float(m["woke"]) - float(m["seen"]["wake"]) - g.WAKE_CUE_LEN) < 2.5 * DT, "payment clears: root pulse + wake play once (%.2f s), then active idle" % (float(m["woke"]) - float(m["seen"]["wake"])))
		# save / load while dormant: it comes back asleep without replaying the droop
		s.food = 0
		s.upkeep_left = 0.01
		tick(3)
		var st2: Dictionary = s.save_state().duplicate(true)
		s.load_state(st2)
		g._after_load()
		g.cue_log.clear()
		tick(2)
		var rec2: Dictionary = g.dorm_view.get(int(c["id"]), {})
		var cc: Dictionary = s.plant_by_id(s.fl(), int(c["id"]))
		check(s.is_dormant(cc) and String(rec2.get("state", "")) == "sleep" and not g.cue_log.any(func(x: Dictionary) -> bool: return x["what"] == "droop"), "after save/load a dormant sprout is shown asleep straight away (driven by the saved upkeep state)")
		s.food = 20
		tick(2)
		var rec3: Dictionary = g.dorm_view.get(int(c["id"]), {})
		check(String(rec3.get("state", "")) == "wake", "and a loaded dormant sprout still plays its wake once paid")
		return true
	return false


# ---------------- E: Compost = Sell ----------------

func start_compost() -> void:
	var s: RtSim7 = s7()
	var c: Dictionary = grow_sprout(Vector2(-150, 200))
	tick(2)
	m["c"] = c
	g.selected = int(c["id"])
	g.hud.refresh()
	var ret: int = s.compost_return(c)
	m["ret"] = ret
	var f0: float = s.food
	var n0: int = s.fl()["plants"].size()
	g.hud.press_sell()  # Sell and Compost are the same button / action
	var armed_txt: String = g.hud.compost_btn.text
	check(s.food == f0 and s.fl()["plants"].size() == n0 and armed_txt.contains("+%d" % ret) and not g.hud.sell_btn.visible, "first press only asks: the confirmation shows the actual return (+%d) ('%s'); no separate Sell button" % [ret, armed_txt])
	g.hud.press_compost()
	m["food_after"] = s.food
	check(s.food == f0 + ret and not s.fl()["plants"].has(c) and s.upkeep_list().filter(func(x: Dictionary) -> bool: return x["plant"] == c).is_empty(), "second press: one return (+%d), the slot is free and its upkeep ends" % ret)


func step_compost() -> bool:
	var s: RtSim7 = s7()
	tick()
	if k == 30:
		# replaying / skipping the clip can't touch the payout
		var fx0: Array = g.compost_fx.duplicate(true)
		for x: Dictionary in fx0:
			var dup: Dictionary = x.duplicate()
			dup["t0"] = s.t
			g.compost_fx.append(dup)
		tick(5)
		g.compost_fx.clear()
		tick(5)
		m["replay_food"] = s.food
	if k == 40:
		check(float(m["replay_food"]) == float(m["food_after"]) and int(s.stats["composted"]) == 1 and int(s.stats["compost_return"]) == int(m["ret"]), "replaying or skipping the crumble clip leaves the payout alone (one compost, +%d)" % int(m["ret"]))
		check(g.cue_log.filter(func(x: Dictionary) -> bool: return x["what"] == "compost").size() == 1, "one compost animation per transaction")
		return true
	return false


# ---------------- F: rat attraction cue ----------------

func start_detect() -> void:
	var s: RtSim7 = s7()
	var r: int = int(stage.substr(6))
	s.ranks["attractor"] = r
	s._apply_upgrades(false)
	var rad: float = s.attraction_radius()
	var h: Vector2 = s.fl()["heart"]
	var start: Vector2 = h + Vector2(-(rad + 40.0), 20.0)
	var e: Dictionary = s.spawn_at("rat", start)
	e["wto"] = h + Vector2(-60, 20)
	e["stuck"] = 0.0
	m["e"] = e
	m["rad"] = rad
	m["r"] = r


func step_detect() -> bool:
	var s: RtSim7 = s7()
	var e: Dictionary = m["e"]
	var before: Vector2 = e["pos"]
	tick()
	if not m.has("cue_t") and e.has("cue"):
		m["cue_t"] = s.t
		m["cue_pos"] = e["pos"]
		m["d"] = (e["pos"] as Vector2).distance_to(s.fl()["heart"])
		m["held"] = true
	if m.has("cue_t") and e.has("cue"):
		m["held"] = m["held"] and (e["pos"] as Vector2).is_equal_approx(m["cue_pos"])
	if m.has("cue_t") and not e.has("cue") and not m.has("end_t"):
		m["end_t"] = s.t
		m["dir_end"] = int(g.vermin.st[int(e["id"])]["dir"])
		m["want"] = Vermin8D.dir_row(g.P(s.fl()["heart"]) - g.P(e["pos"]))
	if m.has("end_t") and s.t - float(m["end_t"]) > 0.5:
		var r: int = int(m["r"])
		var len: float = s.cue_len(s.cfg["vermin"]["detect"])
		check(float(m["d"]) <= float(m["rad"]) + 0.01 and float(m["d"]) > float(m["rad"]) - 5.0, "Attractor %d: the cue fires on the step into the current radius (%.0f, at %.1f)" % [r, float(m["rad"]), float(m["d"])])
		check(m["held"] and absf(float(m["end_t"]) - float(m["cue_t"]) - len) < 2.5 * DT, "Attractor %d: pause + sniff + pivot hold the rat in place %.2f s" % [r, float(m["end_t"]) - float(m["cue_t"])])
		check(int(m["dir_end"]) == int(m["want"]) and bool(e.get("aware", false)) and (e["pos"] as Vector2).distance_to(m["cue_pos"]) > 5.0, "Attractor %d: it pivots to face Albi (%s), then navigation takes the approach" % [r, Vermin8D.DIRS[int(m["dir_end"])]])
		return true
	return false


# ---------------- 77.52: Nature Heal mends plants ----------------

func start_heal() -> void:
	var s: RtSim7 = s7()
	var a: Dictionary = grow_sprout(Vector2(-180, 60))
	var b: Dictionary = grow_sprout(Vector2(180, 60))
	tick(2)
	s.heal_cd = 0.0
	s.mage_mana = 10.0
	check(s.why_not_heal() == "Nothing is hurt.", "with Albi and every plant at full health, Nature Heal says so ('%s')" % s.why_not_heal())
	a["hp"] = float(a["max_hp"]) - 5.0
	b["hp"] = float(b["max_hp"]) - 1.0
	var albi_hp: float = float(s.albi["hp"])
	m["a"] = a
	m["b"] = b
	g.hud._action("heal")  # the dock button / H key path
	tick(1)
	var amt: float = float(s.cfg["mage"]["heal_hp"])
	check(absf(float(a["hp"]) - (float(a["max_hp"]) - 5.0 + amt)) < 0.01 and absf(float(b["hp"]) - float(b["max_hp"])) < 0.01 and float(s.albi["hp"]) == albi_hp, "H with Albi at full HP heals the hurt plants: +%.0f to one, the other clamped to full (+1)" % amt)
	check(absf(s.mage_mana - (10.0 - float(s.cfg["mage"]["heal_cost"]))) < 0.05 and s.heal_cd > 0.0, "costs %d Mage Mana once and starts the %.0f s cooldown" % [int(s.cfg["mage"]["heal_cost"]), float(s.cfg["mage"]["heal_cooldown"])])
	check(g.cue_log.filter(func(x: Dictionary) -> bool: return x["what"] == "plant_heal").size() == 2 and not g.heal_fx.is_empty(), "each healed plant shows its +HP and green motes")


func step_heal() -> bool:
	return true


# ---------------- G (view): entrance peek reveal ----------------

func start_entry_view() -> void:
	var s: RtSim7 = s7()
	s.fl()["first_done"] = false
	s.fl()["next_arrival"] = 0.0
	s.cfg["arrivals"]["b1f"]["first_kind"] = "rat"
	m["widths"] = []


func step_entry_view() -> bool:
	var s: RtSim7 = s7()
	tick()
	var es: Array = s.fl()["enemies"].filter(func(x: Dictionary) -> bool: return x.has("entry"))
	if es.is_empty():
		if m.has("e"):
			var w: Array = m["widths"]
			var inc: bool = true
			for i in range(1, w.size()):
				inc = inc and float(w[i]) >= float(w[i - 1])
			check(w.size() >= 3 and inc and float(w[0]) < float(w[-1]), "the rat's peek reveals it from its leading edge (%s px of its cell)" % str(w))
			check(m["moved_in_peek"] == false and m["stepped"], "it holds still while peeking, then takes its first step inward")
			return true
		return false
	var e: Dictionary = es[0]
	if not m.has("e"):
		m["e"] = e
		m["p0"] = e["pos"]
		m["moved_in_peek"] = false
		m["stepped"] = false
	var en: Dictionary = e["entry"]
	if float(en["t"]) < float(en["peek"]):
		var sp: Dictionary = g._enemy_sprite(e)
		m["widths"].append((sp["src"] as Rect2).size.x)
		m["moved_in_peek"] = m["moved_in_peek"] or not (e["pos"] as Vector2).is_equal_approx(m["p0"])
	else:
		m["stepped"] = m["stepped"] or signf((e["pos"] as Vector2).x - (m["p0"] as Vector2).x) == float(en["dir"])
	return false


# ---------------- G (sim): entrances at max Spawn Rate ----------------

func start_sim_only() -> void:
	var s := RtSim7.new({}, 7)
	s.ranks["spawn_rate"] = 4
	s._apply_upgrades(false)
	s.cfg["vermin"]["attraction_by_rank"] = [0, 0, 0, 0, 0]
	s.cfg["vermin"]["plant_notice"] = 0
	s.cfg["arrivals"]["b1f"]["max_active_cap"] = 40
	s.cfg["arrivals"]["b1f"]["max_active_start"] = 40
	s.albi["hp"] = 1e9
	var info: Dictionary = {}
	var spawn_fit: bool = true
	var outside: int = 0
	var peek_moved: int = 0
	var bad_hand: int = 0
	var f: Dictionary = s.fl()
	var prev: Dictionary = {}
	for i in 60 * 240:
		var n0: int = s.events.size()
		s.step(DT)
		for ev: Dictionary in s.events.slice(n0):
			if ev["fx"] == "entry":
				info[int(ev["id"])] = {"kind": ev["kind"], "pos": ev["pos"]}
				spawn_fit = spawn_fit and s.fits(f, ev["pos"], float(s.cfg["prey"]["rat" if ev["kind"] == "rat" else "roach"]["radius"]))
			if ev["fx"] == "entry_done":
				var e2: Dictionary = {}
				for x: Dictionary in f["enemies"]:
					if int(x["id"]) == int(ev["id"]):
						e2 = x
				if not e2.is_empty() and (not bool(e2["wander"]) or e2.has("entry")):
					bad_hand += 1
		s.events.clear()
		for e: Dictionary in f["enemies"]:
			if not s.fits(f, e["pos"], float(e["radius"])):
				outside += 1
			if e.has("entry") and float(e["entry"]["t"]) < float(e["entry"]["peek"]) and prev.has(int(e["id"])) and not (e["pos"] as Vector2).is_equal_approx(prev[int(e["id"])]):
				peek_moved += 1
		prev.clear()
		for e: Dictionary in f["enemies"]:
			prev[int(e["id"])] = e["pos"]
	var rats: int = info.values().filter(func(x: Dictionary) -> bool: return x["kind"] == "rat").size()
	var roaches: int = info.values().filter(func(x: Dictionary) -> bool: return x["kind"] == "roach").size()
	var ec: Dictionary = s.cfg["vermin"]["entry"]
	check(rats > 10 and roaches > 3 and float(ec["rat"]["peek"]) > float(ec["roach"]["peek"]) and float(ec["roach"]["mult"]) > float(ec["rat"]["mult"]), "4 min at max Spawn Rate: %d rat and %d roach entrances (rat: longer peek, slower first step; roach: quicker scuttle)" % [rats, roaches])
	check(spawn_fit and outside == 0, "every entrance starts at a legal spawn spot where the full footprint fits, and no mob ever leaves the floor (%d off-floor frames)" % outside)
	check(peek_moved == 0 and bad_hand == 0, "nobody moves during its peek, and every entrance hands off to B1F wandering")
	# every legal spot occupied (mobs parked on all 14): arrivals defer instead of overlapping or leaving the floor
	var s2 := RtSim7.new({}, 9)
	s2.ranks["spawn_rate"] = 4
	s2._apply_upgrades(false)
	s2.cfg["arrivals"]["b1f"]["max_active_cap"] = 60
	s2.cfg["arrivals"]["b1f"]["max_active_start"] = 60
	s2.albi["hp"] = 1e9
	var f2: Dictionary = s2.fl()
	f2["first_done"] = true
	f2["hold_first"] = false
	f2["next_arrival"] = 0.0
	for spot: Vector2 in s2.spawn_spots(f2):
		var pk: Dictionary = s2.spawn_at("rat", spot)
		pk["pause"] = 1e9
		pk["path_to"] = spot
	var n_before: int = f2["enemies"].size()
	for i2 in 60 * 10:
		for pk2: Dictionary in f2["enemies"]:
			pk2["path_to"] = pk2["pos"]  # stay parked
		s2.step(DT)
	needle_and_move_checks()
	check(int(s2.stats["deferred_spawns"]) > 0 and f2["enemies"].size() == n_before, "with all %d spots occupied at max Spawn Rate, arrivals defer (%d deferrals, no new mob placed)" % [n_before, int(s2.stats["deferred_spawns"])])


func needle_and_move_checks() -> void:
	# 77.51: Needle is listed (locked with its reason) before any Tank exists; Graft / Move finishes in ~3 s
	var s := RtSim7.new({}, 3)
	s.food = 100
	s.sun = 50
	var h: Vector2 = s.fl()["heart"]
	s.plant("sprout", h + Vector2(-180, 60))
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	var opt: Array = s.evolve_options(c).filter(func(o: Dictionary) -> bool: return o["id"] == "needle")
	check(opt.size() == 1 and String(opt[0]["why"]).begins_with("Grow a Tank first"), "Needle Cactus shows in the Evolve tray before a Tank exists, locked: '%s'" % (opt[0]["why"] if not opt.is_empty() else "missing"))
	s.evolve_branch(int(c["id"]), "tank")
	s.food = 100
	s.plant("sprout", h + Vector2(180, 60))
	var c2: Dictionary = s.fl()["plants"][-1]
	c2["grow"] = 1.0
	s.sun = 50
	var opt2: Array = s.evolve_options(c2).filter(func(o: Dictionary) -> bool: return o["id"] == "needle")
	check(opt2.size() == 1 and String(opt2[0]["why"]) == "", "after a Cactus Tank, Needle is available to the next grown sprout")
	var spots: Array = s.move_spots(c)
	s.food = 20
	s.graft(int(c["id"]), spots[spots.size() / 2])
	var t0: float = s.t
	while not c["graft"].is_empty() and s.t - t0 < 20.0:
		s.step(DT)
	check(c["graft"].is_empty() and absf(s.t - t0 - 3.0) < 3.0 * DT and String(c["species"]) == "tank", "an evolved Tank moves too, and the move finishes in %.2f s (graft.duration 3.0)" % (s.t - t0))


func step_sim_only() -> bool:
	return true
