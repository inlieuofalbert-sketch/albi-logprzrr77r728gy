extends "res://scripts/rt/v3/redesign_game3.gd"
## Sprout dock v4 (branch sprout-dock-v1, catalog 77.37): v3 (upgrade grid, phased feeding) + the Sprout-first
## bottom dock, the contextual Evolve tray (mutually exclusive with the upgrade grid), the in-place Bulb
## evolution with its 80 x 56 growth frames (pivot 61,38; played once, then the mature sprite is held), and a
## pulsing selection ring on the floor. Keys: 1 Plant, E Evolve, U Upgrades, H Nature Heal.

const BULB_DIR := "res://art/bulb_v1/"
var bulb_frames: Array = []
var bulb_idle: Texture2D
var evolve_open: bool = false


func _ready() -> void:
	for i in 7:
		bulb_frames.append(load(BULB_DIR + "bulb_growth_%02d.png" % i))
	bulb_idle = load(BULB_DIR + "bulb_idle.png")
	super._ready()


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = RedesignHud4.new(self, ui)
	overlay = PanelContainer.new()
	overlay.visible = false
	overlay_box = VBoxContainer.new()
	overlay.add_child(overlay_box)


func _cfg_v2() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RtSim4.DATA_V4))


func new_run(inherited: Dictionary) -> void:
	super.new_run(inherited)
	var sd: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else int(Time.get_ticks_usec() % 100000)
	sim = RtSim4.new({}, sd, _load_hive())
	bridge = FeedV3Bridge.new("vine", native)
	vw = bridge.rt.view()
	evolve_open = false
	if hud != null and (hud as RedesignHud4).tray != null:
		(hud as RedesignHud4).tray.visible = false
	_refresh_ui()


func s4() -> RtSim4:
	return sim as RtSim4


## The Evolve tray and the upgrade grid are mutually exclusive; neither pauses the game.
func toggle_evolve(open: bool) -> void:
	var h: RedesignHud4 = hud as RedesignHud4
	if open and grid_open:
		toggle_upgrades(false)
	evolve_open = open and sim.phase == "play" and not viewing_garden
	h.tray.visible = evolve_open
	h._tray_sig = ""
	if evolve_open:
		mode = ""
		if selected < 0:
			_auto_select()
	_refresh_ui()


func toggle_upgrades(open: bool) -> void:
	if open and evolve_open:
		evolve_open = false
		(hud as RedesignHud4).tray.visible = false
	super.toggle_upgrades(open)


## With nothing selected, Evolve picks the newest grown plant (so E on its own is useful).
func _auto_select() -> void:
	var f: Dictionary = sim.fl()
	for i in range(f["plants"].size() - 1, -1, -1):
		var c: Dictionary = f["plants"][i]
		if float(c["grow"]) >= 1.0:
			selected = int(c["id"])
			return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and evolve_open:
		toggle_evolve(false)
		return
	super._unhandled_input(event)


func _after_load() -> void:
	var keep: int = selected
	super._after_load()
	if keep >= 0 and not sim.plant_by_id(sim.fl(), keep).is_empty():
		selected = keep  # a reload keeps the selected plant (e.g. a growing Bulb) in the dock
		_refresh_ui()
	(hud as RedesignHud4)._tray_sig = ""


# ---------------- names / previews for the dock and tray ----------------

func plant_state_name(c: Dictionary) -> String:
	if float(c["grow"]) < 1.0:
		return "SPROUT SEEDLING"
	if c["species"] == "sprout":
		return "GROWN SPROUT"
	if c["species"] == "bulb":
		return "NURSERY BULB"
	return String(sim.cfg["plants"][c["species"]]["label"]).to_upper()


func plant_state_text(c: Dictionary) -> String:
	var hp: String = "HP %d/%d" % [ceili(float(c["hp"])), int(c["max_hp"])]
	if float(c["grow"]) < 1.0:
		return "SLEEPING %d%%  %s" % [roundi(float(c["grow"]) * 100), hp]
	if s4().is_growing_bulb(c):
		return "Bulb growing  %d%%" % roundi(float(c["bulb_p"]) * 100)
	if c["species"] == "bulb":
		return "Mature · +%d capacity" % int(sim.cfg["capacity"]["bulb_bonus"])
	if not c["graft"].is_empty():
		return "GRAFTING %d%%" % roundi(float(c["graft"]["p"]) * 100)
	return "READY  %s" % hp


func form_preview(id: String) -> Texture2D:
	match id:
		"bulb":
			return bulb_idle
		"suncabbage":
			return load("res://art/suncabbage_v1/reference.png")
	return _sprout_tex("idle", 0)


func form_tint(id: String) -> Color:
	return TINT.get(id, Color(1, 1, 1)) if id != "bulb" else Color(1, 1, 1)


# ---------------- Bulb art: growth frames once, then hold the mature sprite ----------------

func _plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	if legacy_view or String(c["species"]) != "bulb":
		return super._plant_sprite(c, end)
	var t2: Texture2D
	if c.has("bulb_p"):
		if float(c["bulb_p"]) >= 1.0:
			t2 = bulb_idle
		else:
			var k: int = mini(6, int(floor((sim.t - float(c.get("bulb_t0", sim.t))) / float(sim.cfg["bulb_evolve"]["anim_frame_s"]))))
			t2 = bulb_frames[k]
	elif float(c["grow"]) < 1.0:
		return super._plant_sprite(c, end)  # legacy v3 direct-planted bulb, still a seedling
	else:
		t2 = bulb_idle
	return {"tex": t2, "rect": Rect2(-SPROUT_ANCHOR * S, Vector2(80, 56) * S), "mod": Color(1, 1, 1), "xf": Transform2D(0.0, P(end["pos"]))}


func _standin_marks(c: Dictionary, p: Vector2) -> void:
	if String(c["species"]) == "bulb":
		if s4().is_growing_bulb(c):
			draw_arc(p + Vector2(0, -30), 30, -PI / 2, -PI / 2 + TAU * float(c["bulb_p"]), 24, Color("e79aa8"), 3)
		return  # the Bulb now has its own (candidate) art
	super._standin_marks(c, p)


func _plant_caption(c: Dictionary) -> String:
	if String(c["species"]) == "bulb":
		return "Bulb (candidate art)" if selected == int(c["id"]) or mode != "" else ""
	return super._plant_caption(c)


func _consume_events() -> void:
	var sid: String = shown_floor()["id"]
	for e: Dictionary in sim.events:
		if String(e.get("floor", sid)) != sid:
			continue
		if e["fx"] == "bulb_mature":
			var f: Dictionary = shown_floor()
			_float(e["pos"] + Vector2(0, -110), "+%d capacity  (%d/%d)" % [int(sim.cfg["capacity"]["bulb_bonus"]), s4().slots_used(f), s4().capacity(f)], Color(0.6, 0.9, 0.5))
	super._consume_events()


## Pulsing selection ring that ties the dock / tray to the plant on the floor.
func _draw() -> void:
	super._draw()
	if sim == null or legacy_view or selected < 0:
		return
	var f: Dictionary = shown_floor()
	var c: Dictionary = sim.plant_by_id(f, selected)
	if c.is_empty():
		return
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
	for end: Dictionary in sim.plant_ends(c):
		_ground_arc(end["pos"], 40.0 + 4.0 * pulse, Color(1.0, 0.82, 0.35, 0.6 + 0.4 * pulse), 4)
