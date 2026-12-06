extends SceneTree
## One take of the feed A/B encounter (77.41) through the normal game scene at normal speed (x1):
## continuous B1F arrivals, three grown Sprouts attacking, Long Vine map-wide, rat-left socket.
## Scripted beats, each triggered by game state so both takes hit them despite different clip lengths:
##   1. a corpse behind the front rubble wall (map-wide pull around an obstacle)
##   2. mid-drag: a tough rat walks into bite reach (the grab holds while Albi bites), then X releases the grab
##   3. mid-drag: F8 save, F9 reload one second later
##   4. roach review: a roach corpse on the left (separate segment)
##   RT_FEED=v5|pld  SHOTS=dir  xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540
##       --write-movie out.avi --fixed-fps 60 -s res://tools/rt/v5/record_v5ab.gd
const H := Vector2(960, 650)
var g: Node
var n := 0
var step := 0
var t0 := 0.0
var shots_dir := ""
var shot_at: Dictionary = {}
var log: Array = []
var tough: Dictionary = {}
var cur: Dictionary = {}


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v5ab_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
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


func key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	g._unhandled_input(ev)


func corpse(nat: Vector2, kind: String = "rat") -> Dictionary:
	var at: Vector2 = s().native_to_ground(nat)
	var e: Dictionary = s().spawn_at(kind, at)
	e["path_to"] = at
	var b: Dictionary = s()._kill(s().fl(), e, "test")
	b["pos"] = at
	return b


func phase() -> String:
	return "" if s().meal.is_empty() else String(s().meal["phase"])


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	for k in shot_at.keys():
		if int(shot_at[k]) == n and shots_dir != "":
			root.get_viewport().get_texture().get_image().save_png(shots_dir.path_join("%s_%s.png" % [s().feed_variant, k]))
	if n == 1:
		g.speed = 1.0
		s().food = 40.0
		for off: Vector2 in [Vector2(-200, 60), Vector2(200, 60), Vector2(0, 230)]:
			s().plant("sprout", H + off)
		for c: Dictionary in s().fl()["plants"]:
			c["grow"] = 1.0  # capture harness: start with grown, attacking Sprouts
		s().ranks["long_vine"] = 3
		s()._apply_upgrades(false)
		s().force_socket = "left"
		s().fl()["first_done"] = true
		s().fl()["next_arrival"] = 1.0
		say("start: continuous B1F, x1, three Sprouts attacking, Long Vine map-wide, rat-left socket")
		return false
	var t: float = s().t
	match step:
		0:
			if t > 3.0 and s().meal.is_empty():
				cur = corpse(Vector2(203, 248))
				say("1. corpse behind the front rubble wall")
				step = 1
		1:
			if phase() == "drag":
				shot("1_pull_around_wall")
			if phase() in ["local"] and int(s().meal["tick"]) == (78 if s().feed_variant == "pld" else 50):
				shot("2_mouth_entry")
			if (s().stats["paid_ids"] as Array).has(int(cur["id"])):
				say("   paid once")
				step = 2
		2:
			if s().meal.is_empty() and s().digest_left <= 0.0:
				cur = corpse(Vector2(96, 118))
				say("2. far-left corpse")
				step = 3
		3:
			if phase() == "drag" and float(s().meal["drag"]) > 25.0:
				tough = s().spawn_at("rat", H + Vector2(-70, 20))
				tough["hp"] = 5.0
				tough["max_hp"] = 5.0
				tough["path_to"] = H + Vector2(-70, 20)
				say("   a rat steps into bite reach mid-drag: the grab holds")
				step = 4
		4:
			if int(s().albi["target"]) >= 0:
				shot("3_grab_held_by_bite")
			if not s().fl()["enemies"].has(tough) and phase() == "drag":
				t0 = t
				say("   rat down, drag resumes")
				step = 5
		5:
			if t - t0 > 0.8 and phase() == "drag":
				key(KEY_X)
				say("   X: grab released mid-floor (no payout)")
				shot("4_released")
				step = 6
		6:
			if phase() == "drag" and float(s().meal["drag"]) > 15.0:
				key(KEY_F8)
				t0 = t
				say("   F8 save mid-grab (%.0f px dragged)" % float(s().meal["drag"]))
				step = 7
		7:
			if t - t0 > 1.0:
				key(KEY_F9)
				say("   F9 reload: back to the saved mid-grab (%s, %.0f px)" % [phase(), float(s().meal.get("drag", 0))])
				shot("5_reloaded_mid_grab")
				t0 = s().t
				step = 8
		8:
			var gone: bool = s()._body_by_id(s().fl(), int(cur["id"])).is_empty()
			var paid_n: int = (s().stats["paid_ids"] as Array).count(int(cur["id"]))
			if (paid_n > 0 or gone or s().t - t0 > 15.0) and s().meal.is_empty() and s().digest_left <= 0.0:
				if paid_n > 0:
					say("   paid %d time(s)" % paid_n)
				elif gone:
					say("   the released corpse rotted before Albi came back to it: zero payout")
				else:
					say("   still waiting on the floor (Albi busy with closer corpses)")
				cur = corpse(s().stage_native("left") + Vector2(-40, -8), "roach")
				say("4. roach review: roach corpse on the left")
				step = 9
		9:
			if phase() == "local" and int(s().meal["tick"]) == (78 if s().feed_variant == "pld" else 50):
				shot("6_roach_mouth_entry")
			if (s().stats["paid_ids"] as Array).has(int(cur["id"])) and s().meal.is_empty() and g.settle_t < 0:
				t0 = s().t
				step = 10
		10:
			if s().t - t0 > 1.0:
				say("end: kills %d, Albi meals %d, bodies paid %d, payments %d, plants %d" % [int(s().stats["kills"]), int(s().seen["meals"]), int(s().stats["bodies_paid"]), (s().stats["paid_ids"] as Array).size(), s().fl()["plants"].size()])
				if shots_dir != "":
					var f := FileAccess.open(shots_dir.path_join("log_%s.txt" % s().feed_variant), FileAccess.WRITE)
					f.store_string("\n".join(PackedStringArray(log)))
					f.close()
				return true
	if s().phase != "play" or n > 60 * 150:
		say("stopped (phase %s)" % s().phase)
		return true
	return false
