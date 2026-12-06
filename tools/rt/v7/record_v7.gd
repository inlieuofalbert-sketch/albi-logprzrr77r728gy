extends SceneTree
## Gameplay capture for B1F eco v1 through EcoGame_v7 at x1 with the F3 boundary overlay on:
## the hidden-grate B1F, wandering rats entering at both open ends, a rat noticing Albi inside the lure ring,
## three feeding vines fetching corpses from both far ends (map-wide Snatch Range), and a dormant sprout.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 --write-movie out.avi
##       --fixed-fps 60 -s res://tools/rt/v7/record_v7.gd
var g: Node
var n := 0
var shots_dir := ""
var log: Array = []


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	OS.set_environment("RT_OVERLAY", "1")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func s() -> RtSim7:
	return g.sim


func say(t: String) -> void:
	var line: String = "[%6.2f s] %s" % [g.sim.t, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if shots_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	img.save_png(shots_dir.path_join("%s.png" % name))
	say("still: " + name)


func corpse(kind: String, nat: Vector2) -> void:
	var e: Dictionary = s().spawn_at(kind, s().native_to_ground(nat))
	s()._kill(s().fl(), e, "test")


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n == 1:
		g.speed = 1.0
		var f: Dictionary = s().fl()
		f["first_done"] = true
		f["hold_first"] = false
		f["next_arrival"] = 99999.0
		s().food = 40.0
		f["bulb_slots"] = 2
		for off: Vector2 in [Vector2(-200, 90), Vector2(210, 120)]:
			s().plant("sprout", f["heart"] + off)
		for c: Dictionary in f["plants"]:
			c["grow"] = 1.0
		var sleepy: Dictionary = f["plants"][1]
		sleepy["dormant"] = true
		sleepy["owed"] = 99
		s().food = 0.0
		for side: int in [0, 1, 0]:
			s()._spawn2(f, "rat", side)
		say("start: B1F eco v1, F3 overlay on; three rats spawn on the open-end spots and wander; the east sprout is dormant (unpaid upkeep)")
		return false
	s().fl()["next_arrival"] = 99999.0
	if n == 90:
		shot("v7_overlay_wander")
	if n == 240:
		var e: Dictionary = s().spawn_at("rat", s().fl()["heart"] + Vector2(-330, 40))
		e["aware"] = false
		e["pause"] = 0.0
		say("a wandering rat drifts inside Albi's lure ring")
	if n == 420:
		s().ranks["vine_capacity"] = 2
		s().ranks["long_vine"] = 5
		s().ranks["quick_pull"] = 3
		s()._apply_upgrades(false)
		corpse("rat", Vector2(12, 200))
		corpse("roach", Vector2(468, 150))
		corpse("rat", Vector2(236, 236))
		say("harness: 3 vines, map-wide Snatch Range, Drag Speed 3; corpses at the far west end, the far east end and the front")
	if n == 600:
		shot("v7_three_vines")
	if n == 780:
		shot("v7_long_drag")
	if n >= 1500 or (n > 900 and s().fetches.is_empty() and s().meal.is_empty() and s().fl()["bodies"].is_empty()):
		say("end: meals %d, fetched %d, promoted %d, paid ids %s, deferred spawns %d, boundary clips %d" % [int(s().seen["meals"]), int(s().stats["fetches"]), int(s().stats["promoted"]), str(s().stats["paid_ids"]), int(s().stats["deferred_spawns"]), int(s().stats["boundary_clips"])])
		shot("v7_end")
		if shots_dir != "":
			var f2 := FileAccess.open(shots_dir.path_join("record_log.txt"), FileAccess.WRITE)
			f2.store_string("\n".join(PackedStringArray(log)))
			f2.close()
		return true
	return false
