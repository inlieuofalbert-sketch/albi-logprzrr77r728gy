extends SceneTree
## 1x clip of an ordinary B1F wave (seed 2, normal prey health and movement) with a graft aimed and in progress.
##   RT_SEED=2 godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 30 -s res://tools/rt/clip_ordinary_wave_graft.gd
## Before recording, the run is played up to t=56 s with ordinary purchases (a Spitter, then a Gulper).
## Recording: aim a graft (the Gulper, or the Spitter if no Gulper was affordable) for 2 s (cursor glides to a rear spot), click, then let the wave play.
## Logs which frames have a living rat behind Albi and how much of it stays visible.
var s: Node
var n := 0
var start_t := 0.0
var dest := Vector2.ZERO
var log := []
var committed := false
var landed_ok := false
const FRAMES := 600

func _initialize() -> void:
	s = load("res://scenes/rt/RtGame.tscn").instantiate(); root.add_child(s)

func _gulper(g) -> Dictionary:
	# the plant being grafted: the Gulper if this run has one, otherwise the Spitter
	for c in g.fl().plants:
		if c.species == "gulper": return c
	return g.fl().plants[0] if not g.fl().plants.is_empty() else {}

func _process(_d: float) -> bool:
	n += 1
	var g = s.sim
	var h: Vector2 = g.fl().heart
	if n == 1:
		while g.t < 56.0 and g.phase == "play":
			var f = g.fl()
			if f.plants.size() == 0 and g.food >= g.price("spitter"): g.plant("spitter", h + Vector2(-190, 40))
			elif f.plants.size() == 1 and g.food >= g.price("gulper"): g.plant("gulper", h + Vector2(190, 60))
			g.step(1.0 / 30.0)
		start_t = g.t
		dest = h + Vector2(-150, -190) if _gulper(g).get("species", "") == "spitter" else h + Vector2(130, -190)
		s.fx.clear(); g.events.clear()
		print("start t=", snappedf(g.t, 0.1), " wave=", g.fl().wave_no + 1, " state=", g.fl().wave_state, " food=", g.food, " plants=", g.fl().plants.size())
	var gl: Dictionary = _gulper(g)
	var rel: float = g.t - start_t
	if not committed and not gl.is_empty():
		if rel >= 1.0 and s.mode == "":
			s.selected = gl.id
			s.mode = "graft"
		if s.mode == "graft":
			var u := clampf((rel - 1.0) / 2.0, 0.0, 1.0)
			s.mouse = gl.pos.lerp(dest, u)  # cursor glide while the fight continues
		if rel >= 3.0:
			var why: String = g.graft(gl.id, s.mouse)
			s.mode = ""
			committed = true
			print("graft committed at t=", snappedf(g.t, 0.01), " to ", s.mouse, " result='", why, "'")
	if committed and not gl.is_empty() and not gl.graft.is_empty():
		landed_ok = gl.graft.to == dest
	# visibility of rats behind Albi this frame
	var pairs = s.occlusion_pairs()
	var albi_pairs := 0
	var vis := []
	for pr in pairs:
		if pr.occ.xf == Transform2D.IDENTITY:  # Albi's sprite is drawn in screen space
			for v in pr.vermin:
				var e := {}
				for en in g.fl().enemies:
					if en.id == v.id: e = en
				if e.is_empty() or e.kind == "roach": continue
				albi_pairs += 1
				vis.append(_visible(e))
	log.append({"t": snappedf(g.t, 0.01), "rats_behind_albi": albi_pairs, "visible": vis, "graft_p": (gl.graft.p if not gl.is_empty() and not gl.graft.is_empty() else -1)})
	if n == FRAMES:
		var fr: Array = log.filter(func(x): return x.rats_behind_albi > 0)
		var mins := []
		for x in fr: mins.append(x.visible.min())
		print("frames=", log.size(), " frames_with_rat_behind_albi=", fr.size(), " min_visible=", (snappedf(mins.min(), 0.001) if mins.size() > 0 else -1),
			" first=", (fr[0].t if fr.size() > 0 else -1), " last=", (fr[-1].t if fr.size() > 0 else -1),
			" graft_dest_matches_click=", landed_ok, " kills=", g.stats.kills, " albi_hp=", g.albi.hp)
		var both: Array = log.filter(func(x): return x.rats_behind_albi > 0 and float(x.graft_p) >= 0.0)
		print("frames with a rat behind Albi WHILE the graft grows: ", both.size())
		var f := FileAccess.open("/tmp/rt/ordinary_clip_log.json", FileAccess.WRITE); f.store_string(JSON.stringify(log)); f.close()
		quit()
	return false

func _visible(e: Dictionary) -> float:
	var C = load("res://tools/rt/clip_rat_behind_albi.gd")
	var p = C.new(); p.s = s; p.rat = e
	return p._visible_fraction()
