class_name PldScore
extends RefCounted
## Polite Little Diner v1 score (from the pack's review.gd / timing.json), as pure functions of the clip tick.
## Returns the frames to sample on the shared close-up layers: route frame (rear/prey/front), body frame and
## mouth frame (-1 = no mouth track) for the local clip; cheek / gulp poses for the chew and gulp phases.

static func local(tick: int) -> Dictionary:
	var t: int = clampi(tick, 0, 89)
	if t < 18:
		return {"vine": floori(28.0 * t / 17.0), "body": 95, "mouth": -1}
	if t < 66:
		var v: int = 29 + floori(16.0 * (t - 18) / 47.0)
		return {"vine": v, "body": mini(v, 45), "mouth": -1}
	if t < 72:
		return {"vine": 45, "body": 45, "mouth": -1}
	var w: int = 46 + t - 72
	return {"vine": w, "body": w, "mouth": w}


## Route frame shown on the roots during the cheek bump / gulp (roots retract: 64,66,..76 then 77).
static func vine_after(phase: String, k: int) -> int:
	return 64 + k * 2 if phase == "chew" else 77
