class_name PlantCatalog
extends RefCounted
## ALL static plant content for the vertical slice, in one place.
## Source: Stage 4 Hand-off v1.3 (strains, forms, 16 traits, 4 materials).
## Names are [SLICE]; numbers marked [DEFAULT] are placeholders for balancing.
## Later this can move to .tres files without changing the rest of the code:
## everything else reads content only through these dictionaries.

var materials: Dictionary = {}   # id -> MaterialData
var traits: Dictionary = {}      # id -> TraitData
var forms: Dictionary = {}       # id -> UnitFormData
var strains: Dictionary = {}     # id -> StrainData
var strain_order: PackedStringArray = PackedStringArray()
var parts: Dictionary = {}       # id -> GraftPartData
var part_order: PackedStringArray = PackedStringArray()
var mutations: Dictionary = {}   # id -> MutationData
## Vermin material drops [DEFAULT]: deterministic, never random (Stage 4: no random drops).
## type -> [material_id, kills per drop]
var vermin_drops: Dictionary = {
	"rat": ["rat_tail", 4],
	"roach": ["chitin_shard", 1],
	"gnat": ["gnat_wing", 1],
}


func _init() -> void:
	_build_materials()
	_build_traits()
	_build_forms()
	_build_combat()
	_build_strains()
	_build_sockets()
	_build_parts()
	_build_mutations()


func get_strain_for_form(form_id: String) -> StrainData:
	var form: UnitFormData = forms.get(form_id)
	return strains.get(form.strain_id) if form != null else null


## True if a trait has any effect on this form (e.g. Needle Volley needs a needle attack).
func trait_applies(trait_id: String, form_id: String) -> bool:
	var t: TraitData = traits.get(trait_id)
	var f: UnitFormData = forms.get(form_id)
	if t == null or f == null:
		return false
	return t.requires_attack_kind < 0 or t.requires_attack_kind == int(f.attack_kind)


# ---------------------------------------------------------------------------

func _build_materials() -> void:
	_material("rare_cactus_fruit", "Rare Cactus Fruit", MaterialData.Source.MARKET, "City market")
	_material("maw_root", "Maw Root", MaterialData.Source.WILD_DROP, "A flesh-eating wild plant beast")
	_material("sanguine_sap", "Sanguine Sap", MaterialData.Source.WILD_DROP, "A blood-feeding wild plant beast")
	_material("caustic_bladder", "Caustic Bladder", MaterialData.Source.WILD_DROP, "An acid-producing wild plant beast")
	# Mutation materials from surges [DEFAULT]
	_material("rat_tail", "Rat Tail", MaterialData.Source.VERMIN_DROP, "Surges: 1 per 4 Mutant Rats defeated")
	_material("chitin_shard", "Chitin Shard", MaterialData.Source.VERMIN_DROP, "Surges: 1 per Armored Roach defeated")
	_material("gnat_wing", "Gnat Wing", MaterialData.Source.VERMIN_DROP, "Surges: 1 per Sewer Gnat defeated")


func _build_traits() -> void:
	var NEEDLE: int = UnitFormData.AttackKind.NEEDLE
	# Cactus strain
	_trait("hardened_rind", "Hardened Rind", "Increases durability.", "thick grey bark plates", {"hp_mult": 1.25})
	_trait("root_anchor", "Root Anchor", "Makes connected roots harder to sever.", "roots fanning into the floor", {}, "", -1, ["root_harden"])
	_trait("barbed_surface", "Barbed Surface", "Retaliates against nearby melee attackers.", "hooked spines", {}, "retaliate")
	_trait("needle_volley", "Needle Volley", "Modifies the unit's needle attack.", "extra needle clusters", {}, "needle_volley", NEEDLE)
	# Flesh-Eater strain
	_trait("quick_digestion", "Quick Digestion", "Processes absorbed flesh faster.", "glowing gut sac", {"digest_mult": 1.5})
	_trait("wide_maw", "Wide Maw", "Improves close-range coverage.", "wider jaw", {"range_add": 0.5})
	_trait("rooted_jaw", "Rooted Jaw", "Makes the plant harder to displace: takes 15% less damage.", "root collar around the stem", {"knockback_resist": 1.0, "damage_taken_mult": 0.85})
	_trait("biomass_reserve", "Biomass Reserve", "Stores extra biomass during a surge and transfers +5 when it ends.", "bulging storage bulb", {"biomass_store_mult": 1.5, "surge_biomass": 5.0})
	# Blood-Drinker strain
	_trait("blood_scent", "Blood Scent", "Prioritizes wounded enemies.", "twitching red feelers", {}, "target_wounded")
	_trait("siphon_roots", "Siphon Roots", "Restores a small amount of health to a connected ally.", "pulsing roots", {}, "siphon_heal")
	_trait("deep_vessel", "Deep Vessel", "Increases blood-processing capacity.", "taller pitcher", {"blood_process_mult": 1.5})
	_trait("clinging_vines", "Clinging Vines", "Stays connected more easily when roots are damaged.", "vines wrapped around the base", {}, "", -1, ["backup_cling"])
	# Acid Vat strain
	_trait("corrosive_blend", "Corrosive Blend", "Improves armor damage.", "green-yellow fizz", {"armor_damage_mult": 1.5})
	_trait("wide_spray", "Wide Spray", "Increases attack area.", "flared spout", {"area_mult": 1.3})
	_trait("lingering_acid", "Lingering Acid", "Leaves a short-lived damage zone.", "dripping rim", {}, "acid_pool")
	_trait("reinforced_vessel", "Reinforced Vessel", "Increases its durability.", "banded vat", {"hp_mult": 1.25})
	# Mutation-only trait options [DEFAULT]
	_trait("plated_spines", "Plated Spines", "Chitin-plated spines: tougher, and hits a little harder.", "armor ridges along the spines", {"hp_mult": 1.15, "dmg_mult": 1.1})
	_trait("iron_rind", "Iron Rind", "Upgraded Hardened Rind.", "dark iron-grey bark plates", {"hp_mult": 1.45})
	_trait("gnat_snapper", "Gnat Snapper", "Snaps flying vermin out of the air.", "upward-tilted jaw", {"hits_flying": 1.0})
	_trait("gaping_maw", "Gaping Maw", "Upgraded Wide Maw: much longer reach.", "huge unhinged jaw", {"range_add": 1.0})
	_trait("thick_blood", "Thick Blood", "Slowly regenerates health.", "syrupy dark veins", {"regen_per_sec": 1.0})
	_trait("chitin_melt", "Chitin Melt", "Acid eats straight through armor.", "orange-tinted acid", {"armor_pierce": 1.0, "dmg_mult": 1.1})
	_trait("deluge_spray", "Deluge Spray", "Upgraded Wide Spray: a much bigger splash.", "double flared spout", {"area_mult": 1.6})


func _build_forms() -> void:
	# grow costs inside the approved 20–30 biomass / 8–12 energy ranges [DEFAULT]
	_form("cactus_brute", "cactus", "Cactus Brute", "Durable front-line unit that holds a narrow route",
		"Broad body, thick roots, large spines", UnitFormData.AttackKind.MELEE, 25, 10, 256, Color(0.35, 0.6, 0.3))
	_form("needle_spitter", "cactus", "Needle Spitter", "Ranged unit that pressures distant or flying enemies",
		"Upright stalk, visible needle clusters", UnitFormData.AttackKind.NEEDLE, 22, 9, 256, Color(0.55, 0.75, 0.35))
	_form("flesh_eater", "flesh_eater", "Flesh-Eater", "Close attacker that processes flesh into biomass",
		"Wide toothed bloom, jaw-like silhouette", UnitFormData.AttackKind.MAW, 24, 10, 128, Color(0.75, 0.35, 0.45))
	_form("blood_drinker", "blood_drinker", "Blood-Drinker", "Support plant that converts blood into biomass or sustains nearby plants",
		"Dark red veins and pulsing pitcher shape", UnitFormData.AttackKind.SIPHON, 26, 11, 128, Color(0.55, 0.08, 0.15))
	_form("acid_vat", "acid_vat", "Acid Vat", "Back-line area attacker against clustered or armored enemies",
		"Bulbous translucent vat with bright acid color", UnitFormData.AttackKind.ACID, 28, 12, 128, Color(0.6, 0.95, 0.2))


## Combat placeholders [DEFAULT]; balancing pass later.
func _build_combat() -> void:
	_combat("cactus_brute", 200.0, 8.0, 1.6, 1.0, false, 0.0, true, 1, 0, 0.0)
	_combat("needle_spitter", 70.0, 10.0, 7.0, 1.2, true, 0.0, false, 1, 0, 0.0)
	_combat("flesh_eater", 120.0, 14.0, 1.8, 1.1, false, 0.0, false, 4, 0, 0.0)
	_combat("blood_drinker", 90.0, 5.0, 4.0, 1.0, false, 0.0, false, 1, 1, 3.0)
	_combat("acid_vat", 100.0, 9.0, 6.0, 1.8, false, 2.0, false, 1, 0, 0.0)
	_apply_bud_overrides()


## data/buds.json: per-bud stat overrides (balance lives in data files). Keys are
## UnitFormData properties, e.g. {"acid_vat": {"max_hp": 170}}.
func _apply_bud_overrides() -> void:
	var d: Dictionary = DataFile.load_json("res://data/buds.json")
	for id: String in d.keys():
		if id.begins_with("_") or not forms.has(id):
			continue
		var f: UnitFormData = forms[id]
		var o: Dictionary = d[id]
		for key: String in o.keys():
			if key.begins_with("_"):
				continue
			if key in f:
				f.set(key, o[key])
			else:
				push_warning("data/buds.json: %s has no stat '%s'" % [id, key])


func _combat(id: String, hp: float, dmg: float, rng: float, interval: float, air: bool,
		area: float, taunt: bool, on_kill: int, per_hit: int, heal: float) -> void:
	var f: UnitFormData = forms[id]
	f.max_hp = hp
	f.damage = dmg
	f.attack_range = rng
	f.attack_interval = interval
	f.can_hit_flying = air
	f.area_radius = area
	f.taunts = taunt
	f.biomass_on_kill = on_kill
	f.biomass_per_hit = per_hit
	f.heal_allies_per_hit = heal


func _build_strains() -> void:
	_strain("cactus", "Cactus strain", "rare_cactus_fruit", ["cactus_brute", "needle_spitter"],
		["hardened_rind", "root_anchor", "barbed_surface", "needle_volley"])
	_strain("flesh_eater", "Flesh-Eater strain", "maw_root", ["flesh_eater"],
		["quick_digestion", "wide_maw", "rooted_jaw", "biomass_reserve"])
	_strain("blood_drinker", "Blood-Drinker strain", "sanguine_sap", ["blood_drinker"],
		["blood_scent", "siphon_roots", "deep_vessel", "clinging_vines"])
	_strain("acid_vat", "Acid Vat strain", "caustic_bladder", ["acid_vat"],
		["corrosive_blend", "wide_spray", "lingering_acid", "reinforced_vessel"])


## Graft sockets per form [DEFAULT].
func _build_sockets() -> void:
	(forms["cactus_brute"] as UnitFormData).graft_sockets = PackedStringArray(["stem", "crown"])
	(forms["needle_spitter"] as UnitFormData).graft_sockets = PackedStringArray(["crown", "organ"])
	(forms["flesh_eater"] as UnitFormData).graft_sockets = PackedStringArray(["stem", "organ"])
	(forms["blood_drinker"] as UnitFormData).graft_sockets = PackedStringArray(["stem", "crown"])
	(forms["acid_vat"] as UnitFormData).graft_sockets = PackedStringArray(["organ", "crown"])


## Graft parts [DEFAULT] (Stage 4 §5 open item 5).
func _build_parts() -> void:
	_part("needle_crown", "Needle Crown", "crown", {"dmg_mult": 1.2}, 0.5, "Needle Crown: +20% damage", "ring of needles on top")
	_part("spore_pod", "Spore Pod", "crown", {"hits_flying": 1.0, "range_add": 1.0}, 0.5, "Spore Pod: hits flying vermin, +1 m range", "puffy pod on the crown")
	_part("vein_sac", "Vein Sac", "stem", {"regen_per_sec": 1.5}, 0.5, "Vein Sac: regenerates 1.5 HP/s", "pulsing red sac on the stem")
	_part("thorn_bark", "Thorn Bark", "stem", {"hp_mult": 1.3}, 0.5, "Thorn Bark: +30% HP", "thorny bark collar")
	_part("acid_gland", "Acid Gland", "organ", {"armor_pierce": 1.0}, 1.0, "Acid Gland: attacks ignore armor", "glowing green gland")


## Mutations [DEFAULT] (Stage 4 §5 open item 4): two per strain.
func _build_mutations() -> void:
	var ADD: int = MutationData.Kind.ADD_TRAIT
	var UP: int = MutationData.Kind.UPGRADE_TRAIT
	var VAR: int = MutationData.Kind.VARIANT
	_mutation("m_plated_spines", "cactus", "Plated Spines", ADD, "chitin_shard", 2, "plated_spines", "",
		"Bugs get to wear armor. Why shouldn't a cactus?")
	_mutation("m_iron_rind", "cactus", "Iron Rind", UP, "rat_tail", 3, "iron_rind", "hardened_rind",
		"Something tough and stringy might toughen the rind. Ew.")
	_mutation("m_gnat_snapper", "flesh_eater", "Gnat Snapper", ADD, "gnat_wing", 2, "gnat_snapper", "",
		"It keeps snapping at the buzzing things and missing. Help it.")
	_mutation("m_gaping_maw", "flesh_eater", "Gaping Maw", UP, "rat_tail", 3, "gaping_maw", "wide_maw",
		"Feed it enough tails and its jaw might just... unhinge.")
	_mutation("m_thick_blood", "blood_drinker", "Thick Blood", ADD, "rat_tail", 2, "thick_blood", "",
		"Rat blood is disgusting. Your Blood-Drinker disagrees.")
	_mutation("m_pale_pitcher", "blood_drinker", "Pale Pitcher (look)", VAR, "gnat_wing", 1, "", "",
		"Translucent wings, translucent pitcher? Fashion is pain.", "Pale pitcher", Color(0.85, 0.7, 0.75))
	_mutation("m_chitin_melt", "acid_vat", "Chitin Melt", ADD, "chitin_shard", 2, "chitin_melt", "",
		"Roach shells hiss when they touch acid. Interesting...")
	_mutation("m_deluge_spray", "acid_vat", "Deluge Spray", UP, "gnat_wing", 2, "deluge_spray", "wide_spray",
		"Wings flap. Spray spreads. You do the math.")


func _part(id: String, name: String, socket: String, mods: Dictionary, upkeep: float, graft_trait: String, tell: String) -> void:
	var p := GraftPartData.new()
	p.id = id
	p.display_name = name
	p.socket = socket
	p.stat_mods = mods
	p.upkeep_delta = upkeep
	p.graft_trait = graft_trait
	p.visual_tell = tell
	p.source_text = "Surge Report reward (one per surge, in rotation)"
	parts[id] = p
	part_order.append(id)


func _mutation(id: String, strain_id: String, name: String, kind: int, material: String, count: int,
		adds: String, replaces: String, hint: String, variant: String = "", color: Color = Color.WHITE) -> void:
	var m := MutationData.new()
	m.id = id
	m.strain_id = strain_id
	m.display_name = name
	m.kind = kind as MutationData.Kind
	m.material_id = material
	m.material_count = count
	m.adds_trait_id = adds
	m.replaces_trait_id = replaces
	m.hint = hint
	m.variant_name = variant
	m.variant_color = color
	mutations[id] = m


func mutations_for(strain_id: String) -> Array:
	var list: Array = []
	for m: MutationData in mutations.values():
		if m.strain_id == strain_id:
			list.append(m)
	return list


# ---------------------------------------------------------------------------

func _material(id: String, name: String, source: MaterialData.Source, source_text: String) -> void:
	var m := MaterialData.new()
	m.id = id
	m.display_name = name
	m.source = source
	m.source_text = source_text
	materials[id] = m


func _trait(id: String, name: String, description: String, tell: String, mods: Dictionary = {},
		ability: String = "", requires_kind: int = -1, tags: Array = []) -> void:
	var t := TraitData.new()
	t.id = id
	t.display_name = name
	t.description = description
	t.visual_tell = tell
	t.stat_mods = mods
	t.ability_id = ability
	t.requires_attack_kind = requires_kind
	t.network_tags = PackedStringArray(tags)
	traits[id] = t


func _form(id: String, strain_id: String, name: String, role: String, tells: String,
		kind: UnitFormData.AttackKind, biomass: int, energy: int, sprite_size: int, color: Color) -> void:
	var f := UnitFormData.new()
	f.id = id
	f.strain_id = strain_id
	f.display_name = name
	f.role = role
	f.visual_tells = tells
	f.attack_kind = kind
	f.grow_biomass = biomass
	f.grow_energy = energy
	f.sprite_size = sprite_size
	f.placeholder_color = color
	forms[id] = f


func _strain(id: String, name: String, material_id: String, form_ids: Array, trait_ids: Array) -> void:
	var s := StrainData.new()
	s.id = id
	s.display_name = name
	s.unlock_material_id = material_id
	s.unit_form_ids = PackedStringArray(form_ids)
	s.base_trait_ids = PackedStringArray(trait_ids)
	strains[id] = s
	strain_order.append(id)
