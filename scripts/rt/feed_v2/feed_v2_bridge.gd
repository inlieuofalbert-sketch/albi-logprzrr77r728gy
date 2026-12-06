class_name FeedV2Bridge
extends RefCounted
## Connects RtSim (unchanged rules) to FeedV2Runtime. Read-only toward the simulation: it never changes
## food, bodies, timers, targets or events. The simulation alone decides and pays.
##
## Mapping (current rules, nothing new): Albi claims a body in reach (albi.swallowing), waits
## cfg.albi.swallow_time, and RtSim._pay_swallow pays once. While an enemy is in his reach the swallow
## does not advance (he bites instead): that is a hold. albi_bite events drive the body-bite clip.
## Feed frame 55 is shown on exactly the tick the simulation pays. A cancelled meal (Albi dies, the body
## vanishes) clears every track at once and the real body is drawn again.
##
## The swallowed prey is a corpse under the current rules, so live = false (fixed pose, no struggle).

const FPS: float = 60.0

var rt: FeedV2Runtime
var body_id: int = -1
var to_native: Callable  # ground position -> native 480 x 270 position
var log: Array = []


func _init(style: String = "vine", native_of: Callable = Callable()) -> void:
	rt = FeedV2Runtime.new(FeedV2View.kits())
	rt.style = style
	to_native = native_of


static func species_of(kind: String) -> String:
	return "roach" if kind.contains("roach") or kind.contains("beetle") else "rat"


func hidden_body() -> int:
	return body_id if rt.meal else -1


func _sim_frame(sim: RtSim) -> int:
	var st: float = float(sim.cfg["albi"]["swallow_time"])
	var elapsed: float = st - float(sim.albi["swallow_left"])
	var lead: float = st - FeedV2Runtime.SW / FPS
	return mini(int(floor((elapsed - lead) * FPS + 0.0001)), FeedV2Runtime.SW - 1)


## Call once per rendered 60 Hz frame after the simulation stepped and before its events are cleared.
## new_events: the simulation events produced since the last call (defaults to sim.events, for callers
## that clear events every frame). Pass a slice when the caller steps the simulation several times per frame.
func update(sim: RtSim, new_events = null) -> Dictionary:
	if sim.phase != "play":
		if rt.meal or rt.tail:
			rt.clear_all("albi_gone")
		body_id = -1
		return rt.view()
	var sw: int = int(sim.albi["swallowing"])
	var fs: int = rt.f_sim
	var held: bool = false
	if body_id >= 0 and sw == body_id:
		fs = _sim_frame(sim)
		held = int(sim.albi["target"]) >= 0
	rt.tick(fs, held)
	if body_id >= 0 and sw != body_id:
		if sim.stats["paid_ids"].has(body_id):
			rt.paid()
			log.append({"t": sim.t, "what": "paid_frame55", "body": body_id})
		else:
			rt.cancel("not_paid")
			log.append({"t": sim.t, "what": "cancel", "body": body_id})
		body_id = -1
	if sw >= 0 and body_id < 0:
		var b: Dictionary = sim._body_by_id(sim.fl(), sw)
		if not b.is_empty():
			body_id = sw
			var off: Vector2 = Vector2.ZERO
			if to_native.is_valid():
				off = (to_native.call(b["pos"]) as Vector2) - Vector2(179.0 + 25.5, 128.0 + 32.0)
			rt.start_meal(species_of(String(b["kind"])), off.round(), false, _sim_frame(sim))
			log.append({"t": sim.t, "what": "start", "body": body_id, "off": off.round()})
	for e: Dictionary in (sim.events if new_events == null else new_events):
		if e["fx"] == "albi_bite":
			rt.albi_bit()
	return rt.view()
