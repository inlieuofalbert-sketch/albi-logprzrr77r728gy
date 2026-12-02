class_name UnitFormData
extends Resource
## A growable plant unit form (Stage 4 §2.2). Several forms can share one strain
## (Cactus strain → Cactus Brute + Needle Spitter).

enum AttackKind { MELEE, NEEDLE, MAW, SIPHON, ACID }

@export var id: String = ""
@export var strain_id: String = ""
@export var display_name: String = ""
@export var role: String = ""
@export var visual_tells: String = ""
@export var attack_kind: AttackKind = AttackKind.MELEE
@export var grow_biomass: int = 25          ## Approved range 20–30.
@export var grow_energy: int = 10           ## Approved range 8–12.
@export var grow_seconds: float = 90.0      ## [DEFAULT] play-time seconds.
@export var upkeep_per_min: float = 1.0     ## [DEFAULT] nature energy while active.
@export var sprite_size: int = 128          ## 256 for Brute/Spitter [SLICE].
@export var placeholder_color: Color = Color.WHITE  ## Used until PixelLab art exists.

## Graft sockets this form accepts ("crown", "stem", "organ") [DEFAULT].
@export var graft_sockets: PackedStringArray = PackedStringArray()

@export_group("Combat [DEFAULT] (Seedling values; Mature ×1.5, Evolved ×2.2)")
@export var max_hp: float = 100.0
@export var damage: float = 8.0
@export var attack_range: float = 1.8
@export var attack_interval: float = 1.0
@export var can_hit_flying: bool = false
@export var area_radius: float = 0.0          ## > 0 = splash damage (Acid Vat).
@export var taunts: bool = false              ## Vermin nearby prefer attacking it (Cactus Brute).
@export var nest_first: bool = false          ## Shoots a nest in range before other vermin (Acid Vat, data/buds.json)...
@export var nest_first_guard: float = 0.0     ## ...except vermin within this many metres of it (self-defence).
@export var biomass_on_kill: int = 1          ## Flesh absorbed when this unit kills.
@export var biomass_per_hit: int = 0          ## Blood absorbed per hit (Blood-Drinker).
@export var heal_allies_per_hit: float = 0.0  ## Blood-Drinker sustain to nearby plants.
