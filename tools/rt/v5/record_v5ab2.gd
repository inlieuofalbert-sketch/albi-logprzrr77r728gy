extends SceneTree
## Captures for Feed A/B v2 through the normal game scene at x1, at gameplay size (960x540 window):
##   SCENE=busy  : continuous B1F, three Sprouts attacking, AUTO feed. On the first rat-left close-up pull a rat runs
##                 into bite reach: the readable defensive bite plays over the held pull, then the pull resumes.
##   SCENE=roach : a roach corpse on the left in the same busy setup (RT_FEED=auto -> v5 fallback, RT_FEED=pld -> PLD
##                 retimed review), shots at the mid-pull and the mouth-entry beats.
##   SHOTS=dir  [--write-movie out.avi --fixed-fps 60]
const H := Vector2(960, 650)
var g: Node
var n := 0
var mode := "busy"
var shots_dir := ""
var shot_at: Dictionary = {}
var log: Array = []
var step := 0
var t0 := 0.0
var cur: Dictionary = {}
var attacker: Dictionary = {}


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v5ab2_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	mode = OS.get_environment("SCENE") if OS.has_environment("SCENE") else "busy"
	g = load("res://scenes/rt/v5/RedesignGame_v5ab.tscn").instantiate()
	root.add_child(g)


func s() -> RtSim5:
	return g.sim


func say(t: String) -> void:
	var line: String = "[%6.2f s | %s] %s" % [g.sim.t, s().feed_variant, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if not shot_at.has(name):
		shot_at[name] = n + 1


func corpse(nat: Vector2, kind: String) -> Dictionary:
	var at: Vector2 = s().native_to_ground(nat)
	var e: Dictionary = s().spawn_at(kind, at)
	e["path_to"] = at
	var b: Dictionary = s()._kill(s().fl(), e, "test")
	b["pos"] = at
	return b


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	for k in shot_at.keys():
		if int(shot_at[k]) == n and shots_dir != "":
			var img: Image = root.get_viewport().get_texture().get_image()
			img.resize(960, 540, Image.INTERPOLATE_NEAREST)  # the build's 960x540 window
			img.save_png(shots_dir.path_join("%s_%s.png" % [mode if mode == "busy" else "roach_" + s().feed_variant, k]))
	if n == 1:
		g.speed = 1.0
		s().food = 40.0
		for off: Vector2 in [Vector2(-200, 60), Vector2(200, 60), Vector2(0, 230)]:
			s().plant("sprout", H + off)
		for c: Dictionary in s().fl()["plants"]:
			c["grow"] = 1.0
		s().ranks["long_vine"] = 2
		s()._apply_upgrades(false)
		s().force_socket = "left"
		s().fl()["first_done"] = true
		s().fl()["next_arrival"] = 1.0
		say("start %s: continuous B1F x1, three Sprouts attacking, feed %s" % [mode, s().feed_variant])
		return false
	var m: Dictionary = s().meal
	var ph: String = "" if m.is_empty() else String(m["phase"])
	if mode == "busy":
		match step:
			0:
				if s().t > 9.0 and s().meal.is_empty() and s().digest_left <= 0.0:
					cur = corpse(s().stage_native("left") + Vector2(-38, -8), "rat")
					say("rat corpse west of Albi")
					step = 1
			1:
				if ph == "local" and int(m["id"]) == int(cur["id"]) and int(m["tick"]) >= 20:
					attacker = s().spawn_at("rat", H + Vector2(118, 14))
					attacker["path_to"] = H + Vector2(82, 12)
					for p0: Vector2 in [Vector2(-420, 120), Vector2(430, -40), Vector2(60, 330)]:
						s().spawn_at("roach" if p0.x > 0 else "rat", H + p0)  # more traffic for the plants
					say("close-up pull at tick %d (%s): a rat runs into bite reach" % [int(m["tick"]), m["variant"]])
					step = 2
			2:
				var df: int = g.defensive_frame()
				if df == 2:
					shot("1_held_pull_bite_start")
				if df == 9:
					shot("2_defensive_bite_mid")
					say("defensive bite, frame %d over the held pull (tick %d)" % [df, int(m.get("tick", -1))])
				if df == 18:
					shot("3_defensive_bite_late")
				if ph == "local" and df < 0 and shot_at.has("2_defensive_bite_mid") and not s().fl()["enemies"].has(attacker):
					t0 = s().t
					step = 3
			3:
				if ph == "local" and int(m["tick"]) >= 50 and not shot_at.has("4_resumed_pull"):
					shot("4_resumed_pull")
					say("pull resumed from the held pose (tick %d)" % int(m["tick"]))
				if (s().stats["paid_ids"] as Array).has(int(cur["id"])) and s().t - t0 > 2.5:
					say("paid %d time(s); kills %d, plant hits so far visible" % [(s().stats["paid_ids"] as Array).count(int(cur["id"])), int(s().stats["kills"])])
					return _end()
	else:
		match step:
			0:
				if s().t > 4.0 and s().meal.is_empty() and s().digest_left <= 0.0:
					cur = corpse(s().stage_native("left") + Vector2(-38, -8), "roach")
					say("roach corpse west of Albi")
					step = 1
			1:
				if ph == "local" and int(m["id"]) == int(cur["id"]):
					var pld: bool = String(m["variant"]) == "pld"
					if int(m["tick"]) == (45 if pld else 36):
						shot("1_mid_pull")
					if int(m["tick"]) == (78 if pld else 50):
						shot("2_mouth_entry")
				if (s().stats["paid_ids"] as Array).has(int(cur["id"])) and s().meal.is_empty():
					say("roach paid %d time(s) (meal style %s)" % [(s().stats["paid_ids"] as Array).count(int(cur["id"])), "PLD" if s().feed_variant == "pld" else "v5 fallback"])
					return _end()
	if n > 60 * 90:
		say("timeout")
		return _end()
	return false


func _end() -> bool:
	if shots_dir != "":
		var f := FileAccess.open(shots_dir.path_join("log_%s_%s.txt" % [mode, s().feed_variant]), FileAccess.WRITE)
		f.store_string("\n".join(PackedStringArray(log)))
		f.close()
	return true
