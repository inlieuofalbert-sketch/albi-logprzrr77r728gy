extends SceneTree
func _initialize() -> void:
	var sc := MealScenario.new()
	var s: RtSimMeals = MealScenario.make()
	sc.setup(s)
	var t := 0.0
	var last := ""
	while t < 45.0:
		sc.tick(s, t)
		s.events.clear()
		s.step(MealScenario.DT)
		t += MealScenario.DT
		for e in s.events:
			if String(e["fx"]) in ["react", "ant_grab", "ant_drop", "swallow", "digested", "prey_cond", "kill", "backup_start", "root_severing", "root_cut", "root_reconnecting", "root_linked", "meal_release", "rotted"]:
				print("%6.2f %s" % [t, str(e).substr(0, 150)])
		var m: String = "" if s.meal.is_empty() else "%s %s %d" % [s.meal["id"], s.meal["phase"], s.meal["tick"]]
		if m.get_slice(" ", 1) != last.get_slice(" ", 1) or m.get_slice(" ", 0) != last.get_slice(" ", 0):
			print("%6.2f meal: %s" % [t, m])
		last = m
	print(s.ant_log)
	print(s.link_log.filter(func(x): return x["what"] != "pulse_arrived").slice(0, 12))
	print("paid ", s.stats["paid_ids"], " double ", s.double_pay)
	print(s.meal_log.filter(func(x): return x["what"] in ["swallow", "digest"]))
	quit()
