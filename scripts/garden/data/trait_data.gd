class_name TraitData
extends Resource
## One strain trait (Stage 4 §2.2). Names are [SLICE]; effects and tells are
## placeholders until balancing. Every trait keeps a visible tell on the plant.

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
## What the player can SEE on the plant when it has this trait.
@export var visual_tell: String = ""
## Placeholder stat changes, e.g. {"hp_mult": 1.25}. Applied once combat exists.
@export var stat_mods: Dictionary = {}
@export var ability_id: String = ""
## UnitFormData.AttackKind this trait needs, or -1 if it works on any form.
@export var requires_attack_kind: int = -1
## Network behaviour hooks, e.g. "root_harden", "backup_cling".
@export var network_tags: PackedStringArray = PackedStringArray()
