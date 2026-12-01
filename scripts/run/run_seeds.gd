class_name RunSeeds
extends RefCounted
## Which bud seeds Albie can plant in this run (Locked Decision 13): the starting
## three, plus seeds that turn up as random offers after certain surges.
## Static run state; RunState resets it on regrow. Numbers: data/seeds.json.
## Classic mode (albie off): every seed is plantable.

const DATA_PATH := "res://data/seeds.json"

static var found: Array[String] = []   # pool seeds offered so far this run


static func data() -> Dictionary:
	return DataFile.load_json(DATA_PATH)


## True if the bud `form_id` can be planted now. Creep Blooms always can.
static func is_unlocked(form_id: String) -> bool:
	if not Scope.on("albie"):
		return true
	if not (data().get("pool", []) as Array).has(form_id):
		return true   # starting seeds and Creep Blooms
	return found.has(form_id)


## Called when a surge ends: maybe offer a new seed. Returns its form id, or "".
static func on_surge_ended(surge_number: int) -> String:
	if not Scope.on("albie"):
		return ""
	var due: bool = false
	for n: Variant in data().get("offer_after_surges", []):
		if int(n) == surge_number:
			due = true
	if not due:
		return ""
	var left: Array[String] = []
	for id: Variant in data().get("pool", []):
		if not found.has(String(id)):
			left.append(String(id))
	if left.is_empty():
		return ""
	var pick: String = left.pick_random()
	found.append(pick)
	return pick


## Buds may only be moved between surges (unless a mutation says otherwise).
static func can_move_now() -> bool:
	if not Scope.on("albie") or not bool(data().get("move_between_surges_only", true)):
		return true
	return SurgeDirector.phase != SurgeDirector.Phase.ACTIVE


static func reset() -> void:
	found.clear()
