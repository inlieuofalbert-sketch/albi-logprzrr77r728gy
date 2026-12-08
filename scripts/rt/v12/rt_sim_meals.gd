class_name RtSimMeals
extends RtSimForms
## 77.86 meal flow on top of RtSimForms (the live RtSim7 rules + forms + ants). Rules in data/rt_meals_v12.json.
## The simulation owns every gameplay fact; the view (scenes/rt/v12/feeding_sequence.gd) only draws it:
##  - ant delivery: an ant walks to a body Albi's vines can't reach, picks it up (grip on pickup frame 3), backs up
##    over creep toward a free rootvine socket's staging grip (facing opposite its travel), sets it down (released
##    on drop frame 3) exactly on that grip. The same body is then claimed by Albi's existing rootvine (local clip
##    from tick 0), so the floor pose, the carried pose and the clip's first frames are one sprite.
##  - preservation: frozen -> three thaw steps -> fresh or spoiled (age frozen while preserved).
##  - sorting: Feed Albi / Alternate Digestion (Wide Maw) / Spoiled, read from gameplay every tick.
##  - root link: gnawed -> sever -> cut (pulses stop at the near edge) -> regrow -> reconnect -> pulses cross.
##  - backup mouth: while the link is cut it eats nearby eligible prey at 50% of Albi's swallow value.
##  - reactions: the sim chooses Crunch! / cheek-puff / Seconds? / side-eye (events "react").
##  - payout: every meal pays once (stats.paid_ids); double attempts are counted in double_pay.

const MEALS: String = "res://data/rt_meals_v12.json"
const DIRS: Array = ["S", "SW", "W", "NW", "N", "NE", "E", "SE"]
const DIRV: Array = [Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]

var M: Dictionary = {}
var ant_rig: Dictionary = {}
var prey_rig: Dictionary = {}
var link: Dictionary = {"state": "linked", "t": 0.0, "gnaw": 0.0, "since_gnaw": 0.0}
var pulses: Array = []          # {id, d, state go|fizzle, t}
var pulse_left: float = 0.0
var backup: Dictionary = {"state": "idle", "body": -1, "t": 0.0, "kind": "", "from": Vector2.ZERO, "sock": "left", "paid": false}
var maw_meals: Array = []       # {plant, body, t, from, kind, sock, paid}
var meal_log: Array = []        # {t, what, id, who, food}
var link_log: Array = []
var double_pay: int = 0
var react_rng := RandomNumberGenerator.new()
var _cd: Dictionary = {"crunch": 0.0, "seconds": 0.0, "side_eye": 0.0}
var _last_meal: Dictionary = {}
var _seen_cond: Dictionary = {}


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	M = JSON.parse_string(FileAccess.get_file_as_string(MEALS))
	ant_rig = JSON.parse_string(FileAccess.get_file_as_string(String(M["ant"]["rig"])))
	prey_rig = JSON.parse_string(FileAccess.get_file_as_string(String(M["prey_rig"])))
	react_rng.seed = seed * 104729 + 7
	pulse_left = float(M["link"]["pulse_every"])
	lantern_rng.seed = seed * 31337 + 5
	_pinwheel_load()


# ======================= helpers =======================

func nv(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func dir8(v: Vector2) -> int:
	if v.length() < 0.0001:
		return 0
	var a: float = atan2(v.y, v.x)  # 0 = E, +pi/2 = S
	var idx: int = int(round(a / (PI / 4.0))) % 8  # 0 E,1 SE,2 S,3 SW,4 W,-3 NW...
	var from_e: Array = ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	return DIRS.find(from_e[(idx + 8) % 8])


func grip_px(face: int) -> Vector2:
	var fr: Array = ant_rig["animations"][DIRS[face]]["carry"]
	return nv(fr[0]["grip_px"])


func species_of(kind: String) -> String:
	return "roach" if kind.contains("roach") or kind.contains("beetle") else "rat"


## The prey crop of a route's floor pose, relative to the body's native anchor (the route's staging grip).
func prey_rect(kind: String, sock: String) -> Rect2:
	var mp: Dictionary = prey_rig["mappings"]["%s_%s" % [species_of(kind), sock]]
	var c: Array = mp["source_crop_xywh"]
	var o: Vector2 = Vector2(176, 122) + Vector2(float(c[0]), float(c[1])) - stage_native(sock)
	return Rect2(o, Vector2(float(c[2]), float(c[3])))


## The prey's leading grip point (the side of its crop nearest the ant), relative to its anchor.
func prey_grip(kind: String, sock: String, face: int) -> Vector2:
	var r: Rect2 = prey_rect(kind, sock)
	var d: Vector2 = DIRV[face]
	return r.get_center() - Vector2(d.x * r.size.x * 0.5, d.y * r.size.y * 0.5)


## Where the ant's pivot stands (native) so its grip holds a body anchored at `anchor`.
func ant_spot(anchor: Vector2, kind: String, sock: String, face: int) -> Vector2:
	return anchor + prey_grip(kind, sock, face) - grip_px(face)


func cond(b: Dictionary) -> String:
	if float(b.get("frozen_left", 0.0)) > 0.0:
		return "frozen"
	if float(b.get("thaw_left", 0.0)) > 0.0:
		var p: float = 1.0 - float(b["thaw_left"]) / float(M["preserve"]["thaw_time"])
		return "thaw_start" if p < 1.0 / 3.0 else ("thaw_mid" if p < 2.0 / 3.0 else "thaw_end")
	if float(b.get("age", 0.0)) >= float(M["preserve"]["spoil_age"]):
		return "spoiled"
	return "fresh"


func preserved(b: Dictionary) -> bool:
	return float(b.get("frozen_left", 0.0)) > 0.0 or float(b.get("thaw_left", 0.0)) > 0.0


func albi_busy() -> bool:
	return not meal.is_empty() or digest_left > 0.0


func _maws(f: Dictionary) -> Array:
	return f["plants"].filter(func(c: Dictionary) -> bool:
		return String(c["species"]) in M["sorting"]["alt_species"] and float(c["grow"]) >= 1.0 and not is_dormant(c))


func _maw_busy(c: Dictionary) -> bool:
	return maw_meals.any(func(m: Dictionary) -> bool: return int(m["plant"]) == int(c["id"]))


func _maw_for(f: Dictionary, b: Dictionary, free_only: bool = true) -> Dictionary:
	var n: Vector2 = native_of(b["pos"])
	for c: Dictionary in _maws(f):
		if free_only and _maw_busy(c):
			continue
		if native_of(c["pos"]).distance_to(n) <= float(M["sorting"]["alt_reach_native"]):
			return c
	return {}


## Gameplay destination of a body: "spoiled" | "alternate" | "feed_albi" (the sorting icon reads this).
func destination(f: Dictionary, b: Dictionary) -> String:
	if b.has("dest_lock"):
		return String(b["dest_lock"])
	if cond(b) == "spoiled":
		return "spoiled"
	if albi_busy() and not _maw_for(f, b).is_empty() and String(b.get("delivered", "")) == "":
		return "alternate"
	return "feed_albi"


func eligible_for_albi(f: Dictionary, b: Dictionary) -> bool:
	return not preserved(b) and cond(b) == "fresh" and destination(f, b) == "feed_albi" and not reserved_local(b)


## While the root link is not connected, bodies inside the backup mouth's reach are its local meals.
func reserved_local(b: Dictionary) -> bool:
	return not linked() and native_of(b["pos"]).distance_to(nv(M["backup"]["pos_native"])) <= float(M["backup"]["reach_native"])


## Test / scenario helper: drop a body (a kill's body) at a native spot.
func add_body(kind: String, at_native: Vector2, opts: Dictionary = {}) -> Dictionary:
	var f: Dictionary = fl()
	var p: Dictionary = cfg["prey"][kind]
	var b: Dictionary = {"id": _id(), "kind": kind, "pos": native_to_ground(at_native), "swallow": float(p["swallow"]), "digest": float(p["digest"]),
			"age": float(opts.get("age", 0.0)), "digest_p": 0.0, "claimed": false, "killed_by": "test", "trial": false,
			"frozen_left": float(opts.get("frozen", 0.0)), "thaw_left": 0.0}
	f["bodies"].append(b)
	stats["bodies"] += 1
	best_route(f, b)
	return b


# ======================= step =======================

func step(dt: float) -> void:
	var f: Dictionary = fl()
	var n0: int = events.size()
	if phase == "play":
		_preserve_tick(f, dt)
		_link_tick(f, dt)
		_pulses_tick(dt)
		_backup_tick(f, dt)
		_maw_tick(f, dt)
	var hold: Array = []
	for e: Dictionary in f["enemies"]:
		if bool(e.get("gnawing", false)):
			hold.append([e, e["pos"]])
	super.step(dt)
	for h: Array in hold:
		if f["enemies"].has(h[0]):
			h[0]["pos"] = h[1]   # a gnawer keeps chewing the link where it is
	for k in _cd:
		_cd[k] = maxf(0.0, float(_cd[k]) - dt)
	if phase == "play":
		_reactions(f, n0)


func _pay(b: Dictionary, amount: float, how: String) -> void:
	if stats["paid_ids"].has(b["id"]):
		double_pay += 1
	super._pay(b, amount, how)
	meal_log.append({"t": t, "what": how, "id": int(b["id"]), "kind": String(b["kind"]), "food": amount})


## Preserved bodies keep their age and don't digest or rot (they are skipped like claimed ones).
func _bodies(f: Dictionary, dt: float) -> void:
	var held: Array = []
	for b: Dictionary in f["bodies"]:
		if preserved(b) and not b["claimed"]:
			b["claimed"] = true
			held.append(b)
	super._bodies(f, dt)
	for b: Dictionary in held:
		b["claimed"] = false


func _preserve_tick(f: Dictionary, dt: float) -> void:
	for b: Dictionary in f["bodies"]:
		if b.has("lantern_t"):
			b["lantern_t"] = float(b["lantern_t"]) + dt
		var was: String = String(_seen_cond.get(int(b["id"]), cond(b)))
		if float(b.get("frozen_left", 0.0)) > 0.0:
			b["frozen_left"] = maxf(0.0, float(b["frozen_left"]) - dt)
			if float(b["frozen_left"]) <= 0.0:
				b["thaw_left"] = float(M["preserve"]["thaw_time"])
		elif float(b.get("thaw_left", 0.0)) > 0.0:
			b["thaw_left"] = maxf(0.0, float(b["thaw_left"]) - dt)
		var now: String = cond(b)
		_seen_cond[int(b["id"])] = now
		if now != was:
			meal_log.append({"t": t, "what": "cond", "id": int(b["id"]), "cond": now})
			events.append({"fx": "prey_cond", "id": int(b["id"]), "cond": now, "pos": b["pos"]})


## Albi's claims (mouth and extra vines) only see bodies eligible for him.
func _hide_ineligible(f: Dictionary) -> Array:
	var hid: Array = []
	for b: Dictionary in f["bodies"]:
		if not b["claimed"] and not eligible_for_albi(f, b):
			b["claimed"] = true
			hid.append(b)
	return hid


func _try_claim(f: Dictionary) -> void:
	var hid: Array = _hide_ineligible(f)
	super._try_claim(f)
	for b: Dictionary in hid:
		b["claimed"] = false
	if not meal.is_empty() and int(meal["id"]) != int(_last_meal.get("id", -1)):
		_last_meal = {"id": int(meal["id"]), "kind": String(meal["kind"])}
		meal_log.append({"t": t, "what": "albi_claim", "id": int(meal["id"]), "sock": String(meal["sock"]), "phase": String(meal["phase"]), "tick": int(meal["tick"])})


func _claim_fetch(f: Dictionary) -> void:
	var hid: Array = _hide_ineligible(f)
	super._claim_fetch(f)
	for b: Dictionary in hid:
		b["claimed"] = false


# ======================= ants: pickup, backward carry, set-down on a socket's staging grip =======================

func _free_sock(f: Dictionary, a: Dictionary) -> String:
	var busy: Array = _socks_in_use()
	for o: Dictionary in ants:
		if not is_same(o, a) and String(o.get("sock", "")) != "":
			busy.append(String(o["sock"]))
	for sock: String in SOCKETS:
		if sock in busy:
			continue
		var taken: bool = false
		for b: Dictionary in f["bodies"]:
			if native_of(b["pos"]).distance_to(stage_native(sock)) < 6.0:
				taken = true
		if not taken:
			return sock
	return ""


func _ants_tick(f: Dictionary, dt: float) -> void:
	if f != fl():
		return
	var A: Dictionary = M["ant"]
	var fps: float = float(A["fps"])
	for c: Dictionary in f["plants"]:
		if String(c["species"]) != "ant_nursery" or float(c["grow"]) < 1.0 or is_dormant(c):
			continue
		c["breed_t"] = float(c.get("breed_t", 0.0)) + dt
		var mine: int = ants.filter(func(a: Dictionary) -> bool: return int(a["home"]) == int(c["id"])).size()
		if mine < int(pc_of("ant_nursery")["ants"]) and float(c["breed_t"]) >= float(pc_of("ant_nursery")["breed_every"]):
			c["breed_t"] = 0.0
			ants.append({"id": _id(), "home": int(c["id"]), "pos": c["pos"], "state": "idle", "body": -1, "think": 0.0, "face": 0, "t": 0.0, "sock": ""})
	for a: Dictionary in ants.duplicate():
		a["t"] = float(a.get("t", 0.0)) + dt
		var home: Dictionary = plant_by_id(f, int(a["home"]))
		var b: Dictionary = _body_by_id(f, int(a["body"]))
		if home.is_empty():
			if not b.is_empty():
				b["claimed"] = false
			ants.erase(a)
			continue
		var st: String = a["state"]
		if st in ["to", "pickup", "carry"] and b.is_empty():
			_ant_state(a, "home")
			a["body"] = -1
			a["sock"] = ""
			continue
		match st:
			"idle":
				a["think"] = float(a["think"]) - dt
				if float(a["think"]) > 0.0:
					continue
				a["think"] = float(cfg["ants"]["think_every"])
				var best: Dictionary = {}
				var bd: float = INF
				for b2: Dictionary in f["bodies"]:
					if b2["claimed"] or not in_creep(f, b2["pos"]) or cond(b2) == "spoiled" or destination(f, b2) != "feed_albi" or reserved_local(b2):
						continue
					var d: float = (b2["pos"] as Vector2).distance_to(a["pos"])
					if d < bd and not _vine_reaches(f, b2):
						bd = d
						best = b2
				if best.is_empty():
					continue
				var sock: String = _free_sock(f, a)
				if sock == "":
					continue
				best["claimed"] = true
				a["body"] = int(best["id"])
				a["sock"] = sock
				var bn: Vector2 = native_of(best["pos"])
				a["carry_face"] = dir8(bn - stage_native(sock))   # faces the prey; backs toward the socket
				a["goal"] = ant_spot(bn, String(best["kind"]), sock, int(a["carry_face"]))
				_ant_state(a, "to")
				ant_log.append({"t": t, "what": "assign", "ant": a["id"], "body": a["body"], "sock": sock})
			"to":
				var goal: Vector2 = a["goal"]
				var an: Vector2 = native_of(a["pos"])
				a["face"] = dir8(goal - an)
				if _ant_move(f, a, goal, float(A["walk_speed"]) * dt):
					a["face"] = int(a["carry_face"])
					_ant_state(a, "pickup")
			"pickup":
				var fr: int = int(float(a["t"]) * fps)
				if fr >= int(ant_rig["events"]["pickup_grip_closed"]) and not a.get("gripped", false):
					a["gripped"] = true
					ant_log.append({"t": t, "what": "grab", "ant": a["id"], "body": a["body"], "face": DIRS[int(a["face"])]})
					events.append({"fx": "ant_grab", "id": int(a["body"])})
				if fr >= int(A["pickup_frames"]):
					_ant_state(a, "carry")
			"carry":
				var sock2: String = a["sock"]
				var kind: String = b["kind"]
				var stg: Vector2 = stage_native(sock2)
				var bn2: Vector2 = native_of(b["pos"])
				# facing opposite travel: the prey trails on the far side from the socket
				var want: int = dir8(bn2 - stg) if bn2.distance_to(stg) > 3.0 else int(a["face"])
				if want != int(a["face"]):
					var cur: Vector2 = (DIRV[int(a["face"])] as Vector2).normalized()
					var ang: float = rad_to_deg(abs(cur.angle_to((bn2 - stg).normalized())))
					if ang > 22.5 + float(A["face_hysteresis_deg"]):
						a["face"] = want
				var goal2: Vector2 = ant_spot(stg, kind, sock2, int(a["face"]))
				var arrived: bool = _ant_move(f, a, goal2, float(A["carry_speed"]) * dt, true)
				var an2: Vector2 = native_of(a["pos"])
				var anchor: Vector2 = an2 - prey_grip(kind, sock2, int(a["face"])) + grip_px(int(a["face"]))
				b["pos"] = native_to_ground(anchor)
				if arrived or an2.distance_to(goal2) <= float(A["drop_tolerance_native"]):
					a["pos"] = native_to_ground(goal2)
					b["pos"] = native_to_ground(stg)
					_ant_state(a, "drop")
			"drop":
				var fr2: int = int(float(a["t"]) * fps)
				if fr2 >= int(ant_rig["events"]["drop_released"]) and int(a["body"]) >= 0:
					b["claimed"] = false
					b["pos"] = native_to_ground(stage_native(String(a["sock"])))
					b["delivered"] = String(a["sock"])
					b["rv_sock"] = String(a["sock"])
					ant_log.append({"t": t, "what": "drop", "ant": a["id"], "body": int(b["id"]), "sock": a["sock"], "native": native_of(b["pos"])})
					events.append({"fx": "ant_drop", "pos": b["pos"], "floor": f["id"], "id": int(b["id"])})
					a["body"] = -1
				if fr2 >= int(A["drop_frames"]):
					a["sock"] = ""
					_ant_state(a, "home")
			"home":
				var hn: Vector2 = native_of(home["pos"])
				a["face"] = dir8(hn - native_of(a["pos"]))
				if native_of(a["pos"]).distance_to(hn) <= float(A["home_radius"]) / 4.0 or _ant_move(f, a, hn + Vector2(0, 4), float(A["walk_speed"]) * dt):
					_ant_state(a, "idle")


func _ant_state(a: Dictionary, s: String) -> void:
	a["state"] = s
	a["t"] = 0.0
	if s != "pickup":
		a["gripped"] = a.get("gripped", false) and s in ["carry", "drop"]


## Move the ant (ground units / s) toward a native goal over creep. `backward` only changes nothing in the rules
## (the facing is set by the caller). True on arrival.
func _ant_move(f: Dictionary, a: Dictionary, goal_native: Vector2, step_len: float, _backward: bool = false) -> bool:
	var to: Vector2 = native_to_ground(goal_native)
	var p: Vector2 = a["pos"]
	var d: Vector2 = to - p
	if d.length() <= step_len:
		a["pos"] = to
		return true
	var np: Vector2 = p + d.normalized() * step_len
	if in_creep(f, np) or not in_creep(f, p):
		a["pos"] = np
	else:
		for ang: float in [0.6, -0.6, 1.2, -1.2]:
			var np2: Vector2 = p + d.normalized().rotated(ang) * step_len
			if in_creep(f, np2):
				a["pos"] = np2
				break
	return false


# ======================= root link, supply pulses, backup mouth =======================

func link_path() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in M["link"]["path_native"]:
		out.append(nv(p))
	return out


static func path_len(p: PackedVector2Array) -> float:
	var L: float = 0.0
	for i in range(1, p.size()):
		L += p[i - 1].distance_to(p[i])
	return L


static func path_at(p: PackedVector2Array, d: float) -> Vector2:
	var left: float = d
	for i in range(1, p.size()):
		var seg: float = p[i - 1].distance_to(p[i])
		if left <= seg:
			return p[i - 1].lerp(p[i], left / maxf(0.0001, seg))
		left -= seg
	return p[-1]


func break_d() -> float:
	var p: PackedVector2Array = link_path()
	var bp: Vector2 = nv(M["link"]["break_native"])
	var L: float = 0.0
	for i in range(1, p.size()):
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(bp, p[i - 1], p[i])
		if q.distance_to(bp) < 0.5:
			return L + p[i - 1].distance_to(q)
		L += p[i - 1].distance_to(p[i])
	return L * 0.5


func linked() -> bool:
	return String(link["state"]) == "linked"


func cut_link(why: String = "test") -> bool:
	if not linked():
		return false
	_link_to("severing", why)
	return true


func _link_to(s: String, why: String = "") -> void:
	link["state"] = s
	link["t"] = 0.0
	link_log.append({"t": t, "what": s, "why": why})
	events.append({"fx": "root_" + s, "pos": nv(M["link"]["break_native"])})


func _link_tick(f: Dictionary, dt: float) -> void:
	var L: Dictionary = M["link"]
	var bp: Vector2 = nv(L["break_native"])
	var gnawer: bool = false
	for e: Dictionary in f["enemies"]:
		var at: bool = native_of(e["pos"]).distance_to(bp) <= float(L["gnaw_radius_native"]) and not e.has("path_to")
		e["gnawing"] = at and String(link["state"]) != "reconnecting"
		if at:
			gnawer = true
	link["t"] = float(link["t"]) + dt
	link["since_gnaw"] = 0.0 if gnawer else float(link["since_gnaw"]) + dt
	match String(link["state"]):
		"linked":
			link["gnaw"] = float(link["gnaw"]) + dt if gnawer else maxf(0.0, float(link["gnaw"]) - dt)
			if float(link["gnaw"]) >= float(L["gnaw_time"]):
				link["gnaw"] = 0.0
				_link_to("severing", "gnawed")
		"severing":
			if float(link["t"]) >= float(L["sever_time"]):
				_link_to("cut")
		"cut":
			if float(link["t"]) >= float(L["regrow_time"]) and float(link["since_gnaw"]) >= float(L["regrow_time"]):
				_link_to("reconnecting")
		"reconnecting":
			if float(link["t"]) >= float(L["reconnect_time"]):
				_link_to("linked", "regrown")   # gameplay confirms the reconnection here


func _pulses_tick(dt: float) -> void:
	var L: Dictionary = M["link"]
	var total: float = path_len(link_path())
	var stop: float = break_d() - float(L["stop_gap_native"])
	pulse_left -= dt
	if pulse_left <= 0.0:
		pulse_left += float(L["pulse_every"])
		pulses.append({"id": _id(), "d": 0.0, "state": "go", "t": 0.0})
	for p: Dictionary in pulses.duplicate():
		p["t"] = float(p["t"]) + dt
		if String(p["state"]) == "fizzle":
			if float(p["t"]) >= float(L["fizzle_time"]):
				pulses.erase(p)
			continue
		var nd: float = float(p["d"]) + float(L["pulse_speed_native"]) * dt
		if not linked() and float(p["d"]) <= stop and nd >= stop:
			p["d"] = stop
			p["state"] = "fizzle"
			p["t"] = 0.0
			link_log.append({"t": t, "what": "pulse_stopped", "id": p["id"]})
			continue
		p["d"] = nd
		if float(p["d"]) >= total:
			pulses.erase(p)
			link_log.append({"t": t, "what": "pulse_arrived", "id": p["id"], "linked": linked()})
			events.append({"fx": "pulse_arrived"})


func _backup_tick(f: Dictionary, dt: float) -> void:
	var B: Dictionary = M["backup"]
	var mouth: Vector2 = nv(B["pos_native"])
	match String(backup["state"]):
		"idle":
			if linked():
				return
			var best: Dictionary = {}
			var bd: float = INF
			for b: Dictionary in f["bodies"]:
				if b["claimed"] or preserved(b) or cond(b) != "fresh":
					continue
				var d: float = native_of(b["pos"]).distance_to(mouth)
				if d <= float(B["reach_native"]) and d < bd:
					bd = d
					best = b
			if best.is_empty():
				return
			best["claimed"] = true
			backup = {"state": "eat", "body": int(best["id"]), "t": 0.0, "kind": String(best["kind"]), "from": native_of(best["pos"]),
					"sock": String(best.get("rv_sock", "left")), "paid": false}
			meal_log.append({"t": t, "what": "backup_claim", "id": int(best["id"])})
			events.append({"fx": "backup_start", "id": int(best["id"])})
		"eat":
			backup["t"] = float(backup["t"]) + dt
			var b2: Dictionary = _body_by_id(f, int(backup["body"]))
			if not bool(backup["paid"]) and float(backup["t"]) >= float(B["swallow_at"]):
				backup["paid"] = true
				if not b2.is_empty():
					_pay_swallow(f, b2, float(cfg["albi"]["swallow_mult"]) * float(B["efficiency"]), 0.0, "backup")
			if float(backup["t"]) >= float(B["meal_time"]):
				backup["state"] = "idle"
				backup["body"] = -1


func _maw_tick(f: Dictionary, dt: float) -> void:
	var S: Dictionary = M["sorting"]
	for c: Dictionary in _maws(f):
		if _maw_busy(c):
			continue
		for b: Dictionary in f["bodies"]:
			if b["claimed"] or preserved(b):
				continue
			var dest: String = destination(f, b)
			if dest == "feed_albi":
				continue
			if native_of(c["pos"]).distance_to(native_of(b["pos"])) > float(S["alt_reach_native"]):
				continue
			b["claimed"] = true
			b["dest_lock"] = dest
			maw_meals.append({"plant": int(c["id"]), "body": int(b["id"]), "t": 0.0, "from": native_of(b["pos"]), "kind": String(b["kind"]),
					"sock": String(b.get("rv_sock", "left")), "paid": false, "dest": dest})
			meal_log.append({"t": t, "what": "maw_claim", "id": int(b["id"]), "dest": dest})
			break
	for m: Dictionary in maw_meals.duplicate():
		m["t"] = float(m["t"]) + dt
		var b2: Dictionary = _body_by_id(f, int(m["body"]))
		if not bool(m["paid"]) and float(m["t"]) >= float(S["alt_swallow_time"]):
			m["paid"] = true
			if not b2.is_empty():
				var y: float = float(S["spoiled_yield"]) if String(m["dest"]) == "spoiled" else float(S["alt_yield"])
				_pay_swallow(f, b2, float(cfg["albi"]["swallow_mult"]) * y, 0.0, "wide_maw")
		if float(m["t"]) >= float(S["alt_swallow_time"]) + 0.3:
			maw_meals.erase(m)


# ======================= reactions (gameplay picks them) =======================

func _react(what: String, extra: Dictionary = {}) -> void:
	var e: Dictionary = {"fx": "react", "what": what, "t": t}
	e.merge(extra)
	events.append(e)
	meal_log.append({"t": t, "what": "react_" + what})


func _reactions(f: Dictionary, n0: int) -> void:
	var R: Dictionary = M["react"]
	for i in range(n0, events.size()):
		var e: Dictionary = events[i]
		match String(e.get("fx", "")):
			"swallow":
				if String(e.get("who", "")) == "albi" and float(_cd["crunch"]) <= 0.0 and react_rng.randf() < float(R["crunch_chance"]):
					_cd["crunch"] = float(R["crunch_cooldown"])
					_react("crunch")
			"meal_phase":
				if String(e.get("phase", "")) == "chew":
					_react("cheek_puff", {"id": int(e["id"])})
			"meal_done":
				var waiting: bool = f["bodies"].any(func(b: Dictionary) -> bool: return eligible_for_albi(f, b) and not b["claimed"])
				if not waiting and float(_cd["seconds"]) <= 0.0 and meal.is_empty():
					_cd["seconds"] = float(R["seconds_cooldown"])
					_react("seconds")
			"meal_release":
				_side_eye()
			"prey_cond":
				if String(e.get("cond", "")) == "spoiled" and native_of(e["pos"]).distance_to(Vector2(240, 166)) <= float(R["side_eye_radius_native"]):
					_side_eye()


func _side_eye() -> void:
	if float(_cd["side_eye"]) > 0.0:
		return
	_cd["side_eye"] = float(M["react"]["side_eye_cooldown"])
	_react("side_eye")


# ======================= 77.87 Lantern Roaches =======================

var lantern_rng := RandomNumberGenerator.new()
var force_lantern: int = 0   # scenario: the next N roach spawns are lanterns


func spawn_at(kind: String, pos: Vector2, look: int = 0) -> Dictionary:
	var e: Dictionary = super.spawn_at(kind, pos, look)
	if kind.contains("roach") and not M.is_empty():
		if force_lantern > 0:
			force_lantern -= 1
			e["lantern"] = true
		elif lantern_rng.randf() < float(M["lantern"]["chance"]):
			e["lantern"] = true
	return e


func _kill(f: Dictionary, e: Dictionary, by: String) -> Dictionary:
	var b: Dictionary = super._kill(f, e, by)
	if bool(e.get("lantern", false)):
		b["lantern"] = true
		b["lantern_t"] = 0.0
	return b


func lantern_glow(d: Dictionary) -> float:
	## 0..1 light strength for a living lantern roach (1) or its corpse (fading)
	if not bool(d.get("lantern", false)):
		return 0.0
	if d.has("lantern_t"):
		return clampf(1.0 - float(d["lantern_t"]) / float(M["lantern"]["fade_time"]), 0.0, 1.0)
	return 1.0


# ======================= 77.88 Unit Pinwheel (per-unit upgrades, six petals per form) =======================

const PINWHEEL: String = "res://data/rt_unit_pinwheel_v12.json"
var PW: Dictionary = {}


func _pinwheel_load() -> void:
	PW = JSON.parse_string(FileAccess.get_file_as_string(PINWHEEL))
	var g: float = float(PW["cost_growth"])
	var bend: float = float(PW["bend"])
	for id: String in PW["stretch"]:
		var st: Dictionary = PW["stretch"][id]
		var d: Dictionary = micro["upgrades"][id]
		var n: int = int(st["max"])
		d["values"] = curve(float(d["values"][0]), float(st["cap"]), n, bend, bool(st.get("int", false)))
		d["costs"] = costs_for(float(st["cost_base"]), g, n)
		d["max"] = n
		d["icon"] = st["icon"]
	for id2: String in PW["new"]:
		var nd: Dictionary = (PW["new"][id2] as Dictionary).duplicate(true)
		var n2: int = int(nd["max"])
		nd["values"] = curve(float(nd["start"]), float(nd["cap"]), n2, bend, bool(nd.get("int", false)))
		nd["costs"] = costs_for(float(nd["cost_base"]), g, n2)
		nd["status"] = "placeholder" if bool(nd.get("placeholder", false)) else "proposal"
		micro["upgrades"][id2] = nd
	for form: String in PW["petals"]:
		micro["forms"][form] = PW["petals"][form]
	# a placeholder stat a plant's rules never read must not be bought as if it worked
	micro["placeholders_buyable"] = true


func petal_ids(c: Dictionary) -> Array:
	if PW.is_empty():
		_pinwheel_load()
	return micro_ids(c)


func unit_level(c: Dictionary) -> int:
	var lv: int = 1
	for id: String in (c.get("micro", {}) as Dictionary):
		lv += int(c["micro"][id])
	return lv


## micro_state plus unlock conditions and the no-effect guard for placeholder rows.
func petal_state(c: Dictionary, id: String) -> Dictionary:
	if PW.is_empty():
		_pinwheel_load()
	var d: Dictionary = micro_def(id)
	var st: Dictionary = micro_state(c, id)
	for req: Dictionary in d.get("requires", []):
		if micro_rank(c, String(req["micro"])) < int(req["rank"]):
			st["kind"] = "locked"
			st["why"] = "Needs %s rank %d" % [String(micro_def(String(req["micro"]))["label"]), int(req["rank"])]
			return st
	if bool(d.get("placeholder", false)) and String(st["kind"]) == "ok":
		st["kind"] = "placeholder"
		st["why"] = "Placeholder: no effect yet"
	return st


func buy_petal(plant_id: int, id: String) -> String:
	var c: Dictionary = plant_anywhere(plant_id)
	if c.is_empty():
		return "That plant is gone."
	var st: Dictionary = petal_state(c, id)
	if String(st["kind"]) != "ok":
		return String(st["why"])
	return buy_micro(plant_id, id)
