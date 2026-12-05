extends SceneTree
## Lists, per seed, when Albi's meals start, hold, show the bite and pay (unchanged rules, no plants
## unless PLANT=1), to choose gameplay recording windows. Headless.
func _init() -> void:
	for seed in range(1, int(OS.get_environment("SEEDS")) + 1 if OS.has_environment("SEEDS") else 13):
		var sim := RtSim.new({}, seed)
		var br := FeedV2Bridge.new("vine", func(g: Vector2) -> Vector2:
			var h: Vector2 = sim.fl()["heart"]
			return Vector2(480.0 + (g.x - h.x) * 0.5, 332.0 + (g.y - h.y) * 0.5 * 0.766) / 2.0)
		var ev: Array = []
		for i in 240 * 60:
			if OS.get_environment("PLANT") == "1" and sim.fl()["plants"].is_empty() and sim.food >= sim.price("spitter"):
				sim.plant("spitter", sim.fl()["heart"] + Vector2(-190, 120))
			sim.step(1.0 / 60.0)
			br.update(sim)
			sim.events.clear()
			if sim.phase != "play":
				break
		for l: Dictionary in br.rt.log:
			var w: String = l["what"]
			if w.begins_with("hold:") or w == "start" or w == "bite" or w.begins_with("pull:") or w.begins_with("chain"):
				ev.append("%s@%.2f" % [w, l["tick"] / 60.0])
		var sp: Array = br.log.filter(func(x): return x["what"] == "start").map(func(x): return [snappedf(x["t"], 0.01), sim.stats.get("x", 0)])
		print("seed %d: %s" % [seed, " ".join(ev.filter(func(x: String) -> bool: return not x.begins_with("bite") and not x.begins_with("start")))])
		print("   starts: ", br.log.filter(func(x): return x["what"] == "start").map(func(x): return "%.1f(%s)" % [x["t"], x["off"]]))
	quit()
