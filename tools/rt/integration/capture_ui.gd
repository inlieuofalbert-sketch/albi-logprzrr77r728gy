extends SceneTree
## Stills of the botanical UI v1 in the integration game (engine-rendered; native 480x270 and exact x2).
##   godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 -s res://tools/rt/integration/capture_ui.gd
## OUT_DIR (default /tmp/ui_caps). Seed 3, a Spitter and a Gulper planted; the run is played headlessly to
## 150 s (wave 6) with the same fixed steps. The garden and lost-screen stills use a test harness (marks
## B1F cleared to descend; sets Albi's HP to 0) purely to show those panels.
var s: Node
var n := 0
var out := ""

func _initialize() -> void:
	OS.set_environment("RT_SEED", "3")
	OS.set_environment("RT_FREEZE", "1")
	out = OS.get_environment("OUT_DIR") if OS.has_environment("OUT_DIR") else "/tmp/ui_caps"
	DirAccess.make_dir_recursive_absolute(out)
	s = load("res://scenes/rt/integration/IntegrationGame_v1.tscn").instantiate(); root.add_child(s)

func _skip(to: float) -> void:
	var g: RtSim = s.sim
	while g.t < to and g.phase == "play":
		var b0: int = g.events.size()
		g.step(1.0 / 60.0)
		s.vw = s.bridge.update(g, g.events.slice(b0))
		g.events.clear()

func _shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	img.save_png(out.path_join(name + "_2x.png"))
	img.resize(480, 270, Image.INTERPOLATE_NEAREST)
	img.save_png(out.path_join(name + "_native.png"))
	print("shot ", name)

func _process(_d: float) -> bool:
	n += 1
	var g: RtSim = s.sim
	match n:
		1:
			g.food = 30.0
			g.plant("spitter", g.fl().heart + Vector2(-190, 40)); g.plant("gulper", g.fl().heart + Vector2(190, 60))
			_skip(150.0)
		240:
			_shot("ui_busy_wave6")
			s.selected = g.fl().plants[0].id
		300:
			_shot("ui_busy_wave6_inspector")
			s._aim_plant("spitter", "buy")
		330:
			_shot("ui_planting_alert")
			s.mode = ""
			s.selected = -1
			g.albi["hp"] = float(g.albi["max_hp"]) * 0.3
		360:
			_shot("ui_hurt_alert")
			g.albi["hp"] = float(g.albi["max_hp"])
			while g.fl()["wave_state"] != "calm":
				_skip(g.t + 1.0)
			g.fl()["cleared"] = true
			g.descend()
			g.events.clear()
		420:
			_shot("ui_b2f_floor_actions")
			s._toggle_garden()
		480:
			_shot("ui_garden_panel")
			s._toggle_garden()
			g.albi["hp"] = 0.0
			g.phase = "dead"
		540:
			_shot("ui_lost_screen")
			quit()
	return false
