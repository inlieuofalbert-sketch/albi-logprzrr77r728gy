class_name GraftPartData
extends Resource
## A graft part (Stage 4 §2 GraftPartData). One graft slot per individual plant,
## outside the 4 strain traits. Compatibility = the form has a matching socket.
## All content is [DEFAULT] placeholder (Stage 4 §5 open item 5).

@export var id: String = ""
@export var display_name: String = ""
@export var socket: String = ""                ## "crown", "stem" or "organ"
@export var stat_mods: Dictionary = {}         ## Same keys as TraitData.stat_mods
@export var upkeep_delta: float = 0.0          ## Extra Nature/min while grafted
@export var graft_trait: String = ""           ## Shown as the "Graft" trait chip
@export var visual_tell: String = ""
@export var source_text: String = ""
