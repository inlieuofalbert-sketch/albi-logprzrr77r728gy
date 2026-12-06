extends SceneTree
## Gameplay-size captures of the leafy rootvine in EcoGame_v7 with live feeding states.
##   MODE=1 | 2 | 3 (vines), SHOTS=dir, --write-movie out.avi --fixed-fps 60
## 1: one vine, max Snatch Range, a rat at the far west edge.
## 2: two vines, left rat + right roach (far).  3: three vines, left rat, front rat, right roach.
var g: Node
var n := 0
var mode := 3
var dir := ""
var log: Array = []
var shots: Dictionary = {}


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	mode = int(OS.get_environment("MODE")) if OS.has_environment("MODE") else 3
	dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func say(t: String) -> void:
	var line: String = "[%6.2f s] %s" % [g.sim.t, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if dir == "" or shots.has(name):
		return
	shots[name] = true
	DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	img.save_png(dir.path_join("vines%d_%s.png" % [mode, name]))
	say("still " + name)


func corpse(kind: String, nat: Vector2) -> void:
	var s: RtSim7 = g.sim
	var e: Dictionary = s.spawn_at(kind, s.native_to_ground(nat))
	s._kill(s.fl(), e, "test")


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = g.sim
	if n == 2:
		g.speed = 1.0
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		s.ranks["long_vine"] = 5
		s.ranks["quick_pull"] = 3
		s.ranks["vine_capacity"] = mode - 1
		s._apply_upgrades(false)
		if g.idles != null:
			g.idles.wait = 1e9
		match mode:
			1:
				corpse("rat", Vector2(12, 196))
			2:
				corpse("rat", Vector2(39, 195))
				corpse("roach", Vector2(429, 204))
			3:
				corpse("rat", Vector2(39, 195))
				corpse("rat", Vector2(158, 236))
				corpse("roach", Vector2(429, 204))
		say("%d vine(s); Snatch Range map-wide, Drag Speed 3; corpses placed" % mode)
		return false
	if n < 3:
		return false
	s.fl()["next_arrival"] = 1e9
	var ph: Array = []
	if not s.meal.is_empty():
		ph.append("mouth:%s/%s" % [s.meal["sock"], s.meal["phase"]])
	for fe: Dictionary in s.fetches:
		ph.append("%s:%s" % [fe["sock"], fe["phase"]])
	var sig: String = " ".join(PackedStringArray(ph))
	if not has_meta("sig") or get_meta("sig") != sig:
		set_meta("sig", sig)
		say(sig if sig != "" else ("digesting" if s.digest_left > 0.0 else "idle"))
	var drags: int = ph.filter(func(p: String) -> bool: return p.ends_with("/drag") or p.ends_with(":drag")).size()
	var grips: int = ph.filter(func(p: String) -> bool: return p.ends_with("grip")).size()
	if grips >= 1:
		shot("grab")
	if drags >= mini(mode, 3):
		shot("drag_all")
	if ph.filter(func(p: String) -> bool: return p.ends_with(":wait")).size() >= 1:
		shot("parked")
	if s.fl()["bodies"].is_empty() and s.meal.is_empty() and s.fetches.is_empty() and n > 120:
		if not has_meta("end"):
			set_meta("end", n)
		if n - int(get_meta("end")) > 50:
			say("end: paid %s, promoted %d" % [str(s.stats["paid_ids"]), int(s.stats["promoted"])])
			if dir != "":
				var f := FileAccess.open(dir.path_join("record_vines%d.txt" % mode), FileAccess.WRITE)
				f.store_string("\n".join(PackedStringArray(log)))
				f.close()
			return true
	return n > 60 * 60
