class_name MutationData
extends Resource
## A strain mutation (Stage 4: known mutation + material, 20 Biomass + 15 Nature).
## Adds a trait option, upgrades an option, or unlocks a variant look.
## FUTURE units only: existing plants and saved templates keep their traits.
## Listed in Mutate once Will has seen its material; before that the Codex shows
## the vague, funny hint. All content is [DEFAULT] (Stage 4 §5 open item 4).

enum Kind { ADD_TRAIT, UPGRADE_TRAIT, VARIANT }

@export var id: String = ""
@export var strain_id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.ADD_TRAIT
@export var material_id: String = ""
@export var material_count: int = 1
@export var adds_trait_id: String = ""        ## ADD_TRAIT, and the new trait of UPGRADE_TRAIT
@export var replaces_trait_id: String = ""    ## UPGRADE_TRAIT: the option it replaces
@export var variant_name: String = ""         ## VARIANT
@export var variant_color: Color = Color.WHITE
@export var hint: String = ""                 ## Codex hint before the material is seen
@export var seconds: float = 120.0            ## Play time ("Ready in 2:00")
