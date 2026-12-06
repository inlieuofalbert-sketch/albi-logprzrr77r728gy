extends SceneTree
## Vermin size + big rat removal (catalog 77.49), through EcoGame_v7:
##  - Rat 8D and Roach 8D bodies are the same length in all 8 directions, in every state the game draws
##    (stand, walk, attack, hurt, dodge, death), measured from the exact texture region the game picks.
##  - every 8D kind (rat, roach, drain_rat, drain_beetle) draws the same 64x64 cell at the same x4 scale.
##  - big_rat never arrives on B1F / B2F / B3F, and a big rat in an old save loads as a plain rat.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/vermin_size_checks.gd
const DIRS := ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0
var imgs: Dictionary = {}


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		_run()
		var f := FileAccess.open("user://vermin_size_checks.txt", FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
		print("%d ok, %d failed" % [ok, bad])
		quit(1 if bad > 0 else 0)
	return false


func _img(t: Texture2D) -> Image:
	var k: String = t.resource_path
	if not imgs.has(k):
		imgs[k] = t.get_image()
	return imgs[k]


## Body size, as tools/art/normalize_vermin_8d.py measures it: opaque pixels minus 1-px-thin parts (tail, legs,
## antennae: a 3x3 opening), largest blob kept, size = sqrt(principal length x sqrt(area)).
static func body_len(im: Image, r: Rect2) -> float:
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	var a := PackedByteArray()
	a.resize(w * h)
	for y in h:
		for x in w:
			a[y * w + x] = 1 if im.get_pixel(int(r.position.x) + x, int(r.position.y) + y).a > 0.0 else 0
	var er := PackedByteArray()
	er.resize(w * h)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var all := 1
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					all = all & a[(y + dy) * w + x + dx]
			er[y * w + x] = all
	var op := PackedByteArray()
	op.resize(w * h)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if er[y * w + x] == 1:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						op[(y + dy) * w + x + dx] = 1
	var seen := PackedByteArray()
	seen.resize(w * h)
	var best: Array = []
	for i in w * h:
		if op[i] == 1 and seen[i] == 0:
			var comp: Array = []
			var stack: Array = [i]
			seen[i] = 1
			while not stack.is_empty():
				var q: int = stack.pop_back()
				comp.append(Vector2(q % w, q / w))
				for nb: int in [q - 1, q + 1, q - w, q + w]:
					if nb >= 0 and nb < w * h and op[nb] == 1 and seen[nb] == 0 and absi(nb % w - q % w) <= 1:
						seen[nb] = 1
						stack.append(nb)
			if comp.size() > best.size():
				best = comp
	if best.size() < 3:
		return 0.0
	var m := Vector2.ZERO
	for p: Vector2 in best:
		m += p
	m /= best.size()
	var cxx := 0.0
	var cyy := 0.0
	var cxy := 0.0
	for p: Vector2 in best:
		var d: Vector2 = p - m
		cxx += d.x * d.x
		cyy += d.y * d.y
		cxy += d.x * d.y
	# numpy eigh picks the larger-eigenvalue axis; same here
	var tr: float = cxx + cyy
	var det: float = cxx * cyy - cxy * cxy
	var l1: float = 0.5 * tr + sqrt(maxf(0.25 * tr * tr - det, 0.0))
	var ax := Vector2(cxy, l1 - cxx) if absf(cxy) > 1e-9 else (Vector2(1, 0) if cxx >= cyy else Vector2(0, 1))
	ax = ax.normalized()
	var lo := 1e9
	var hi := -1e9
	for p: Vector2 in best:
		var v: float = (p - m).dot(ax)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return sqrt((hi - lo + 1.0) * sqrt(float(best.size())))


static func median(a: Array) -> float:
	var b: Array = a.duplicate()
	b.sort()
	return float(b[b.size() / 2]) if b.size() % 2 == 1 else 0.5 * (float(b[b.size() / 2 - 1]) + float(b[b.size() / 2]))


## Median body length per direction for one state over every frame of the clip, from the sprites the game itself
## would draw (the clip is sampled finely in time and each distinct frame is counted once).
func lens_for(e: Dictionary, act: String, moving: bool) -> Array:
	var V: Vermin8D = g.vermin
	var out: Array = []
	for d in 8:
		var by_frame: Dictionary = {}
		for i in 48:
			V.st[int(e["id"])] = {"kind": e["kind"], "dir": d, "v": Vector2.ZERO, "act": act, "t": 0.0, "walk_t": 0.0, "pos": e["pos"], "moving": moving}
			if act != "":
				V.st[int(e["id"])]["t"] = Vermin8D._dur(V.data[e["kind"]]["actions"][act]) * (float(i) + 0.5) / 48.0
			elif moving:
				V.st[int(e["id"])]["walk_t"] = Vermin8D._dur(V.data[e["kind"]]["actions"]["walk"]) * (float(i) + 0.5) / 48.0
			var es: Dictionary = g._enemy_sprite(e)
			var key: String = str(es["tex"].resource_path, es["src"])
			if not by_frame.has(key):
				by_frame[key] = body_len(_img(es["tex"]), es["src"])
		out.append(median(by_frame.values()))
	return out


func spread(a: Array) -> float:
	var m: float = median(a)
	var w := 0.0
	for x: float in a:
		w = maxf(w, absf(x - m) / m)
	return w


func _run() -> void:
	var sim: RtSim7 = g.sim
	var f: Dictionary = sim.fl()
	f["next_arrival"] = 1e9
	# --- 1. same size in all 8 directions, every state ---
	var old_anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v6a.json"))
	var old_rat: Dictionary = old_anim["vermin"]["rat"]
	var old_im: Image = (load(String(old_rat["actions"]["walk"]["atlas"])) as Texture2D).get_image()
	var old_l: Array = []
	for d in 8:
		var ls: Array = []
		for fr in 8:
			ls.append(body_len(old_im, Rect2(fr * 64, d * 64, 64, 64)))
		old_l.append(median(ls))
	var summary: Array = []
	for kind: String in ["rat", "roach", "drain_rat", "drain_beetle"]:
		var e: Dictionary = sim.spawn_at(kind, Vector2(240, 200))
		var V: Vermin8D = g.vermin
		check(V.handles(kind), "%s draws from the 8D pack (no scaled stand-in sprite)" % kind)
		var states: Array = [["stand", "", false], ["walk", "", true]]
		for act: String in ["attack", "hurt", "dodge"]:
			if V.data[kind]["actions"].has(act):
				states.append([act, act, false])
		var worst := 0.0
		var walk_l: Array = []
		for stt: Array in states:
			var l: Array = lens_for(e, stt[1], stt[2])
			if stt[0] == "walk":
				walk_l = l
			worst = maxf(worst, spread(l))
			if kind in ["rat", "roach"]:
				summary.append("      %s %-6s %s" % [kind, stt[0], " ".join(l.map(func(x): return "%4.1f" % x))])
		var es: Dictionary = g._enemy_sprite(e)
		check((es["rect"] as Rect2).size == Vector2(256, 256) and (es["src"] as Rect2).size == Vector2(64, 64), "%s draws one 64x64 cell at x4 (256 px on screen), whatever the direction" % kind)
		var lim: float = 0.10
		check(worst <= lim, "%s: body size (tail and legs stripped) stays within %d%% of its median in all 8 directions for every state (worst %.1f%%)" % [kind, int(lim * 100), worst * 100.0])
		V.st.erase(int(e["id"]))
		f["enemies"].erase(e)
	for s: String in summary:
		print(s)
		lines.append(s)
	check(spread(old_l) > 0.15, "before (anim_v6a rat walk) the rat's body size swung %.0f%% by direction: %s" % [spread(old_l) * 100.0, " ".join(old_l.map(func(x): return "%4.1f" % x))])
	# death clip (roach only; rat kills hand over to the corpse art)
	var V2: Vermin8D = g.vermin
	for kind: String in ["rat", "roach"]:
		if V2.data[kind]["actions"].has("death"):
			var a: Dictionary = V2.data[kind]["actions"]["death"]
			var dl: Array = []
			for d in 8:
				var fl: Array = []
				for fr in int(a["frames"]):
					fl.append(body_len(_img(FeedV2View.tex(a["atlas"])), Rect2(fr * 64, d * 64, 64, 64)))
				dl.append(median(fl))
			check(spread(dl) <= 0.10, "%s death clip: body size within 10%% across directions (worst %.1f%%)" % [kind, spread(dl) * 100.0])
	# --- 2. big rat removed ---
	var mixes_ok: bool = true
	for fid: String in ["b1f", "b2f", "b3f"]:
		for m: Array in sim.cfg["arrivals"][fid]["mix"]:
			mixes_ok = mixes_ok and String(m[0]) != "big_rat"
	check(mixes_ok, "no floor's arrival mix lists big_rat")
	var kinds: Dictionary = {}
	for fid: String in ["b1f", "b2f", "b3f"]:
		for sd: int in [3, 7]:
			var s := RtSim7.new({}, sd)
			if fid != "b1f":
				s.debug_goto_floor(fid)
			s.albi["hp"] = 1e9
			s.ranks["spawn_rate"] = 4
			var seen: Dictionary = {}
			for i in 60 * 600:
				s.step(1.0 / 60.0)
				for e2: Dictionary in s.fl()["enemies"]:
					if not seen.has(int(e2["id"])):
						seen[int(e2["id"])] = true
						kinds[fid + ":" + String(e2["kind"])] = int(kinds.get(fid + ":" + String(e2["kind"]), 0)) + 1
	var any_big: bool = false
	for k: String in kinds:
		any_big = any_big or k.ends_with(":big_rat")
	check(not any_big and int(kinds.get("b1f:rat", 0)) > 20, "10 minutes x 2 seeds per floor at max Spawn Rate: no big rat ever arrives (%s)" % str(kinds))
	var s2 := RtSim7.new({}, 5)
	var big: Dictionary = s2.spawn_at("rat", Vector2(240, 200))
	big["kind"] = "big_rat"
	big["hp"] = 5.0
	big["id"] = 4242
	var dead: Dictionary = s2.spawn_at("rat", Vector2(200, 200))
	var corpse: Dictionary = s2._kill(s2.fl(), dead, "test")
	corpse["kind"] = "big_rat"
	corpse["id"] = 4343
	var st: Dictionary = s2.save_state().duplicate(true)
	var s3 := RtSim7.new({}, 5)
	s3.load_state(st)
	var conv: bool = true
	var found := 0
	for e3: Dictionary in s3.fl()["enemies"]:
		if int(e3["id"]) == 4242:
			found += 1
			conv = conv and String(e3["kind"]) == "rat" and float(e3["hp"]) <= 3.0
	for b3: Dictionary in s3.fl()["bodies"]:
		if int(b3["id"]) == 4343:
			found += 1
			conv = conv and String(b3["kind"]) == "rat"
	check(conv and found == 2, "a big rat (and a big-rat corpse) in an old save loads as a plain rat with rat HP")
	check(FeedV2Bridge.species_of("drain_beetle") == "roach" and FeedV2Bridge.species_of("drain_rat") == "rat", "feeding art matches the 8D look: drain_beetle eats as a roach, drain_rat as a rat")
