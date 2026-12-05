class_name FeedV2Runtime
extends RefCounted
## Feed runtime v2 (presentation only). Builds each displayed frame from separate tracks instead of
## playing one baked clip:
##   body | rear vine | prey | front vine | mouth_front, then the external stone lip (drawn by the scene).
##
## Three independent things are kept apart, as the Dec 5 handoff (77.4) asks:
##   1. simulation event state  - owned by RtSim, read by the bridge; this class never pays or decides.
##   2. feed position f         - where the meal is along the authored path (feed-local frames 0-95).
##   3. motion phases           - prey phase (mod 24) and vine phase (mod 32), advanced every tick and
##                                never reset by a hold, a bite or a resume.
## A hold pauses only f. The body track can be replaced for 24 ticks by the defensive bite clip.
##
## Timing contract: the bridge passes the simulation's own swallow progress as f_sim (feed frames,
## negative during the lead-in). Frame 55 is shown on the tick the simulation pays and on no other
## tick. Before that, f follows f_sim; after a hold it either waits (animated) until f_sim catches up or,
## if it fell behind, catches up linearly so it reaches 54 exactly when f_sim does.
##
## Corpses vs live prey: under the current rules Albi only swallows bodies, so the gameplay bridge
## always passes live = false and the prey holds one fixed pose (no struggle). live = true is for the
## isolated replay's illustrative live-capture demos only; it is not a rule.

const SW: int = 55  # feed-local swallow frame (prey gone)
const LAST: int = 95
const GRIP: int = 26  # completed grip; the supplied hold loop starts here
const OPEN: int = 40  # body frames 0-39 are the idle pose; the mouth opens from 40
const ENTRY: int = 51  # prey starts entering the mouth (authored prey shrinks/masks 51-54)
const BODY_IDLE_FROM: int = 70  # body frames 70-95 equal idle
const VINE_GONE_FROM: int = 77  # vine fully retracted
const BITE_LEN: int = 24
const LEAD: int = 17  # sim lead-in ticks before feed frame 0 (1.2 s - 55/60 s)
const ALBI_RECT: Rect2 = Rect2(44, 0, 36, 38)  # Albi's body in the cell (face, flower, cheeks)
const SLIDE_END: int = 8  # a real-position corpse reaches the grip start by feed frame 8 (tightening)

var species: String = "rat"
var style: String = "vine"  # vine (binding vine, has hold art) | root (mouth-entry v2 root feed, no hold art)
var live: bool = false
var kit: Dictionary = {}  # species -> runtime json (offsets, phases, hold map)

# current meal (before payment)
var meal: bool = false
var f: float = 0.0  # presentation feed position (negative = lead-in)
var f_sim: int = -LEAD
var p: int = 0  # prey phase (mod 24)
var v: int = 24  # vine phase (mod 32); authored frame 0 has vine phase 24
var hold: String = ""  # "" | lead | seek | ease | loop | late
var branch: String = "feed"  # vine branch for 27-54: feed (phase f+24) | cont (phase f+8)
var resume_snap: int = 0
var looped: bool = false  # the hold loop has been on screen since the grip; cleared when the pull starts  # last resume's vine phase snap (phase steps), for checks
var slide_from: Vector2 = Vector2.ZERO  # real-position start offset (cell px) of the corpse
var behind_rate: bool = false
# tail (after payment)
var tail: bool = false
var tail_f: float = 0.0
var tail_branch: String = "feed"
var tail_species: String = "rat"
# body override
var bite: int = -1
var bite_pending: bool = false
var log: Array = []
var ticks: int = 0


func _init(kits: Dictionary = {}) -> void:
	kit = kits


func _k() -> Dictionary:
	return kit[species]


## Feed frame shown (f can land on whole frames through float sums; the epsilon keeps 26.9999 at 27).
func fi() -> int:
	return int(floor(f + 0.0001))


func note(what: String) -> void:
	log.append({"tick": ticks, "what": what, "f": snappedf(f, 0.01), "f_sim": f_sim, "p": p, "v": v})


# ---------------- commands (from the bridge or a scripted scenario) ----------------

## A new meal is claimed. start_offset is the real body's position relative to the authored grip start,
## in native px (Vector2.ZERO = already in the lane, e.g. after an approach).
func start_meal(sp: String, start_offset: Vector2, is_live: bool = false, sim_frame: int = -LEAD) -> void:
	if meal:
		cancel("replaced")
	meal = true
	species = sp
	live = is_live
	f_sim = sim_frame
	f = float(sim_frame)
	p = 0
	v = 24
	hold = ""
	branch = "feed"
	slide_from = start_offset
	looped = false
	note("start")


func cancel(why: String) -> void:
	if not meal:
		return
	note("cancel:" + why)
	meal = false
	hold = ""


func clear_all(why: String) -> void:
	cancel(why)
	if tail:
		note("tail_cleared:" + why)
	tail = false
	bite = -1
	bite_pending = false


## The simulation paid for this meal on this tick: show frame 55 now and start the recovery tail.
func paid() -> void:
	if not meal:
		return
	f = SW
	tail = true
	tail_f = SW
	tail_branch = branch
	tail_species = species
	meal = false
	hold = ""
	note("swallow_frame_at_payment")


## Albi bit something this tick (RtSim event albi_bite). Presentation only.
func albi_bit() -> void:
	if bite >= 0:
		bite_pending = true
		return
	if _body_is_idle():
		bite = 0
		note("bite")
	else:
		note("bite_not_shown")


# ---------------- per tick ----------------

## One 60 Hz tick. sim_frame: the simulation's swallow progress in feed frames for the current meal
## (ignored without a meal). held: the simulation's swallow is paused this tick (Albi is biting).
func tick(sim_frame: int, held: bool) -> void:
	ticks += 1
	if bite >= 0:
		bite += 1
		if bite >= BITE_LEN:
			bite = -1
			if bite_pending:
				bite_pending = false
				if _body_is_idle():
					bite = 0
					note("bite")
	if tail:
		var rate: float = 1.0
		if meal and tail_f < VINE_GONE_FROM:
			var n: int = -sim_frame  # ticks until the next meal's frame 0
			if n <= 0:
				tail = false
				note("chain_cut")
			else:
				rate = maxf(1.0, (VINE_GONE_FROM - tail_f) / float(n))
		if tail:
			tail_f += rate
			if tail_f >= VINE_GONE_FROM and meal:
				tail = false
				note("chain_tail_done")
			elif tail_f > LAST:
				tail = false
				note("idle")
	if meal:
		_meal_tick(sim_frame, held)
	if bite >= 0 and not _body_is_idle():
		bite = -1  # the meal needs Albi's mouth (frame 40+, or the gulp after payment): cut the bite
		note("bite_cut")


func _meal_tick(sim_frame: int, held: bool) -> void:
	if live and f >= 0.0:  # a live prey struggles from feed frame 0 (the handoff pose is phase 0)
		p = (p + 1) % 24
	var prev_vine_shown: int = vine_phase_shown()
	f_sim = sim_frame
	if held:
		_held_tick()
	else:
		_free_tick()
	# keep the vine phase equal to what is on screen when authored frames are shown; advance it in loops
	if in_loop():
		v = (prev_vine_shown + 1) % 32
	else:
		v = vine_phase_shown()


func _held_tick() -> void:
	if hold == "":
		if f < 0.0:
			hold = "lead"
		elif f < GRIP:
			hold = "seek"
		elif f < OPEN:
			hold = "ease" if f > GRIP else "loop"
		else:
			hold = "late"
		note("hold:" + hold)
	match hold:
		"seek":
			f = minf(f + 1.0, GRIP)
			if f >= GRIP:
				hold = "loop"
				note("hold:loop")
		"ease":
			f = maxf(f - 1.0, GRIP)
			if f <= GRIP:
				hold = "loop"
				note("hold:loop")
		_:
			pass


func _free_tick() -> void:
	if hold != "":
		note("release:" + hold)
		hold = ""
		if f > float(f_sim) and f < GRIP:
			hold = "seek"
	var fs: float = float(f_sim)
	if f < 0.0 or fs < 0.0:
		if f <= fs or f < 0.0:
			f = fs if f < 0.0 else f
		return
	if f > fs:  # ahead after a hold: finish the grip, then wait in the animated loop
		if f < GRIP:
			f = minf(f + 1.0, GRIP)
		return
	if f < fs:  # behind after easing back: catch up so that f reaches 54 when f_sim does
		var start: int = fi()
		f = f + (54.0 - f) / float(maxi(1, 54 - f_sim + 1))
		f = minf(f, fs)
		_pull_started(start)
		return
	var before: int = fi()
	f = fs
	_pull_started(before)


func _pull_started(before: int) -> void:
	if fi() > GRIP:
		looped = false
	if before <= GRIP and fi() > GRIP and style == "vine":
		# choose the authored pull branch whose vine phase is nearest the running phase
		var want: int = (v + fi() - GRIP) % 32
		var df: int = _cdist(want, int(_k()["feed_vine_phase"][fi()]))
		var dc: int = _cdist(want, int(_k()["continuous_vine_phase_pull"][str(fi())]))
		branch = "feed" if df <= dc else "cont"
		resume_snap = mini(df, dc)
		note("pull:" + branch + " snap " + str(resume_snap))


static func _cdist(a: int, b: int) -> int:
	var d: int = absi(a - b) % 32
	return mini(d, 32 - d)


func _body_is_idle() -> bool:
	if tail and tail_f < BODY_IDLE_FROM:
		return false
	if meal and (f >= OPEN or hold == "late"):
		return false
	return true


## True while the vine hold loop is on screen: held at the grip, or waiting there (animated) for the
## simulation to catch up after the capture was finished during a hold.
func in_loop() -> bool:
	if not (meal and style == "vine" and fi() == GRIP):
		return false
	if hold == "loop" or (hold == "" and f > float(f_sim)):
		looped = true
	return hold == "loop" or looped


func vine_phase_shown() -> int:
	if not meal or f < 0.0:
		return v
	var fr: int = fi()
	if in_loop():
		return v
	if fr <= GRIP:
		return int(_k()["feed_vine_phase"][fr])
	if branch == "cont" and fr < SW:
		return int(_k()["continuous_vine_phase_pull"][str(fr)])
	return int(_k()["feed_vine_phase"][mini(fr, LAST)])


# ---------------- view ----------------

## What to draw this tick. Each track is null (empty) or [atlas key, frame]. Prey adds an offset in
## native px and whether it is clipped to the 80 x 56 cell (authored frames are clipped).
func view() -> Dictionary:
	var out: Dictionary = {"body": ["feed_body", 0], "rear": null, "front": null, "mouth": null, "prey": null}
	var sp: String = species if meal else tail_species
	out["species"] = sp
	# body
	if bite >= 0:
		out["body"] = ["bite", bite]
	elif tail and tail_f < BODY_IDLE_FROM:
		out["body"] = ["feed_body", int(floor(tail_f))]
	elif meal and f >= OPEN:
		out["body"] = ["feed_body", fi()]
	# vine / root tracks
	if tail and tail_f < VINE_GONE_FROM:
		var tf: int = int(floor(tail_f))
		var tk: String = "root" if style == "root" else ("cont" if tail_branch == "cont" and tf <= 58 else "feed")
		var ti: int = tf + 48 if tk == "cont" else tf
		out["rear"] = [tk + "_rear", ti]
		out["front"] = [tk + "_front", ti]
		out["species"] = tail_species
	elif meal and f >= 0.0:
		var fr: int = fi()
		if style == "root":
			out["rear"] = ["root_rear", fr]
			out["front"] = ["root_front", fr]
		elif in_loop():
			var hf: int = int(_k()["hold_frame_for_vine_phase"][v])
			out["rear"] = ["hold_rear", hf]
			out["front"] = ["hold_front", hf]
		elif fr > GRIP and branch == "cont":
			out["rear"] = ["cont_rear", fr + 48]
			out["front"] = ["cont_front", fr + 48]
		else:
			out["rear"] = ["feed_rear", fr]
			out["front"] = ["feed_front", fr]
		if fr >= 50 and fr < SW:
			out["mouth"] = [("root" if style == "root" else "feed") + "_mouth", fr]
	# prey
	if meal:
		var fi2: int = maxi(0, fi())
		var ph: int = p if live else int(_k()["corpse_phase"])
		if fi2 >= ENTRY:
			if live:
				out["prey"] = {"key": ("root" if style == "root" else "feed") + "_prey", "frame": fi2, "off": Vector2i.ZERO, "clip": true}
			else:
				out["prey"] = {"key": "corpse_entry", "frame": fi2 - ENTRY, "off": Vector2i.ZERO, "clip": true}
		else:
			var o: Array = _k()["prey_offsets"][fi2][ph]
			var off: Vector2i = Vector2i(int(o[0]), int(o[1]))
			var s: Vector2 = slide_offset()
			var back: bool = slide_from.y < 6.0 and s != Vector2.ZERO and Rect2(Vector2(14, 22) + s, Vector2(26, 22)).intersects(ALBI_RECT)
			out["prey"] = {"key": "pose", "frame": ph, "off": off + Vector2i(roundi(s.x), roundi(s.y)), "clip": s == Vector2.ZERO, "back": back}
	return out


## A corpse lying behind Albi (in depth) is drawn on the back prey track until it is clear of his body.
func slide_behind() -> bool:
	return slide_from.x > 9.0 and slide_from.y < 6.0


## Real-position corpse: offset from the grip start, shrinking to zero by feed frame SLIDE_END. Bodies
## to the right of Albi go round the front of his base, never across his face.
func slide_offset() -> Vector2:
	if slide_from == Vector2.ZERO:
		return Vector2.ZERO
	var s: float = clampf((f + LEAD) / float(LEAD + SLIDE_END), 0.0, 1.0)
	if slide_from.x <= 9.0:
		return slide_from * (1.0 - s)
	# right of the lane: from behind Albi go left behind his body first; in front, drop below his face
	# first and pass in front of his base
	var pts: Array = [slide_from]
	if slide_behind():
		pts.append(Vector2(4.0, slide_from.y))
	else:
		var y: float = maxf(slide_from.y, 14.0)
		pts.append(Vector2(slide_from.x, y))
		pts.append(Vector2(10.0, y))
	pts.append(Vector2.ZERO)
	var total: float = 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector2).distance_to(pts[i - 1])
	var d: float = s * total
	for i in range(1, pts.size()):
		var seg: float = (pts[i] as Vector2).distance_to(pts[i - 1])
		if d <= seg or i == pts.size() - 1:
			return (pts[i - 1] as Vector2).lerp(pts[i], clampf(d / maxf(seg, 0.001), 0.0, 1.0))
		d -= seg
	return Vector2.ZERO
