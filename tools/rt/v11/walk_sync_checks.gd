extends SceneTree
## 77.69 walk animation vs movement, in the real EcoGame_v7 scene: for every walking vermin, every frame, compare
## the walk-cycle advance with the distance actually covered on screen (feet should stay planted: frames per
## native px = 8 / stride), and the drawn direction row with the direction it actually moved.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v11/walk_sync_checks.gd
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0
var stage := 0
var acc: Dictionary = {}  # kind -> {px, frames, steps, dir_ok, dir_n, speeds}
var last: Dictionary = {}  # id -> {pos, walk_t, row}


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
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = g.sim
	if n == 3:
		s.albi["hp"] = 1e6
		s.albi["max_hp"] = 1e6
		s.albi["reach"] = 0.0
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		_spawn_row(["rat", "roach", "drain_rat", "drain_beetle"])
		stage = 1
		return false
	if stage == 1 and n == 3 + 60 * 25:
		s.debug_goto_floor("b4f")
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		s.albi["reach"] = 0.0
		_spawn_row(["soot_rat", "root_roach", "rivet_roach", "sluice_beetle"])
		last.clear()
		stage = 2
		return false
	if stage >= 1:
		_measure(s)
	if stage == 2 and n == 3 + 60 * 50:
		_report()
		return true
	return false


func _spawn_row(kinds: Array) -> void:
	var s: RtSim7 = g.sim
	var heart: Vector2 = s.fl()["heart"]
	for k in 3:
		for i in kinds.size():
			var e: Dictionary = s.spawn_at(kinds[i], heart + Vector2(-700 + 1400 * (k % 2), -60 + i * 70 + k * 20))
			e["aware"] = true
			e["hp"] = 1e5
			e["max_hp"] = 1e5


func _measure(s: RtSim7) -> void:
	var V: Vermin8D = g.vermin
	if V == null:
		return
	for e: Dictionary in s.fl()["enemies"]:
		var id: int = int(e["id"])
		if not V.st.has(id):
			continue
		var st: Dictionary = V.st[id]
		var kind: String = String(e["kind"])
		var p: Vector2 = g.P(e["pos"])
		var now: Dictionary = {"pos": p, "walk_t": float(st["walk_t"]), "row": int(st["dir"]), "act": String(st["act"]), "entry": e.has("entry") or e.has("cue")}
		if last.has(id):
			var l: Dictionary = last[id]
			var mv: Vector2 = p - (l["pos"] as Vector2)
			var px: float = mv.length() / 4.0
			if px > 0.05 and String(now["act"]) == "" and not bool(now["entry"]) and not bool(l["entry"]):
				var w: Dictionary = V.data[kind]["actions"]["walk"]
				var frames: float = (float(now["walk_t"]) - float(l["walk_t"])) / Vermin8D._dur(w) * 8.0
				var a: Dictionary = acc.get(kind, {"px": 0.0, "frames": 0.0, "steps": 0, "dir_ok": 0, "dir_n": 0, "speed": 0.0})
				a["px"] = float(a["px"]) + px
				a["frames"] = float(a["frames"]) + frames
				a["steps"] = int(a["steps"]) + 1
				a["speed"] = float(a["speed"]) + px * 60.0
				if px > 0.25:
					a["dir_n"] = int(a["dir_n"]) + 1
					var want: int = Vermin8D.dir_row(mv)
					var dd: int = absi(posmod(int(now["row"]) - want + 4, 8) - 4)
					if dd <= 1:
						a["dir_ok"] = int(a["dir_ok"]) + 1
				acc[kind] = a
		last[id] = now


func _report() -> void:
	var V: Vermin8D = g.vermin
	for kind: String in acc:
		var a: Dictionary = acc[kind]
		var w: Dictionary = V.data[kind]["actions"]["walk"]
		var prof: Dictionary = VerminLooks.profile(kind, 0)
		var stride: float = float(w.get("stride_px", 0.0)) * (float(prof.get("length", 1.0)) if not prof.is_empty() else 1.0)
		var want: float = 8.0 / stride
		var got: float = float(a["frames"]) / maxf(0.001, float(a["px"]))
		var spd: float = float(g.sim.cfg["prey"][kind]["speed"]) / 4.0  # hunting speed, side-on, native px/s
		var cyc: float = stride / maxf(0.01, spd)
		check(absf(got / want - 1.0) < 0.03, "%s: %.3f walk frames per native px moved (stride %.1f px wants %.3f): feet stay planted; hunting side-on (%.1f px/s) one cycle takes %.2f s" % [kind, got, stride, want, spd, cyc])
		var dok: float = float(a["dir_ok"]) / maxf(1.0, float(a["dir_n"]))
		check(dok >= 0.95, "%s: drawn facing within one row of the actual movement on %.0f%% of moving frames" % [kind, dok * 100.0])
	var summary: String = "%d ok, %d failed" % [ok, bad]
	print(summary)
	lines.append(summary)
	var fo := FileAccess.open("res://docs/rt/v11/walk_sync_checks.txt", FileAccess.WRITE)
	if fo != null:
		fo.store_string("\n".join(lines) + "\n")
	quit()
