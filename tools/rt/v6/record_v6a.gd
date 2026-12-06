extends SceneTree
## Gameplay capture for anim v6a through the normal game scene at x1 (B1F). Quiet start so Albi's idle variations
## play, then a rat and a roach come in from opposite sides past two Sprouts; Albi fights, the roach collapses and
## is picked up by the rootvine. Stills are saved at the build's 960x540 window size.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 --write-movie out.avi
##       --fixed-fps 60 -s res://tools/rt/v6/record_v6a.gd
const H := Vector2(960, 650)
var g: Node
var n := 0
var shots_dir := ""
var shot_at: Dictionary = {}
var log: Array = []
var step := 0
var rat: Dictionary = {}
var roach: Dictionary = {}
var roach_body := -1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v6a_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v6/AnimGame_v6a.tscn").instantiate()
	root.add_child(g)


func s() -> RtSim5:
	return g.sim


func say(t: String) -> void:
	var line: String = "[%6.2f s] %s" % [g.sim.t, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if not shot_at.has(name):
		shot_at[name] = n + 1


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	for k in shot_at.keys():
		if int(shot_at[k]) == n and shots_dir != "":
			var img: Image = root.get_viewport().get_texture().get_image()
			img.resize(960, 540, Image.INTERPOLATE_NEAREST)
			img.save_png(shots_dir.path_join("%s.png" % k))
	if n == 1:
		g.speed = 1.0
		s().fl()["next_arrival"] = 99999.0
		s().fl()["first_done"] = true
		s().food = 20.0
		for off: Vector2 in [Vector2(-230, 120), Vector2(230, 120)]:
			s().plant("sprout", H + off)
		for c: Dictionary in s().fl()["plants"]:
			c["grow"] = 1.0
		s().ranks["long_vine"] = 2
		s()._apply_upgrades(false)
		g.idles.wait = 0.8
		say("start: quiet B1F, two grown Sprouts, idle variations on")
		return false
	s().fl()["next_arrival"] = 99999.0
	var idle: String = g.idles.playing_id()
	if idle != "" and not shot_at.has("idle_" + idle.get_slice("/", 1)) and g.idles.t > 0.6:
		shot("idle_" + idle.get_slice("/", 1))
		say("idle variation: %s" % idle)
	match step:
		0:
			if s().t > 13.0 and g.idles.cur < 0:
				rat = s().spawn_at("rat", H + Vector2(-760, 60))
				roach = s().spawn_at("roach", H + Vector2(760, -40))
				for e: Dictionary in [rat, roach]:
					e["hp"] = float(e["hp"]) * 4.0  # capture harness: tough enough to reach Albi and bite
					e["max_hp"] = e["hp"]
				say("a rat enters from the west, a roach from the east (4x HP so they reach Albi)")
				step = 1
		1:
			# capture harness: the simulation has a float-precision stall where an enemy that walks up to exactly
			# its stop distance never reaches "contact" and so never bites (pre-existing; see the v6a notes).
			# Nudge a stalled one 0.5 px closer so the recording can show the attack clips.
			for e: Dictionary in [rat, roach]:
				if s().fl()["enemies"].has(e) and g.vermin.sprite(e).get("state", "") == "stand" and int(e.get("_nudged", 0)) == 0:
					var tg: Dictionary = e.get("tgt", {})
					if tg.has("pos") and (e["pos"] as Vector2).distance_to(tg["pos"]) <= float(tg["radius"]) + float(e["radius"]) * 0.6 + 0.01:
						e["pos"] = (e["pos"] as Vector2).move_toward(tg["pos"], 0.5)
						e["_nudged"] = 1
						say("harness: nudged the stalled %s 0.5 px into contact" % e["kind"])
			for e: Dictionary in [rat, roach]:
				if not s().fl()["enemies"].has(e):
					continue
				var sp: Dictionary = g.vermin.sprite(e)
				var key: String = "%s_%s" % [e["kind"], sp.get("state", "")]
				if sp.get("state", "") in ["walk", "attack", "hurt"] and not shot_at.has(key) and (sp["state"] != "walk" or s().t > 14.5):
					shot(key)
					say("%s %s_%s" % [e["kind"], sp["state"], sp["dir"]])
			for bid in g.vermin.deaths.keys():
				var ds: Dictionary = g.vermin.death_sprite(bid)
				if roach_body < 0:
					roach_body = bid
					say("roach collapses (death_%s)" % g.vermin.log.filter(func(l: Dictionary) -> bool: return l["what"] == "death")[-1]["dir"])
				if int(ds["frame"]) == 5:
					shot("roach_death_mid")
			if roach_body >= 0 and not g.vermin.deaths.has(roach_body):
				shot("roach_corpse_after_collapse")
			var m: Dictionary = s().meal
			if roach_body >= 0 and not m.is_empty() and int(m["id"]) == roach_body and String(m["phase"]) == "drag":
				shot("roach_corpse_dragged")
			if roach_body >= 0 and (s().stats["paid_ids"] as Array).has(roach_body) and s().meal.is_empty() and s().fl()["enemies"].is_empty():
				say("roach corpse eaten: paid %d time(s); rat %s" % [(s().stats["paid_ids"] as Array).count(roach_body), "alive" if s().fl()["enemies"].has(rat) else "down"])
				step = 2
				g.idles.wait = 1.0
		2:
			# capture harness: show any idle variation the random schedule hasn't reached yet, one after another
			if g.idles.cur < 0 and g.albi_neutral() and g.idles.played.size() < 6:
				for i in g.idles.clips.size():
					if not g.idles.played.has(g.idles.clips[i]["id"]):
						g.idles.start(i, s().t)
						say("harness: play %s now" % g.idles.clips[i]["id"])
						break
			if s().meal.is_empty() and g.idles.cur < 0 and g.idles.played.size() >= 6 or s().t > 80.0:
				say("end: idles played %s; vermin events %s" % [str(g.idles.played), str(_counts())])
				if shots_dir != "":
					DirAccess.make_dir_recursive_absolute(shots_dir)
					var f := FileAccess.open(shots_dir.path_join("record_log.txt"), FileAccess.WRITE)
					f.store_string("\n".join(PackedStringArray(log)))
					f.close()
				return true
	if n > 60 * 90:
		say("timeout")
		return true
	return false


func _counts() -> Dictionary:
	var c: Dictionary = {}
	for l: Dictionary in g.vermin.log:
		c[l["what"]] = int(c.get(l["what"], 0)) + 1
	return c
