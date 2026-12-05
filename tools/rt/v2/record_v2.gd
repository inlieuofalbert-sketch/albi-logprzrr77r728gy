extends SceneTree
## Engine-rendered playthrough of the redesign build: the normal game scene, B1F -> Heartbud garden -> B2F,
## played by a scripted "player" that only uses the same calls the HUD buttons and clicks make (plant via a
## mouse click on the board, branch/evolve/upgrade/stability/descend/garden via the HUD handlers).
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 --write-movie out.avi \
##       --fixed-fps 60 -s res://tools/rt/v2/record_v2.gd        (SPEED=3 by default; SHOTS=dir for stills)
const H := Vector2(960, 650)
const A := Vector2(1200, 770)
const LIT := Vector2(1320, 900)
const DEF := Vector2(865, 680)  # beside the seam, so it also guards the Heartbud later
const DEF2 := Vector2(1055, 680)
const BULB := Vector2(960, 520)
const DEP := Vector2(1180, 820)
const TANK := Vector2(760, 600)

var g: Node
var n := 0
var stage := 0
var ids: Dictionary = {}
var shots_dir := ""
var shot_taken: Dictionary = {}
var stage_t := 0.0
var log: Array = []


func _initialize() -> void:
	OS.set_environment("RT_SEED", OS.get_environment("RT_SEED") if OS.has_environment("RT_SEED") else "21")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v2_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v2/RedesignGame_v2.tscn").instantiate()
	root.add_child(g)


func say(t: String) -> void:
	var line: String = "[%6.1f s sim | frame %d] %s" % [g.sim.t, n, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if shot_taken.has(name):
		return
	shot_taken[name] = n + 2  # taken two frames later so the HUD has refreshed


func click_plant(species: String, pos: Vector2) -> String:
	g.hud._action(species)
	if g.mode != "plant":
		return "not aimed"
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = g.get_canvas_transform() * g.P(pos)
	var before: int = g.sim.fl()["plants"].size()
	g._unhandled_input(ev)
	if g.sim.fl()["plants"].size() > before:
		return ""
	return "click refused"


func newest() -> int:
	return int(g.sim.fl()["plants"][-1]["id"])


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n == 1:
		g.speed = float(OS.get_environment("SPEED")) if OS.has_environment("SPEED") else 3.0
		say("start B1F; continuous arrivals, Albi shaded")
	if OS.has_environment("FAST"):  # headless dry run: extra game frames per tree frame
		for k2 in 5:
			g._process(1.0 / 60.0)
	for k in shot_taken.keys():
		if int(shot_taken[k]) == n and shots_dir != "":
			root.get_viewport().get_texture().get_image().save_png(shots_dir.path_join("%s.png" % k))
	var s: RtSim2 = g.sim
	var f: Dictionary = s.fl()
	# a threat tether on screen
	for e: Dictionary in g.shown_floor()["enemies"]:
		if e.get("tgt", {}).get("kind", "") == "plant":
			shot("threat_%s" % g.shown_floor()["id"])
	if s.fl()["id"] == "b2f" and stage < 98 and float(s.albi["hp"]) < float(s.albi["max_hp"]) * 0.6 and s.food >= s.price("rind") + 4 and not g.viewing_garden:
		g.hud._action("rind")
		say("B2F: thicken rind (heals)")
	var gd: Dictionary = s.garden()
	if not gd.is_empty() and not bool(gd["support"]) and not ids.has("hb_lost"):
		ids["hb_lost"] = true
		say("B1F Heartbud lost (garden plants left: %d, garden enemies %d)" % [gd["plants"].size(), gd["enemies"].size()])
		shot("11_heartbud_lost")
	if n % 60 == 0 and OS.has_environment("DEBUG"):
		say("cur %s: plants %s, enemies %d, sun %.1f mana %.1f food %d albi %d" % [f["id"], str(f["plants"].map(func(c: Dictionary) -> String: return "%s %.0f" % [c["species"], float(c["hp"])])), f["enemies"].size(), s.sun, s.mana, int(s.food), int(s.albi["hp"])])
	if not gd.is_empty() and n % 300 == 0:
		say("garden: heartbud %.1f hp, plants %s, enemies %d, sun %.1f mana %.1f" % [float(gd["heartbud"]["hp"]), str(gd["plants"].map(func(c: Dictionary) -> String: return "%s %.0f" % [c["species"], float(c["hp"])])), gd["enemies"].size(), s.sun, s.mana])
	match stage:
		0:
			if n == 200:
				shot("01_b1f_first_rat")
			if int(s.seen["meals"]) >= 1:
				say("first meal paid; food %d" % int(s.food))
				shot("02_first_meal")
				stage = 1
		1:
			if s.food >= s.price("sprout"):
				say("plant common sprout (click): %s" % click_plant("sprout", A))
				ids["a"] = newest()
				g.selected = ids["a"]
				stage = 2
		2:
			var a: Dictionary = s.plant_by_id(f, ids["a"])
			if a.is_empty():
				say("first sprout was eaten; replant")
				stage = 1
			if float(a.get("grow", 0.0)) >= 1.0 and not shot_taken.has("03_sprout_wakes"):
				say("the seedling wakes")
				shot("03_sprout_wakes")
			if float(a.get("grow", 0.0)) >= 1.0 and s.food >= s.price("sprout"):
				say("plant sprout in the lit grate patch: %s" % click_plant("sprout", LIT))
				ids["lit"] = newest()
				g.selected = ids["lit"]
				stage = 3
		3:
			var c: Dictionary = s.plant_by_id(f, ids["lit"])
			if c.is_empty():
				say("lit sprout was eaten; replant when the relay stands")
				stage = 2 if not s.plant_by_id(f, ids["a"]).is_empty() else 1
				return false
			if float(c["grow"]) >= 1.0 and float(c["absorbed"]) > 2.0:
				shot("04_absorbing_sunlight")
			if s.why_not_branch(c, "suncabbage") == "":
				g._cmd(s.evolve_branch(ids["lit"], "suncabbage"))
				say("first Suncabbage from its own absorbed light (bank was %.1f)" % s.sun)
				stage = 4
				stage_t = s.t
		4:
			if s.t - stage_t > 4.0:
				shot("05_suncabbage_banking")
			var ra: Dictionary = s.plant_by_id(f, ids["a"])
			if not ra.is_empty() and ra["species"] == "sprout" and s.why_not_branch(ra, "tank") == "":
				g.selected = ids["a"]
				g._cmd(s.evolve_branch(ids["a"], "tank"))
				say("B1F: the relay sprout guarding the Suncabbage -> Cactus Tank (first sunlight spent)")
			if s.food >= s.price("bulb") and not ra.is_empty() and ra["species"] == "tank":
				say("Nursery Bulb at the cap: %s" % click_plant("bulb", BULB))
				stage = 41
		41:
			if s.food >= s.price("sprout"):
				say("plant a seam defender: %s" % click_plant("sprout", DEF))
				ids["def"] = newest()
				stage = 42
		42:
			if s.capacity(f) >= 5 and s.food >= s.price("sprout"):
				shot("05b_bulb_capacity")
				say("bulb open (capacity %d); second seam defender: %s" % [s.capacity(f), click_plant("sprout", DEF2)])
				stage = 43
		43:
			stage = 5
		5:
			if float(s.albi["hp"]) < float(s.albi["max_hp"]) * 0.55 and s.food >= s.price("rind"):
				g.hud._action("rind")
				say("thicken rind")
			if s.can_start_stability() == "":
				g.hud._floor_action("stability")
				say("start hands-off stability check")
				stage = 6
		6:
			var st: Dictionary = f["stability"]
			if float(st.get("measure_from", -1.0)) >= 0.0 and s.stability_progress(f) > 0.4:
				shot("06_stability_running")
			match String(st.get("result", "")):
				"held":
					say("stability held (%d enemies alive, Albi %d HP)" % [f["enemies"].size(), int(s.albi["hp"])])
					stage = 65
					stage_t = s.t
				"failed", "invalid":
					say("stability %s; retry" % st["result"])
					stage = 5
		65:
			if f["enemies"].size() <= 2 or s.t - stage_t > 20.0:  # wait briefly for a lull
				say("descend with %d enemies on B1F" % f["enemies"].size())
				g.hud._floor_action("descend")
				stage = 7
				stage_t = s.t
		7:
			if s.t - stage_t > 1.0:
				shot("07_b2f_arrival")
			if s.food >= s.price("sprout"):
				say("B2F: sprout on the dungeon-energy deposit: %s" % click_plant("sprout", DEP))
				ids["dep"] = newest()
				stage = 8
		8:
			if s.food >= s.price("sprout"):
				say("B2F: sprout for a Tank: %s" % click_plant("sprout", TANK))
				ids["tank"] = newest()
				stage = 9
		9:
			var tc: Dictionary = s.plant_by_id(f, ids["tank"])
			if tc.is_empty():
				stage = 8
			elif s.why_not_branch(tc, "tank") == "":
				g.selected = ids["tank"]
				g._cmd(s.evolve_branch(ids["tank"], "tank"))
				say("Cactus Tank (paid from banked sunlight)")
				stage = 10
		10:
			var dc: Dictionary = s.plant_by_id(f, ids["dep"])
			if dc.is_empty() and s.food >= s.price("sprout"):
				say("deposit sprout lost; replant: %s" % click_plant("sprout", DEP))
				ids["dep"] = newest()
			if not dc.is_empty() and s.why_not_branch(dc, "manawick") == "":
				g._cmd(s.evolve_branch(ids["dep"], "manawick"))
				say("Mana Wick on the deposit")
				stage = 11
				stage_t = s.t

		11:
			if s.t - stage_t > 3.0:
				shot("08_b2f_manawick")
				g.hud._floor_action("garden")
				say("view the B1F Heartbud garden (it keeps running)")
				stage = 12
				stage_t = s.t
		12:
			if s.t - stage_t > 2.0:
				shot("09_heartbud_garden")
			if s.t - stage_t > 8.0:
				g.hud._floor_action("garden")
				say("back to B2F")
				stage = 13
		13:
			var tk: Dictionary = s.plant_by_id(f, ids["tank"])
			if not tk.is_empty() and s.sun >= 5.0 and s.mana >= 5.0 and tk["species"] == "tank":
				g.selected = ids["tank"]
				g._cmd(s.evolve_tank(ids["tank"], 5.0, 5.0))
				say("Tank evolution 5 sunlight + 5 dungeon energy -> %s" % s.plant_label(tk))
				stage = 14
				stage_t = s.t
		14:
			if s.t - stage_t > 3.0:
				shot("10_mixed_evolution")
			if s.t - stage_t > 12.0:
				stage = 99
	if s.phase != "play" and stage < 98:
		say("Albi fell: %s" % str(s.hive_snapshot()))
		shot("99_wipe")
		stage = 98
		stage_t = Time.get_ticks_msec()
	if stage == 98 and Time.get_ticks_msec() - stage_t > 3000:
		stage = 99
	if stage == 99 or n > 60 * 240:
		say("end: stage %d, floors %s, food %d, sun %.1f, mana %.1f, water %d, kills %d" % [stage, str(s.floors.map(func(x: Dictionary) -> String: return x["id"])), int(s.food), s.sun, s.mana, int(s.water), int(s.stats["kills"])])
		var fa := FileAccess.open(OS.get_environment("LOG") if OS.has_environment("LOG") else "user://record_v2_log.txt", FileAccess.WRITE)
		fa.store_string("\n".join(PackedStringArray(log)))
		fa.close()
		return true
	return false
