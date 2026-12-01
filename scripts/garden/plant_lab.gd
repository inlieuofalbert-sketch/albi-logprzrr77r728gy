extends Node
## PlantLab (autoload). Owns plant progression and production:
## materials inventory, unlocked strains, strain templates, Root Nursery queues,
## grown units (placed in the garden or in storage).
##
## Rules (Stage 4 Hand-off v1.3):
## - Unlock a strain once: its material + 15 biomass + 10 nature energy.
## - Templates: up to 3 per unit form, 1–4 traits each, confirmed in a mandatory panel.
## - Queue: max 3 per Nursery; each unit costs its grow cost; grows over play time.
## - Cancel: full refund before production starts, 50% after.
## - Disconnected (inactive) Nurseries pause and keep progress.
## - Finished units appear beside the Nursery on free creep, else go to storage.
## Development (step 7):
## - Graft: one part per individual plant (12/8; remove/replace 5 Biomass, part returns).
## - Evolve: Seedling → Mature → Evolved from battle XP (25/20); stats only; the
##   cocoon opens after the next completed surge.
## - Mutate: strain-level, known mutation + material (20/15), 2:00 play time,
##   future units only.

signal lab_changed()
signal unit_finished(form_id: String, placed_in_world: bool)

## [DEBUG] Start with one of each unlock material until the market and wild drops exist.
const DEBUG_START_MATERIALS: bool = true

var catalog: PlantCatalog
var inventory: Dictionary = {}        # material_id -> int
var unlocked: Dictionary = {}         # strain_id -> true
var templates: Dictionary = {}        # form_id -> Array of {"name": String, "traits": PackedStringArray}
var active_template: Dictionary = {}  # form_id -> int index into templates[form_id]
var nurseries: Dictionary = {}        # nursery network uid -> {"name": String, "node": Node3D, "queue": Array}
var storage: Array = []               # Array of plant dictionaries (see _make_plant)
var placed: Dictionary = {}           # plant network uid -> plant dictionary
var placed_nodes: Dictionary = {}     # plant network uid -> GardenPlant node
## Surge loadout: Array of {"form_id": String, "template_name": String}.
## Limited by PlayerProgress.loadout_slots(); NOT a limit on owned plants.
var loadout: Array = []
## Saved lines: seed/branch of permanently lost plants (Stage 4). Regrow at a
## connected Root Nursery for a flat 15 Biomass + 10 Nature → Seedling, Lv 1,
## same form + strain traits; graft only if its branch was saved.
var saved_lines: Array = []
## Set by SurgeDirector. Units that finish mid-surge go to storage with an alert.
var surge_active: bool = false
var surge_ready_count: int = 0
## Graft parts owned: part_id -> count.
var parts: Dictionary = {}
## Materials Will has ever held (mutations become "known" once their material is seen).
var seen_materials: Dictionary = {}
## Applied mutations per strain: strain_id -> Array of mutation ids.
var strain_mutations: Dictionary = {}
## Mutations in progress: Array of {"id": String, "remaining": float, "total": float}.
var pending_mutations: Array = []

## [DEFAULT] battle XP needed to evolve INTO this stage, and what plants earn.
const EVOLVE_XP: Dictionary = {"Mature": 60, "Evolved": 150}
const STAGES: PackedStringArray = ["Seedling", "Mature", "Evolved"]
const PLANT_XP_PER_KILL: int = 10
const PLANT_XP_PER_SURGE: int = 15

var _nursery_count: int = 0


func _ready() -> void:
	catalog = PlantCatalog.new()
	if DEBUG_START_MATERIALS:
		for id: String in catalog.materials.keys():
			if (catalog.materials[id] as MaterialData).source != MaterialData.Source.VERMIN_DROP:
				inventory[id] = 1
				seen_materials[id] = true
		for id: String in catalog.part_order:
			parts[id] = 1   # [DEBUG] one of each graft part until rewards are tuned


## A fresh run (RunState): no buds placed, stored or queued.
func reset_run() -> void:
	nurseries.clear()
	storage.clear()
	placed.clear()
	placed_nodes.clear()
	saved_lines.clear()
	pending_mutations.clear()
	surge_active = false
	surge_ready_count = 0
	_nursery_count = 0


func _process(delta: float) -> void:
	for uid: int in nurseries.keys():
		var queue: Array = nurseries[uid]["queue"]
		if queue.is_empty() or is_nursery_paused(uid):
			continue
		var item: Dictionary = queue[0]
		item["started"] = true
		item["remaining"] = float(item["remaining"]) - delta
		if float(item["remaining"]) <= 0.0:
			queue.pop_front()
			_finish_unit(uid, item)
	_tick_mutations(delta)


# ---------------------------------------------------------------------------
# Strains
# ---------------------------------------------------------------------------

func is_unlocked(strain_id: String) -> bool:
	return unlocked.has(strain_id)


func material_count(material_id: String) -> int:
	return int(inventory.get(material_id, 0))


func add_material(material_id: String, amount: int = 1) -> void:
	inventory[material_id] = material_count(material_id) + amount
	if amount > 0:
		seen_materials[material_id] = true
	lab_changed.emit()


func add_part(part_id: String, amount: int = 1) -> void:
	parts[part_id] = int(parts.get(part_id, 0)) + amount
	lab_changed.emit()


## "" if the strain can be unlocked now, otherwise the reason.
func unlock_reason(strain_id: String) -> String:
	var strain: StrainData = catalog.strains.get(strain_id)
	if strain == null:
		return "Unknown strain"
	if is_unlocked(strain_id):
		return "Already unlocked"
	var econ: EconomyConfig = GardenNetwork.economy
	var material: MaterialData = catalog.materials.get(strain.unlock_material_id)
	if material_count(strain.unlock_material_id) < 1:
		return "Missing: %s ×1 (%s)" % [material.display_name, material.source_text]
	if GardenNetwork.biomass < econ.strain_unlock_biomass:
		return "Need %d more Biomass" % (econ.strain_unlock_biomass - GardenNetwork.biomass)
	if GardenNetwork.energy < float(econ.strain_unlock_energy):
		return "Need %d more Nature energy" % ceili(float(econ.strain_unlock_energy) - GardenNetwork.energy)
	return ""


func unlock_strain(strain_id: String) -> bool:
	if unlock_reason(strain_id) != "":
		return false
	var econ: EconomyConfig = GardenNetwork.economy
	if not GardenNetwork.try_spend(econ.strain_unlock_biomass, econ.strain_unlock_energy):
		return false
	var strain: StrainData = catalog.strains[strain_id]
	inventory[strain.unlock_material_id] = material_count(strain.unlock_material_id) - 1
	unlocked[strain_id] = true
	lab_changed.emit()
	return true


# ---------------------------------------------------------------------------
# Templates
# ---------------------------------------------------------------------------

## Trait ids this form may choose from (strain pool; mutations will add here later).
## Strain trait pool for configuring templates: base pool, plus options added by
## mutations, with upgraded options replacing the ones they upgrade.
func available_trait_ids(form_id: String) -> PackedStringArray:
	var strain: StrainData = catalog.get_strain_for_form(form_id)
	if strain == null:
		return PackedStringArray()
	var pool: PackedStringArray = strain.base_trait_ids.duplicate()
	for mid: String in strain_mutations.get(strain.id, []):
		var m: MutationData = catalog.mutations[mid]
		match m.kind:
			MutationData.Kind.ADD_TRAIT:
				if not pool.has(m.adds_trait_id):
					pool.append(m.adds_trait_id)
			MutationData.Kind.UPGRADE_TRAIT:
				var i: int = pool.find(m.replaces_trait_id)
				if i >= 0:
					pool[i] = m.adds_trait_id
				elif not pool.has(m.adds_trait_id):
					pool.append(m.adds_trait_id)
	return pool


## True if this trait option came from a mutation (shown with ★ / "Mutation" tag).
func is_mutation_trait(trait_id: String) -> bool:
	for m: MutationData in catalog.mutations.values():
		if m.adds_trait_id == trait_id:
			return true
	return false


func get_templates(form_id: String) -> Array:
	return templates.get(form_id, [])


func get_active_template(form_id: String) -> Dictionary:
	var list: Array = get_templates(form_id)
	var index: int = int(active_template.get(form_id, 0))
	if list.is_empty():
		return {}
	return list[clampi(index, 0, list.size() - 1)]


func set_active_template(form_id: String, index: int) -> void:
	active_template[form_id] = index
	lab_changed.emit()


func template_reason(form_id: String, trait_ids: PackedStringArray, index: int) -> String:
	var econ: EconomyConfig = GardenNetwork.economy
	if trait_ids.size() < econ.trait_min_confirm:
		return "Pick at least %d trait" % econ.trait_min_confirm
	if trait_ids.size() > econ.trait_cap:
		return "Max %d traits" % econ.trait_cap
	var pool: PackedStringArray = available_trait_ids(form_id)
	for t: String in trait_ids:
		if not pool.has(t):
			return "Trait not available for this strain"
	if index < 0 and get_templates(form_id).size() >= econ.templates_per_unit_form_max:
		return "Max %d templates for this form" % econ.templates_per_unit_form_max
	return ""


## Saves a new template (index = -1) or replaces one. Reconfiguring is free.
func save_template(form_id: String, template_name: String, trait_ids: PackedStringArray, index: int = -1) -> bool:
	if template_reason(form_id, trait_ids, index) != "":
		return false
	var list: Array = get_templates(form_id).duplicate()
	var clean_name: String = template_name.strip_edges()
	if clean_name == "":
		clean_name = "Template %d" % (list.size() + 1 if index < 0 else index + 1)
	var entry: Dictionary = {"name": clean_name, "traits": trait_ids.duplicate()}
	if index < 0 or index >= list.size():
		list.append(entry)
		index = list.size() - 1
	else:
		list[index] = entry
	templates[form_id] = list
	active_template[form_id] = index
	lab_changed.emit()
	return true


# ---------------------------------------------------------------------------
# Root Nurseries & production
# ---------------------------------------------------------------------------

func register_nursery(uid: int, node: Node3D) -> String:
	_nursery_count += 1
	var nursery_name: String = "Root Nursery %d" % _nursery_count
	nurseries[uid] = {"name": nursery_name, "node": node, "queue": []}
	lab_changed.emit()
	return nursery_name


func is_nursery_paused(uid: int) -> bool:
	return GardenNetwork.get_status(uid) == GardenNetwork.Status.INACTIVE


func get_queue(uid: int) -> Array:
	return nurseries[uid]["queue"] if nurseries.has(uid) else []


## "" if one unit of this form can be queued at this Nursery now, otherwise the reason.
func queue_reason(nursery_uid: int, form_id: String) -> String:
	var form: UnitFormData = catalog.forms.get(form_id)
	if form == null:
		return "Pick a unit form"
	if not nurseries.has(nursery_uid):
		return "Build a Root Nursery first (Garden Edit → 5)"
	if not is_unlocked(form.strain_id):
		return "Strain not unlocked"
	if get_active_template(form_id).is_empty():
		return "Configure this strain first"
	if is_nursery_paused(nursery_uid):
		return "Root Nursery not connected to a Heart"
	if get_queue(nursery_uid).size() >= GardenNetwork.economy.nursery_queue_max:
		return "Queue full (%d/%d)" % [GardenNetwork.economy.nursery_queue_max, GardenNetwork.economy.nursery_queue_max]
	if GardenNetwork.biomass < form.grow_biomass:
		return "Need %d more Biomass" % (form.grow_biomass - GardenNetwork.biomass)
	if GardenNetwork.energy < float(form.grow_energy):
		return "Need %d more Nature energy" % ceili(float(form.grow_energy) - GardenNetwork.energy)
	return ""


func queue_unit(nursery_uid: int, form_id: String) -> bool:
	if queue_reason(nursery_uid, form_id) != "":
		return false
	var form: UnitFormData = catalog.forms[form_id]
	if not GardenNetwork.try_spend(form.grow_biomass, form.grow_energy):
		return false
	var template: Dictionary = get_active_template(form_id)
	get_queue(nursery_uid).append({
		"form_id": form_id,
		"template_name": template["name"],
		"traits": (template["traits"] as PackedStringArray).duplicate(),
		"total": form.grow_seconds,
		"remaining": form.grow_seconds,
		"started": false,
		"paid_biomass": form.grow_biomass,
		"paid_energy": form.grow_energy,
		"regrow": false,
	})
	lab_changed.emit()
	return true


## Refund (biomass, energy) the player would get for cancelling this queue item.
func refund_for(item: Dictionary) -> Vector2i:
	var econ: EconomyConfig = GardenNetwork.economy
	var rate: float = econ.cancel_refund_after_start if bool(item["started"]) else econ.cancel_refund_before_start
	return Vector2i(floori(int(item["paid_biomass"]) * rate), floori(int(item["paid_energy"]) * rate))


func cancel_queue_item(nursery_uid: int, index: int) -> void:
	var queue: Array = get_queue(nursery_uid)
	if index < 0 or index >= queue.size():
		return
	var refund: Vector2i = refund_for(queue[index])
	queue.remove_at(index)
	GardenNetwork.add_biomass(refund.x)
	GardenNetwork.add_energy(float(refund.y))
	lab_changed.emit()


func _finish_unit(nursery_uid: int, item: Dictionary) -> void:
	var plant: Dictionary = _make_plant(item)
	var placed_in_world: bool = false
	var world: GardenWorld = GardenWorld.find(get_tree())
	var nursery_node: Node3D = nurseries[nursery_uid]["node"]
	if world != null and is_instance_valid(nursery_node) and not surge_active:
		var spot: Vector3 = world.find_free_spot_near(nursery_node.global_position)
		if spot.is_finite():
			spawn_plant(plant, spot)
			placed_in_world = true
	if not placed_in_world:
		storage.append(plant)
		if surge_active:
			surge_ready_count += 1
			var form: UnitFormData = catalog.forms.get(String(item["form_id"]))
			GardenNetwork.log_event("Ready in Storage: %s (deploy with 1-8)" % (
				form.display_name if form != null else "plant"), Color(0.6, 1.0, 0.6))
	unit_finished.emit(String(item["form_id"]), placed_in_world)
	lab_changed.emit()


func _make_plant(item: Dictionary) -> Dictionary:
	var plant: Dictionary = {
		"form_id": String(item["form_id"]),
		"template_name": String(item["template_name"]),
		"traits": (item["traits"] as PackedStringArray).duplicate(),
		"stage": "Seedling",
		"level": 1,
		"xp": 0,
		"graft": "",
		"evolve_pending": false,
	}
	# Variant looks from mutations apply to future units of the strain.
	var strain: StrainData = catalog.get_strain_for_form(plant["form_id"])
	if strain != null:
		for mid: String in strain_mutations.get(strain.id, []):
			var m: MutationData = catalog.mutations[mid]
			if m.kind == MutationData.Kind.VARIANT:
				plant["variant"] = m.variant_name
				plant["variant_color"] = m.variant_color
	return plant


## Puts a plant into the garden at `pos` (must be valid connected creep).
func spawn_plant(plant: Dictionary, pos: Vector3) -> GardenPlant:
	var world: GardenWorld = GardenWorld.find(get_tree())
	var node := GardenPlant.new()
	node.plant = plant
	node.position = world.to_local(pos)
	world.add_child(node)
	placed[node.uid] = plant
	placed_nodes[node.uid] = node
	lab_changed.emit()
	return node


## Hotbar planting: a fresh Seedling of `form_id` (the strain's saved traits if a
## template exists). Not stored anywhere until spawn_plant().
func new_seedling(form_id: String) -> Dictionary:
	var t: Dictionary = get_active_template(form_id)
	var traits: PackedStringArray = PackedStringArray()
	if not t.is_empty() and t.has("traits"):
		traits = (t["traits"] as PackedStringArray).duplicate()
	return _make_plant({"form_id": form_id, "template_name": String(t.get("name", "Wild")), "traits": traits})


## Takes a placed plant out of the garden (uproot / move). Returns its data so it
## can be planted again; nothing is saved or refunded here.
func uproot_plant(uid: int) -> Dictionary:
	if not placed.has(uid):
		return {}
	var plant: Dictionary = placed[uid]
	var node: Node = placed_nodes.get(uid)
	if is_instance_valid(node) and node is GardenPlant:
		plant["hp"] = (node as GardenPlant).hp
	placed.erase(uid)
	placed_nodes.erase(uid)
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		world.unregister_node(uid)
	GardenNetwork.remove_node(uid)
	if is_instance_valid(node):
		node.queue_free()
	lab_changed.emit()
	return plant


## TD-style upgrade: Seedling → Mature → Evolved, paid in Biomass + Nature, instant.
const UPGRADE_COST: Dictionary = {"Mature": Vector2i(30, 10), "Evolved": Vector2i(60, 25)}   ## [DEFAULT]


func upgrade_cost(plant: Dictionary) -> Vector2i:
	var next: String = next_stage(plant)
	var c: Vector2i = UPGRADE_COST.get(next, Vector2i.ZERO)
	if not Scope.on("nature_energy"):
		c.y = 0   # Biomass-only economy (Locked Decision 22).
	return c


func upgrade_plant(uid: int) -> bool:
	if not placed.has(uid):
		return false
	var plant: Dictionary = placed[uid]
	var next: String = next_stage(plant)
	if next == "":
		return false
	var cost: Vector2i = upgrade_cost(plant)
	if not GardenNetwork.try_spend(cost.x, cost.y):
		return false
	plant["stage"] = next
	plant.erase("hp")   # refresh_stats() → full HP at the new stage
	var node: GardenPlant = placed_nodes.get(uid) as GardenPlant
	if node != null:
		node.refresh_stats()
		node.heal(99999.0)
	lab_changed.emit()
	return true


## Moves a placed plant back into storage (traits/stage kept).
func store_plant(uid: int) -> void:
	if not placed.has(uid):
		return
	var plant: Dictionary = placed[uid]
	var node: Node = placed_nodes.get(uid)
	placed.erase(uid)
	placed_nodes.erase(uid)
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		world.unregister_node(uid)
	GardenNetwork.remove_node(uid)
	if is_instance_valid(node):
		node.queue_free()
	storage.append(plant)
	lab_changed.emit()


# ---------------------------------------------------------------------------
# Surge loadout
# ---------------------------------------------------------------------------

func loadout_reason(form_id: String, template_name: String) -> String:
	if loadout.size() >= PlayerProgress.loadout_slots():
		var next_level: int = PlayerProgress.next_slot_level()
		return "Loadout full" + ("" if next_level == 0 else " (next slot at Will Lv %d)" % next_level)
	for entry: Dictionary in loadout:
		if entry["form_id"] == form_id and entry["template_name"] == template_name:
			return "Already in the loadout"
	return ""


func add_to_loadout(form_id: String, template_name: String) -> bool:
	if loadout_reason(form_id, template_name) != "":
		return false
	loadout.append({"form_id": form_id, "template_name": template_name})
	lab_changed.emit()
	return true


func remove_from_loadout(index: int) -> void:
	if index >= 0 and index < loadout.size():
		loadout.remove_at(index)
		lab_changed.emit()


## How many grown units of this form + template wait in storage.
func ready_count(form_id: String, template_name: String) -> int:
	var count: int = 0
	for plant: Dictionary in storage:
		if plant["form_id"] == form_id and plant["template_name"] == template_name:
			count += 1
	return count


## Removes and returns one stored unit of this form + template ({} if none).
func take_from_storage(form_id: String, template_name: String) -> Dictionary:
	for i: int in storage.size():
		var plant: Dictionary = storage[i]
		if plant["form_id"] == form_id and plant["template_name"] == template_name:
			storage.remove_at(i)
			lab_changed.emit()
			return plant
	return {}


## [DEBUG] Instantly finishes every queued unit in connected Nurseries.
func debug_finish_all() -> void:
	for uid: int in nurseries.keys():
		if is_nursery_paused(uid):
			continue
		var queue: Array = nurseries[uid]["queue"]
		while not queue.is_empty():
			_finish_unit(uid, queue.pop_front())
	for job: Dictionary in pending_mutations:
		job["remaining"] = 0.0
	_tick_mutations(0.0)
	complete_pending_evolutions()


## Called by GardenPlant when it dies: the individual is lost, its line is saved.
func plant_died(uid: int) -> void:
	if not placed.has(uid):
		return
	var plant: Dictionary = placed[uid]
	var node: Node = placed_nodes.get(uid)
	placed.erase(uid)
	placed_nodes.erase(uid)
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		world.unregister_node(uid)
	GardenNetwork.remove_node(uid)
	if is_instance_valid(node):
		node.queue_free()
	var form: UnitFormData = catalog.forms.get(String(plant["form_id"]))
	saved_lines.append({
		"form_id": plant["form_id"],
		"template_name": plant["template_name"],
		"traits": (plant["traits"] as PackedStringArray).duplicate(),
		"graft": "",
	})
	# [DEFAULT] The graft branch is always saved: the part goes back to inventory.
	var part_id: String = String(plant.get("graft", ""))
	if part_id != "":
		parts[part_id] = int(parts.get(part_id, 0)) + 1
		GardenNetwork.log_event("Its %s graft was saved (back in inventory)." % (
			catalog.parts[part_id] as GraftPartData).display_name, Color(0.8, 0.9, 0.6))
	var bud_name: String = form.display_name if form != null else "A plant"
	if Scope.on("albie"):
		GardenNetwork.log_event("%s was eaten." % bud_name, Color(1.0, 0.6, 0.4))
	else:
		GardenNetwork.log_event("%s was lost. Its line is saved: regrow at a Root Nursery." % bud_name, Color(1.0, 0.6, 0.4))
	lab_changed.emit()


func regrow_reason(nursery_uid: int) -> String:
	var econ: EconomyConfig = GardenNetwork.economy
	if not nurseries.has(nursery_uid):
		return "Build a Root Nursery first"
	if is_nursery_paused(nursery_uid):
		return "Root Nursery not connected to a Heart"
	if get_queue(nursery_uid).size() >= econ.nursery_queue_max:
		return "Queue full"
	if GardenNetwork.biomass < econ.regrow_biomass:
		return "Need %d more Biomass" % (econ.regrow_biomass - GardenNetwork.biomass)
	if GardenNetwork.energy < float(econ.regrow_energy):
		return "Need %d more Nature energy" % ceili(float(econ.regrow_energy) - GardenNetwork.energy)
	return ""


func regrow_line(nursery_uid: int, index: int) -> bool:
	if index < 0 or index >= saved_lines.size() or regrow_reason(nursery_uid) != "":
		return false
	var econ: EconomyConfig = GardenNetwork.economy
	if not GardenNetwork.try_spend(econ.regrow_biomass, econ.regrow_energy):
		return false
	var line: Dictionary = saved_lines[index]
	saved_lines.remove_at(index)
	var form: UnitFormData = catalog.forms[String(line["form_id"])]
	get_queue(nursery_uid).append({
		"form_id": line["form_id"],
		"template_name": line["template_name"],
		"traits": (line["traits"] as PackedStringArray).duplicate(),
		"total": form.grow_seconds,
		"remaining": form.grow_seconds,
		"started": false,
		"paid_biomass": econ.regrow_biomass,
		"paid_energy": econ.regrow_energy,
		"regrow": true,
	})
	lab_changed.emit()
	return true


func count_placed() -> int:
	return placed.size()


# ---------------------------------------------------------------------------
# Plant stats (traits + graft + stage). GardenPlant and the UI previews both
# read these, so the numbers always match.
# ---------------------------------------------------------------------------

## Merged modifiers from strain traits and the graft part.
## *_mult keys multiply, *_add / per_sec keys add, flags (hits_flying, armor_pierce) = max.
func plant_mods(plant: Dictionary) -> Dictionary:
	var mods: Dictionary = {}
	var sources: Array = []
	for t: String in plant.get("traits", PackedStringArray()):
		var data: TraitData = catalog.traits.get(t)
		if data != null:
			sources.append(data.stat_mods)
	var part: GraftPartData = catalog.parts.get(String(plant.get("graft", "")))
	if part != null:
		sources.append(part.stat_mods)
	for m: Dictionary in sources:
		for key: String in m.keys():
			var v: float = float(m[key])
			if key.ends_with("_mult"):
				mods[key] = float(mods.get(key, 1.0)) * v
			elif key == "hits_flying" or key == "armor_pierce":
				mods[key] = maxf(float(mods.get(key, 0.0)), v)
			else:
				mods[key] = float(mods.get(key, 0.0)) + v
	return mods


## Effective numbers for a plant (optionally as if it were at another stage).
func effective_stats(plant: Dictionary, stage: String = "") -> Dictionary:
	var form: UnitFormData = catalog.forms.get(String(plant.get("form_id", "")))
	if form == null:
		return {}
	var mods: Dictionary = plant_mods(plant)
	var s: String = stage if stage != "" else String(plant.get("stage", "Seedling"))
	var stage_mult: float = float(GardenPlant.STAGE_MULT.get(s, 1.0))
	var part: GraftPartData = catalog.parts.get(String(plant.get("graft", "")))
	return {
		"max_hp": form.max_hp * stage_mult * float(mods.get("hp_mult", 1.0)),
		"damage": form.damage * stage_mult * float(mods.get("dmg_mult", 1.0)),
		"range": form.attack_range + float(mods.get("range_add", 0.0)),
		"interval": form.attack_interval,
		"area": form.area_radius * float(mods.get("area_mult", 1.0)),
		"hits_flying": form.can_hit_flying or float(mods.get("hits_flying", 0.0)) > 0.0,
		"armor_pierce": float(mods.get("armor_pierce", 0.0)) > 0.0,
		"acid": form.attack_kind == UnitFormData.AttackKind.ACID,
		"regen": float(mods.get("regen_per_sec", 0.0)),
		"upkeep": form.upkeep_per_min + (part.upkeep_delta if part != null else 0.0),
	}


## Every grown plant: in the garden first, then storage.
func all_plants() -> Array:
	var list: Array = placed.values()
	list.append_array(storage)
	return list


func uid_for(plant: Dictionary) -> int:
	for uid: int in placed.keys():
		if is_same(placed[uid], plant):
			return uid
	return 0


func _refresh_plant_node(plant: Dictionary) -> void:
	var uid: int = uid_for(plant)
	var node: GardenPlant = placed_nodes.get(uid) as GardenPlant
	if node != null and is_instance_valid(node):
		node.refresh_stats()


func plant_title(plant: Dictionary) -> String:
	var form: UnitFormData = catalog.forms.get(String(plant.get("form_id", "")))
	var where: String = "garden" if uid_for(plant) != 0 else "storage"
	return "%s \"%s\" · %s · %s" % [form.display_name if form != null else "?", plant.get("template_name", ""),
		plant.get("stage", "Seedling"), where]


# ---------------------------------------------------------------------------
# Graft (individual plant)
# ---------------------------------------------------------------------------

func graft_reason(plant: Dictionary, part_id: String) -> String:
	var econ: EconomyConfig = GardenNetwork.economy
	var part: GraftPartData = catalog.parts.get(part_id)
	var form: UnitFormData = catalog.forms.get(String(plant.get("form_id", "")))
	if part == null or form == null:
		return "Pick a host plant and a part"
	if not form.graft_sockets.has(part.socket):
		return "✕ %s has no %s socket (sockets: %s)" % [form.display_name, part.socket, ", ".join(form.graft_sockets)]
	if String(plant.get("graft", "")) == part_id:
		return "Already grafted"
	if int(parts.get(part_id, 0)) <= 0:
		return "You don't have a %s" % part.display_name
	var extra: int = econ.graft_remove_biomass if String(plant.get("graft", "")) != "" else 0
	if GardenNetwork.biomass < econ.graft_biomass + extra:
		return "Need %d more Biomass" % (econ.graft_biomass + extra - GardenNetwork.biomass)
	if GardenNetwork.energy < float(econ.graft_energy):
		return "Need %d more Nature energy" % ceili(float(econ.graft_energy) - GardenNetwork.energy)
	return ""


## Grafts (or replaces: +5 Biomass, the old part returns to inventory).
func graft(plant: Dictionary, part_id: String) -> bool:
	if graft_reason(plant, part_id) != "":
		return false
	var econ: EconomyConfig = GardenNetwork.economy
	var old: String = String(plant.get("graft", ""))
	var biomass_cost: int = econ.graft_biomass + (econ.graft_remove_biomass if old != "" else 0)
	if not GardenNetwork.try_spend(biomass_cost, econ.graft_energy):
		return false
	if old != "":
		parts[old] = int(parts.get(old, 0)) + 1
	parts[part_id] = int(parts[part_id]) - 1
	plant["graft"] = part_id
	_refresh_plant_node(plant)
	GardenNetwork.log_event("Grafted %s." % (catalog.parts[part_id] as GraftPartData).display_name, Color(0.7, 1.0, 0.6))
	lab_changed.emit()
	return true


func remove_graft_reason(plant: Dictionary) -> String:
	if String(plant.get("graft", "")) == "":
		return "No graft to remove"
	if GardenNetwork.biomass < GardenNetwork.economy.graft_remove_biomass:
		return "Need %d more Biomass" % (GardenNetwork.economy.graft_remove_biomass - GardenNetwork.biomass)
	return ""


func remove_graft(plant: Dictionary) -> bool:
	if remove_graft_reason(plant) != "":
		return false
	if not GardenNetwork.try_spend(GardenNetwork.economy.graft_remove_biomass, 0):
		return false
	var old: String = String(plant["graft"])
	parts[old] = int(parts.get(old, 0)) + 1
	plant["graft"] = ""
	_refresh_plant_node(plant)
	lab_changed.emit()
	return true


# ---------------------------------------------------------------------------
# Evolve (individual plant, battle XP, opens after the next surge)
# ---------------------------------------------------------------------------

func next_stage(plant: Dictionary) -> String:
	var i: int = STAGES.find(String(plant.get("stage", "Seedling")))
	return STAGES[i + 1] if i >= 0 and i + 1 < STAGES.size() else ""


func evolve_reason(plant: Dictionary) -> String:
	var econ: EconomyConfig = GardenNetwork.economy
	var target: String = next_stage(plant)
	if target == "":
		return "Fully evolved"
	if bool(plant.get("evolve_pending", false)):
		return "Cocooned: opens after the next surge"
	var need: int = int(EVOLVE_XP[target]) - int(plant.get("xp", 0))
	if need > 0:
		return "Needs %d more battle XP" % need
	if GardenNetwork.biomass < econ.evolve_biomass:
		return "Need %d more Biomass" % (econ.evolve_biomass - GardenNetwork.biomass)
	if GardenNetwork.energy < float(econ.evolve_energy):
		return "Need %d more Nature energy" % ceili(float(econ.evolve_energy) - GardenNetwork.energy)
	return ""


func start_evolve(plant: Dictionary) -> bool:
	if evolve_reason(plant) != "":
		return false
	var econ: EconomyConfig = GardenNetwork.economy
	if not GardenNetwork.try_spend(econ.evolve_biomass, econ.evolve_energy):
		return false
	plant["evolve_pending"] = true
	_refresh_plant_node(plant)
	GardenNetwork.log_event("A vine cocoon wraps the plant. It opens after the next surge.", Color(0.8, 0.9, 0.6))
	lab_changed.emit()
	return true


func add_plant_xp(plant: Dictionary, amount: int) -> void:
	plant["xp"] = int(plant.get("xp", 0)) + amount


## Called by SurgeDirector when a surge ends: survivors earn XP, cocoons open.
func on_surge_completed() -> void:
	var stored: int = 0
	for plant: Dictionary in placed.values():
		add_plant_xp(plant, PLANT_XP_PER_SURGE)
		stored += roundi(float(plant_mods(plant).get("surge_biomass", 0.0)))   # Biomass Reserve
	if stored > 0:
		GardenNetwork.add_biomass(stored)
		GardenNetwork.log_event("Biomass Reserves transferred +%d Biomass." % stored, Color(0.85, 0.7, 0.5))
	complete_pending_evolutions()


func complete_pending_evolutions() -> void:
	var any: bool = false
	for plant: Dictionary in all_plants():
		if not bool(plant.get("evolve_pending", false)):
			continue
		var target: String = next_stage(plant)
		plant["evolve_pending"] = false
		if target == "":
			continue
		plant["xp"] = maxi(0, int(plant.get("xp", 0)) - int(EVOLVE_XP[target]))
		plant["stage"] = target
		plant.erase("hp")   # Comes out of the cocoon at full health.
		_refresh_plant_node(plant)
		var form: UnitFormData = catalog.forms.get(String(plant["form_id"]))
		GardenNetwork.log_event("The cocoon bursts: %s is now %s!" % [
			form.display_name if form != null else "plant", target], Color(1.0, 0.9, 0.5))
		any = true
	if any:
		lab_changed.emit()


# ---------------------------------------------------------------------------
# Mutate (strain-level, future units only)
# ---------------------------------------------------------------------------

func is_mutation_known(mutation_id: String) -> bool:
	var m: MutationData = catalog.mutations.get(mutation_id)
	return m != null and seen_materials.has(m.material_id)


func is_mutation_applied(mutation_id: String) -> bool:
	var m: MutationData = catalog.mutations.get(mutation_id)
	return m != null and (strain_mutations.get(m.strain_id, []) as Array).has(mutation_id)


func is_mutation_pending(mutation_id: String) -> bool:
	for job: Dictionary in pending_mutations:
		if String(job["id"]) == mutation_id:
			return true
	return false


func mutate_reason(mutation_id: String) -> String:
	var econ: EconomyConfig = GardenNetwork.economy
	var m: MutationData = catalog.mutations.get(mutation_id)
	if m == null:
		return "Pick a mutation"
	if not is_unlocked(m.strain_id):
		return "Unlock the strain first"
	if not is_mutation_known(mutation_id):
		return "Unknown: find its material first"
	if is_mutation_applied(mutation_id):
		return "Already mutated"
	if is_mutation_pending(mutation_id):
		return "Mutating..."
	var have: int = material_count(m.material_id)
	if have < m.material_count:
		return "✕ Need %s ×%d (have %d)" % [(catalog.materials[m.material_id] as MaterialData).display_name,
			m.material_count, have]
	if GardenNetwork.biomass < econ.mutate_biomass:
		return "Need %d more Biomass" % (econ.mutate_biomass - GardenNetwork.biomass)
	if GardenNetwork.energy < float(econ.mutate_energy):
		return "Need %d more Nature energy" % ceili(float(econ.mutate_energy) - GardenNetwork.energy)
	return ""


func start_mutation(mutation_id: String) -> bool:
	if mutate_reason(mutation_id) != "":
		return false
	var econ: EconomyConfig = GardenNetwork.economy
	if not GardenNetwork.try_spend(econ.mutate_biomass, econ.mutate_energy):
		return false
	var m: MutationData = catalog.mutations[mutation_id]
	inventory[m.material_id] = material_count(m.material_id) - m.material_count
	pending_mutations.append({"id": mutation_id, "remaining": m.seconds, "total": m.seconds})
	lab_changed.emit()
	return true


func _tick_mutations(delta: float) -> void:
	for i: int in range(pending_mutations.size() - 1, -1, -1):
		var job: Dictionary = pending_mutations[i]
		job["remaining"] = float(job["remaining"]) - delta
		if float(job["remaining"]) > 0.0:
			continue
		pending_mutations.remove_at(i)
		var m: MutationData = catalog.mutations[String(job["id"])]
		if not strain_mutations.has(m.strain_id):
			strain_mutations[m.strain_id] = []
		(strain_mutations[m.strain_id] as Array).append(m.id)
		GardenNetwork.log_event("★ Mutation complete: %s (future units of the strain)" % m.display_name,
			Color(0.75, 1.0, 0.55))
		lab_changed.emit()
