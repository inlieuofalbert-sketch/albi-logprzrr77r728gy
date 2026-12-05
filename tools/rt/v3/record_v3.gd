extends SceneTree
## Engine-rendered capture of the upgrade-grid build through the normal game scene, driven only through the
## HUD / grid handlers and key handling the player uses (U, tab buttons, tile buttons, Buy, H, F8, F9).
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 --write-movie out.avi \
##       --fixed-fps 60 -s res://tools/rt/v3/record_v3.gd      (SHOTS=dir for stills, SPEED default 2)
const H := Vector2(960, 650)
var g: Node
var n := 0
var stage := 0
var stage_t := 0.0
var shots_dir := ""
var shot_at: Dictionary = {}
var log: Array = []
var saved: Dictionary = {}


func _initialize() -> void:
	OS.set_environment("RT_SEED", OS.get_environment("RT_SEED") if OS.has_environment("RT_SEED") else "7")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v3_test/hive.json"))
	shots_dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v3/RedesignGame_v3.tscn").instantiate()
	root.add_child(g)


func say(t: String) -> void:
	var line: String = "[%6.1f s sim | frame %d] %s" % [g.sim.t, n, t]
	print(line)
	log.append(line)


func shot(name: String) -> void:
	if not shot_at.has(name):
		shot_at[name] = n + 2


func key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	g._unhandled_input(ev)


func click_plant(pos: Vector2) -> void:
	g.hud._action("sprout")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = g.get_canvas_transform() * g.P(pos)
	g._unhandled_input(ev)


func panel() -> UpgradeGridPanel:
	return g.hud.grid_panel


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n == 1:
		g.speed = float(OS.get_environment("SPEED")) if OS.has_environment("SPEED") else 2.0
		say("start B1F (continuous arrivals)")
	for k in shot_at.keys():
		if int(shot_at[k]) == n and shots_dir != "":
			root.get_viewport().get_texture().get_image().save_png(shots_dir.path_join("%s.png" % k))
	var s: RtSim3 = g.sim
	if not s.meal.is_empty() and s.meal["phase"] == "chew" and stage < 3:
		shot("01_chew_and_digestion_hud")
	if s.meal.is_empty() and s.digest_left > 1.5 and stage < 3:
		shot("02_digesting")
	match stage:
		0:
			if int(s.seen["meals"]) >= 1 and s.food >= s.price("sprout"):
				click_plant(H + Vector2(-200, 60))
				say("planted a common sprout")
				stage = 1
		1:
			if s.food >= 4 and int(s.albi["target"]) >= 0:
				key(KEY_U)
				say("U: grid open while Albi is biting (%d enemies)" % s.fl()["enemies"].size())
				panel().open_tab("Hunt")
				panel()._tile_pressed(0)
				stage = 2
				stage_t = s.t
		2:
			if s.t - stage_t > 1.0:
				var f0: float = s.food
				panel().buy_selected()
				say("Buy Long Vine during combat: rank %d, spent %d Morsels (combat continues)" % [s.rank("long_vine"), int(f0 - s.food)])
				shot("03_bought_long_vine_in_combat")
				stage = 3
				stage_t = s.t
		3:
			if s.t - stage_t > 2.0:
				panel().open_tab("Hold")
				say("Hold tab")
				shot("04_hold_tab")
				stage = 4
				stage_t = s.t
		4:
			if s.t - stage_t > 2.0:
				panel().open_tab("Grow")
				say("Grow tab")
				shot("05_grow_tab")
				stage = 5
				stage_t = s.t
		5:
			if s.t - stage_t > 2.0:
				panel().open_tab("Hunt")
				panel()._tile_pressed(5)
				var f1: float = s.food
				panel().buy_selected()
				say("Split Husk: %s; Buy pressed anyway, spent %d" % [s.buy_state("split_husk")["why"], int(f1 - s.food)])
				shot("06_unavailable_spends_nothing")
				stage = 6
				stage_t = s.t
		6:
			if s.t - stage_t > 2.0 and s.food >= s.upgrade_cost("quick_chew"):
				panel()._tile_pressed(1)
				var f2: float = s.food
				panel().buy_selected()
				say("Buy Quick Chew: spent %d; chew now %d ticks (digestion still %.1f s)" % [int(f2 - s.food), s.phase_ticks("chew"), float(s.cfg["feed"]["digest_time"])])
				shot("07_quick_chew_bought")
				stage = 7
				stage_t = s.t
		7:
			if float(s.albi["hp"]) < float(s.albi["max_hp"]) - 6.0 and s.mage_mana >= 4.0:
				var m0: float = s.mage_mana
				key(KEY_H)
				say("H: Nature Heal, Mage Mana %d -> %d" % [int(m0), int(s.mage_mana)])
				shot("08_nature_heal")
				stage = 8
				stage_t = s.t
			elif s.t - stage_t > 25.0:
				s.albi["hp"] = float(s.albi["hp"]) - 7.0  # capture harness: make room for a heal
		8:
			if s.t - stage_t > 2.0:
				saved = {"ranks": s.ranks.duplicate(), "food": s.food}
				key(KEY_F8)
				say("F8 save: Morsels %d, ranks %s" % [int(s.food), str(_owned(s))])
				stage = 9
				stage_t = s.t
		9:
			if s.t - stage_t > 6.0:
				say("6 s later: Morsels %d" % int(g.sim.food))
				key(KEY_F9)
				var s2: RtSim3 = g.sim
				say("F9 load: Morsels %d, ranks %s, match=%s" % [int(s2.food), str(_owned(s2)), str(s2.ranks == saved["ranks"] and s2.food == saved["food"])])
				g.toggle_upgrades(true)
				panel().open_tab("Hunt")
				shot("09_restored_save")
				stage = 10
				stage_t = s2.t
		10:
			if g.sim.t - stage_t > 4.0:
				g.toggle_upgrades(false)
				stage = 11
				stage_t = g.sim.t
		11:
			var m: Dictionary = g.sim.meal
			if not m.is_empty() and float(m.get("dist", 0.0)) > float(g.sim.albi["reach"]):
				say("Long Vine grabs a corpse %d px away (bite reach %d)" % [int(m["dist"]), int(g.sim.albi["reach"])])
				shot("10_long_vine_far_corpse")
				stage = 12
				stage_t = g.sim.t
			elif g.sim.t - stage_t > 30.0:
				stage = 12
				stage_t = g.sim.t
		12:
			if g.sim.t - stage_t > 4.0:
				stage = 99
	if g.sim.phase != "play" and stage < 99:
		say("Albi fell")
		stage = 99
	if stage == 99 or n > 60 * 200:
		say("end: Morsels %d, ranks %s, kills %d, paid %d (unique %d)" % [int(g.sim.food), str(_owned(g.sim)), int(g.sim.stats["kills"]), int(g.sim.stats["bodies_paid"]), (g.sim.stats["paid_ids"] as Array).size()])
		var fa := FileAccess.open(OS.get_environment("LOG") if OS.has_environment("LOG") else "user://record_v3_log.txt", FileAccess.WRITE)
		fa.store_string("\n".join(PackedStringArray(log)))
		fa.close()
		return true
	return false


func _owned(s: RtSim3) -> Dictionary:
	var o: Dictionary = {}
	for id: String in s.ranks:
		if int(s.ranks[id]) > 0:
			o[id] = s.ranks[id]
	return o
