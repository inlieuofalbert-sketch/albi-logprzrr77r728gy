class_name GardenDevTabs
extends RefCounted
## Content for the Garden window's development tabs (Stage 3 §3–§5, Stage 4):
##   GRAFT  — one part on an individual plant; compatibility shown up front, no failure.
##   EVOLVE — Seedling → Mature → Evolved from battle XP; stats only; cocoon opens after the next surge.
##   MUTATE — strain-level, known mutation + material; future units only; 2:00 play time.
##   CODEX  — strains, unit forms, traits, mutations (hints until seen), materials, parts.
## Every disabled button says why (tooltip + reason line). Placeholder styling.

const TEXT: int = 19
const SMALL: int = 16
const DIM: Color = Color(0.7, 0.72, 0.7)
const GOOD: Color = Color(0.6, 1.0, 0.6)
const BAD: Color = Color(1.0, 0.55, 0.5)

var _rebuild: Callable      # Asks the window to redraw (selection changes don't emit lab_changed).
var graft_host: Dictionary = {}
var graft_part: String = ""
var evolve_sel: Dictionary = {}
var mutate_strain: String = "cactus"
var codex_cat: String = "Strains"


func _init(rebuild: Callable) -> void:
	_rebuild = rebuild


# ---------------------------------------------------------------------------
# HUB — the garden at a glance (read-only; refreshes once a second)
# ---------------------------------------------------------------------------

func build_hub(page: VBoxContainer) -> void:
	var lab := PlantLab
	var net := GardenNetwork
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	page.add_child(cols)
	var left: VBoxContainer = _col(cols, 440)
	var mid: VBoxContainer = _col(cols, 440)
	var right: VBoxContainer = _col(cols, 440)

	# --- Left: resources, Hearts, Will, next surge
	var income: float = net.get_energy_rate_per_min()
	var upkeep: float = net.get_upkeep_per_min()
	left.add_child(_label("RESOURCES", TEXT))
	left.add_child(_label("Biomass %d · Nature %d (%+.1f/min)" % [net.biomass, int(net.energy), income - upkeep], SMALL))
	left.add_child(_label("%s: %d sunlit ivy × +%.0f = +%.0f/min · upkeep -%.1f/min" % [
		"☀ Day" if net.is_day else "🌙 Night", net.get_connected_ivy_count(), net.get_rate_per_endpoint(), income, upkeep], SMALL, DIM))
	left.add_child(_label("HEARTS", TEXT))
	var h_index: int = 0
	for h: int in net.get_heart_uids():
		h_index += 1
		var hp: float = net.get_heart_hp(h)
		var mx: float = net.get_heart_max_hp(h)
		left.add_child(_label("Heart %d  %d / %d  %s" % [h_index, ceili(hp), int(mx),
			"●" if net.is_heart_alive(h) else "✕ regrowing after the surge"], SMALL,
			GOOD if hp >= mx * 0.5 else (BAD if hp <= 0.0 else Color(1.0, 0.8, 0.4))))
	left.add_child(_label("WILL", TEXT))
	left.add_child(_label("Lv %d · HP %d/%d · SP %d/%d · XP %d/%d · loadout %d slots" % [
		PlayerProgress.level, ceili(PlayerProgress.hp), int(PlayerProgress.max_hp()), int(PlayerProgress.sp),
		int(PlayerProgress.max_sp()), PlayerProgress.xp, PlayerProgress.xp_to_next(PlayerProgress.level),
		PlayerProgress.loadout_slots()], SMALL))
	left.add_child(_label("SURGES", TEXT))
	var director: SurgeDirector = SurgeDirector.instance
	if director == null:
		left.add_child(_label("No surge director in this scene.", SMALL, DIM))
	else:
		match SurgeDirector.phase:
			SurgeDirector.Phase.ACTIVE:
				left.add_child(_label("SURGE %d — wave %d/%d · %d vermin left" % [director.surge_number,
					director.wave_index, director.wave_count, director.alive_count()], SMALL, BAD))
			_:
				left.add_child(_label("Next minor surge in %s (held while this window is open)" % _clock(director.countdown), SMALL))
		left.add_child(_label("Surges survived: %d" % director.surge_number, SMALL, DIM))

	# --- Middle: network + Nurseries
	mid.add_child(_label("NETWORK", TEXT))
	var plant_kind: int = GardenNetwork.NodeKind.PLANT
	mid.add_child(_label("Plants: %d connected · %d weakened · %d inactive · %d in storage" % [
		net.count_by_status(plant_kind, GardenNetwork.Status.CONNECTED),
		net.count_by_status(plant_kind, GardenNetwork.Status.BACKUP),
		net.count_by_status(plant_kind, GardenNetwork.Status.INACTIVE), lab.storage.size()], SMALL))
	var severed: int = 0
	for e: int in net.get_edge_uids():
		if net.is_root_severed(e):
			severed += 1
	mid.add_child(_label("Severed roots: %d%s" % [severed, "  (repair: Garden Edit tool 3 or F9)" if severed > 0 else ""],
		SMALL, BAD if severed > 0 else GOOD))
	mid.add_child(_label("ROOT NURSERIES", TEXT))
	if lab.nurseries.is_empty():
		mid.add_child(_label("None yet: Garden Edit (E) → tool 5.", SMALL, DIM))
	for uid: int in lab.nurseries.keys():
		var queue: Array = lab.get_queue(uid)
		var state: String = "⏸ paused (not connected)" if lab.is_nursery_paused(uid) else "● connected"
		var head: String = "idle"
		if not queue.is_empty():
			var item: Dictionary = queue[0]
			head = "%s · %s left · %d/%d queued" % [(lab.catalog.forms[String(item["form_id"])] as UnitFormData).display_name,
				_clock(float(item["remaining"])), queue.size(), GardenNetwork.economy.nursery_queue_max]
		mid.add_child(_label("%s — %s — %s" % [lab.nurseries[uid]["name"], state, head], SMALL))
	if not lab.saved_lines.is_empty():
		mid.add_child(_label("Saved lines to regrow: %d (Root Nursery tab)" % lab.saved_lines.size(), SMALL, Color(1.0, 0.8, 0.4)))

	# --- Right: development + inventory
	right.add_child(_label("DEVELOPMENT", TEXT))
	var ready: int = 0
	var cocoons: int = 0
	for plant: Dictionary in lab.all_plants():
		if bool(plant.get("evolve_pending", false)):
			cocoons += 1
		elif lab.evolve_reason(plant) == "":
			ready += 1
	right.add_child(_label("Ready to evolve: %d · in cocoons: %d" % [ready, cocoons], SMALL, GOOD if ready > 0 else Color.WHITE))
	for job: Dictionary in lab.pending_mutations:
		right.add_child(_label("Mutating %s — %s" % [(lab.catalog.mutations[String(job["id"])] as MutationData).display_name,
			_clock(float(job["remaining"]))], SMALL))
	var known: int = 0
	for mid_id: String in lab.catalog.mutations.keys():
		if lab.is_mutation_known(mid_id) and not lab.is_mutation_applied(mid_id) and not lab.is_mutation_pending(mid_id):
			known += 1
	right.add_child(_label("Known mutations not yet done: %d" % known, SMALL))
	right.add_child(_label("INVENTORY", TEXT))
	var mats: PackedStringArray = []
	for mat_id: String in lab.catalog.materials.keys():
		if lab.material_count(mat_id) > 0:
			mats.append("%s ×%d" % [(lab.catalog.materials[mat_id] as MaterialData).display_name, lab.material_count(mat_id)])
	right.add_child(_label("Materials: " + (", ".join(mats) if not mats.is_empty() else "none"), SMALL))
	var part_list: PackedStringArray = []
	for part_id: String in lab.catalog.part_order:
		if int(lab.parts.get(part_id, 0)) > 0:
			part_list.append("%s ×%d" % [(lab.catalog.parts[part_id] as GraftPartData).display_name, int(lab.parts[part_id])])
	right.add_child(_label("Graft parts: " + (", ".join(part_list) if not part_list.is_empty() else "none"), SMALL))


# ---------------------------------------------------------------------------
# GRAFT
# ---------------------------------------------------------------------------

func build_graft(page: VBoxContainer) -> void:
	var lab := PlantLab
	var econ: EconomyConfig = GardenNetwork.economy
	page.add_child(_label("GRAFT · one part per plant, outside its 4 strain traits · %d Biomass + %d Nature · replace/remove %d Biomass (the old part comes back)" % [
		econ.graft_biomass, econ.graft_energy, econ.graft_remove_biomass], TEXT))
	var plants: Array = lab.all_plants()
	if plants.is_empty():
		page.add_child(_label("No grown plants yet: grow one in the Root Nursery tab.", SMALL, DIM))
		return
	if not _contains(plants, graft_host):
		graft_host = plants[0]

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	page.add_child(cols)
	var left: VBoxContainer = _col(cols, 430)
	var mid: VBoxContainer = _col(cols, 470)
	var right: VBoxContainer = _col(cols, 430)

	left.add_child(_label("HOST PLANT", TEXT))
	for plant: Dictionary in plants:
		var b := _button(lab.plant_title(plant) + _graft_suffix(plant), SMALL)
		b.toggle_mode = true
		b.button_pressed = is_same(plant, graft_host)
		b.pressed.connect(func() -> void:
			graft_host = plant
			_rebuild.call())
		left.add_child(b)

	right.add_child(_label("PARTS (inventory)", TEXT))
	var form: UnitFormData = lab.catalog.forms.get(String(graft_host["form_id"]))
	for part_id: String in lab.catalog.part_order:
		var part: GraftPartData = lab.catalog.parts[part_id]
		var have: int = int(lab.parts.get(part_id, 0))
		var fits: bool = form != null and form.graft_sockets.has(part.socket)
		var b := _button("%s %s ×%d · %s socket · %s" % ["✓" if fits else "✕", part.display_name, have,
			part.socket, part.graft_trait], SMALL)
		b.toggle_mode = true
		b.button_pressed = graft_part == part_id
		b.modulate = Color.WHITE if fits and have > 0 else Color(0.65, 0.65, 0.65)
		b.tooltip_text = "Look: %s\nUpkeep +%.1f Nature/min\nFrom: %s" % [part.visual_tell, part.upkeep_delta, part.source_text]
		b.pressed.connect(func() -> void:
			graft_part = part_id
			_rebuild.call())
		right.add_child(b)

	mid.add_child(_label("PREVIEW", TEXT))
	mid.add_child(_label("%s · sockets: %s" % [lab.plant_title(graft_host), ", ".join(form.graft_sockets) if form != null else "?"], SMALL))
	var current: String = String(graft_host.get("graft", ""))
	mid.add_child(_label("Graft slot: %s" % ((lab.catalog.parts[current] as GraftPartData).graft_trait if current != "" else "empty"), SMALL))
	if graft_part != "":
		var after: Dictionary = graft_host.duplicate()
		after["graft"] = graft_part
		_stat_rows(mid, lab.effective_stats(graft_host), lab.effective_stats(after))
		var reason: String = lab.graft_reason(graft_host, graft_part)
		var total: int = econ.graft_biomass + (econ.graft_remove_biomass if current != "" else 0)
		var go := _button("GRAFT %s (%d Biomass + %d Nature)" % [(lab.catalog.parts[graft_part] as GraftPartData).display_name,
			total, econ.graft_energy], TEXT)
		go.disabled = reason != ""
		go.tooltip_text = reason
		go.pressed.connect(func() -> void: lab.graft(graft_host, graft_part))
		mid.add_child(go)
		if reason != "":
			mid.add_child(_label(reason, SMALL, BAD))
	else:
		mid.add_child(_label("Pick a part on the right.", SMALL, DIM))
	if current != "":
		var rr: String = lab.remove_graft_reason(graft_host)
		var rm := _button("Remove graft (%d Biomass, part returns)" % econ.graft_remove_biomass, SMALL)
		rm.disabled = rr != ""
		rm.tooltip_text = rr
		rm.pressed.connect(func() -> void: lab.remove_graft(graft_host))
		mid.add_child(rm)


func _graft_suffix(plant: Dictionary) -> String:
	var g: String = String(plant.get("graft", ""))
	return "  +" + (PlantLab.catalog.parts[g] as GraftPartData).display_name if g != "" else ""


# ---------------------------------------------------------------------------
# EVOLVE
# ---------------------------------------------------------------------------

func build_evolve(page: VBoxContainer) -> void:
	var lab := PlantLab
	var econ: EconomyConfig = GardenNetwork.economy
	page.add_child(_label("EVOLVE · Seedling → Mature (%d XP) → Evolved (%d XP) · %d Biomass + %d Nature · stats only, keeps traits and graft · the cocoon opens after the next surge" % [
		int(lab.EVOLVE_XP["Mature"]), int(lab.EVOLVE_XP["Evolved"]), econ.evolve_biomass, econ.evolve_energy], TEXT))
	page.add_child(_label("Plants earn battle XP: +%d per kill, +%d for each surge they're in the garden for." % [
		lab.PLANT_XP_PER_KILL, lab.PLANT_XP_PER_SURGE], SMALL, DIM))
	var plants: Array = lab.all_plants()
	if plants.is_empty():
		page.add_child(_label("No grown plants yet.", SMALL, DIM))
		return
	if not _contains(plants, evolve_sel):
		evolve_sel = plants[0]
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	page.add_child(cols)
	var left: VBoxContainer = _col(cols, 560)
	var right: VBoxContainer = _col(cols, 600)

	left.add_child(_label("PLANTS", TEXT))
	for plant: Dictionary in plants:
		var r: String = lab.evolve_reason(plant)
		var tag: String = " ✓ ready" if r == "" else ("  🌀 cocoon" if bool(plant.get("evolve_pending", false)) else "")
		var target: String = lab.next_stage(plant)
		var xp_text: String = "  XP %d/%d" % [int(plant.get("xp", 0)), int(lab.EVOLVE_XP[target])] if target != "" else "  (max)"
		var b := _button(lab.plant_title(plant) + xp_text + tag, SMALL)
		b.toggle_mode = true
		b.button_pressed = is_same(plant, evolve_sel)
		b.pressed.connect(func() -> void:
			evolve_sel = plant
			_rebuild.call())
		left.add_child(b)

	var target_stage: String = lab.next_stage(evolve_sel)
	var track: PackedStringArray = []
	for st: String in lab.STAGES:
		track.append(("●" if st == String(evolve_sel["stage"]) else "○") + " " + st)
	right.add_child(_label(" ── ".join(track), TEXT))
	if target_stage == "":
		right.add_child(_label("Fully evolved.", SMALL, GOOD))
		return
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.max_value = float(lab.EVOLVE_XP[target_stage])
	bar.value = float(evolve_sel.get("xp", 0))
	right.add_child(bar)
	_stat_rows(right, lab.effective_stats(evolve_sel), lab.effective_stats(evolve_sel, target_stage))
	right.add_child(_label("Strain traits kept ✓   Graft kept ✓   Time: after the next surge ⚔", SMALL, DIM))
	var reason: String = lab.evolve_reason(evolve_sel)
	var go := _button("EVOLVE → %s (%d Biomass + %d Nature)" % [target_stage, econ.evolve_biomass, econ.evolve_energy], TEXT)
	go.disabled = reason != ""
	go.tooltip_text = reason
	go.pressed.connect(func() -> void: lab.start_evolve(evolve_sel))
	right.add_child(go)
	if reason != "":
		right.add_child(_label(reason, SMALL, BAD))


# ---------------------------------------------------------------------------
# MUTATE
# ---------------------------------------------------------------------------

func build_mutate(page: VBoxContainer) -> void:
	var lab := PlantLab
	var econ: EconomyConfig = GardenNetwork.economy
	page.add_child(_label("MUTATE STRAIN · %d Biomass + %d Nature + material · affects FUTURE units only (existing plants and templates keep their traits)" % [
		econ.mutate_biomass, econ.mutate_energy], TEXT))
	var strain_row := HBoxContainer.new()
	for sid: String in lab.catalog.strain_order:
		var st: StrainData = lab.catalog.strains[sid]
		var b := _button(st.display_name + ("" if lab.is_unlocked(sid) else " 🔒"), SMALL)
		b.toggle_mode = true
		b.button_pressed = sid == mutate_strain
		b.pressed.connect(func() -> void:
			mutate_strain = sid
			_rebuild.call())
		strain_row.add_child(b)
	page.add_child(strain_row)

	var strain: StrainData = lab.catalog.strains[mutate_strain]
	var forms: PackedStringArray = []
	for fid: String in strain.unit_form_ids:
		forms.append((lab.catalog.forms[fid] as UnitFormData).display_name)
	var pool: PackedStringArray = []
	for tid: String in lab.available_trait_ids(strain.unit_form_ids[0]):
		pool.append(("★" if lab.is_mutation_trait(tid) else "") + (lab.catalog.traits[tid] as TraitData).display_name)
	page.add_child(_label("Forms: %s\nTrait options (%d): %s" % [", ".join(forms), pool.size(), ", ".join(pool)], SMALL))
	page.add_child(HSeparator.new())
	page.add_child(_label("KNOWN MUTATIONS", TEXT))

	for m: MutationData in lab.catalog.mutations_for(mutate_strain):
		var row := VBoxContainer.new()
		if not lab.is_mutation_known(m.id):
			row.add_child(_label("? Unknown mutation: \"%s\"" % m.hint, SMALL, DIM))
			page.add_child(row)
			continue
		var mat: MaterialData = lab.catalog.materials[m.material_id]
		var have: int = lab.material_count(m.material_id)
		row.add_child(_label("▸ %s  ·  needs %s ×%d (%s have %d)  ·  %s" % [m.display_name, mat.display_name,
			m.material_count, "✓" if have >= m.material_count else "✕", have, _mutation_effect(m)], SMALL))
		if lab.is_mutation_applied(m.id):
			row.add_child(_label("   ✓ Done: new option available in Configure Strain", SMALL, GOOD))
		elif lab.is_mutation_pending(m.id):
			for job: Dictionary in lab.pending_mutations:
				if String(job["id"]) == m.id:
					row.add_child(_label("   Mutating... ready in %s" % _clock(float(job["remaining"])), SMALL, Color(0.9, 0.9, 0.5)))
		else:
			var reason: String = lab.mutate_reason(m.id)
			var go := _button("MUTATE (%d Biomass + %d Nature + %s ×%d · %s)" % [econ.mutate_biomass, econ.mutate_energy,
				mat.display_name, m.material_count, _clock(m.seconds)], SMALL)
			go.disabled = reason != ""
			go.tooltip_text = reason
			go.pressed.connect(func() -> void: lab.start_mutation(m.id))
			row.add_child(go)
			if reason != "":
				row.add_child(_label("   " + reason, SMALL, BAD))
		page.add_child(row)


func _mutation_effect(m: MutationData) -> String:
	var traits: Dictionary = PlantLab.catalog.traits
	match m.kind:
		MutationData.Kind.ADD_TRAIT:
			var t: TraitData = traits[m.adds_trait_id]
			return "adds option [%s]: %s (look: %s)" % [t.display_name, t.description, t.visual_tell]
		MutationData.Kind.UPGRADE_TRAIT:
			return "upgrades [%s] → [%s]" % [(traits[m.replaces_trait_id] as TraitData).display_name,
				(traits[m.adds_trait_id] as TraitData).display_name]
		_:
			return "unlocks the look \"%s\"" % m.variant_name


# ---------------------------------------------------------------------------
# CODEX
# ---------------------------------------------------------------------------

func build_codex(page: VBoxContainer) -> void:
	var lab := PlantLab
	var cats: PackedStringArray = ["Strains", "Unit forms", "Traits", "Mutations", "Materials", "Parts"]
	var row := HBoxContainer.new()
	row.add_child(_label("CODEX   ", TEXT, Color.WHITE, false))
	for c: String in cats:
		var b := _button(c, SMALL)
		b.toggle_mode = true
		b.button_pressed = c == codex_cat
		b.pressed.connect(func() -> void:
			codex_cat = c
			_rebuild.call())
		row.add_child(b)
	page.add_child(row)
	page.add_child(HSeparator.new())
	var cat: PlantCatalog = lab.catalog
	match codex_cat:
		"Strains":
			for sid: String in cat.strain_order:
				var st: StrainData = cat.strains[sid]
				var mat: MaterialData = cat.materials[st.unlock_material_id]
				var forms: PackedStringArray = []
				for fid: String in st.unit_form_ids:
					forms.append((cat.forms[fid] as UnitFormData).display_name)
				var muts: Array = cat.mutations_for(sid)
				var done: int = (lab.strain_mutations.get(sid, []) as Array).size()
				page.add_child(_label("%s %s" % ["✓" if lab.is_unlocked(sid) else "🔒", st.display_name], TEXT))
				page.add_child(_label("   Unlocked by: %s ×1 (%s) · %d Biomass + %d Nature\n   Forms: %s · Mutations %d / %d" % [
					mat.display_name, mat.source_text, GardenNetwork.economy.strain_unlock_biomass,
					GardenNetwork.economy.strain_unlock_energy, ", ".join(forms), done, muts.size()], SMALL, DIM))
		"Unit forms":
			for fid: String in cat.forms.keys():
				var f: UnitFormData = cat.forms[fid]
				page.add_child(_label(f.display_name, TEXT))
				page.add_child(_label("   %s · look: %s\n   Seedling: HP %d · dmg %d · range %.1f m · every %.1f s%s · grow %d Biomass + %d Nature · graft sockets: %s" % [
					f.role, f.visual_tells,
					int(f.max_hp), int(f.damage), f.attack_range, f.attack_interval,
					" · hits flying" if f.can_hit_flying else "", f.grow_biomass, f.grow_energy,
					", ".join(f.graft_sockets)], SMALL, DIM))
		"Traits":
			for tid: String in cat.traits.keys():
				var t: TraitData = cat.traits[tid]
				var tag: String = "Mutation" if lab.is_mutation_trait(tid) else "Template"
				page.add_child(_label("%s  [%s] — %s  (look: %s)" % [t.display_name, tag, t.description, t.visual_tell], SMALL))
		"Mutations":
			for m: MutationData in cat.mutations.values():
				var st_name: String = (cat.strains[m.strain_id] as StrainData).display_name
				if lab.is_mutation_known(m.id):
					page.add_child(_label("%s (%s) — %s%s" % [m.display_name, st_name, _mutation_effect(m),
						"  ✓" if lab.is_mutation_applied(m.id) else ""], SMALL))
				else:
					page.add_child(_label("? %s mutation: \"%s\"" % [st_name, m.hint], SMALL, DIM))
		"Materials":
			for mid: String in cat.materials.keys():
				var mat: MaterialData = cat.materials[mid]
				page.add_child(_label("%s ×%d — from: %s" % [mat.display_name, lab.material_count(mid), mat.source_text], SMALL))
		"Parts":
			for pid: String in cat.part_order:
				var p: GraftPartData = cat.parts[pid]
				page.add_child(_label("%s ×%d — %s socket · %s · upkeep +%.1f/min · look: %s · from: %s" % [
					p.display_name, int(lab.parts.get(pid, 0)), p.socket, p.graft_trait, p.upkeep_delta,
					p.visual_tell, p.source_text], SMALL))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _stat_rows(parent: Control, before: Dictionary, after: Dictionary) -> void:
	var rows: Array = [["HP", "max_hp", "%d"], ["Damage", "damage", "%.1f"], ["Range", "range", "%.1f m"],
		["Splash", "area", "%.1f m"], ["Regen", "regen", "%.1f/s"], ["Upkeep", "upkeep", "%.1f/min"]]
	for r: Array in rows:
		var a: float = float(before.get(r[1], 0.0))
		var b: float = float(after.get(r[1], 0.0))
		if is_equal_approx(a, 0.0) and is_equal_approx(b, 0.0):
			continue
		var arrow: String = ""
		var color: Color = Color.WHITE
		if b > a + 0.001:
			arrow = " ▲"
			color = BAD if r[1] == "upkeep" else GOOD
		elif b < a - 0.001:
			arrow = " ▼"
			color = GOOD if r[1] == "upkeep" else BAD
		var fmt: String = String(r[2])
		parent.add_child(_label("%s  %s → %s%s" % [r[0], fmt % a, fmt % b, arrow], SMALL, color))
	for flag: Array in [["hits_flying", "Hits flying"], ["armor_pierce", "Ignores armor"], ["acid", "Acid (halves armor)"]]:
		if bool(after.get(flag[0], false)) != bool(before.get(flag[0], false)):
			parent.add_child(_label("%s: %s" % [flag[1], "yes ▲" if bool(after[flag[0]]) else "no ▼"], SMALL, GOOD))


func _contains(list: Array, item: Dictionary) -> bool:
	for x: Dictionary in list:
		if is_same(x, item):
			return true
	return false


func _col(parent: Control, width: float) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.custom_minimum_size = Vector2(width, 0)
	c.add_theme_constant_override("separation", 6)
	parent.add_child(c)
	return c


func _label(text: String, size: int, color: Color = Color.WHITE, wrap_text: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	if wrap_text:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b


static func _clock(seconds: float) -> String:
	var s: int = maxi(0, ceili(seconds))
	return "%d:%02d" % [floori(s / 60.0), s % 60]
