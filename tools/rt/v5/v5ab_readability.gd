extends SceneTree
## Combat-readability numbers for the A/B (77.41): same seed, same encounter, normal speed, plants attacking.
## Counts Albi's bites that land while a feeding pose owns his body (the bite art can't show then) and the
## time his body spends in a feeding pose.
var g: Node
var n := 0


func _initialize() -> void:
	g = load("res://scenes/rt/v5/RedesignGame_v5ab.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if g.sim == null or n < 3:
		return false
	var out: Array = []
	for v: String in ["v5", "pld"]:
		for seed: int in [11, 23, 37]:
			OS.set_environment("RT_SEED", str(seed))
			g.new_run({})
			g.paused = true
			var s: RtSim5 = g.sim
			s.feed_variant = v
			s.food = 40.0
			for off: Vector2 in [Vector2(-200, 60), Vector2(200, 60), Vector2(0, 230)]:
				s.plant("sprout", Vector2(960, 650) + off)
			for c: Dictionary in s.fl()["plants"]:
				c["grow"] = 1.0
			s.ranks["long_vine"] = 2
			s._apply_upgrades(false)
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1.0
			var bites := 0
			var hidden := 0
			var feed_ticks := 0
			var meals := 0
			for i in 60 * 120:
				g.sim_tick()
				var busy: bool = g.rv_state()["mode"] != ""
				if busy:
					feed_ticks += 1
				for e: Dictionary in s.events:
					if e["fx"] == "albi_bite":
						bites += 1
						if busy:
							hidden += 1
					if e["fx"] == "meal_done":
						meals += 1
				s.events.clear()
			out.append("%s seed %d: %d meals, Albi bit %d times, %d of them while a feeding pose owned his body (%d%%), feeding pose on screen %.0f%% of the 2 min" % [v, seed, meals, bites, hidden, roundi(100.0 * hidden / maxf(1, bites)), 100.0 * feed_ticks / (60 * 120)])
	for l in out:
		print(l)
	var f := FileAccess.open("res://docs/rt/v5ab/readability_numbers.txt", FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(out)) + "\n")
	f.close()
	return true
