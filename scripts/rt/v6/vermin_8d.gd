class_name Vermin8D
extends RefCounted
## Eight-direction rat / roach presentation (Rat 8D v1, Roach 8D v1). Presentation only: it reads the simulation
## after each 60 Hz step and never writes to it.
##   facing  - screen-space direction of travel (EMA-smoothed so it doesn't flicker); while standing it faces the
##             enemy's current target. Atlas rows: S, SW, W, NW, N, NE, E, SE.
##   walk    - loops while the enemy moved this tick (the clip clock only runs while moving); standing = facing pose
##   attack  - one-shot when the simulation commits a bite (its attack timer resets to the cooldown)
##   hurt    - one-shot on the simulation's "hit" event at the enemy's position
##   death   - roach only (the rat pack has no death clip and none was in the project): one-shot at the kill position,
##             in the last facing, drawn instead of the corpse; then a short crossfade into the existing corpse art
##             (the corpse that feeding uses). Ends early if Albi's rootvine grips that corpse first.
##   dodge   - loaded, but the simulation has no dodge / miss event, so nothing triggers it yet.

const DIRS: Array = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]

var data: Dictionary = {}
var st: Dictionary = {}  # enemy id -> {kind, dir, v: Vector2, act, t, walk_t, pos}
var deaths: Dictionary = {}  # body id -> {kind, dir, t, pos, done_t}
var log: Array = []  # {what, id, kind, dir, at}
var crossfade: int = 8
var walk_sync: Dictionary = {}  # 77.69: distance-driven walk cycles (data/anim_v7.json walk_sync)


func _init(anim: Dictionary) -> void:
	data = (anim["vermin"] as Dictionary).duplicate()
	for alias: String in anim.get("vermin_aliases", {}):  # 77.49: drain_rat / drain_beetle reuse the 8D packs at 1:1
		data[alias] = data[String(anim["vermin_aliases"][alias])]
	crossfade = int(anim["death_handoff"]["crossfade_ticks"])
	walk_sync = anim.get("walk_sync", {})


func handles(kind: String) -> bool:
	return data.has(kind)


## Screen direction (canvas px, y down) -> atlas row (S, SW, W, NW, N, NE, E, SE).
static func dir_row(v: Vector2) -> int:
	var k: int = posmod(int(round(atan2(v.y, v.x) / (PI / 4.0))), 8)  # E=0, SE=1, S=2, SW=3, W=4, NW=5, N=6, NE=7
	return posmod(k - 2, 8)


static func _dur(a: Dictionary) -> float:
	var s: float = 0.0
	for x in a["per_frame"]:
		s += float(x)
	return s


static func _frame_at(a: Dictionary, t: float) -> int:
	var acc: float = 0.0
	var pf: Array = a["per_frame"]
	for i in pf.size():
		acc += float(pf[i])
		if t < acc:
			return i
	return pf.size() - 1


## Before the step: what each enemy looked like (id -> {pos, timer, kind}).
func snapshot(f: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in f["enemies"]:
		out[int(e["id"])] = {"pos": e["pos"], "timer": float(e["timer"]), "kind": String(e["kind"])}
	return out


## After the step. P: ground -> canvas Callable. events: this step's simulation events.
func update(f: Dictionary, before: Dictionary, events: Array, P: Callable, dt: float, at: float) -> void:
	var alive: Dictionary = {}
	for e: Dictionary in f["enemies"]:
		var id: int = int(e["id"])
		alive[id] = true
		var kind: String = String(e["kind"])
		if not handles(kind):
			continue
		if not st.has(id):
			st[id] = {"kind": kind, "dir": 0, "v": Vector2.ZERO, "act": "", "t": 0.0, "walk_t": 0.0, "pos": e["pos"], "moving": false}
		var s: Dictionary = st[id]
		var moved: Vector2 = (P.call(e["pos"]) as Vector2) - (P.call(s["pos"]) as Vector2)
		s["moving"] = moved.length() > 0.05
		if s["moving"]:
			s["v"] = (s["v"] as Vector2) * 0.6 + moved.normalized() * 0.4
			s["walk_t"] = float(s["walk_t"]) + walk_advance(e, moved, dt)
		else:
			var tg: Dictionary = e.get("tgt", {})
			if tg.has("pos"):
				var to: Vector2 = (P.call(tg["pos"]) as Vector2) - (P.call(e["pos"]) as Vector2)
				if to.length() > 0.5:
					s["v"] = to.normalized()
		if (s["v"] as Vector2).length() > 0.05:
			s["dir"] = dir_row(s["v"])
		s["pos"] = e["pos"]
		# attack: the simulation reset this enemy's bite timer to its cooldown this step
		if before.has(id) and float(e["timer"]) > float(before[id]["timer"]) + 0.05:
			_play(id, "attack", at)
		if s["act"] != "":
			s["t"] = float(s["t"]) + dt
			if float(s["t"]) >= _dur(data[kind]["actions"][s["act"]]):
				s["act"] = ""
	for ev: Dictionary in events:
		if ev["fx"] == "hit":
			var best: int = -1
			for e: Dictionary in f["enemies"]:
				if handles(String(e["kind"])) and (e["pos"] as Vector2).distance_to(ev["pos"]) < 1.0:
					best = int(e["id"])
			if best >= 0:
				_play(best, "hurt", at)
		elif ev["fx"] == "kill" and handles(String(ev.get("kind", ""))):
			# the enemy that vanished at this position this step
			var gone: int = -1
			var best_d: float = 40.0  # ground units: the enemy may have stepped since the snapshot
			for id in before.keys():
				var dd: float = (before[id]["pos"] as Vector2).distance_to(ev["pos"])
				if not alive.has(id) and dd < best_d:
					gone = id
					best_d = dd
			var dir: int = int(st[gone]["dir"]) if st.has(gone) else 0
			var body: Dictionary = {}
			for b: Dictionary in f["bodies"]:
				if (b["pos"] as Vector2).distance_to(ev["pos"]) < 0.01 and String(b["kind"]) == String(ev["kind"]) and float(b["age"]) <= dt * 1.5:
					body = b
			log.append({"what": "death", "id": gone, "kind": ev["kind"], "dir": DIRS[dir], "body": int(body.get("id", -1)), "at": at})
			if data[String(ev["kind"])]["actions"].has("death") and not body.is_empty():
				deaths[int(body["id"])] = {"kind": String(ev["kind"]), "dir": dir, "t": 0.0, "pos": ev["pos"], "fade": -1}
	for id in st.keys():
		if not alive.has(id):
			st.erase(id)
	for bid in deaths.keys():
		var d: Dictionary = deaths[bid]
		if int(d["fade"]) >= 0:
			d["fade"] = int(d["fade"]) + 1
			if int(d["fade"]) >= crossfade:
				deaths.erase(bid)
				log.append({"what": "corpse", "body": bid, "at": at})
			continue
		d["t"] = float(d["t"]) + dt
		if float(d["t"]) >= _dur(data[d["kind"]]["actions"]["death"]):
			d["fade"] = 0


## Walk-clock advance for one step: time-driven (dt) unless walk_sync is on and the pack has a stride, then the
## cycle advances by the on-screen distance covered (native px) over the stride, scaled by the look's length.
func walk_advance(e: Dictionary, moved_canvas: Vector2, dt: float) -> float:
	var w: Dictionary = data[String(e["kind"])]["actions"]["walk"]
	if not bool(walk_sync.get("enabled", false)) or not w.has("stride_px"):
		return dt
	var stride: float = float(w["stride_px"])
	var prof: Dictionary = VerminLooks.profile(String(e["kind"]), int(e.get("look", 0)))
	if not prof.is_empty():
		stride *= float(prof.get("length", 1.0))
	var native: float = moved_canvas.length() / float(walk_sync.get("canvas_per_native", 4.0))
	return native / maxf(0.5, stride) * _dur(w)


func _play(id: int, act: String, at: float) -> void:
	var s: Dictionary = st.get(id, {})
	if s.is_empty() or not data[s["kind"]]["actions"].has(act):
		return
	if s["act"] == "hurt" and act == "attack" and float(s["t"]) < 0.1:
		return  # a fresh hurt reads first
	s["act"] = act
	s["t"] = 0.0
	log.append({"what": act, "id": id, "kind": s["kind"], "dir": DIRS[int(s["dir"])], "at": at})


## The rootvine has gripped the corpse: start the crossfade into the corpse art now (it finishes inside the
## 0.25 s grip, before the drag moves the corpse).
func end_death(bid: int) -> void:
	if deaths.has(bid) and int(deaths[bid]["fade"]) < 0:
		deaths[bid]["fade"] = 0
		deaths[bid]["cut"] = true
		log.append({"what": "death_cut_by_grip", "body": bid})


## {tex, region, pivot, cell, alpha} for the enemy now, or {} to fall back.
func sprite(e: Dictionary) -> Dictionary:
	var id: int = int(e["id"])
	var kind: String = String(e["kind"])
	if not handles(kind) or not st.has(id):
		return {}
	var s: Dictionary = st[id]
	var v: Dictionary = data[kind]
	var cell := Vector2(v["cell"][0], v["cell"][1])
	var row: int = int(s["dir"])
	if s["act"] != "":
		var a: Dictionary = v["actions"][s["act"]]
		var fr: int = _frame_at(a, float(s["t"]))
		return {"tex": FeedV2View.tex(a["atlas"]), "region": Rect2(Vector2(fr, row) * cell, cell), "pivot": Vector2(v["pivot"][0], v["pivot"][1]), "cell": cell, "state": s["act"], "frame": fr, "dir": DIRS[row]}
	if s["moving"]:
		var w: Dictionary = v["actions"]["walk"]
		var fr2: int = _frame_at(w, fposmod(float(s["walk_t"]), _dur(w)))
		return {"tex": FeedV2View.tex(w["atlas"]), "region": Rect2(Vector2(fr2, row) * cell, cell), "pivot": Vector2(v["pivot"][0], v["pivot"][1]), "cell": cell, "state": "walk", "frame": fr2, "dir": DIRS[row]}
	return {"tex": FeedV2View.tex(v["facing"]), "region": Rect2(Vector2(row, 0) * cell, cell), "pivot": Vector2(v["pivot"][0], v["pivot"][1]), "cell": cell, "state": "stand", "frame": 0, "dir": DIRS[row]}


## Death clip frame for a body that is still collapsing: {tex, region, pivot, cell, alpha} or {}.
func death_sprite(bid: int) -> Dictionary:
	if not deaths.has(bid):
		return {}
	var d: Dictionary = deaths[bid]
	var v: Dictionary = data[d["kind"]]
	var a: Dictionary = v["actions"]["death"]
	var cell := Vector2(v["cell"][0], v["cell"][1])
	var fr: int = a["frames"] - 1 if int(d["fade"]) >= 0 else _frame_at(a, float(d["t"]))
	var alpha: float = 1.0 if int(d["fade"]) < 0 else 1.0 - float(int(d["fade"]) + 1) / float(crossfade)
	return {"tex": FeedV2View.tex(a["atlas"]), "region": Rect2(Vector2(fr, int(d["dir"])) * cell, cell), "pivot": Vector2(v["pivot"][0], v["pivot"][1]), "cell": cell, "alpha": alpha, "frame": fr, "fading": int(d["fade"]) >= 0}


func corpse_alpha(bid: int) -> float:
	## How much of the corpse art shows (0 while the collapse plays, rising through the crossfade, else 1).
	if not deaths.has(bid):
		return 1.0
	var d: Dictionary = deaths[bid]
	if int(d["fade"]) < 0:
		return 0.0
	return float(int(d["fade"]) + 1) / float(crossfade)
