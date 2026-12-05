class_name FeedV2Approach
extends RefCounted
## Live-prey approach into feeding range (isolated replay only; under the current rules a live rat is
## bitten, not swallowed, so gameplay never hands a live walker into a feed). Walk phase comes from the
## distance still to travel, so the cycle lands exactly on the handoff pose whatever the speed.
##
## Handoff repair (no new art): the rat approach v1 settle ends on the Dec 4 corrected feed frame 0;
## the Dec 5 feeds start 2 px right and 1 px up, so the whole approach is drawn shifted by RAT_REPAIR and
## its last settle frame is then pixel-identical to the new feeds' frame 0. The roach has no settle; walk
## phase 0 shifted by ROACH_REPAIR is pixel-identical to the roach feeds' frame 0.

const RAT_REPAIR: Vector2i = Vector2i(2, -1)
const ROACH_REPAIR: Vector2i = Vector2i(-10, 1)
const RAT_STRIDE: float = 19.25  # native px per 24-frame cycle (package manifest; illustrative)
const ROACH_STRIDE: float = 16.0  # provisional: the roach package gives no stride
const SETTLE_FRAMES: int = 12

var species: String


func _init(sp: String) -> void:
	species = sp


## Walk phase for `d` native px still to go. Rat: phase 23 on arrival, then the 12-frame settle.
## Roach: phase 0 on arrival (that pose is the feed's frame 0).
func walk_phase(d: float) -> int:
	var stride: float = RAT_STRIDE if species == "rat" else ROACH_STRIDE
	var arrive: int = 23 if species == "rat" else 0
	return posmod(arrive - int(floor(d / stride * 24.0 + 0.0001)), 24)


func pos_at(d: float) -> Vector2:
	return Vector2(-d, 0.0)


func repair() -> Vector2i:
	return RAT_REPAIR if species == "rat" else ROACH_REPAIR


## Prey track for a walker `d` px from the handoff point, or settling (settle_i 0..11, rat only).
func prey_view(d: float, settle_i: int = -1) -> Dictionary:
	var off: Vector2i = Vector2i(roundi(-d), 0) + repair()
	if settle_i >= 0:
		return {"key": "rat_settle", "frame": settle_i, "off": RAT_REPAIR, "clip": false}
	return {"key": species + "_walk", "frame": walk_phase(d), "off": off, "clip": false}
