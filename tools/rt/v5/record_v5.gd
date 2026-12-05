extends SceneTree
## Engine-rendered capture of the rootvine retrieval build through the normal game scene (RedesignGame_v5).
## A quiet B1F (no arrivals) with test corpses placed by the script; upgrades bought through RtSim3.buy_upgrade.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 --write-movie out.avi \
##       --fixed-fps 60 -s res://tools/rt/v5/record_v5.gd      (SHOTS=dir)
const H := Vector2(960, 650)
var g: Node
var n := 0
var step := 0
var wait_until := 0.0
var shots_dir := ""
var shot_at: Dictionary = {}
var log: Array = []
var cur: Dictionary = {}
var routes: Array = []
var bite_rat: Dictionary = {}


func _initialize() -> void:
	OS.set_environment("RT_SEED", "7")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v5_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v5/RedesignGame_v5.tscn").instantiate()
	root.add_child(g)
	for sp: String in ["rat", "roach"]:
		for sock: String in ["left", "right", "front"]:
			routes.append([sp, sock])


func s() -> RtSim5:
	return g.sim


func say(t: String) -> void:
	var line: String = "[%6.2f s sim | frame %d] %s" % [g.sim.t, n, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if not shot_at.has(name):
		shot_at[name] = n + 1


func corpse(nat: Vector2, kind: String = "rat") -> Dictionary:
	var at: Vector2 = s().native_to_ground(nat)
	var e: Dictionary = s().spawn_at(kind, at)
	e["path_to"] = at
	var b: Dictionary = s()._kill(s().fl(), e, "test")
	b["pos"] = at
	return b


func phase() -> String:
	return "" if s().meal.is_empty() else String(s().meal["phase"])


func buy(id: String) -> void:
	s().food = maxf(s().food, float(s().upgrade_cost(id)) + 1.0)
	var why: String = s().buy_upgrade(id)
	say("buy %s -> rank %d %s (%s)" % [id, s().rank(id), s().effect_text(id), "ok" if why == "" else why])


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	for k in shot_at.keys():
		if int(shot_at[k]) == n and shots_dir != "":
			root.get_viewport().get_texture().get_image().save_png(shots_dir.path_join("%s.png" % k))
	if n == 1:
		g.speed = 1.0
		if OS.get_environment("ROUTES_ONLY") == "1":
			step = 10
			s().ranks["long_vine"] = 3
			s()._apply_upgrades(false)
		s().fl()["next_arrival"] = 99999.0
		s().fl()["first_done"] = true
		s().food = 0.0
		return false
	s().fl()["next_arrival"] = 99999.0
	if s().t < wait_until:
		return false
	match step:
		0:
			cur = corpse(s().stage_native("left"))
			say("1. LOCAL PICKUP: rat corpse on the left staging grip, base range (%s)" % s().effect_text("long_vine"))
			step = 1
		1:
			if phase() == "local" and int(s().meal["tick"]) == 40:
				shot("01_local_pickup_f40")
			if phase() == "chew" and int(s().meal["tick"]) == 30:
				shot("02_closed_mouth_chew")
			if phase() == "gulp" and int(s().meal["tick"]) == 12:
				shot("03_gulp")
			if s().meal.is_empty() and s().digest_left <= 0.0 and g.settle_t < 0 and (s().stats["paid_ids"] as Array).has(int(cur["id"])):
				say("   paid once at local frame 55; chew, gulp and settle played")
				step = 2
		2:
			cur = corpse(Vector2(424, 194))
			say("2. DISTANT CORPSE behind the rubble wall, base range")
			wait_until = s().t + 1.5
			step = 3
		3:
			say("   rejected: %s, route %d px > reach %d px" % [cur.get("rv", "?"), int(cur.get("rv_reach", 0)), int(s().vine_range())])
			shot("04_far_rejected_short_range")
			buy("long_vine")
			buy("long_vine")
			wait_until = s().t + 1.5
			step = 4
		4:
			say("   still %s at %s" % [cur.get("rv", "?"), s().effect_text("long_vine")])
			shot("05_far_rejected_long_range")
			buy("long_vine")
			step = 5
		5:
			if phase() == "extend" and float(s().meal["ext"]) > 130.0:
				shot("06_mapwide_extend_around_wall")
			if phase() == "grip":
				shot("07_grip")
			if phase() == "drag" and float(s().meal["drag"]) > 90.0:
				shot("08_drag_around_wall")
			if phase() == "local" and int(s().meal["tick"]) == 30:
				shot("09_handoff_right_socket_f30")
				say("   map-wide claim on the %s socket; route %d px; handed off to the close-up clip" % [s().meal["sock"], int(s().meal["reach"])])
			if s().meal.is_empty() and (s().stats["paid_ids"] as Array).has(int(cur["id"])) and s().digest_left <= 0.0:
				step = 6
		6:
			cur = corpse(Vector2(240, 72))
			var c2: Dictionary = corpse(Vector2(351, 191), "roach")
			say("3. UNREACHABLE: one against the back wall, one wedged in the rubble (map-wide)")
			wait_until = s().t + 2.0
			step = 7
		7:
			say("   %s / %s; Albi idle" % [cur.get("rv", "?"), s().fl()["bodies"][-1].get("rv", "?")])
			shot("10_unreachable_no_route")
			wait_until = s().t + 0.2
			step = 70
		70:
			for b: Dictionary in s().fl()["bodies"].duplicate():
				s().fl()["bodies"].erase(b)
			cur = corpse(Vector2(100, 120))
			s().force_socket = "left"
			say("4. INTERRUPTED DRAG: far-left corpse")
			step = 8
		8:
			if phase() == "drag" and float(s().meal["drag"]) > 40.0 and bite_rat.is_empty():
				bite_rat = s().spawn_at("rat", H + Vector2(70, 10))
				bite_rat["hp"] = 14.0
				bite_rat["max_hp"] = 14.0
				bite_rat["path_to"] = H + Vector2(70, 10)
				say("   a rat walks into bite reach mid-drag: the drag holds while Albi bites")
			if not bite_rat.is_empty() and int(s().albi["target"]) >= 0:
				shot("11_drag_held_by_bite")
			if not bite_rat.is_empty() and not s().fl()["enemies"].has(bite_rat) and phase() == "drag" and not has_meta("resumed"):
				set_meta("resumed", true)
				say("   rat dead: drag resumes (%.0f px of %.0f)" % [float(s().meal["drag"]), s().meal_travel().drag_distance()])
			if has_meta("resumed") and phase() == "drag" and not has_meta("released") and float(s().meal["drag"]) > 120.0:
				set_meta("released", true)
				s().release_meal("demo")
				say("   release: claim dropped, corpse stays mid-floor; re-claimed on the next look")
				shot("12_released_mid_floor")
			if has_meta("released") and s().meal.is_empty() and (s().stats["paid_ids"] as Array).has(int(cur["id"])) and s().digest_left <= 0.0:
				say("   paid once (%d payments for this corpse)" % (s().stats["paid_ids"] as Array).count(int(cur["id"])))
				# the rat Albi killed is a corpse too; let him eat it before the route tour
				step = 9
		9:
			if s().fl()["bodies"].is_empty() and s().meal.is_empty() and s().digest_left <= 0.0:
				s().force_socket = ""
				step = 10
		10:
			if routes.is_empty():
				step = 99
				return false
			var r: Array = routes.pop_front()
			var offs: Dictionary = {"left": Vector2(-45, -12), "right": Vector2(45, -12), "front": Vector2(14, 34)}
			s().force_socket = r[1]
			cur = corpse(s().stage_native(r[1]) + offs[r[1]], r[0])
			set_meta("route", "%s_%s" % r)
			say("5. ROUTE %s %s%s" % [r[0], r[1], "  (approved)" if r[0] == "rat" and r[1] == "left" else "  (review candidate)"])
			set_meta("route_t", s().t)
			step = 11
		11:
			if s().meal.is_empty() and s().t - float(get_meta("route_t")) > 3.0 and not cur["claimed"]:
				say("   NOT CLAIMED (%s) - skipped" % cur.get("rv", "?"))
				s().fl()["bodies"].erase(cur)
				step = 10
			if phase() == "drag" and float(s().meal["drag"]) > 15.0:
				shot("13_%s_drag" % get_meta("route"))
			if phase() == "local" and int(s().meal["tick"]) == 42:
				shot("14_%s_local_f42" % get_meta("route"))
			if s().meal.is_empty() and (s().stats["paid_ids"] as Array).has(int(cur["id"])) and s().digest_left <= 0.0 and g.settle_t < 0:
				step = 10
		99:
			say("done: food paid %d bodies, %d payments recorded" % [int(s().stats["bodies_paid"]), (s().stats["paid_ids"] as Array).size()])
			if shots_dir != "":
				var f := FileAccess.open(shots_dir.path_join("record_log.txt"), FileAccess.WRITE)
				f.store_string("\n".join(PackedStringArray(log)))
				f.close()
			return true
	return false
