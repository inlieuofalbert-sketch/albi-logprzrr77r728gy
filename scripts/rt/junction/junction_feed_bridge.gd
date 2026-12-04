class_name JunctionFeedBridge
extends RefCounted
## Connects the existing confirmed feed action in RtSim to the junction feed clip. Read-only toward
## the simulation: it never changes food, bodies, timers or targets. The simulation alone pays.
##
## The existing action (unchanged rules): with nothing to bite, Albi claims a body within reach
## (albi.swallowing = body id, the body is reserved: no digestion, no other swallower), waits
## cfg.albi.swallow_time (1.2 s), then pays once in RtSim._pay_swallow and removes the body.
##
## Timing bridge: the art's proposed swallow is frame 55 (916.667 ms); the sim pays at 1200 ms.
## While the sim is swallowing, the clip frame is derived from the sim's own swallow progress with a
## lead-in hold, so frame 55 appears on exactly the tick the sim pays. Frames 56-95 then play on sim
## time after the payment, and the clip returns to exact idle. Pausing or speeding the sim moves the
## clip with it. If the swallow ends without payment (Albi dies, body vanishes, sim reset), the clip is
## cancelled at once and the body is no longer hidden.
##
## Stalls: in the existing rules a prey entering Albi's reach pauses his swallow while he bites (the
## claimed body waits). Before the root has gripped (frames below GRIP_FRAME) the bridge then shows
## Albi idle and lets the real body be drawn normally, so no frozen extra rat appears; once the root
## holds the prey, the clip holds its frame until the sim's swallow resumes.

const FPS: float = 60.0
const SWALLOW_FRAME: int = 55
const LAST_FRAME: int = 95
const GRIP_FRAME: int = 20  # from here the root holds the prey (first contact frame in the kit)

var state: String = "idle"  # idle | pre (before the sim pays) | post (after the sim paid)
var body_id: int = -1  # body being fed (hidden from the normal drawing while pre)
var paid_t: float = 0.0
var frame: int = -1  # -1 = idle
var stalled: bool = false  # sim swallow paused by Albi biting, before the root has gripped
var log: Array = []  # [{t, what, body}] for checks


func hidden_body() -> int:
	return body_id if state == "pre" and not stalled else -1


func _lead(sim: RtSim) -> float:
	return float(sim.cfg["albi"]["swallow_time"]) - SWALLOW_FRAME / FPS


func _note(sim: RtSim, what: String) -> void:
	log.append({"t": snappedf(sim.t, 0.0001), "what": what, "body": body_id, "frame": frame})


func cancel(sim: RtSim, why: String) -> void:
	if state == "idle":
		return
	_note(sim, "cancel:" + why)
	state = "idle"
	body_id = -1
	frame = -1
	stalled = false


## Call once per rendered frame after the simulation has stepped. Returns the clip frame (-1 idle).
func update(sim: RtSim) -> int:
	if sim.phase != "play":
		cancel(sim, "albi_gone")
		return frame
	var sw: int = int(sim.albi["swallowing"])
	if state == "post":
		if sw >= 0 and sw != body_id:  # a new meal began before the tail finished: cut to it
			_note(sim, "cut_for_new_meal")
			state = "idle"
		else:
			frame = SWALLOW_FRAME + int(floor((sim.t - paid_t) * FPS + 0.0001))
			if frame > LAST_FRAME:
				state = "idle"
				body_id = -1
				frame = -1
				_note(sim, "idle")
			return frame
	if state == "idle":
		if sw < 0:
			frame = -1
			return frame
		state = "pre"
		body_id = sw
		_note(sim, "start")
	# state == "pre"
	if sw == body_id:
		var st: float = float(sim.cfg["albi"]["swallow_time"])
		var elapsed: float = st - float(sim.albi["swallow_left"])
		var f: int = clampi(int(floor((elapsed - _lead(sim)) * FPS + 0.0001)), 0, SWALLOW_FRAME - 1)
		var biting: bool = int(sim.albi["target"]) >= 0
		var now_stalled: bool = biting and f < GRIP_FRAME
		if now_stalled != stalled:
			stalled = now_stalled
			_note(sim, "stall_before_grip" if stalled else "resume")
		frame = -1 if stalled else f
		return frame
	# the sim stopped swallowing this body: paid (frame 55 now) or interrupted (cancel)
	if sim.stats["paid_ids"].has(body_id):
		state = "post"
		paid_t = sim.t
		frame = SWALLOW_FRAME
		_note(sim, "swallow_frame_at_payment")
		return frame
	cancel(sim, "not_paid")
	return update(sim) if sw >= 0 else frame
