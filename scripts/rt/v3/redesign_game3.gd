extends "res://scripts/rt/v2/redesign_game.gd"
## Redesign v3 (branch upgrade-grid-v1): v2 + the approved 77.34 upgrade grid bound to RtSim3, phased
## feeding (pull / entry / chew / gulp / confirmed swallow / digestion), interim Mage Mana + Nature Heal.
## Keys: 1 Sprout, 2 Bulb, U upgrades, H Nature Heal, 6-9 floor actions, F8/F9 save/load, F10 reset hive.

var grid_open: bool = false


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = RedesignHud3.new(self, ui)
	overlay = PanelContainer.new()
	overlay.visible = false
	overlay_box = VBoxContainer.new()
	overlay.add_child(overlay_box)


func _cfg_v2() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RtSim3.DATA_V3))


func new_run(inherited: Dictionary) -> void:
	super.new_run(inherited)
	var sd: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else int(Time.get_ticks_usec() % 100000)
	sim = RtSim3.new({}, sd, _load_hive())
	bridge = FeedV3Bridge.new("vine", native)
	vw = bridge.rt.view()
	grid_open = false
	if hud != null and (hud as RedesignHud3).grid_panel != null:
		(hud as RedesignHud3).grid_panel.visible = false
	_refresh_ui()


func s3() -> RtSim3:
	return sim as RtSim3


## Open / close the grid. Combat keeps running underneath (no pause).
func toggle_upgrades(open: bool) -> void:
	var h: RedesignHud3 = hud as RedesignHud3
	grid_open = open and sim.phase == "play"
	h.grid_panel.visible = grid_open
	if grid_open:
		mode = ""
		h.grid_panel._sig = ""
		h.grid_panel.refresh()
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and grid_open:
		toggle_upgrades(false)
		return
	super._unhandled_input(event)


func _after_load() -> void:
	super._after_load()
	bridge = FeedV3Bridge.new("vine", native)
	vw = bridge.rt.view()
	var h: RedesignHud3 = hud as RedesignHud3
	h.grid_panel._sig = ""


func _consume_events() -> void:
	var sid: String = shown_floor()["id"]
	for e: Dictionary in sim.events:
		if String(e.get("floor", sid)) != sid:
			continue
		match String(e["fx"]):
			"upgrade":
				_float(sim.fl()["heart"] + Vector2(0, -150), "%s %d" % [String(s3().tile(e["id"])["label"]), int(e["rank"])], GOLD)
			"crit":
				_float(e["pos"] + Vector2(0, -60), "crit!", Color(1.0, 0.8, 0.4))
			"nature_heal":
				_float(sim.fl()["heart"] + Vector2(0, -130), "Nature Heal", Color(0.75, 0.6, 1.0))
	var n0: int = fx.size()
	super._consume_events()
	for i in range(n0, fx.size()):
		if fx[i]["kind"] == "text":
			fx[i]["text"] = String(fx[i]["text"]).replace(" food (swallowed)", " Morsels").replace("(creep)", "Morsels (digested)")


## v3 has no approved chew art, so it labels the chew; later builds with chew art turn this off.
func _chew_label() -> bool:
	return true


func _draw() -> void:
	super._draw()
	if sim == null or legacy_view or viewing_garden:
		return
	var f: Dictionary = sim.fl()
	var s: RtSim3 = s3()
	if grid_open or (s.rank("long_vine") > 0 and mode != ""):
		# corpse-grab reach (Long Vine) vs bite reach, on the ground plane
		_ground_arc(f["heart"], s.grab_reach(), Color(0.65, 0.85, 0.4, 0.55), 2)
		_ground_arc(f["heart"], float(s.albi["reach"]), Color(0.95, 0.75, 0.4, 0.35), 2)
	if _chew_label() and not s.meal.is_empty() and s.meal["phase"] == "chew":
		var p: Vector2 = P(f["heart"]) + Vector2(0, -150 - 6.0 * absf(sin(sim.t * 12.0)))
		draw_string_outline(font, p + Vector2(-60, 0), "chew", HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, 6, Color.BLACK)
		draw_string(font, p + Vector2(-60, 0), "chew", HORIZONTAL_ALIGNMENT_CENTER, 120, WORLD_LABEL, Color("e5ddae"))
