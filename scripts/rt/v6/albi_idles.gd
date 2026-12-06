class_name AlbiIdles
extends RefCounted
## Albi's ambient idle variations (Cute Idles v1 + v2: six clips, 80x56 cells, anchor 61,38 = the feed body's
## own cell, so his planted contact point never moves). Presentation only, stepped on the game's 60 Hz sim ticks:
## while Albi is neutral a random delay runs down, then a random clip plays once (never the same clip twice in a
## row). Anything non-neutral (a bite, a grab or meal, a hit on Albi, death) cuts the clip at once.
## Uses its own RNG so the simulation's random stream is untouched.

var clips: Array = []  # [{id, title, atlas, first, frames, per_frame, ends: PackedFloat64Array}]
var sched: Dictionary = {}
var rng := RandomNumberGenerator.new()
var cur: int = -1  # playing clip index, -1 = none
var t: float = 0.0  # seconds into the playing clip
var wait: float = 0.0  # seconds of neutral time until the next clip
var last: int = -1
var log: Array = []  # {what: start|end|cut, id, at}
var played: Dictionary = {}  # id -> times started
## 77.59 chain mode (idle_schedule.chain): no gaps, the next clip starts the tick the last one ends or Albi's body
## frees up, so he is never a still frame. busy (set by the game before step) skips idle_schedule.calm_only clips
## while something is going on (a meal on the vine, an enemy in reach, a fresh hit). A wait >= 1e8 still disables
## idles (the capture / check scripts use it).
var chain: bool = false
var busy: bool = false
const OFF := 1e8


func _init(data: Dictionary, seed: int = 1) -> void:
	rng.seed = seed
	sched = data["idle_schedule"]
	for c: Dictionary in data["idles"]:
		var ends := PackedFloat64Array()
		var acc: float = 0.0
		for s in c["per_frame"]:
			acc += float(s)
			ends.append(acc)
		var d: Dictionary = c.duplicate()
		d["ends"] = ends
		clips.append(d)
	chain = bool(sched.get("chain", false))
	wait = 0.0 if chain else _roll(sched["first_delay"])


func _gap(r: Array) -> float:
	if wait >= OFF:
		return wait
	return 0.0 if chain else _roll(r)


func _roll(r: Array) -> float:
	return rng.randf_range(float(r[0]), float(r[1]))


func _pick() -> int:
	if clips.size() <= 1:
		return 0
	var pool: Array = []
	var calm: Array = sched.get("calm_only", [])
	for k in clips.size():
		if busy and calm.has(clips[k]["id"]):
			continue
		if bool(sched.get("no_repeat", true)) and k == last:
			continue
		pool.append(k)
	if pool.is_empty():
		pool = range(clips.size())
	return pool[rng.randi_range(0, pool.size() - 1)]


## One 1/60 s step. neutral: nothing else owns Albi's body this tick. at: sim time, for the log.
func step(neutral: bool, dt: float, at: float) -> void:
	if not neutral:
		if cur >= 0:
			log.append({"what": "cut", "id": clips[cur]["id"], "at": at})
			cur = -1
			wait = _gap(sched["after_interrupt"])
		return
	if cur >= 0:
		t += dt
		if t >= float(clips[cur]["ends"][-1]) - 0.0001:
			log.append({"what": "end", "id": clips[cur]["id"], "at": at})
			cur = -1
			wait = _gap(sched["delay"])
			if wait <= 0.0:
				start(_pick(), at)
		return
	wait -= dt
	if wait <= 0.0:
		start(_pick(), at)


func start(i: int, at: float = 0.0) -> void:
	cur = i
	last = i
	t = 0.0
	var id: String = clips[i]["id"]
	played[id] = int(played.get(id, 0)) + 1
	log.append({"what": "start", "id": id, "at": at})


## [atlas path, cell index] of the frame to draw now, or [] when no clip plays.
func frame() -> Array:
	if cur < 0:
		return []
	var c: Dictionary = clips[cur]
	var ends: PackedFloat64Array = c["ends"]
	var k: int = 0
	while k < ends.size() - 1 and t >= ends[k]:
		k += 1
	return [c["atlas"], int(c["first"]) + k]


func playing_id() -> String:
	return "" if cur < 0 else String(clips[cur]["id"])
