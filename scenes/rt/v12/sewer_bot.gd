extends RefCounted
## 77.120 test bot (SEWER_BOT=1): plays the big map through the host's own actions and the sim API, touching every
## screen and system, and prints BOT lines for the report. Not part of normal play.
var h: Node
var rng := RandomNumberGenerator.new()
var next := {}
var fails := {}
var did := {}
var evo_i := 0
var log_t := 0.0


func _init(host: Node) -> void:
	h = host
	rng.seed = 4242


func _due(k: String, every: float) -> bool:
	if h.t >= float(next.get(k, 0.0)):
		next[k] = h.t + every
		return true
	return false


func _r(what: String, why: String) -> void:
	if why == "":
		did[what] = int(did.get(what, 0)) + 1
	else:
		var key := what + ": " + why
		fails[key] = int(fails.get(key, 0)) + 1


func tick() -> void:
	var sim: RtSimSewer = h.sim
	if sim.phase != "play":
		if not did.has("_dead_logged"):
			did["_dead_logged"] = 1
			print("BOT t=%.1f ALBI DIED (phase %s)" % [h.t, sim.phase])
		return
	var f: Dictionary = sim.fl()
	if h.t < 1.0:
		h.speed_i = 2
		sim.food = maxf(sim.food, 40.0)
	# plant Sprouts around Albi on his creep
	if _due("plant", 2.5) and f["plants"].size() < 24:
		for k in 12:
			var a := rng.randf() * TAU
			var n := Vector2(240, 166) + Vector2(cos(a), sin(a) * 0.766) * rng.randf_range(24, 70)
			var why: String = sim.plant("sprout", sim.native_to_ground(n))
			_r("plant", why)
			if why == "":
				break
	# evolve every grown infant into the next option in turn (covers every kind)
	if _due("evolve", 3.0):
		for c: Dictionary in f["plants"]:
			if String(c["species"]) != "sprout" or float(c["grow"]) < 1.0:
				continue
			var opts: Array = sim.evolve_options(c)
			if opts.is_empty():
				continue
			var o: Dictionary = opts[evo_i % opts.size()]
			evo_i += 1
			sim.sun = maxf(sim.sun, 30.0)
			sim.food = maxf(sim.food, 60.0)
			_r("evolve " + String(o["id"]), sim.evolve_option(int(c["id"]), o))
			break
	# plant petals, Albi petals, journal upgrades, lantern upgrades
	if _due("buy", 4.0):
		sim.food = maxf(sim.food, 30.0)
		var ps: Array = f["plants"].filter(func(p: Dictionary) -> bool: return float(p["grow"]) >= 1.0)
		if not ps.is_empty():
			var c2: Dictionary = ps[rng.randi() % ps.size()]
			var ids: Array = sim.petal_ids(c2)
			if not ids.is_empty():
				_r("petal", sim.buy_petal(int(c2["id"]), String(ids[rng.randi() % ids.size()])))
			if String(c2["species"]) == "root_node":
				_r("lantern_up", sim.upgrade_lantern(int(c2["id"])))
		var aids: Array = sim.petal_ids(sim.albi_unit())
		_r("albi_petal", sim.buy_albi_petal(String(aids[rng.randi() % aids.size()])))
		var tabs: Array = h.book_tabs()
		var tb: Array = tabs[rng.randi() % tabs.size()]
		if not (tb[1] as Array).is_empty():
			_r("journal", sim.buy_upgrade(String(tb[1][rng.randi() % (tb[1] as Array).size()])))
	# every screen, in turn, drawn for a while
	if _due("screen", 2.0):
		var screens := ["albi", "book", "combat", "plant", "evolve", "feeding", "combat"]
		var m: String = screens[int(h.t / 2.0) % screens.size()]
		if m in ["plant", "evolve"]:
			var ps2: Array = f["plants"]
			if ps2.is_empty():
				m = "combat"
			else:
				h.sel_id = int(ps2[rng.randi() % ps2.size()]["id"])
		h.mode = m
		did["screen " + m] = int(did.get("screen " + m, 0)) + 1
		if m == "book":
			h._do("btab:" + String(h.book_tabs()[rng.randi() % h.book_tabs().size()][0]))
	# camera: zoom in / out and pan
	if _due("cam", 5.0):
		h._zoom(1 if rng.randf() < 0.5 else -1, Vector2(h.get_window().size) * 0.5)
		h.cam += Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20))
	# Albi: heal, transform on / off, move onto a surface root
	if _due("heal", 9.0):
		_r("heal", sim.nature_heal())
	if _due("maw", 15.0):
		sim.food = maxf(sim.food, 40.0)
		_r("transform", sim.start_mukbang())
	if _due("move", 20.0) and h.t > 19.0:
		var spot := Vector2.ZERO
		for id: StringName in sim.roads:
			var sp: PackedVector2Array = sim.rn.spine(id)
			if sp.size() > 4:
				spot = sp[sp.size() / 2]
				break
		if spot != Vector2.ZERO:
			sim.food = maxf(sim.food, float(sim.albi_move_price()) + 5.0)
			_r("move_albi", h.move_albi(spot))
		else:
			_r("move_albi", "no road yet")
	if h.t - log_t >= 10.0:
		log_t = h.t
		var a: Dictionary = sim.albi
		print("BOT t=%.0f albi %d/%d food %d sun %.0f plants %d mobs %d ants %d kills %d lairs %s roads %d" % [h.t, ceili(float(a["hp"])), int(a["max_hp"]), int(sim.food), sim.sun, f["plants"].size(), f["enemies"].size(), sim.ants.size(), int(sim.stats.get("kills", 0)), str(sim.lairs.map(func(l): return sim.native_of(l["pos"]).round())), sim.roads.size()])


func report() -> void:
	print("BOT DONE t=%.1f" % h.t)
	for k: String in did.keys():
		print("BOT did  %s x%d" % [k, did[k]])
	for k2: String in fails.keys():
		print("BOT fail %s x%d" % [k2, fails[k2]])
