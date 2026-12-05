class_name FeedV3Bridge
extends FeedV2Bridge
## Feed runtime bridge for RtSim3's phased meal (pull -> entry -> chew -> gulp -> confirmed swallow).
## Read-only toward the simulation. The feed position comes from the simulation's own phase clock:
##   pull  -> feed frames -17..47 (compressed by Quick Pull), entry -> 48..51,
##   chew  -> holds the existing mouth-entry pose at frame 51 (the modular chew loop is a review candidate,
##            not approved, so it is not drawn), gulp -> 52..54; frame 55 on the payment tick (confirmed
##            swallow = gulp-local frame 3 = original source frame 55).


func _sim_frame(sim: RtSim) -> int:
	var s3: RtSim3 = sim as RtSim3
	if s3 == null or s3.meal.is_empty():
		return super._sim_frame(sim)
	return mini(s3.feed_frame(), FeedV2Runtime.SW - 1)
