extends RefCounted

const RAT := [
	{"name": "Sewer Brown", "tint": Color.WHITE, "length": 1.0, "girth": 1.0},
	{"name": "Rustback", "tint": Color(1.15, 0.94, 0.81), "length": 0.97, "girth": 1.13},
	{"name": "Slate", "tint": Color(0.87, 0.97, 1.13), "length": 1.10, "girth": 0.91},
	{"name": "Dustcoat", "tint": Color(1.22, 1.16, 1.09), "length": 0.92, "girth": 0.97},
]
const ROACH := [
	{"name": "Sewer Red", "tint": Color.WHITE, "length": 1.0, "girth": 1.0},
	{"name": "Amber Shell", "tint": Color(1.16, 1.30, 1.00), "length": 0.96, "girth": 1.12},
	{"name": "Soot Shell", "tint": Color(0.77, 0.82, 0.94), "length": 1.10, "girth": 0.92},
	{"name": "Copper Shell", "tint": Color(1.23, 0.93, 0.80), "length": 1.04, "girth": 1.05},
]


static func index_for_spawn(appearance_seed: int) -> int:
	# A separate, stable seed gives a 50% baseline and distributes the other half.
	var roll := posmod(hash(appearance_seed), 6)
	return maxi(0, roll - 2)


static func profile(species: StringName, index: int) -> Dictionary:
	var variants := ROACH if species == &"roach" else RAT
	return variants[clampi(index, 0, variants.size() - 1)]


static func visual_scale(appearance: Dictionary, facing: Vector2) -> Vector2:
	var direction := facing.normalized()
	var lateral := direction.x * direction.x if facing != Vector2.ZERO else 1.0
	var length: float = appearance["length"]
	var girth: float = appearance["girth"]
	return Vector2(lerpf(girth, length, lateral), lerpf(length, girth, lateral))
