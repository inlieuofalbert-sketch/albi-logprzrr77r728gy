extends CanvasLayer
## Garden window (Stage 3 v2.0 / Stage 4). Press L to open/close.
## Tabs: Hub, Root Nursery, Roster, Graft, Evolve, Mutate, Codex (Stage 3 §0 order).
## The development tabs' content lives in GardenDevTabs (garden_dev_tabs.gd).
##
## ROOT NURSERY tab:
## Left: strains (locked → unlock card; unlocked → unit forms).
## Middle: selected form, saved templates (max 3 per form), grow cost/time, Queue.
## Right: the selected Nursery's queue (progress, cancel with refund shown) + storage.
## ROSTER tab: every grown unit (in the garden / in storage) with status, Store
## button, and the surge loadout (slots 3 → 8 by Will's level).
## Strain Configuration is a MANDATORY modal: Esc/close can't dismiss it; it stays
## until the player confirms (or, when editing, presses "Keep current traits").
## Placeholder UI styling until the UI art from the Stage 4 asset list exists.

const WINDOW_SIZE: Vector2 = Vector2(1440, 800)
const TITLE_SIZE: int = 30
const TEXT_SIZE: int = 19
const SMALL_SIZE: int = 16
const TAB_NAMES: PackedStringArray = ["Hub", "Root Nursery", "Roster", "Graft", "Evolve", "Mutate", "Codex"]
enum { PAGE_HUB, PAGE_NURSERY, PAGE_ROSTER, PAGE_GRAFT, PAGE_EVOLVE, PAGE_MUTATE, PAGE_CODEX }

var _open: bool = false
var _page: int = 0   # index into TAB_NAMES
var _roster_filter: String = "all"
var _nursery_uid: int = 0
var _form_id: String = ""

# Strain Configuration modal state
var _modal_open: bool = false
var _modal_form_id: String = ""
var _modal_edit_index: int = -1   # -1 = new template
var _modal_checks: Dictionary = {}   # trait_id -> CheckBox

var _dim: ColorRect
var _window: PanelContainer
var _nursery_select: OptionButton
var _nursery_status: Label
var _strain_box: VBoxContainer
var _detail_box: VBoxContainer
var _queue_box: VBoxContainer
var _queue_bars: Array = []   # ProgressBar per queue row, refreshed every frame
var _footer: Label
var _tab_buttons: Array = []
var _nursery_page: Control
var _roster_page: VBoxContainer
var _nursery_header: Array = []   # Controls only shown on the Root Nursery tab
var _dev_pages: Dictionary = {}   # page index (Hub, Graft..Codex) -> VBoxContainer
var _dev: GardenDevTabs

var _modal_dim: ColorRect
var _modal_panel: PanelContainer
var _modal_title: Label
var _modal_name: LineEdit
var _modal_traits: VBoxContainer
var _modal_count: Label
var _modal_confirm: Button
var _modal_keep: Button


func _ready() -> void:
	layer = 20
	_dev = GardenDevTabs.new(_rebuild)
	_build_window()
	_build_modal()
	_dim.visible = false
	_window.visible = false
	_modal_dim.visible = false
	PlantLab.lab_changed.connect(_on_data_changed)
	GardenNetwork.resources_changed.connect(_on_resources_changed)
	GardenNetwork.network_changed.connect(_on_data_changed)
	PlayerProgress.progress_changed.connect(_on_data_changed)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if not Scope.on("root_nursery_window") and not _open:
		return   # Parked (scope freeze): L does nothing.
	if _modal_open:
		if key.physical_keycode == KEY_ESCAPE or key.physical_keycode == KEY_L:
			get_viewport().set_input_as_handled()  # Mandatory: can't be dismissed.
			_flash(_modal_count)
		return
	if key.physical_keycode == KEY_L:
		if _open or UIState.menus_open == 0:
			_set_open(not _open)
			get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_ESCAPE and _open:
		_set_open(false)
		get_viewport().set_input_as_handled()
	elif _open and key.physical_keycode == KEY_TAB:
		_set_page((_page + 1) % TAB_NAMES.size())
		get_viewport().set_input_as_handled()
	elif _open and _page == PAGE_NURSERY and (key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_KP_ENTER):
		_on_queue_pressed()
		get_viewport().set_input_as_handled()


var _tick: float = 0.0


func _process(delta: float) -> void:
	if not _open:
		return
	# Mutate tab shows a live countdown: redraw it once a second.
	var live: bool = _page == PAGE_HUB or (_page == PAGE_MUTATE and not PlantLab.pending_mutations.is_empty())
	if live and not _modal_open:
		_tick += delta
		if _tick >= 1.0:
			_tick = 0.0
			_rebuild()
	var queue: Array = PlantLab.get_queue(_nursery_uid)
	for i: int in mini(queue.size(), _queue_bars.size()):
		var item: Dictionary = queue[i]
		var bar: ProgressBar = _queue_bars[i]
		bar.value = 100.0 * (1.0 - float(item["remaining"]) / maxf(0.01, float(item["total"])))


# ---------------------------------------------------------------------------
# Open / close & refresh
# ---------------------------------------------------------------------------

func _set_open(value: bool) -> void:
	if value == _open:
		return
	_open = value
	_dim.visible = value
	_window.visible = value
	if value:
		UIState.push_menu()
		if not PlantLab.nurseries.has(_nursery_uid):
			_nursery_uid = PlantLab.nurseries.keys()[0] if not PlantLab.nurseries.is_empty() else 0
		_rebuild()
	else:
		UIState.pop_menu()


func _on_data_changed() -> void:
	if _open and not _modal_open:
		_rebuild()


func _on_resources_changed(_b: int, _e: float) -> void:
	if _open and not _modal_open:
		if _page == PAGE_NURSERY:
			_rebuild_detail()
		_rebuild_footer()


func _rebuild() -> void:
	for i: int in _tab_buttons.size():
		(_tab_buttons[i] as Button).button_pressed = i == _page
	_nursery_page.visible = _page == PAGE_NURSERY
	(_roster_page.get_meta("scroll") as Control).visible = _page == PAGE_ROSTER
	for i: int in _dev_pages.keys():
		((_dev_pages[i] as Control).get_meta("scroll") as Control).visible = _page == i
	for c: Control in _nursery_header:
		c.visible = _page == PAGE_NURSERY
	match _page:
		PAGE_NURSERY:
			_rebuild_nursery_select()
			_rebuild_strains()
			_rebuild_detail()
			_rebuild_queue()
		PAGE_ROSTER:
			_rebuild_roster()
		_:
			var page: VBoxContainer = _dev_pages[_page]
			_clear(page)
			match _page:
				PAGE_HUB: _dev.build_hub(page)
				PAGE_GRAFT: _dev.build_graft(page)
				PAGE_EVOLVE: _dev.build_evolve(page)
				PAGE_MUTATE: _dev.build_mutate(page)
				PAGE_CODEX: _dev.build_codex(page)
	_rebuild_footer()


## Opens the window on a tab (the Grove Heart menu's Mutate / Graft buttons).
func open_page(page: int) -> void:
	_page = clampi(page, 0, TAB_NAMES.size() - 1)
	if _open:
		_rebuild()
	else:
		_set_open(true)


func _set_page(page: int) -> void:
	_page = page
	_rebuild()


func _rebuild_nursery_select() -> void:
	_nursery_select.clear()
	var index: int = 0
	var selected: int = -1
	for uid: int in PlantLab.nurseries.keys():
		var paused: bool = PlantLab.is_nursery_paused(uid)
		_nursery_select.add_item(("⏸ " if paused else "● ") + String(PlantLab.nurseries[uid]["name"]), uid)
		if uid == _nursery_uid:
			selected = index
		index += 1
	if selected >= 0:
		_nursery_select.select(selected)
	if PlantLab.nurseries.is_empty():
		_nursery_status.text = "No Root Nursery yet: build one in Garden Edit (E → 5)."
		_nursery_status.modulate = Color(1.0, 0.75, 0.3)
	elif PlantLab.is_nursery_paused(_nursery_uid):
		_nursery_status.text = "⏸ Not connected to a Heart: production paused (progress kept). Repair or reroute roots."
		_nursery_status.modulate = Color(1.0, 0.75, 0.3)
	else:
		_nursery_status.text = "● Connected"
		_nursery_status.modulate = Color(0.6, 1.0, 0.6)


func _rebuild_strains() -> void:
	_clear(_strain_box)
	_strain_box.add_child(_label("STRAINS", TEXT_SIZE, Color(0.85, 0.95, 0.8)))
	for strain_id: String in PlantLab.catalog.strain_order:
		var strain: StrainData = PlantLab.catalog.strains[strain_id]
		if PlantLab.is_unlocked(strain_id):
			_strain_box.add_child(_label("✓ " + strain.display_name, TEXT_SIZE))
			for form_id: String in strain.unit_form_ids:
				var form: UnitFormData = PlantLab.catalog.forms[form_id]
				var b := Button.new()
				b.text = "    " + form.display_name
				b.toggle_mode = true
				b.button_pressed = form_id == _form_id
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.add_theme_font_size_override("font_size", TEXT_SIZE)
				b.pressed.connect(_select_form.bind(form_id))
				_strain_box.add_child(b)
		else:
			_strain_box.add_child(_unlock_card(strain))
		_strain_box.add_child(HSeparator.new())


func _unlock_card(strain: StrainData) -> Control:
	var econ: EconomyConfig = GardenNetwork.economy
	var material: MaterialData = PlantLab.catalog.materials[strain.unlock_material_id]
	var have: int = PlantLab.material_count(strain.unlock_material_id)
	var forms: PackedStringArray = PackedStringArray()
	for form_id: String in strain.unit_form_ids:
		forms.append((PlantLab.catalog.forms[form_id] as UnitFormData).display_name)
	var box := VBoxContainer.new()
	box.add_child(_label("🔒 " + strain.display_name, TEXT_SIZE, Color(0.8, 0.8, 0.8)))
	box.add_child(_label("Needs %s ×1 (%s)  %s have %d" % [material.display_name, material.source_text,
		"✓" if have > 0 else "✕", have], SMALL_SIZE))
	box.add_child(_label("Unlocks: " + ", ".join(forms), SMALL_SIZE))
	box.add_child(_label("Cost: %d Biomass + %d Nature (one time). The material is never needed again." % [
		econ.strain_unlock_biomass, econ.strain_unlock_energy], SMALL_SIZE))
	var reason: String = PlantLab.unlock_reason(strain.id)
	var b := Button.new()
	b.text = "Unlock" if reason == "" else "Unlock  (" + reason + ")"
	b.disabled = reason != ""
	b.tooltip_text = reason
	b.add_theme_font_size_override("font_size", TEXT_SIZE)
	b.pressed.connect(_on_unlock_pressed.bind(strain.id))
	box.add_child(b)
	return box


func _rebuild_detail() -> void:
	_clear(_detail_box)
	var form: UnitFormData = PlantLab.catalog.forms.get(_form_id)
	if form == null:
		_detail_box.add_child(_label("Pick an unlocked unit form on the left.", TEXT_SIZE, Color(0.8, 0.8, 0.8)))
		return
	var strain: StrainData = PlantLab.catalog.strains[form.strain_id]
	_detail_box.add_child(_label(form.display_name.to_upper(), TITLE_SIZE))
	_detail_box.add_child(_label("%s · %s" % [strain.display_name, form.role], SMALL_SIZE))
	_detail_box.add_child(_label("Look: " + form.visual_tells, SMALL_SIZE, Color(0.8, 0.85, 0.8)))
	_detail_box.add_child(HSeparator.new())

	# Templates (max 3 per form)
	var econ: EconomyConfig = GardenNetwork.economy
	var list: Array = PlantLab.get_templates(_form_id)
	_detail_box.add_child(_label("TEMPLATES (%d/%d)" % [list.size(), econ.templates_per_unit_form_max], TEXT_SIZE))
	var row := HBoxContainer.new()
	var active_index: int = int(PlantLab.active_template.get(_form_id, 0))
	for i: int in list.size():
		var chip := Button.new()
		chip.text = String((list[i] as Dictionary)["name"])
		chip.toggle_mode = true
		chip.button_pressed = i == active_index
		chip.add_theme_font_size_override("font_size", TEXT_SIZE)
		chip.pressed.connect(PlantLab.set_active_template.bind(_form_id, i))
		row.add_child(chip)
	if list.size() < econ.templates_per_unit_form_max:
		var new_chip := Button.new()
		new_chip.text = "+ New template"
		new_chip.add_theme_font_size_override("font_size", TEXT_SIZE)
		new_chip.pressed.connect(_open_modal.bind(_form_id, -1))
		row.add_child(new_chip)
	_detail_box.add_child(row)

	var template: Dictionary = PlantLab.get_active_template(_form_id)
	if template.is_empty():
		_detail_box.add_child(_label("No template yet: configure this strain before growing.", SMALL_SIZE, Color(1.0, 0.75, 0.3)))
	else:
		var names: PackedStringArray = PackedStringArray()
		for t: String in template["traits"]:
			names.append("[Template] " + (PlantLab.catalog.traits[t] as TraitData).display_name)
		_detail_box.add_child(_label("Traits %d/4: %s" % [names.size(), "  ".join(names)], SMALL_SIZE))
		var edit := Button.new()
		edit.text = "Configure Strain… (edit \"%s\", free)" % template["name"]
		edit.add_theme_font_size_override("font_size", TEXT_SIZE)
		edit.pressed.connect(_open_modal.bind(_form_id, active_index))
		_detail_box.add_child(edit)
	_detail_box.add_child(HSeparator.new())

	# Cost, time, queue
	_detail_box.add_child(_label("GROW COST  %d Biomass + %d Nature per unit" % [form.grow_biomass, form.grow_energy], TEXT_SIZE))
	_detail_box.add_child(_label("TIME  Ready in %d:%02d of play  ·  starts as a Seedling" % [
		floori(form.grow_seconds / 60.0), int(form.grow_seconds) % 60], SMALL_SIZE))
	_detail_box.add_child(_label("OUTPUT  Beside the Nursery on free creep, otherwise storage", SMALL_SIZE))
	var reason: String = PlantLab.queue_reason(_nursery_uid, _form_id)
	var queue_button := Button.new()
	queue_button.text = "QUEUE 1 UNIT  (Enter)" if reason == "" else reason
	queue_button.disabled = reason != ""
	queue_button.tooltip_text = reason
	queue_button.add_theme_font_size_override("font_size", TEXT_SIZE + 2)
	queue_button.pressed.connect(_on_queue_pressed)
	_detail_box.add_child(queue_button)


func _rebuild_queue() -> void:
	_clear(_queue_box)
	_queue_bars.clear()
	var econ: EconomyConfig = GardenNetwork.economy
	var queue: Array = PlantLab.get_queue(_nursery_uid)
	_queue_box.add_child(_label("QUEUE (%d/%d)" % [queue.size(), econ.nursery_queue_max], TEXT_SIZE))
	for i: int in queue.size():
		var item: Dictionary = queue[i]
		var form: UnitFormData = PlantLab.catalog.forms[String(item["form_id"])]
		var row := VBoxContainer.new()
		row.add_child(_label("%d. %s \"%s\"%s" % [i + 1, form.display_name, item["template_name"],
			"" if i == 0 else "  (waiting)"], SMALL_SIZE))
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 16)
		bar.show_percentage = false
		row.add_child(bar)
		_queue_bars.append(bar)
		var refund: Vector2i = PlantLab.refund_for(item)
		var cancel := Button.new()
		cancel.text = "Cancel (refund %d Biomass + %d Nature)" % [refund.x, refund.y]
		cancel.add_theme_font_size_override("font_size", SMALL_SIZE)
		cancel.pressed.connect(_on_cancel_pressed.bind(i))
		row.add_child(cancel)
		_queue_box.add_child(row)
	for _i: int in econ.nursery_queue_max - queue.size():
		_queue_box.add_child(_label("[ empty ]", SMALL_SIZE, Color(0.6, 0.6, 0.6)))
	_queue_box.add_child(HSeparator.new())
	_queue_box.add_child(_label("In the garden: %d units   ·   Storage: %d units" % [
		PlantLab.count_placed(), PlantLab.storage.size()], SMALL_SIZE))
	# Saved lines (plants lost in surges): flat-cost regrow → Seedling, same traits.
	if not PlantLab.saved_lines.is_empty():
		_queue_box.add_child(HSeparator.new())
		var econ_r: EconomyConfig = GardenNetwork.economy
		_queue_box.add_child(_label("SAVED LINES (lost plants)", TEXT_SIZE))
		var reason: String = PlantLab.regrow_reason(_nursery_uid)
		for i: int in PlantLab.saved_lines.size():
			var line: Dictionary = PlantLab.saved_lines[i]
			var lform: UnitFormData = PlantLab.catalog.forms[String(line["form_id"])]
			var regrow := Button.new()
			regrow.text = "Regrow %s \"%s\" (%d Biomass + %d Nature)" % [lform.display_name,
				line["template_name"], econ_r.regrow_biomass, econ_r.regrow_energy]
			regrow.add_theme_font_size_override("font_size", SMALL_SIZE)
			regrow.disabled = reason != ""
			regrow.tooltip_text = reason if reason != "" else "Comes back as a Seedling, Lv 1, with its strain traits."
			regrow.pressed.connect(func() -> void: PlantLab.regrow_line(_nursery_uid, i))
			_queue_box.add_child(regrow)


func _rebuild_roster() -> void:
	_clear(_roster_page)

	# --- Loadout -----------------------------------------------------------
	var slots: int = PlayerProgress.loadout_slots()
	var next_level: int = PlayerProgress.next_slot_level()
	_roster_page.add_child(_label("SURGE LOADOUT  %d/%d slots  ·  Will Lv %d%s" % [
		PlantLab.loadout.size(), slots, PlayerProgress.level,
		"" if next_level == 0 else "  ·  next slot at Lv %d" % next_level], TEXT_SIZE))
	_roster_page.add_child(_label("Placement slots for surges (keys 1–8): not a limit on plants owned or grown.", SMALL_SIZE, Color(0.8, 0.85, 0.8)))
	var slot_row := HBoxContainer.new()
	for i: int in PlantLab.loadout.size():
		var entry: Dictionary = PlantLab.loadout[i]
		var form: UnitFormData = PlantLab.catalog.forms[String(entry["form_id"])]
		var b := Button.new()
		b.text = "[%d] %s \"%s\" ×%d  ✕" % [i + 1, form.display_name, entry["template_name"],
			PlantLab.ready_count(entry["form_id"], entry["template_name"])]
		b.tooltip_text = "Remove from loadout"
		b.add_theme_font_size_override("font_size", SMALL_SIZE)
		b.pressed.connect(PlantLab.remove_from_loadout.bind(i))
		slot_row.add_child(b)
	if PlantLab.loadout.is_empty():
		slot_row.add_child(_label("(empty: add templates below)", SMALL_SIZE, Color(0.7, 0.7, 0.7), false))
	_roster_page.add_child(slot_row)

	_roster_page.add_child(_label("Add a template to the loadout:", SMALL_SIZE))
	var add_row := HFlowContainer.new()
	var any_template: bool = false
	for strain_id: String in PlantLab.catalog.strain_order:
		if not PlantLab.is_unlocked(strain_id):
			continue
		for form_id: String in (PlantLab.catalog.strains[strain_id] as StrainData).unit_form_ids:
			var form: UnitFormData = PlantLab.catalog.forms[form_id]
			for t: Dictionary in PlantLab.get_templates(form_id):
				any_template = true
				var reason: String = PlantLab.loadout_reason(form_id, String(t["name"]))
				var add := Button.new()
				add.text = "+ %s \"%s\"" % [form.display_name, t["name"]]
				add.disabled = reason != ""
				add.tooltip_text = reason
				add.add_theme_font_size_override("font_size", SMALL_SIZE)
				add.pressed.connect(PlantLab.add_to_loadout.bind(form_id, String(t["name"])))
				add_row.add_child(add)
	if not any_template:
		add_row.add_child(_label("No templates yet: unlock and configure a strain in the Root Nursery tab.", SMALL_SIZE, Color(0.7, 0.7, 0.7), false))
	_roster_page.add_child(add_row)
	_roster_page.add_child(HSeparator.new())

	# --- Units -------------------------------------------------------------
	var filter_row := HBoxContainer.new()
	filter_row.add_child(_label("UNITS   ", TEXT_SIZE, Color.WHITE, false))
	var filters: Array = [["all", "All"], ["garden", "In garden"], ["storage", "Storage"], ["weak", "Weakened"], ["inactive", "Inactive"]]
	for f: Array in filters:
		var fb := Button.new()
		fb.text = f[1]
		fb.toggle_mode = true
		fb.button_pressed = _roster_filter == f[0]
		fb.add_theme_font_size_override("font_size", SMALL_SIZE)
		fb.pressed.connect(_set_roster_filter.bind(String(f[0])))
		filter_row.add_child(fb)
	_roster_page.add_child(filter_row)

	var shown: int = 0
	var status_text: PackedStringArray = ["● connected", "◐ weakened (backup)", "✕ inactive"]
	for uid: int in PlantLab.placed.keys():
		var status: int = GardenNetwork.get_status(uid)
		if _roster_filter == "storage" or (_roster_filter == "weak" and status != GardenNetwork.Status.BACKUP) \
				or (_roster_filter == "inactive" and status != GardenNetwork.Status.INACTIVE):
			continue
		var plant: Dictionary = PlantLab.placed[uid]
		var row := HBoxContainer.new()
		row.add_child(_label("%s  ·  In garden  ·  %s" % [_plant_title(plant), status_text[status]], SMALL_SIZE, Color.WHITE, false))
		var store := Button.new()
		store.text = "Move to storage"
		store.add_theme_font_size_override("font_size", SMALL_SIZE)
		store.pressed.connect(PlantLab.store_plant.bind(uid))
		row.add_child(store)
		_roster_page.add_child(row)
		shown += 1
	if _roster_filter == "all" or _roster_filter == "storage":
		var groups: Dictionary = {}
		for plant: Dictionary in PlantLab.storage:
			var key: String = _plant_title(plant)
			groups[key] = int(groups.get(key, 0)) + 1
		for key: String in groups.keys():
			_roster_page.add_child(_label("%s  ·  Storage ×%d" % [key, groups[key]], SMALL_SIZE))
			shown += 1
	if shown == 0:
		_roster_page.add_child(_label("No units match this filter.", SMALL_SIZE, Color(0.7, 0.7, 0.7)))


func _set_roster_filter(filter: String) -> void:
	_roster_filter = filter
	_rebuild()


func _plant_title(plant: Dictionary) -> String:
	var form: UnitFormData = PlantLab.catalog.forms.get(String(plant["form_id"]))
	var names: PackedStringArray = PackedStringArray()
	for t: String in plant["traits"]:
		names.append((PlantLab.catalog.traits[t] as TraitData).display_name)
	return "%s \"%s\" · %s Lv %d · %s" % [form.display_name if form != null else "?", plant["template_name"],
		plant["stage"], int(plant["level"]), ", ".join(names)]


func _rebuild_footer() -> void:
	_footer.text = "Biomass %d   Nature %d   ·   L / Esc close   ·   Materials: %s" % [
		GardenNetwork.biomass, int(GardenNetwork.energy), _materials_text()]


func _materials_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: String in PlantLab.catalog.materials.keys():
		parts.append("%s ×%d" % [(PlantLab.catalog.materials[id] as MaterialData).display_name, PlantLab.material_count(id)])
	return ", ".join(parts)


# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _select_form(form_id: String) -> void:
	_form_id = form_id
	_rebuild()


func _on_unlock_pressed(strain_id: String) -> void:
	if not PlantLab.unlock_strain(strain_id):
		return
	var strain: StrainData = PlantLab.catalog.strains[strain_id]
	_form_id = strain.unit_form_ids[0]
	_rebuild()
	_open_modal(_form_id, -1)  # Mandatory first template right after unlocking.


func _on_queue_pressed() -> void:
	PlantLab.queue_unit(_nursery_uid, _form_id)


func _on_cancel_pressed(index: int) -> void:
	PlantLab.cancel_queue_item(_nursery_uid, index)


func _on_nursery_selected(index: int) -> void:
	_nursery_uid = _nursery_select.get_item_id(index)
	_rebuild()


# ---------------------------------------------------------------------------
# Strain Configuration modal (mandatory)
# ---------------------------------------------------------------------------

func _open_modal(form_id: String, edit_index: int) -> void:
	_modal_open = true
	_modal_form_id = form_id
	_modal_edit_index = edit_index
	var form: UnitFormData = PlantLab.catalog.forms[form_id]
	var strain: StrainData = PlantLab.catalog.strains[form.strain_id]
	_modal_title.text = "CONFIGURE STRAIN · %s → %s" % [strain.display_name, form.display_name]

	var current: PackedStringArray = PackedStringArray()
	var list: Array = PlantLab.get_templates(form_id)
	if edit_index >= 0 and edit_index < list.size():
		current = (list[edit_index] as Dictionary)["traits"]
		_modal_name.text = String((list[edit_index] as Dictionary)["name"])
	else:
		_modal_name.text = "Template %d" % (list.size() + 1)

	_clear(_modal_traits)
	_modal_checks.clear()
	for trait_id: String in PlantLab.available_trait_ids(form_id):
		var t: TraitData = PlantLab.catalog.traits[trait_id]
		var applies: bool = PlantLab.catalog.trait_applies(trait_id, form_id)
		var check := CheckBox.new()
		check.add_theme_font_size_override("font_size", TEXT_SIZE)
		check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if applies:
			check.text = "%s%s: %s   (look: %s)" % ["★ " if PlantLab.is_mutation_trait(trait_id) else "",
				t.display_name, t.description, t.visual_tell]
		else:
			check.text = "%s: no effect on this form" % t.display_name
			check.disabled = true
		check.button_pressed = applies and current.has(trait_id)
		check.toggled.connect(_on_trait_toggled.bind(trait_id))
		_modal_traits.add_child(check)
		_modal_checks[trait_id] = check

	_modal_keep.visible = edit_index >= 0
	_modal_dim.visible = true
	UIState.push_menu()
	_update_modal_count()


func _close_modal() -> void:
	_modal_open = false
	_modal_dim.visible = false
	UIState.pop_menu()
	_rebuild()


func _selected_traits() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for trait_id: String in _modal_checks.keys():
		if (_modal_checks[trait_id] as CheckBox).button_pressed:
			ids.append(trait_id)
	return ids


func _on_trait_toggled(pressed: bool, trait_id: String) -> void:
	if pressed and _selected_traits().size() > GardenNetwork.economy.trait_cap:
		(_modal_checks[trait_id] as CheckBox).set_pressed_no_signal(false)
		_modal_count.text = "Max %d traits: deselect one first" % GardenNetwork.economy.trait_cap
		_flash(_modal_count)
		return
	_update_modal_count()


func _update_modal_count() -> void:
	var count: int = _selected_traits().size()
	_modal_count.text = "Selected %d/%d  ·  Applies to FUTURE units of this template only" % [
		count, GardenNetwork.economy.trait_cap]
	var reason: String = PlantLab.template_reason(_modal_form_id, _selected_traits(), _modal_edit_index)
	_modal_confirm.disabled = reason != ""
	_modal_confirm.tooltip_text = reason
	_modal_confirm.text = "CONFIRM TEMPLATE" if reason == "" else "CONFIRM TEMPLATE  (" + reason + ")"


func _on_modal_confirm() -> void:
	if PlantLab.save_template(_modal_form_id, _modal_name.text, _selected_traits(), _modal_edit_index):
		_close_modal()


func _on_modal_keep() -> void:
	_close_modal()  # Editing only: keeping the current traits counts as confirming.


# ---------------------------------------------------------------------------
# Building the UI (placeholder styling)
# ---------------------------------------------------------------------------

func _build_window() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.5)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP  # Blocks clicks to the world.
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)

	_window = PanelContainer.new()
	_window.custom_minimum_size = WINDOW_SIZE
	_window.add_theme_stylebox_override("panel", _panel_style())
	_center_holder(self).add_child(_window)

	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	_window.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_label("GARDEN", TITLE_SIZE, Color.WHITE, false))
	for i: int in TAB_NAMES.size():
		var tab := Button.new()
		tab.text = TAB_NAMES[i]
		tab.toggle_mode = true
		tab.add_theme_font_size_override("font_size", TEXT_SIZE)
		tab.pressed.connect(_set_page.bind(i))
		header.add_child(tab)
		_tab_buttons.append(tab)
	header.add_child(VSeparator.new())
	_nursery_select = OptionButton.new()
	_nursery_select.add_theme_font_size_override("font_size", TEXT_SIZE)
	_nursery_select.item_selected.connect(_on_nursery_selected)
	header.add_child(_nursery_select)
	_nursery_status = _label("", SMALL_SIZE)
	_nursery_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_nursery_status)
	_nursery_header = [_nursery_select, _nursery_status]
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close := Button.new()
	close.text = "Close (L / Esc) · Tab: next tab"
	close.pressed.connect(_set_open.bind(false))
	header.add_child(close)
	root.add_child(header)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)
	_nursery_page = body
	_strain_box = _column(body, 380)
	_detail_box = _column(body, 0)
	_queue_box = _column(body, 380)

	var roster_scroll := ScrollContainer.new()
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(roster_scroll)
	_roster_page = VBoxContainer.new()
	_roster_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_page.add_theme_constant_override("separation", 6)
	roster_scroll.add_child(_roster_page)
	_roster_page.set_meta("scroll", roster_scroll)

	for i: int in [PAGE_HUB, PAGE_GRAFT, PAGE_EVOLVE, PAGE_MUTATE, PAGE_CODEX]:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		root.add_child(scroll)
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 6)
		scroll.add_child(page)
		page.set_meta("scroll", scroll)
		_dev_pages[i] = page

	_footer = _label("", SMALL_SIZE, Color(0.85, 0.85, 0.85))
	root.add_child(_footer)


func _build_modal() -> void:
	_modal_dim = ColorRect.new()
	_modal_dim.color = Color(0, 0, 0, 0.6)
	_modal_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_modal_dim)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1100, 0)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.55, 0.85, 0.45)))
	_center_holder(_modal_dim).add_child(panel)
	_modal_panel = panel

	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	_modal_title = _label("", TITLE_SIZE - 4)
	box.add_child(_modal_title)
	box.add_child(_label("This panel must be confirmed before anything can be grown.", SMALL_SIZE, Color(1.0, 0.85, 0.5)))
	var name_row := HBoxContainer.new()
	name_row.add_child(_label("Template name:", TEXT_SIZE, Color.WHITE, false))
	_modal_name = LineEdit.new()
	_modal_name.custom_minimum_size = Vector2(320, 0)
	_modal_name.max_length = 24
	_modal_name.add_theme_font_size_override("font_size", TEXT_SIZE)
	name_row.add_child(_modal_name)
	box.add_child(name_row)
	box.add_child(_label("AVAILABLE TRAITS (pick 1–4)", TEXT_SIZE))
	_modal_traits = VBoxContainer.new()
	box.add_child(_modal_traits)
	_modal_count = _label("", SMALL_SIZE)
	box.add_child(_modal_count)

	var buttons := HBoxContainer.new()
	_modal_confirm = Button.new()
	_modal_confirm.add_theme_font_size_override("font_size", TEXT_SIZE + 2)
	_modal_confirm.pressed.connect(_on_modal_confirm)
	buttons.add_child(_modal_confirm)
	_modal_keep = Button.new()
	_modal_keep.text = "Keep current traits"
	_modal_keep.add_theme_font_size_override("font_size", TEXT_SIZE)
	_modal_keep.pressed.connect(_on_modal_keep)
	buttons.add_child(_modal_keep)
	box.add_child(buttons)


## Full-screen CenterContainer that keeps its child centred, even while wrapped
## text is still settling its size (code-built panels need this).
func _center_holder(parent: Node) -> CenterContainer:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return holder


## Opaque placeholder panel style (until the Stage 4 UI art exists).
func _panel_style(border: Color = Color(0.35, 0.55, 0.3)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.09, 0.97)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	return sb


func _column(parent: Control, min_width: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(min_width, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if min_width <= 0.0:
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	return col


## Wrapping labels are for column text; titles/inline labels pass wrap_text = false
## (a wrapping label inside an HBox would collapse to zero width).
func _label(text: String, size: int, color: Color = Color.WHITE, wrap_text: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	if wrap_text:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _flash(control: CanvasItem) -> void:
	var tween: Tween = create_tween()
	control.modulate = Color(1.0, 0.4, 0.4)
	tween.tween_property(control, "modulate", Color.WHITE, 0.5)
