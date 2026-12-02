extends CanvasLayer
## Surge HUD (concept-art look from the UI kit, code-built like the other windows):
##   - Top-left: Will's portrait frame + stat panel (name, level, HP and SP bars,
##     thin gold XP line).
##   - Top-centre: surge banner (next surge timer · warning · wave + vermin left · "held").
##   - Left side: event feed (roots severed, flesh absorbed, Ready in Storage, ...).
##   - Centre: Surge Report after each surge (Enter / button to collect). Counts as a
##     menu while open, so the next surge timer holds until it's dismissed.

const FEED_MAX: int = 7
const FEED_SECONDS: float = 7.0

@export var director_path: NodePath

var _director: SurgeDirector
var _will_label: Label
var _hp_bar: Range
var _xp_bar: Range
var _sp_bar: Range
var _hp_text: Label
var _sp_text: Label
var _banner_panel: Control
var _banner: Label
var _feed: VBoxContainer
var _boss_panel: Control
var _boss_bar: TextureProgressBar
var _boss_name: Label
var _report_holder: CenterContainer
var _report_body: Label
var _banner_phase: int = -1


func _ready() -> void:
	layer = 11
	_director = get_node_or_null(director_path) as SurgeDirector
	_build_top()
	_build_feed()
	_build_report()
	GardenNetwork.event_logged.connect(_add_feed)
	PlayerProgress.progress_changed.connect(_refresh_will)
	if _director != null:
		_director.surge_ended.connect(_show_report)
	_refresh_will()


func _process(_delta: float) -> void:
	_refresh_banner()
	_refresh_will()   # cheap; keeps SP regen ticking smoothly
	_refresh_boss()
	# Fade out old feed lines.
	var now: float = Time.get_ticks_msec() / 1000.0
	for line: Node in _feed.get_children():
		var age: float = now - float(line.get_meta("born", now))
		var label := line as Label
		label.modulate.a = clampf((FEED_SECONDS - age) / 1.5, 0.0, 1.0)
		if age > FEED_SECONDS:
			line.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _report_holder.visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER or key.keycode == KEY_ESCAPE:
			_close_report()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Top: Will + surge banner
# ---------------------------------------------------------------------------

func _build_top() -> void:
	var root: Control = HudKit.root(self)
	# Portrait + stat panel (top-left).
	var portrait := TextureRect.new()
	portrait.texture = Art.texture("res://assets/ui/portrait_albie.png" if Scope.on("albie") else "res://assets/ui/portrait_will.png", true)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(portrait)
	var stat: TextureRect = HudKit.frame(root, "stat_panel", Vector2(150, 10), Vector2(380, 124))
	var frame: TextureRect = HudKit.frame(root, "portrait_frame", Vector2(6, 4), Vector2(164, 154))
	var pr: Rect2 = HudKit.inner(frame, 0.22, 0.20, 0.84, 0.84)
	portrait.position = pr.position
	portrait.size = pr.size
	root.move_child(portrait, 0)

	_will_label = HudKit.label("Will", 28)
	var nr: Rect2 = HudKit.inner(stat, 0.11, 0.03, 0.87, 0.32)
	_will_label.position = nr.position
	_will_label.size = nr.size
	_will_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(_will_label)

	var hp_r: Rect2 = HudKit.inner(stat, 0.11, 0.32, 0.866, 0.485)
	var sp_r: Rect2 = HudKit.inner(stat, 0.11, 0.588, 0.866, 0.75)
	_hp_bar = _kit_bar(root, "bar_red", hp_r)
	_sp_bar = _kit_bar(root, "bar_blue", sp_r)
	_hp_text = _bar_text(root, hp_r, "HP")
	_sp_text = _bar_text(root, sp_r, "SP")
	# Thin gold XP line under the bars.
	var xp := ProgressBar.new()
	xp.show_percentage = false
	xp.mouse_filter = Control.MOUSE_FILTER_PASS
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.78, 0.3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.08, 0.06, 0.9)
	xp.add_theme_stylebox_override("fill", fill)
	xp.add_theme_stylebox_override("background", bg)
	xp.position = Vector2(sp_r.position.x, sp_r.end.y + 4)
	xp.size = Vector2(sp_r.size.x, 4)
	root.add_child(xp)
	_xp_bar = xp

	# Surge banner (top-centre).
	_banner_panel = Control.new()
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_banner_panel)
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.offset_left = -270
	_banner_panel.offset_right = 270
	_banner_panel.offset_top = 10
	_banner_panel.offset_bottom = 88
	var banner_frame: TextureRect = HudKit.frame(_banner_panel, "banner", Vector2.ZERO, Vector2(540, 78))
	_banner = HudKit.label("", 24)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var br: Rect2 = HudKit.inner(banner_frame, 0.07, 0.2, 0.93, 0.8)
	_banner.position = br.position
	_banner.size = br.size
	_banner_panel.add_child(_banner)

	# Floor boss HP (under the banner; only while a boss is out).
	_boss_panel = Control.new()
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_boss_panel)
	_boss_panel.anchor_left = 0.5
	_boss_panel.anchor_right = 0.5
	_boss_panel.offset_left = -330
	_boss_panel.offset_right = 330
	_boss_panel.offset_top = 92
	_boss_panel.offset_bottom = 176
	var boss_frame: TextureRect = HudKit.frame(_boss_panel, "stat_panel", Vector2.ZERO, Vector2(660, 84))
	_boss_name = HudKit.label("", 22, Color(1.0, 0.78, 0.6))
	var bn: Rect2 = HudKit.inner(boss_frame, 0.11, 0.03, 0.87, 0.36)
	_boss_name.position = bn.position
	_boss_name.size = bn.size
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_panel.add_child(_boss_name)
	var hr: Rect2 = HudKit.inner(boss_frame, 0.11, 0.40, 0.866, 0.70)
	_boss_bar = _kit_bar(_boss_panel, "bar_red", hr)
	_boss_panel.visible = false


func _kit_bar(parent: Control, piece: String, r: Rect2) -> TextureProgressBar:
	var b: TextureProgressBar = HudKit.bar(piece)
	b.position = r.position + Vector2(3, 3)
	b.size = r.size - Vector2(6, 6)
	parent.add_child(b)
	return b


func _bar_text(parent: Control, r: Rect2, tag: String) -> Label:
	var tag_label := HudKit.label(tag, 18)
	tag_label.position = r.position + Vector2(8, 0)
	tag_label.size = Vector2(40, r.size.y)
	tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(tag_label)
	var l := HudKit.label("", 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = r.position
	l.size = r.size - Vector2(10, 0)
	parent.add_child(l)
	return l


func _refresh_will() -> void:
	if Scope.on("albie"):
		# Albie mode: his health is the Heart's (vermin hurt him through it).
		var hearts: Array = GardenNetwork.get_heart_uids()
		var h: int = int(hearts[0]) if not hearts.is_empty() else 0
		var hp: float = GardenNetwork.get_heart_hp(h) if h != 0 else 0.0
		var mx: float = maxf(1.0, GardenNetwork.get_heart_max_hp(h)) if h != 0 else 1.0
		_will_label.text = "Albie   Lv %d" % PlayerProgress.level
		_hp_text.text = "%d/%d" % [ceili(hp), int(mx)]
		_hp_bar.max_value = mx
		_hp_bar.value = hp
		_hp_bar.tooltip_text = "Albie's health %d / %d" % [ceili(hp), int(mx)]
		_sp_text.text = "%d/%d" % [int(PlayerProgress.sp), int(PlayerProgress.max_sp())]
		_sp_bar.max_value = PlayerProgress.max_sp()
		_sp_bar.value = PlayerProgress.sp
		_xp_bar.max_value = PlayerProgress.xp_to_next(PlayerProgress.level)
		_xp_bar.value = PlayerProgress.xp
		return
	var down: String = "  · KNOCKED DOWN" if PlayerProgress.hp <= 0.0 else ""
	_will_label.text = "Will   Lv %d%s" % [PlayerProgress.level, down]
	_hp_text.text = "%d/%d" % [ceili(PlayerProgress.hp), int(PlayerProgress.max_hp())]
	_sp_text.text = "%d/%d" % [int(PlayerProgress.sp), int(PlayerProgress.max_sp())]
	_hp_bar.max_value = PlayerProgress.max_hp()
	_hp_bar.value = PlayerProgress.hp
	_hp_bar.tooltip_text = "HP %d / %d" % [ceili(PlayerProgress.hp), int(PlayerProgress.max_hp())]
	_sp_bar.max_value = PlayerProgress.max_sp()
	_sp_bar.value = PlayerProgress.sp
	_sp_bar.tooltip_text = "SP %d / %d" % [int(PlayerProgress.sp), int(PlayerProgress.max_sp())]
	_xp_bar.max_value = PlayerProgress.xp_to_next(PlayerProgress.level)
	_xp_bar.value = PlayerProgress.xp


func _refresh_boss() -> void:
	var room: PlateRoom = PlateRoom.instance
	var boss: Vermin = room.get_boss() if room != null else null
	_boss_panel.visible = boss != null
	if boss == null:
		return
	_boss_name.text = "%s   %d / %d" % [boss.data["name"], ceili(maxf(boss.hp, 0.0)), int(boss.max_hp)]
	_boss_bar.max_value = boss.max_hp
	_boss_bar.value = boss.hp


func _refresh_banner() -> void:
	if _director == null:
		_banner_panel.visible = false
		return
	if _banner_phase != SurgeDirector.phase:
		_banner_phase = SurgeDirector.phase
		var colors: Array = [
			[HudKit.CREAM, Color(0.3, 0.35, 0.3)],
			[Color(1.0, 0.82, 0.35), Color(0.85, 0.65, 0.2)],
			[Color(1.0, 0.5, 0.45), Color(0.85, 0.3, 0.25)],
		]
		_banner.add_theme_color_override("font_color", colors[_banner_phase][0])
	var held: String = "   (held)" if _director.is_held() and SurgeDirector.phase != SurgeDirector.Phase.ACTIVE else ""
	var albie: bool = Scope.on("albie")
	var home: PlateRoom = PlateRoom.home()
	if albie and _director.nests_left() == 0 and SurgeDirector.phase != SurgeDirector.Phase.ACTIVE:
		# Endgame: no nests means no more surges; the banner tracks the boss instead.
		if home != null and home.cleared_at != "":
			_banner.text = "Layer cleared in %s!" % home.cleared_at
		elif home != null and home.boss_out():
			_banner.text = "No nests left: eat the Rat King!"
		else:
			_banner.text = "No nests left: something is coming..."
		return
	match SurgeDirector.phase:
		SurgeDirector.Phase.COUNTDOWN:
			if albie:
				_banner.text = "Next surge in %s%s" % [_clock(_director.countdown), held]
			else:
				_banner.text = "Next minor surge in %s%s" % [_clock(_director.countdown), held]
		SurgeDirector.Phase.WARNING:
			_banner.text = ("⚠ Surge in %s: the nests are stirring!%s" if albie
				else "⚠ Surge in %s — ready the garden!%s") % [_clock(_director.countdown), held]
		SurgeDirector.Phase.ACTIVE:
			if albie:
				var n: int = _director.surge_number
				var total: int = _director.scripted_surges()
				var which: String = ("SURGE %d/%d" % [n, total]) if n <= total else ("SURGE %d (overtime)" % n)
				_banner.text = "%s — Wave %d/%d" % [which, _director.wave_index, _director.wave_count]
			else:
				_banner.text = "MINOR SURGE — Wave %d/%d" % [_director.wave_index, _director.wave_count]
			_banner.tooltip_text = "Surge %d · %d vermin left" % [_director.surge_number, _director.alive_count()]


# ---------------------------------------------------------------------------
# Event feed
# ---------------------------------------------------------------------------

func _build_feed() -> void:
	_feed = VBoxContainer.new()
	_feed.position = Vector2(16, 172)
	_feed.custom_minimum_size = Vector2(520, 0)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)


func _add_feed(text: String, color: Color) -> void:
	var line := _label(text, 17)
	line.add_theme_color_override("font_color", color)
	line.add_theme_color_override("font_outline_color", Color.BLACK)
	line.add_theme_constant_override("outline_size", 5)
	line.set_meta("born", Time.get_ticks_msec() / 1000.0)
	_feed.add_child(line)
	while _feed.get_child_count() > FEED_MAX:
		var old: Node = _feed.get_child(0)
		_feed.remove_child(old)
		old.queue_free()


# ---------------------------------------------------------------------------
# Surge Report
# ---------------------------------------------------------------------------

func _build_report() -> void:
	_report_holder = CenterContainer.new()
	_report_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_report_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_report_holder.visible = false
	add_child(_report_holder)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.85, 0.7, 0.3)))
	panel.custom_minimum_size = Vector2(520, 0)
	_report_holder.add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := _label("Surge Report", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	column.add_child(title)
	_report_body = _label("", 18)
	column.add_child(_report_body)
	var button := Button.new()
	button.text = "Collect  (Enter)"
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(_close_report)
	column.add_child(button)


func _show_report(r: Dictionary) -> void:
	var headline: String
	var albie: bool = Scope.on("albie")
	match String(r["result"]):
		"cleared":
			headline = "Albie held! Every vermin was eaten." if albie else "Garden held! Every vermin was dealt with."
		"retreated":
			headline = ("The last vermin scurried back into the nests." if _director.nests_left() > 0 else "The last vermin fled into the dark.") if albie \
				else "The last vermin scurried back down the drains."
		_:
			headline = "Albie was overrun... he regrows." if albie else "The garden was overrun... the Hearts are regrowing."
	var kills: Dictionary = r["kills"]
	var kill_parts: PackedStringArray = []
	for type_id: String in kills.keys():
		kill_parts.append("%d %s" % [int(kills[type_id]), String(Vermin.type_data(type_id).get("name", type_id))])
	var kill_text: String = ", ".join(kill_parts) if not kill_parts.is_empty() else "none"
	# Albie mode, no nests left: the Rat King is climbing out right now, so the report
	# would cover the boss fight. One feed line instead (the rewards are already paid).
	if albie and _director.nests_left() == 0:
		GardenNetwork.log_event("Surge %d over: +%d Biomass, +%d XP." % [int(r["surge"]),
			int(r["reward_biomass"]) + int(r["absorbed_biomass"]), int(r["reward_xp"])], Color(0.85, 0.9, 0.7))
		return
	var lines: PackedStringArray = [
		("Surge %d · %d waves" if albie else "Minor surge %d · %d waves") % [int(r["surge"]), int(r["waves"])],
		headline,
		"",
		"Defeated: %s" % kill_text,
		"Flesh & blood absorbed: +%d Biomass" % int(r["absorbed_biomass"]),
		"",
		("Rewards (guaranteed): +%d Biomass · +%d Nature · +%d Will XP" % [
			int(r["reward_biomass"]), int(r["reward_energy"]), int(r["reward_xp"])]) if Scope.on("nature_energy")
			else ("Rewards (guaranteed): +%d Biomass · +%d XP" % [int(r["reward_biomass"]), int(r["reward_xp"])]),
	]
	var mats: Dictionary = r.get("materials", {})
	var mat_parts: PackedStringArray = []
	for mid: String in mats.keys():
		mat_parts.append("%s ×%d" % [(PlantLab.catalog.materials[mid] as MaterialData).display_name, int(mats[mid])])
	if not mat_parts.is_empty() and Scope.on("surge_materials"):
		lines.append("Materials: " + ", ".join(mat_parts))
	if String(r.get("part", "")) != "" and Scope.on("surge_materials"):
		lines.append("Graft part: %s" % (PlantLab.catalog.parts[String(r["part"])] as GraftPartData).display_name)
	if String(r.get("new_seed", "")) != "":
		var seed_id: String = String(r["new_seed"])
		var form: UnitFormData = PlantLab.catalog.forms.get(seed_id)
		lines.append("New seed: %s (F%d)" % [form.display_name if form != null else seed_id, Planting.SEEDS.find(seed_id) + 1])
	if int(r.get("catchup", 0)) > 0:
		lines.append("Second wind: +%d Biomass (a nest is still standing)" % int(r["catchup"]))
	lines.append(("Buds: +%d battle XP each" if albie else "Garden plants: +%d battle XP each · cocoons opened") % PlantLab.PLANT_XP_PER_SURGE)
	if int(r["plants_lost"]) > 0:
		lines.append(("Plants lost: %d (lines saved: regrow at a Root Nursery)" if Scope.on("root_nursery_window")
			else ("Buds eaten: %d" if albie else "Plants lost: %d")) % int(r["plants_lost"]))
	if int(r["roots_severed"]) > 0:
		lines.append("Roots severed: %d (repair in Garden Edit, tool 3)" % int(r["roots_severed"]))
	if int(r["hearts_revived"]) > 0:
		lines.append("Hearts regrown: %d (at %d%% health)" % [int(r["hearts_revived"]),
			roundi(GardenNetwork.economy.heart_revive_fraction * 100.0)])
	if int(r["will_knockdowns"]) > 0:
		lines.append("Will was knocked down %d×" % int(r["will_knockdowns"]))
	if int(r["ready_in_storage"]) > 0:
		lines.append("Ready in Storage: %d new plant(s) — deploy with 1-8" % int(r["ready_in_storage"]))
	_report_body.text = "\n".join(lines)
	if not _report_holder.visible:
		_report_holder.visible = true
		UIState.push_menu()


func _close_report() -> void:
	if _report_holder.visible:
		_report_holder.visible = false
		UIState.pop_menu()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _style(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.09, 0.92)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(color: Color, width: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 18)
	bar.show_percentage = false
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.2, 0.2, 0.2)
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	return bar


static func _clock(seconds: float) -> String:
	var s: int = maxi(0, ceili(seconds))
	return "%d:%02d" % [floori(s / 60.0), s % 60]
