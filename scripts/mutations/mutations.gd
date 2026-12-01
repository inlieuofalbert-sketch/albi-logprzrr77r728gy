class_name Mutations
extends RefCounted
## The run's mutations (Mutation_System_v1, demo pool of 6). Static state: it
## lives as long as the run; RunState.reset clears it on regrow.
## Definitions, offer rules and numbers: data/mutations.json.

const DATA_PATH := "res://data/mutations.json"

static var picked: Array[String] = []


static func data() -> Dictionary:
	return DataFile.load_json(DATA_PATH)


static func defs() -> Dictionary:
	return data().get("mutations", {})


static func def(id: String) -> Dictionary:
	return defs().get(id, {})


## True if Albie has this mutation in the current run.
static func has(id: String) -> bool:
	return picked.has(id) and Scope.on("albie")


## A number from a mutation's entry (e.g. num("bone_spitter", "damage", 18)).
static func num(id: String, key: String, default: float) -> float:
	return float(def(id).get(key, default))


static func pick(id: String) -> void:
	if not picked.has(id):
		picked.append(id)


static func reset() -> void:
	picked.clear()


static func path_of(id: String) -> String:
	return String(def(id).get("path", ""))


static func path_name(path: String) -> String:
	return String((data().get("paths", {}) as Dictionary).get(path, {}).get("name", path.capitalize()))


static func path_question(path: String) -> String:
	return String((data().get("paths", {}) as Dictionary).get(path, {}).get("question", ""))


static func path_color(path: String) -> Color:
	var c: Variant = (data().get("paths", {}) as Dictionary).get(path, {}).get("color", [1, 1, 1])
	if c is Array and (c as Array).size() >= 3:
		return Color(float(c[0]), float(c[1]), float(c[2]))
	return Color.WHITE


## Up to offer_size unpicked mutations. The run's first offer has one from each
## path; later ones draw from whatever is left. Empty = nothing left to offer.
static func make_offer() -> Array[String]:
	var size: int = int(data().get("offer_size", 3))
	var remaining: Array[String] = []
	for id: String in defs().keys():
		if not picked.has(id):
			remaining.append(id)
	var out: Array[String] = []
	if remaining.is_empty():
		return out
	if picked.is_empty():
		for path: String in (data().get("paths", {}) as Dictionary).keys():
			var in_path: Array[String] = []
			for id: String in remaining:
				if path_of(id) == path:
					in_path.append(id)
			if not in_path.is_empty() and out.size() < size:
				out.append(in_path.pick_random())
		return out
	remaining.shuffle()
	for id: String in remaining:
		if out.size() >= size:
			break
		out.append(id)
	return out
