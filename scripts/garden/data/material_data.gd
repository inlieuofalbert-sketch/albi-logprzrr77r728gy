class_name MaterialData
extends Resource
## An unlock or crafting material (Stage 4 §2.2).

enum Source { MARKET, WILD_DROP, RIFT, VERMIN_DROP }

@export var id: String = ""
@export var display_name: String = ""
@export var source: Source = Source.MARKET
@export var source_text: String = ""   ## Shown in the Codex: where to get it.
