class_name StrainData
extends Resource
## A plant strain (Stage 4 §2.2). Unlocked once with its material + 15 biomass
## + 10 nature energy; then any of its unit forms can be grown.

@export var id: String = ""
@export var display_name: String = ""
@export var unlock_material_id: String = ""
@export var unit_form_ids: PackedStringArray = PackedStringArray()
@export var base_trait_ids: PackedStringArray = PackedStringArray()
@export_multiline var codex_text: String = ""
