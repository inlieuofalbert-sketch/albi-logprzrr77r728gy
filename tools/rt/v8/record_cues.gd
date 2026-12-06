extends SceneTree
## 77.50 gameplay-size captures of the live cues in EcoGame_v7 (one sim tick per rendered frame = real time at 60 fps).
##   MODE=release|digest|graft|dormant|compost|detect|entry  --write-movie out.avi --fixed-fps 60
## Each take stages the situation (corpse, sprout, rat...) and then lets the real simulation + view play it.
var g: Node
var n := 0
var mode := "release"
var m: Dictionary = {}
var cap: Label
var frames := 420


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	mode = OS.get_environment("MODE") if OS.has_environment("MODE") else "release"
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)
	var layer := CanvasLayer.new()
	layer.layer = 90
	root.add_child(layer)
	cap = Label.new()
	cap.position = Vector2(24, 470)
	cap.add_theme_font_size_override("font_size", 22)
	cap.add_theme_color_override("font_color", Color(1.0, 0.93, 0.7))
	cap.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	cap.add_theme_constant_override("shadow_offset_x", 2)
	cap.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(cap)


func s7() -> RtSim7:
	return g.sim


func corpse(kind: String, nat: Vector2) -> Dictionary:
	var e: Dictionary = s7().spawn_at(kind, s7().native_to_ground(nat))
	return s7()._kill(s7().fl(), e, "test")


func sprout(off: Vector2) -> Dictionary:
	var s: RtSim7 = s7()
	s.food = 100
	s.plant("sprout", Vector2(s.fl()["heart"]) + off)
	var c: Dictionary = s.fl()["plants"][-1]
	c["grow"] = 1.0
	return c


func setup() -> void:
	var s: RtSim7 = s7()
	g.paused = true
	s.fl()["first_done"] = true
	s.fl()["next_arrival"] = 1e9
	s.fl()["hold_first"] = false
	s.albi["hp"] = 1e9
	s.upkeep_left = 1e9
	if g.idles != null:
		g.idles.wait = 1e9
	match mode:
		"release":
			s.ranks["long_vine"] = 5
			s._apply_upgrades(false)
			m["b"] = corpse("rat", Vector2(46, 205))
			frames = 560
		"digest":
			s.ranks["long_vine"] = 5
			s._apply_upgrades(false)
			corpse("rat", Vector2(150, 190))
			frames = 560
		"graft":
			var c: Dictionary = sprout(Vector2(-180, 60))
			c["hp"] = float(c["max_hp"]) * 0.45
			m["c"] = c
			frames = 300
		"dormant":
			m["c"] = sprout(Vector2(180, 60))
			frames = 420
		"compost":
			m["c"] = sprout(Vector2(-150, 200))
			frames = 200
		"detect":
			var h: Vector2 = s.fl()["heart"]
			var rad: float = s.attraction_radius()
			var e: Dictionary = s.spawn_at("rat", h + Vector2(-(rad + 60.0), 30.0))
			e["wto"] = h + Vector2(-60, 30)
			m["e"] = e
			frames = 300
		"entry":
			s.ranks["spawn_rate"] = 4
			s._apply_upgrades(false)
			s.cfg["arrivals"]["b1f"]["first_kind"] = "rat"
			s.fl()["first_done"] = false
			s.fl()["next_arrival"] = 0.2
			frames = 420


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = s7()
	if n == 2:
		setup()
		return false
	if n < 2:
		return false
	var k: int = n - 2
	match mode:
		"release":
			cap.text = "RELEASE MID-DRAG  /  RECOIL  /  REGRAB FROM THE DROP POINT"
			if not m.has("rel") and String(s.meal.get("phase", "")) == "drag" and float(s.meal["drag"]) >= 48.0:
				m["rel"] = s.t
				s.release_meal("capture")
				s._retarget = 0.9  # a short readable beat before the live claim logic retargets
		"digest":
			cap.text = "DIGESTING  %.1f s" % s.digest_left if g.digest_pose() else ("FEEDING" if not s.meal.is_empty() else "READY")
		"graft":
			if k == 40:
				var c: Dictionary = m["c"]
				var spots: Array = s.move_spots(c)
				var best: Vector2 = spots[0]
				for sp: Vector2 in spots:
					if absf(sp.distance_to(c["pos"]) - 260.0) < absf(best.distance_to(c["pos"]) - 260.0):
						best = sp
				s.food = 20
				s.graft(int(c["id"]), best)
			cap.text = "GRAFT / MOVE  (damaged sprout, same id)" + ("  /  MOVING" if not m["c"]["graft"].is_empty() else "")
		"dormant":
			var c2: Dictionary = m["c"]
			if k == 30:
				s.food = 0
				s.upkeep_left = 0.01
			if k == 250:
				s.food = 20
			var st: String = String(g.dorm_view.get(int(c2["id"]), {}).get("state", "active"))
			cap.text = "UPKEEP UNPAID  /  " + st.to_upper() if s.is_dormant(c2) else ("UPKEEP PAID  /  " + st.to_upper())
		"compost":
			var c3: Dictionary = m["c"]
			if k == 30:
				g.selected = int(c3["id"])
				g.hud.press_compost()
			if k == 60:
				g.hud.press_compost()
			cap.text = "COMPOST / SELL  /  " + g.hud.compost_btn.text if k < 60 else "COMPOSTED  /  ONE RETURN"
		"detect":
			var e2: Dictionary = m["e"]
			cap.text = "WANDER" if not e2.get("aware", false) else ("CATCHES A SCENT" if e2.has("cue") else "APPROACH")
		"entry":
			var nr: int = s.fl()["enemies"].filter(func(x: Dictionary) -> bool: return x.has("entry")).size()
			cap.text = "ENTRANCES AT MAX SPAWN RATE  /  %d entering" % nr
	g.sim_tick()
	g._consume_events()
	if k >= frames:
		quit(0)
	return false
