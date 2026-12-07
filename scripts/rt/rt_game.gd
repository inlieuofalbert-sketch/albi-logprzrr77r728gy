extends Node2D
## Albi Must Eat, real-time rebuild (prototype v1): the playable floor view, HUD and input.
## All rules live in RtSim (scripts/rt/rt_sim.gd). This script draws them and turns clicks into commands.
## Art: reused project sprites on a panel-C floor (deep teal wet stone, aged bronze, golden roots).
## Saves: only the preserved lineage seed, at user://rt_v1/lineage.json (a separate save location).

const SAVE_DIR: String = "user://rt_v1"
const SAVE_PATH: String = "user://rt_v1/lineage.json"

# panel C palette (sampled from the approved B1F audition, bottom panel)
const STONE: Array[Color] = [Color8(39, 84, 84), Color8(32, 72, 74), Color8(49, 88, 84), Color8(23, 53, 53)]
const GROUT: Color = Color8(7, 27, 32)
const MOSS: Color = Color8(112, 132, 60)
const BRONZE: Color = Color8(168, 116, 58)
const BRONZE_DARK: Color = Color8(96, 62, 30)
const GOLD: Color = Color8(232, 184, 72)
const FRESH: Color = Color8(150, 220, 80)
const WITHER: Color = Color8(150, 98, 46)
const TEXT: Color = Color8(246, 236, 210)
# B2F Rust Drain: its own environment palette
const RUST_STONE: Array[Color] = [Color8(92, 52, 40), Color8(78, 44, 36), Color8(104, 62, 44), Color8(60, 34, 30)]
const RUST_GROUT: Color = Color8(28, 14, 14)

var sim: RtSim
var seed_no: int = 1
var speed: float = 1.0
var paused: bool = false
var viewing_garden: bool = false
var mode: String = ""  # "" | "plant" | "graft"
var plant_species: String = ""
var plant_source: String = "buy"
var selected: int = -1
var mouse: Vector2 = Vector2.ZERO
var fx: Array = []  # {kind, pos, to, t, life, text, color}
var tex: Dictionary = {}
var bg: Dictionary = {}  # floor id -> Texture2D
var font: Font
var lost_shown: bool = false
var saved_note: String = ""

# HUD
var ui: CanvasLayer
var top: Label
var hp_bar: ProgressBar
var side: VBoxContainer
var buttons: Dictionary = {}
var inspector: RichTextLabel
var log_box: RichTextLabel
var banner: Label
var overlay: PanelContainer
var overlay_box: VBoxContainer


func _ready() -> void:
	font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pixel art, including the floor kit
	# Gameplay camera is locked at 50 deg. 35 deg is a developer comparison only:
	# set RT_CAMERA=35 or launch with "-- --camera=35". There is no player-facing switch.
	if OS.has_environment("RT_CAMERA"):
		camera_deg = int(OS.get_environment("RT_CAMERA"))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--camera="):
			camera_deg = int(a.split("=")[1])
	if not KIT_S.has(camera_deg):
		camera_deg = 50
	_occl_root = Node2D.new()
	_occl_root.name = "OcclusionOutlines"
	add_child(_occl_root)
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = load("res://shaders/rt_occluded_rim.gdshader")
	_load_textures()
	_build_ui()
	new_run(_load_lineage())


func new_run(inherited: Dictionary) -> void:
	seed_no += 1
	sim = RtSim.new({}, int(Time.get_ticks_usec() % 100000) if not OS.has_environment("RT_SEED") else int(OS.get_environment("RT_SEED")), inherited)
	mode = ""
	selected = -1
	viewing_garden = false
	lost_shown = false
	saved_note = ""
	fx.clear()
	overlay.visible = false
	_refresh_ui()


# ======================= assets =======================

func _t(path: String) -> Texture2D:
	return load(path) as Texture2D


func _load_textures() -> void:
	tex = {
		"albi": _t("res://assets/hex/clone_content.png"), "albi_alarmed": _t("res://assets/hex/clone_alarmed.png"),
		"albi_fed": _t("res://assets/hex/clone_fed.png"), "albi_hungry": _t("res://assets/hex/clone_hungry.png"),
		"albi_smug": _t("res://assets/hex/clone_smug.png"), "clone_pot": _t("res://assets/hex/pot_content.png"),
		"clone_pot_asleep": _t("res://assets/hex/pot_asleep.png"),
		"spitter": _t("res://assets/hex/unit_spitter.png"), "gulper": _t("res://assets/hex/unit_vat.png"),
		"sprout": _t("res://assets/hex/unit_blank.png"),
		"rat": _t("res://assets/sprites/vermin/rat.png"), "roach": _t("res://assets/sprites/vermin/roach.png"),
		"wall": _t("res://assets/rt/b1f_wall_band_panel_c_v1.png"),
		"gulp_fx": _t("res://assets/hex/fx_gulp.png"), "bite_fx": _t("res://assets/hex/fx_bite.png"),
		"kit50": _t("res://assets/rt/b1f_floor_kit_v1/b1f_sewer_floor_50deg.png"),
		"kit35": _t("res://assets/rt/b1f_floor_kit_v1/b1f_sewer_floor_35deg.png"),
	}


# ======================= HUD =======================

func _btn(id: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 46)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	side.add_child(b)
	buttons[id] = b
	return b


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", GOLD)
	side.add_child(l)


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var topbar := PanelContainer.new()
	topbar.position = Vector2(0, 0)
	topbar.size = Vector2(1920, 56)
	topbar.add_theme_stylebox_override("panel", _style(Color(0.03, 0.1, 0.11, 0.86), BRONZE))
	ui.add_child(topbar)
	var hb := HBoxContainer.new()
	topbar.add_child(hb)
	top = Label.new()
	top.add_theme_font_size_override("font_size", 24)
	top.add_theme_color_override("font_color", TEXT)
	top.custom_minimum_size = Vector2(1180, 0)
	hb.add_child(top)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(320, 30)
	hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color8(150, 220, 80)
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.6)
	back.set_corner_radius_all(4)
	hp_bar.add_theme_stylebox_override("fill", fill)
	hp_bar.add_theme_stylebox_override("background", back)
	hb.add_child(hp_bar)
	var sp := PanelContainer.new()
	sp.position = Vector2(1592, 64)
	sp.size = Vector2(320, 0)
	sp.clip_contents = true
	sp.add_theme_stylebox_override("panel", _style(Color(0.03, 0.1, 0.11, 0.86), BRONZE))
	ui.add_child(sp)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 5)
	sp.add_child(side)
	_section("FEED ALBI")
	_btn("bite", "", func() -> void: _cmd(sim.upgrade_albi("bite")))
	_btn("rind", "", func() -> void: _cmd(sim.upgrade_albi("rind")))
	_section("GROW AN OFFSPRING")
	_btn("spitter", "", func() -> void: _aim_plant("spitter", "buy"))
	_btn("gulper", "", func() -> void: _aim_plant("gulper", "buy"))
	_btn("inherited", "", func() -> void: _aim_plant(String(sim.lineage.get("species", "spitter")), "inherited"))
	_btn("cutting", "", func() -> void: _aim_plant(String(sim.cuttings[0]["species"]), "cutting:0"))
	_section("SELECTED PLANT")
	_btn("graft", "", _aim_graft)
	_section("FLOOR")
	_btn("trial", "Start marked trial", func() -> void: _cmd(sim.start_trial()))
	_btn("descend", "Descend (leave a clone)", func() -> void: _cmd(sim.descend()))
	_btn("garden", "Visit B1F garden", _toggle_garden)
	_btn("knot", "", func() -> void: _cmd(sim.use_material()))
	_btn("speed", "", func() -> void: speed = 2.0 if speed == 1.0 else 1.0)
	_btn("pause", "", func() -> void: paused = not paused)
	inspector = RichTextLabel.new()
	inspector.bbcode_enabled = true
	inspector.fit_content = true
	inspector.custom_minimum_size = Vector2(300, 150)
	inspector.add_theme_font_size_override("normal_font_size", 17)
	side.add_child(inspector)
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.position = Vector2(16, 900)
	log_box.size = Vector2(1100, 170)
	log_box.scroll_following = true
	log_box.add_theme_font_size_override("normal_font_size", 19)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(log_box)
	banner = Label.new()
	banner.position = Vector2(400, 70)
	banner.size = Vector2(1100, 40)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 26)
	banner.add_theme_color_override("font_color", GOLD)
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	banner.add_theme_constant_override("outline_size", 6)
	ui.add_child(banner)
	overlay = PanelContainer.new()
	overlay.position = Vector2(460, 200)
	overlay.custom_minimum_size = Vector2(1000, 0)
	overlay.add_theme_stylebox_override("panel", _style(Color(0.02, 0.07, 0.08, 0.95), GOLD))
	ui.add_child(overlay)
	overlay_box = VBoxContainer.new()
	overlay_box.add_theme_constant_override("separation", 8)
	overlay.add_child(overlay_box)
	overlay.visible = false


func _style(bgc: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bgc
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(10)
	return s


func _cmd(why: String) -> void:
	if why != "":
		_float(sim.fl()["heart"] + Vector2(0, -120), why, Color(1, 0.6, 0.5))
	_refresh_ui()


func _aim_plant(species: String, source: String) -> void:
	if sim.phase != "play" or viewing_garden:
		return
	mode = "plant"
	plant_species = species
	plant_source = source
	_refresh_ui()


func _aim_graft() -> void:
	if selected < 0 or sim.phase != "play" or viewing_garden:
		return
	mode = "graft"
	_refresh_ui()


func _toggle_garden() -> void:
	if sim.garden().is_empty():
		return
	viewing_garden = not viewing_garden
	fx.clear()
	mode = ""
	selected = -1
	_refresh_ui()


func _refresh_ui() -> void:
	if sim == null:
		return
	var f: Dictionary = sim.fl()
	var a: Dictionary = sim.albi
	var wave_txt: String
	if f["wave_trial"]:
		wave_txt = "MARKED TRIAL (hands off)"
	elif f["wave_state"] == "wave":
		wave_txt = "Wave %d" % (int(f["wave_no"]) + 1)
	else:
		wave_txt = "Calm, next wave in %ds" % ceili(float(f["calm_left"]))
	var g: Dictionary = sim.garden()
	var gtxt: String = "" if g.is_empty() else "   Garden +%.2f/s (made %.1f)" % [float(g["garden_rate"]), float(g.get("garden_food", 0.0))]
	top.text = "  %s   |   Food %d%s   |   %s   |   Albi %d/%d  bite %d" % [
			("VIEWING " + String(g["label"]) + " GARDEN (below is paused)") if viewing_garden else String(f["label"]),
			floori(sim.food), gtxt, wave_txt, ceili(float(a["hp"])), int(a["max_hp"]), int(a["damage"])]
	hp_bar.max_value = float(a["max_hp"])
	hp_bar.value = float(a["hp"])
	var playing: bool = sim.phase == "play" and not viewing_garden
	buttons["bite"].text = "Sharpen bite  (%d food)" % sim.price("bite")
	buttons["rind"].text = "Thicken rind  (%d food)" % sim.price("rind")
	buttons["spitter"].text = "Needle Spitter  (%d food)" % sim.price("spitter")
	buttons["gulper"].text = "Gulper  (%d food)" % sim.price("gulper")
	for k: String in ["bite", "rind", "spitter", "gulper"]:
		buttons[k].disabled = not playing or sim.food < sim.price(k)
	buttons["inherited"].visible = sim.inherited_pending
	if sim.inherited_pending:
		buttons["inherited"].text = "Free seed: %s %s" % [sim.trait_label(sim.lineage["trait"]), sim.cfg["plants"][sim.lineage["species"]]["label"]]
	buttons["cutting"].visible = not sim.cuttings.is_empty() and not viewing_garden
	if not sim.cuttings.is_empty():
		buttons["cutting"].text = "Free cutting: %s" % sim.cuttings[0]["name"]
	var sel: Dictionary = sim.plant_by_id(f if not viewing_garden else g, selected) if selected >= 0 else {}
	buttons["graft"].text = "Graft selected  (%d food)" % sim.price("graft")
	buttons["graft"].disabled = not playing or sel.is_empty() or sim.food < sim.price("graft") or not sel.get("graft", {}).is_empty() or float(sel.get("grow", 0.0)) < 1.0
	buttons["trial"].visible = sim.can_start_trial() == "" or f["wave_trial"]
	buttons["trial"].disabled = not playing or f["wave_trial"]
	buttons["descend"].visible = sim.can_descend() == "" and not viewing_garden
	buttons["garden"].visible = not g.is_empty()
	buttons["garden"].text = "Back to %s" % String(f["label"]) if viewing_garden else "Visit B1F garden"
	buttons["knot"].visible = sim.materials > 0 and not viewing_garden
	buttons["knot"].text = "Feed Albi a golden knot (%d)" % sim.materials
	buttons["speed"].text = "Speed x%d" % int(speed)
	buttons["pause"].text = "Resume" if paused else "Pause"
	_inspector(sel)
	var lines: Array[String] = sim.log_lines.slice(maxi(0, sim.log_lines.size() - 5))
	log_box.text = "[color=#e8b848]System:[/color] " + "\n[color=#e8b848]System:[/color] ".join(PackedStringArray(lines))
	if mode == "plant":
		banner.text = "Planting %s: click a lit spot on the creep (right-click cancels). The fight keeps going." % sim.cfg["plants"][plant_species]["label"]
	elif mode == "graft":
		banner.text = "Grafting: click the destination on the creep (right-click cancels). The fight keeps going."
	elif f["wave_trial"]:
		var tc: Dictionary = sim.cfg["trial"]
		banner.text = "TRIAL: hands off. Albi must end at %d%%+ HP with no plant lost.  Now %d%%%s" % [roundi(float(tc["min_albi_hp_frac"]) * 100), roundi(float(a["hp"]) / float(a["max_hp"]) * 100), "  (forfeited: you acted)" if f["trial"].get("attended", false) else ""]
	elif viewing_garden:
		banner.text = "B1F garden: click a plant to inspect it or take a cutting."
	else:
		banner.text = ""
	if sim.phase == "dead" and not lost_shown:
		_show_lost()
	if viewing_garden:
		_show_garden_panel(g, sel)
	elif sim.phase == "play":
		overlay.visible = false


func _inspector(c: Dictionary) -> void:
	if c.is_empty():
		inspector.text = "[color=#cfc]Click a plant to select it.[/color]\nCreep shows while placing."
		return
	var tr: Dictionary = sim.cfg["traits"][c["trait"]]
	var state: String = "growing %d%%" % roundi(float(c["grow"]) * 100) if float(c["grow"]) < 1.0 else ("grafting %d%%" % roundi(float(c["graft"]["p"]) * 100) if not c["graft"].is_empty() else "rooted")
	inspector.text = "[b]%s[/b]\n%s, %s\n[color=#e8b848]Trait: %s[/color] (%s)\nHP %d/%d   kills %d   meals %d\nfood swallowed %.0f" % [
			c["name"], sim.cfg["plants"][c["species"]]["label"], state, tr["label"], tr["text"], ceili(float(c["hp"])), int(c["max_hp"]),
			int(c["kills"]), int(c["meals"]), float(c["food"])]


func _clear_overlay() -> void:
	for ch: Node in overlay_box.get_children():
		ch.queue_free()


func _olabel(text: String, size: int = 22, color: Color = TEXT) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(overlay.custom_minimum_size.x - 30, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	overlay_box.add_child(l)


func _obutton(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 20)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	overlay_box.add_child(b)


var _garden_sig: String = ""


func _show_garden_panel(g: Dictionary, sel: Dictionary) -> void:
	var sig: String = "%d|%d|%d|%s" % [selected, int(g.get("materials_ready", 0)), sim.cuttings.size(), str(sel.get("cut", false))]
	if overlay.visible and sig == _garden_sig:
		return
	_garden_sig = sig
	_clear_overlay()
	overlay.position = Vector2(20, 270)
	overlay.custom_minimum_size = Vector2(640, 0)
	overlay.size = Vector2(640, 0)
	_olabel("B1F garden, tended by Albi's rooted clone", 24, GOLD)
	var names: PackedStringArray = []
	for c: Dictionary in g["plants"]:
		names.append("%s (%s)" % [c["name"], sim.trait_label(c["trait"])])
	_olabel("Below is paused while you are here. Plants: %s." % ", ".join(names), 17)
	_olabel("Makes %.2f food/s for the hive (%.1f so far). Golden root knots ready: %d." % [float(g["garden_rate"]), float(g.get("garden_food", 0.0)), int(g.get("materials_ready", 0))], 19)
	_obutton("Collect golden root knots", func() -> void: sim.collect_materials(); _garden_sig = ""; _refresh_ui())
	if not sel.is_empty():
		_obutton("Take a cutting of %s (%s)" % [sel["name"], sim.trait_label(sel["trait"])], func() -> void: _cmd(sim.take_cutting(selected)); _garden_sig = "")
	overlay.visible = true


func _show_lost() -> void:
	lost_shown = true
	_clear_overlay()
	overlay.position = Vector2(460, 200)
	overlay.custom_minimum_size = Vector2(1000, 0)
	overlay.size = Vector2(1000, 0)
	_olabel("Albi has been eaten.", 34, Color(1, 0.55, 0.5))
	_olabel("The run is over and every garden dies with him. Preserve one seed: its trait will sprout for free at the start of your next run.", 21)
	var specs: Array = sim.specimens()
	if specs.is_empty():
		_olabel("No plants grew this run, so there is nothing to preserve.", 20)
	for s: Dictionary in specs:
		var tr: Dictionary = sim.cfg["traits"][s["trait"]]
		_obutton("Preserve %s (%s, %s: %s)  from %s, kills %d, meals %d" % [s["name"], sim.cfg["plants"][s["species"]]["label"], tr["label"], tr["text"], s["floor"], int(s["kills"]), int(s["meals"])],
				func() -> void: _save_lineage(s))
	_obutton("Start a new run without a seed", func() -> void: _save_lineage({}))
	overlay.visible = true


func _save_lineage(s: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	var keep: Dictionary = {} if s.is_empty() else {"species": s["species"], "trait": s["trait"], "name": s["name"], "saved_unix": Time.get_unix_time_from_system()}
	f.store_string(JSON.stringify(keep))
	f.close()
	new_run(keep)


func _load_lineage() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return d if d is Dictionary else {}


# ======================= loop and input =======================

var _selftest_t: float = -1.0
var _selftest_frames: int = 0


## Launched with "-- --rt-selftest": plays itself for 15 s at x2, then writes a screenshot and a report
## next to the executable, so a build can be checked on a machine nobody is watching.
func _selftest(delta: float) -> void:
	if _selftest_t < 0.0:
		if not ("--rt-selftest" in OS.get_cmdline_user_args()):
			return
		_selftest_t = 0.0
		speed = 2.0
	_selftest_t += delta
	_selftest_frames += 1
	if sim.fl()["plants"].is_empty() and sim.food >= sim.price("spitter"):
		sim.plant("spitter", sim.fl()["heart"] + Vector2(-190, 40))
	var dir: String = OS.get_executable_path().get_base_dir()
	# occlusion moment: a sturdy rat walks a fixed lane at contact distance behind Albi
	if _selftest_t >= 8.0 and not has_meta("st_rat"):
		var r: Dictionary = sim.spawn_at("rat", sim.fl()["heart"] + Vector2(-124, -66))
		r["hp"] = 40.0
		r["max_hp"] = 40.0
		r["path_to"] = sim.fl()["heart"] + Vector2(400, -66)
		set_meta("st_rat", r)
	if has_meta("st_rat") and not has_meta("st_shot") and _selftest_t >= 9.0:
		set_meta("st_shot", true)
		set_meta("st_masks", occlusion_pairs().size())
		get_viewport().get_texture().get_image().save_png(dir.path_join("selftest_occlusion.png"))
	if _selftest_t < 15.0:
		return
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(dir.path_join("selftest_board.png"))
	var rep: Dictionary = {"ok": sim.phase == "play" and int(sim.stats["kills"]) >= 1, "os": OS.get_name(), "version": Engine.get_version_info()["string"],
			"renderer": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(),
			"window": str(get_viewport().get_visible_rect().size), "fps_avg": snappedf(_selftest_frames / _selftest_t, 0.1),
			"sim_t": snappedf(sim.t, 0.1), "wave": sim.fl()["wave_no"], "kills": sim.stats["kills"], "albi_hp": sim.albi["hp"],
			"plants": sim.fl()["plants"].size(), "food": snappedf(sim.food, 0.1), "user_dir": OS.get_user_data_dir(),
			"camera_deg": camera_deg, "occlusion_pairs_at_9s": get_meta("st_masks", -1), "hud_camera_switch": buttons.has("camera")}
	var f := FileAccess.open(dir.path_join("selftest_report.txt"), FileAccess.WRITE)
	f.store_string(JSON.stringify(rep, "  "))
	f.close()
	get_tree().quit()


func _process(delta: float) -> void:
	if sim == null:
		return
	_selftest(delta)
	if not paused and not viewing_garden and sim.phase == "play":
		var dt: float = minf(delta, 0.05) * speed
		sim.step(dt)
	elif viewing_garden:
		sim._gardens(minf(delta, 0.05) * speed)  # the garden keeps growing while you look
	_consume_events()
	for e: Dictionary in fx.duplicate():
		e["t"] = float(e["t"]) + delta
		if e["t"] >= e["life"]:
			fx.erase(e)
	_refresh_ui()
	queue_redraw()
	_update_occlusion()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse = G(get_canvas_transform().affine_inverse() * event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			mode = ""
		elif event.keycode == KEY_SPACE:
			paused = not paused
	if not (event is InputEventMouseButton and event.pressed):
		return
	var screen_click: Vector2 = get_canvas_transform().affine_inverse() * event.position
	mouse = G(screen_click)
	if event.button_index == MOUSE_BUTTON_RIGHT:
		mode = ""
		return
	if event.button_index != MOUSE_BUTTON_LEFT or sim.phase != "play":
		return
	var f: Dictionary = sim.garden() if viewing_garden else sim.fl()
	if mode == "plant":
		var why: String = sim.plant(plant_species, mouse, plant_source)
		if why == "":
			mode = ""
		else:
			_float(mouse + Vector2(0, -40), why, Color(1, 0.6, 0.5))
		return
	if mode == "graft":
		var why2: String = sim.graft(selected, mouse)
		if why2 == "":
			mode = ""
		else:
			_float(mouse + Vector2(0, -40), why2, Color(1, 0.6, 0.5))
		return
	selected = -1
	for c: Dictionary in f["plants"]:
		for end: Dictionary in sim.plant_ends(c):
			if screen_click.distance_to(P(end["pos"]) + Vector2(0, -30)) < 60.0:
				selected = c["id"]
	_garden_sig = ""


func _float(p: Vector2, text: String, color: Color) -> void:
	fx.append({"kind": "text", "pos": p, "t": 0.0, "life": 1.8, "text": text, "color": color})


func _consume_events() -> void:
	if viewing_garden:
		sim.events.clear()
		return
	for e: Dictionary in sim.events:
		match String(e["fx"]):
			"swallow":
				fx.append({"kind": "gulp", "pos": e["pos"], "t": 0.0, "life": 0.6})
				_float(e["pos"] + Vector2(0, -30), "+%.0f food (swallowed)" % float(e["food"]), FRESH)
			"digested":
				_float(e["pos"] + Vector2(0, -30), "+%.0f (creep)" % float(e["food"]), Color(0.75, 0.85, 0.6))
			"spit":
				fx.append({"kind": "needle", "pos": e["pos"], "to": e["to"], "t": 0.0, "life": 0.25, "power": e["power"], "muzzle": e.has("muzzle")})
			"albi_bite", "gulper_bite":
				fx.append({"kind": "bite", "pos": e["pos"], "t": 0.0, "life": 0.3})
			"hit_albi":
				fx.append({"kind": "hurt", "pos": sim.fl()["heart"], "t": 0.0, "life": 0.35})
			"kill":
				fx.append({"kind": "pop", "pos": e["pos"], "t": 0.0, "life": 0.4})
			"rotted":
				_float(e["pos"], "rotted away", Color(0.6, 0.6, 0.6))
			"trial_done":
				fx.append({"kind": "flash", "pos": sim.fl()["heart"], "t": 0.0, "life": 1.2, "ok": e["stable"]})
	sim.events.clear()


# ======================= camera (B1F floor kit projection) =======================
## The rules work in flat ground coordinates (1 unit = 1 screen pixel across at 1080p). The floor kit
## art is pre-projected at a camera elevation of 50 or 35 degrees, so the view squashes ground depth by
## s = sin(elevation) around Albi's foot. Sprites stay upright at one fixed scale for both angles.
## Reference: kit viewport 960 x 540 with Albi's foot at (480, 336); this scene is 1920 x 1080, so x2.

const KIT_FOOT: Vector2 = Vector2(960, 672)  # (480, 336) in the 960 x 540 kit, at 1080p
const KIT_S: Dictionary = {50: 0.7660, 35: 0.5736}
var camera_deg: int = 50


func cam_s() -> float:
	return float(KIT_S[camera_deg])


## ground -> screen
func P(g: Vector2) -> Vector2:
	var h: Vector2 = sim.fl()["heart"] if sim != null else Vector2(960, 650)
	return Vector2(KIT_FOOT.x + (g.x - h.x), KIT_FOOT.y + (g.y - h.y) * cam_s())


## screen -> ground (cursor targeting)
func G(sp: Vector2) -> Vector2:
	var h: Vector2 = sim.fl()["heart"] if sim != null else Vector2(960, 650)
	return Vector2(h.x + (sp.x - KIT_FOOT.x), h.y + (sp.y - KIT_FOOT.y) / cam_s())


func _ground_circle(c: Vector2, r: float, col: Color) -> void:
	draw_set_transform(P(c), 0.0, Vector2(1.0, cam_s()))
	draw_circle(Vector2.ZERO, r, col)
	draw_set_transform(Vector2.ZERO)


func _ground_arc(c: Vector2, r: float, col: Color, width: float) -> void:
	var pts: PackedVector2Array = []
	var n: int = maxi(24, int(r / 6.0))
	for i: int in n + 1:
		pts.append(P(c + Vector2.from_angle(TAU * i / n) * r))
	draw_polyline(pts, col, width)


# ======================= occlusion outlines =======================
## Living vermin hidden behind Albi or an offspring get a thin warm bone rim, drawn only over the
## occluder's own pixels (a clip-children mask), so the visible part of the rat is untouched and
## normal depth sorting is preserved. Corpses are never outlined.

const BONE: Color = Color8(238, 222, 188)
var _occl_root: Node2D
var _outline_mat: ShaderMaterial
var _masks: Array = []  # pooled mask nodes, each with one outline child


func _bbox(xf: Transform2D, r: Rect2) -> Rect2:
	var pts: Array = [xf * r.position, xf * (r.position + Vector2(r.size.x, 0)), xf * (r.position + Vector2(0, r.size.y)), xf * r.end]
	var out := Rect2(pts[0], Vector2.ZERO)
	for q: Vector2 in pts:
		out = out.expand(q)
	return out


func _mask_node(i: int) -> Node2D:
	while _masks.size() <= i:
		var m := Node2D.new()
		m.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var o := Node2D.new()
		o.material = _outline_mat
		o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		m.add_child(o)
		m.draw.connect(func() -> void:
			var d: Dictionary = m.get_meta("occ")
			m.draw_set_transform_matrix(d["xf"])
			m.draw_texture_rect(d["tex"], d["rect"], false))
		o.draw.connect(func() -> void:
			for es: Dictionary in o.get_meta("vermin"):
				o.draw_set_transform_matrix(es["xf"])
				o.draw_texture_rect_region(es["tex"], es["rect"], es["src"], BONE))
		_occl_root.add_child(m)
		_masks.append(m)
	return _masks[i]


## Which living vermin are behind which occluders right now: [{occ, vermin: [sprites]}].
func occlusion_pairs() -> Array:
	var out: Array = []
	if sim == null:
		return out
	var f: Dictionary = sim.garden() if viewing_garden else sim.fl()
	var occs: Array = []
	var hs: Dictionary = _heart_sprite(f)
	hs["y"] = f["heart"].y
	occs.append(hs)
	for c: Dictionary in f["plants"]:
		for end: Dictionary in sim.plant_ends(c):
			var ps: Dictionary = _plant_sprite(c, end)
			ps["y"] = end["pos"].y
			occs.append(ps)
	for o: Dictionary in occs:
		var ob: Rect2 = _bbox(o["xf"], o["rect"])
		var behind: Array = []
		for e: Dictionary in f["enemies"]:
			if e["pos"].y >= float(o["y"]):
				continue  # in front of (or level with) the occluder: nothing is hidden
			var es: Dictionary = _enemy_sprite(e)
			if _bbox(es["xf"], es["rect"]).intersects(ob):
				es["id"] = e["id"]
				behind.append(es)
		if not behind.is_empty():
			out.append({"occ": o, "vermin": behind})
	return out


func _update_occlusion() -> void:
	var pairs: Array = occlusion_pairs()
	for i: int in maxi(pairs.size(), _masks.size()):
		var m: Node2D = _mask_node(i) if i < pairs.size() else _masks[i]
		if i >= pairs.size():
			m.visible = false
			continue
		m.visible = true
		m.set_meta("occ", pairs[i]["occ"])
		var o: Node2D = m.get_child(0)
		o.set_meta("vermin", pairs[i]["vermin"])
		m.queue_redraw()
		o.queue_redraw()


# ======================= drawing =======================

func _draw() -> void:
	if sim == null:
		return
	var f: Dictionary = sim.garden() if viewing_garden else sim.fl()
	var bgt: Texture2D = tex["kit%d" % camera_deg]
	draw_texture_rect(bgt, Rect2(Vector2.ZERO, Vector2(1920, 1080)), false, Color(1, 1, 1) if f["id"] == "b1f" else Color(0.95, 0.55, 0.42))
	_draw_creep(f, mode != "")
	_draw_roots(f)
	for b: Dictionary in f["bodies"]:
		_draw_body(f, b)
	# depth sort every standing actor by ground depth: farther (smaller y) first
	var actors: Array = [{"y": f["heart"].y, "kind": "heart"}]
	for c: Dictionary in f["plants"]:
		for end: Dictionary in sim.plant_ends(c):
			actors.append({"y": end["pos"].y, "kind": "plant", "c": c, "end": end})
	for e: Dictionary in f["enemies"]:
		actors.append({"y": e["pos"].y, "kind": "enemy", "e": e})
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
	for a: Dictionary in actors:
		match String(a["kind"]):
			"heart":
				_draw_heart(f)
			"plant":
				_draw_plant_end(a["c"], a["end"])
			"enemy":
				_draw_enemy(a["e"])
	for e: Dictionary in fx:
		_draw_fx(e)
	if mode != "" and not viewing_garden:
		_draw_ghost(f)


func _draw_creep(f: Dictionary, reveal: bool) -> void:
	var discs: Array = sim.creep_discs(f)
	var a: float = 0.16 if reveal else 0.035
	for d: Array in discs:
		_ground_circle(d[0], float(d[1]), Color(GOLD.r, GOLD.g * 0.9, 0.25, a))
	if not reveal:
		return
	for d: Array in discs:
		var n: int = int(float(d[1]) / 6.0)
		for i: int in n:
			var gp: Vector2 = d[0] + Vector2.from_angle(TAU * i / n) * float(d[1])
			var inside: bool = false
			for o: Array in discs:
				if o != d and gp.distance_to(o[0]) < float(o[1]) - 1.0:
					inside = true
					break
			if not inside:
				draw_circle(P(gp), 2.5, GOLD)


func _draw_roots(f: Dictionary) -> void:
	for c: Dictionary in f["plants"]:
		for end: Dictionary in sim.plant_ends(c):
			var s: float = clampf(float(end["strength"]) / (float(sim.cfg["graft"]["overlap_power"]) if end["end"] != "only" else 1.0), 0.15, 1.0)
			var col: Color = GOLD if end["end"] != "source" else GOLD.lerp(WITHER, 0.7)
			col.a = 0.55 * s
			var a: Vector2 = f["heart"]
			var b: Vector2 = end["pos"]
			var mid: Vector2 = (a + b) / 2.0 + (b - a).orthogonal().normalized() * 20.0
			var pts: PackedVector2Array = []
			for i: int in 13:
				var u: float = i / 12.0
				pts.append(P(a.lerp(mid, u).lerp(mid.lerp(b, u), u)))
			draw_polyline(pts, col, 3.0 + 2.0 * s)


func _shadow(g: Vector2, r: float) -> void:
	draw_set_transform(P(g), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)


## How Albi (or the garden's clone) is drawn: {tex, rect (screen), mod}. Shared by the floor drawing
## and by the occlusion masks, so the outline clips to exactly the pixels you see.
func _heart_sprite(f: Dictionary) -> Dictionary:
	var g: Vector2 = f["heart"]
	var p: Vector2 = P(g)
	if f["garden"]:
		var t2: Texture2D = tex["clone_pot"]
		var s2: float = 0.32
		return {"tex": t2, "rect": Rect2(p - Vector2(t2.get_width() * s2 / 2.0, t2.get_height() * s2 - 20), t2.get_size() * s2), "mod": Color(1, 1, 1), "xf": Transform2D.IDENTITY}
	var near: bool = not sim._nearest_enemy(f, g, 280.0).is_empty()
	var key: String = "albi_fed" if int(sim.albi["swallowing"]) >= 0 else ("albi_alarmed" if near else ("albi_hungry" if sim.food < 3 else "albi"))
	var t: Texture2D = tex[key]
	var hurt: bool = false
	for e: Dictionary in fx:
		if e["kind"] == "hurt":
			hurt = true
	var bob: float = 0.0 if OS.has_environment("RT_FREEZE") else sin(Time.get_ticks_msec() / 300.0) * 3.0
	var sc: float = 0.52 + 0.02 * int(sim.albi["bite"]) + 0.02 * int(sim.albi["rind"])
	return {"tex": t, "rect": Rect2(p - Vector2(t.get_width() * sc / 2.0, t.get_height() * sc - 24 + bob), t.get_size() * sc),
			"mod": Color(1, 0.55, 0.55) if hurt else Color(1, 1, 1), "xf": Transform2D.IDENTITY}


func _draw_heart(f: Dictionary) -> void:
	var g: Vector2 = f["heart"]
	var p: Vector2 = P(g)
	_shadow(g, 70)
	var hs: Dictionary = _heart_sprite(f)
	draw_texture_rect(hs["tex"], hs["rect"], false, hs["mod"])
	if f["garden"]:
		return
	var frac: float = float(sim.albi["hp"]) / float(sim.albi["max_hp"])
	draw_arc(p + Vector2(0, 10), 64, PI * 0.15, PI * 0.85, 24, Color(0, 0, 0, 0.6), 7)
	draw_arc(p + Vector2(0, 10), 64, PI * 0.85 - (PI * 0.7) * frac, PI * 0.85, 24, Color(0.95, 0.35, 0.4) if frac < 0.5 else FRESH, 5)


## How one plant end is drawn: {tex, rect (local), mod, xf (local -> screen)}.
func _plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	var p: Vector2 = P(end["pos"])
	var grow: float = float(c["grow"])
	var t: Texture2D = tex[c["species"]] if grow >= 0.35 else tex["sprout"]
	var base: float = 0.38 if c["species"] == "spitter" else 0.40
	var sc: float = base * (0.45 + 0.55 * grow) if grow < 1.0 else base
	var rot: float = 0.0
	var sy: float = 1.0
	var mod: Color = Color(1, 1, 1)
	if end["end"] == "source":
		var p2: float = float(c["graft"]["p"])
		mod = Color(1, 1, 1).lerp(Color(0.75, 0.48, 0.22), minf(1.0, p2 * 1.6))
		rot = 0.75 * p2 * (1.0 if int(c["id"]) % 2 == 0 else -1.0)
		sy = 1.0 - 0.5 * p2
		sc = base * (1.0 - 0.25 * p2)
	elif end["end"] == "dest":
		var p3: float = float(c["graft"]["p"])
		sc = base * (0.3 + 0.7 * p3)
		mod = Color(0.7, 1.3, 0.6).lerp(Color(1, 1, 1), p3)
	var size: Vector2 = t.get_size() * sc
	return {"tex": t, "rect": Rect2(Vector2(-size.x / 2.0, -size.y + 10), size), "mod": mod,
			"xf": Transform2D(rot, Vector2(1.0, sy), 0.0, p)}


func _draw_plant_end(c: Dictionary, end: Dictionary) -> void:
	var g: Vector2 = end["pos"]
	var p: Vector2 = P(g)
	var grow: float = float(c["grow"])
	var t: Texture2D = tex[c["species"]] if grow >= 0.35 else tex["sprout"]
	var base: float = 0.38 if c["species"] == "spitter" else 0.40
	var sc: float = base * (0.45 + 0.55 * grow) if grow < 1.0 else base
	var rot: float = 0.0
	var sy: float = 1.0
	var mod: Color = Color(1, 1, 1)
	if end["end"] == "source":
		var p2: float = float(c["graft"]["p"])
		mod = Color(1, 1, 1).lerp(Color(0.75, 0.48, 0.22), minf(1.0, p2 * 1.6))
		rot = 0.75 * p2 * (1.0 if int(c["id"]) % 2 == 0 else -1.0)
		sy = 1.0 - 0.5 * p2
		sc = base * (1.0 - 0.25 * p2)
	elif end["end"] == "dest":
		var p3: float = float(c["graft"]["p"])
		sc = base * (0.3 + 0.7 * p3)
		mod = Color(0.7, 1.3, 0.6).lerp(Color(1, 1, 1), p3)
		draw_circle(p + Vector2(0, -10), 26 + 10 * sin(Time.get_ticks_msec() / 160.0), Color(FRESH.r, FRESH.g, FRESH.b, 0.18))
	if selected == int(c["id"]):
		_ground_arc(g, 48, GOLD, 3)
		var r: float = sim.plant_stat(c, "range") if c["species"] == "spitter" else sim.plant_stat(c, "reach")
		_ground_arc(g, r, Color(GOLD.r, GOLD.g, GOLD.b, 0.35), 2)
	_shadow(g, 34 * sc / base)
	var ps: Dictionary = _plant_sprite(c, end)
	draw_set_transform_matrix(ps["xf"])
	draw_texture_rect(ps["tex"], ps["rect"], false, ps["mod"])
	draw_set_transform(Vector2.ZERO)
	if end["end"] == "dest" or end["end"] == "source":
		var label: String = "withering" if end["end"] == "source" else "growing"
		var lc: Color = Color(0.85, 0.6, 0.35) if end["end"] == "source" else FRESH
		draw_string_outline(font, p + Vector2(-60, 36), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 18, 5, Color.BLACK)
		draw_string(font, p + Vector2(-60, 36), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 18, lc)
	if end["end"] != "source":
		draw_string_outline(font, p + Vector2(-70, 52), sim.trait_label(c["trait"]), HORIZONTAL_ALIGNMENT_CENTER, 140, 15, 4, Color(0, 0, 0, 0.8))
		draw_string(font, p + Vector2(-70, 52), sim.trait_label(c["trait"]), HORIZONTAL_ALIGNMENT_CENTER, 140, 15, GOLD)
	if float(c["hp"]) < float(c["max_hp"]):
		var fr: float = float(c["hp"]) / float(c["max_hp"])
		draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48, 5)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48 * fr, 5)), FRESH if fr > 0.5 else Color(1, 0.4, 0.3))


func _frame(kind: String) -> Dictionary:
	var big: bool = kind.contains("rat")  # 77.69: soot_rat too
	var t: Texture2D = tex["rat"] if big else tex["roach"]
	var n: int = 4
	var fw: float = t.get_width() / float(n)
	var i: int = 0 if OS.has_environment("RT_FREEZE") else int(Time.get_ticks_msec() / 140) % n
	return {"tex": t, "src": Rect2(fw * i, 0, fw, t.get_height())}


## The modulate one living prey is drawn with (the kind's tint; 77.65 variants multiply their own on top).
func _enemy_mod(e: Dictionary) -> Color:
	return _enemy_tint(e["kind"])


## The modulate a corpse's art is multiplied by (white unless a variant look applies).
func _body_mod(_b: Dictionary) -> Color:
	return Color.WHITE


func _enemy_tint(kind: String) -> Color:
	match kind:
		"drain_rat":
			return Color(1.0, 0.7, 0.55)
		"drain_beetle":
			return Color(0.9, 0.75, 1.0)
		"big_rat":
			return Color(0.92, 0.92, 0.95)
	return Color(1, 1, 1)


## How one living prey is drawn: {tex, src, rect (local), xf (local -> screen)}.
func _enemy_sprite(e: Dictionary) -> Dictionary:
	var fr: Dictionary = _frame(e["kind"])
	var sc: float = 1.8 * float(sim.cfg["prey"][e["kind"]]["scale"])
	var size: Vector2 = fr["src"].size * sc
	return {"tex": fr["tex"], "src": fr["src"], "rect": Rect2(Vector2(-size.x / 2.0, -size.y + 6), size),
			"xf": Transform2D(0.0, Vector2(-float(e["facing"]), 1.0), 0.0, P(e["pos"]))}


func _draw_enemy(e: Dictionary) -> void:
	var sc: float = 1.8 * float(sim.cfg["prey"][e["kind"]]["scale"])
	var g: Vector2 = e["pos"]
	var p: Vector2 = P(g)
	var es: Dictionary = _enemy_sprite(e)
	var size: Vector2 = es["rect"].size
	_shadow(g, 26 * sc)
	draw_set_transform_matrix(es["xf"])
	draw_texture_rect_region(es["tex"], es["rect"], es["src"], _enemy_mod(e))
	draw_set_transform(Vector2.ZERO)
	if e["trial"]:
		_ground_arc(g, 30, Color(1, 0.8, 0.3, 0.7), 2)
	var hf: float = float(e["hp"]) / float(e["max_hp"])
	if hf < 1.0:
		draw_rect(Rect2(p + Vector2(-20, -size.y - 6), Vector2(40, 4)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p + Vector2(-20, -size.y - 6), Vector2(40 * hf, 4)), Color(0.95, 0.4, 0.35))


func _draw_body(f: Dictionary, b: Dictionary) -> void:
	var fr: Dictionary = _frame(b["kind"])
	var dp: float = float(b["digest_p"])
	var sc: float = 1.6 * float(sim.cfg["prey"][b["kind"]]["scale"]) * (1.0 - 0.5 * dp)
	var size: Vector2 = fr["src"].size * sc
	var g: Vector2 = b["pos"]
	var p: Vector2 = P(g)
	var col: Color = Color(0.55, 0.5, 0.5, 0.9).lerp(Color(0.5, 0.55, 0.25, 0.6), dp) * _body_mod(b)
	draw_set_transform(p, PI, Vector2(1.0, 0.8))
	draw_texture_rect_region(fr["tex"], Rect2(-size / 2.0, size), fr["src"], col)
	draw_set_transform(Vector2.ZERO)
	if sim.in_creep(f, g) and not b["claimed"]:
		draw_arc(p, 22, -PI / 2, -PI / 2 + TAU * dp, 20, Color(0.8, 0.9, 0.4, 0.8), 3)
	elif not b["claimed"]:
		draw_string(font, p + Vector2(-40, -18), "rotting", HORIZONTAL_ALIGNMENT_CENTER, 80, 13, Color(0.7, 0.7, 0.7, 0.8))


func _draw_fx(e: Dictionary) -> void:
	var u: float = float(e["t"]) / float(e["life"])
	var p: Vector2 = P(e["pos"])
	match String(e["kind"]):
		"text":
			var col: Color = e["color"]
			col.a = 1.0 - u
			draw_string_outline(font, p + Vector2(-150, -40 * u), e["text"], HORIZONTAL_ALIGNMENT_CENTER, 300, 20, 5, Color(0, 0, 0, col.a))
			draw_string(font, p + Vector2(-150, -40 * u), e["text"], HORIZONTAL_ALIGNMENT_CENTER, 300, 20, col)
		"needle":
			# 77.60: a committed Needle strike starts at its facing's muzzle (pos already is that point)
			var a: Vector2 = p + (Vector2.ZERO if bool(e.get("muzzle", false)) else Vector2(0, -70))
			var b: Vector2 = P(e["to"]) + Vector2(0, -20)
			var q: Vector2 = a.lerp(b, u)
			var dir: Vector2 = (b - a).normalized()
			draw_line(q - dir * 16, q + dir * 6, Color(0.85, 1.0, 0.5, 0.5 + 0.5 * float(e["power"])), 3)
		"bite":
			var t: Texture2D = tex["bite_fx"]
			var s: float = 0.25
			draw_texture_rect(t, Rect2(p - t.get_size() * s / 2.0 - Vector2(0, 20), t.get_size() * s), false, Color(1, 1, 1, 1.0 - u))
		"gulp":
			var t2: Texture2D = tex["gulp_fx"]
			var s2: float = 0.35 * (0.5 + u)
			draw_texture_rect(t2, Rect2(p - t2.get_size() * s2 / 2.0, t2.get_size() * s2), false, Color(1, 1, 1, 1.0 - u))
		"pop":
			draw_circle(p, 10 + 30 * u, Color(1, 0.9, 0.6, 0.5 * (1.0 - u)))
		"flash":
			_ground_circle(e["pos"], 100 + 500 * u, Color(GOLD.r, GOLD.g, GOLD.b, 0.25 * (1.0 - u)) if e["ok"] else Color(1, 0.3, 0.3, 0.25 * (1.0 - u)))


func _draw_ghost(f: Dictionary) -> void:
	var why: String = sim.why_not_spot(f, mouse, selected if mode == "graft" else -1)
	var ok: bool = why == ""
	var col: Color = Color(0.5, 1.0, 0.5, 0.55) if ok else Color(1.0, 0.4, 0.35, 0.55)
	var species: String = plant_species
	var pm: Vector2 = P(mouse)
	if mode == "graft":
		var c: Dictionary = sim.plant_by_id(f, selected)
		if c.is_empty():
			return
		species = c["species"]
		draw_dashed_line(P(c["pos"]), pm, GOLD, 2.0, 10.0)
	_ground_circle(mouse, float(sim.cfg["creep"]["footprint"]), col)
	var t: Texture2D = tex[species]
	var sc: float = 0.38 if species == "spitter" else 0.40
	draw_texture_rect(t, Rect2(pm - Vector2(t.get_width() * sc / 2.0, t.get_height() * sc - 10), t.get_size() * sc), false, Color(1, 1, 1, 0.55))
	var tr_id: String = ""
	if mode == "graft":
		tr_id = String(sim.plant_by_id(f, selected).get("trait", ""))
	elif plant_source == "inherited":
		tr_id = String(sim.lineage.get("trait", ""))
	elif plant_source.begins_with("cutting:") and not sim.cuttings.is_empty():
		tr_id = String(sim.cuttings[0]["trait"])
	var probe: Dictionary = {"species": species, "trait": tr_id}
	var reach: float = sim.plant_stat(probe, "range") if species == "spitter" else sim.plant_stat(probe, "reach")
	_ground_arc(mouse, reach, Color(col.r, col.g, col.b, 0.4), 2)
	if not ok:
		draw_string_outline(font, pm + Vector2(-150, 60), why, HORIZONTAL_ALIGNMENT_CENTER, 300, 18, 5, Color.BLACK)
		draw_string(font, pm + Vector2(-150, 60), why, HORIZONTAL_ALIGNMENT_CENTER, 300, 18, Color(1, 0.7, 0.6))
