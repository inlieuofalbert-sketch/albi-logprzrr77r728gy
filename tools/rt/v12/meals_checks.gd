extends SceneTree
## 77.86 meal-flow checks: the B1F feeding sequence (MealScenario on RtSimMeals), headless, sim only.
##   godot --headless --path . -s res://tools/rt/v12/meals_checks.gd
var ok := 0
var bad := 0


func check(c: bool, w: String) -> void:
	print(("ok   " if c else "FAIL ") + w)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	var sc := MealScenario.new()
	var s: RtSimMeals = MealScenario.make()
	sc.setup(s)
	var t := 0.0
	var ev: Array = []
	var last_pos: Dictionary = {}
	var max_jump: Dictionary = {}       # body id -> largest per-tick move while carried (native px)
	var claimed_while: Dictionary = {}  # body id -> cond when Albi claimed it
	var pulses_while_cut := 0
	var paid_while_cut_by_backup := 0
	while t < 40.0:
		sc.tick(s, t)
		s.events.clear()
		s.step(MealScenario.DT)
		t += MealScenario.DT
		for e: Dictionary in s.events:
			var e2: Dictionary = e.duplicate()
			e2["t"] = t
			ev.append(e2)
			if String(e["fx"]) == "pulse_arrived" and not s.linked():
				pulses_while_cut += 1
		for a: Dictionary in s.ants:
			if String(a["state"]) == "carry" and int(a["body"]) >= 0:
				var b: Dictionary = s._body_by_id(s.fl(), int(a["body"]))
				var n: Vector2 = s.native_of(b["pos"])
				var id: int = int(b["id"])
				if last_pos.has(id):
					max_jump[id] = maxf(float(max_jump.get(id, 0.0)), n.distance_to(last_pos[id]))
				last_pos[id] = n
		if not s.meal.is_empty() and not claimed_while.has(int(s.meal["id"])):
			var bm: Dictionary = s._body_by_id(s.fl(), int(s.meal["id"]))
			claimed_while[int(s.meal["id"])] = [s.cond(bm) if not bm.is_empty() else "?", String(s.meal["phase"]), int(s.meal["tick"]), String(s.meal["sock"])]
	var ids: Dictionary = sc.ids
	var drops: Array = s.ant_log.filter(func(x): return x["what"] == "drop")
	var swallows: Array = s.meal_log.filter(func(x): return x["what"] == "swallow")
	# ---- 1. rat and roach through the ant -> rootvine handoff
	for key: String in ["rat_a", "roach_b"]:
		var id: int = int(ids[key])
		var d: Array = drops.filter(func(x): return int(x["body"]) == id)
		check(d.size() == 1, "%s: one ant carried it and set it down once" % key)
		if d.is_empty():
			continue
		var sock: String = d[0]["sock"]
		check((d[0]["native"] as Vector2).distance_to(s.stage_native(sock)) < 0.01, "%s: released exactly on the %s rootvine staging grip %s" % [key, sock, s.stage_native(sock)])
		var cw: Array = claimed_while.get(id, [])
		check(not cw.is_empty() and cw[1] == "local" and int(cw[2]) == 0 and cw[3] == sock, "%s: Albi's rootvine takes the same corpse on the same route from close-up frame 0 (%s)" % [key, str(cw)])
		check(float(max_jump.get(id, 99.0)) < 2.0, "%s: carried smoothly (largest move per tick %.2f native px)" % [key, float(max_jump.get(id, 99.0))])
		check(swallows.filter(func(x): return int(x["id"]) == id).size() == 1, "%s: swallowed and paid once" % key)
	# ---- 2. frozen meal through thaw
	var fc: int = int(ids["rat_c"])
	var conds: Array = s.meal_log.filter(func(x): return x["what"] == "cond" and int(x["id"]) == fc).map(func(x): return x["cond"])
	check(conds.slice(0, 4) == ["thaw_start", "thaw_mid", "thaw_end", "fresh"], "frozen rat: frozen -> thaw start / mid / end -> fresh (%s)" % str(conds.slice(0, 4)))
	var fdrop: Array = drops.filter(func(x): return int(x["body"]) == fc)
	var thaw_t: float = s.meal_log.filter(func(x): return x["what"] == "cond" and int(x["id"]) == fc and x["cond"] == "thaw_start")[0]["t"] if conds.size() > 0 else 0.0
	check(not fdrop.is_empty() and float(fdrop[0]["t"]) < thaw_t, "frozen rat: an ant carried it while still frozen (dropped %.1f s, thaw starts %.1f s)" % [float(fdrop[0]["t"]) if not fdrop.is_empty() else -1.0, thaw_t])
	check(claimed_while.has(fc) and claimed_while[fc][0] == "fresh", "frozen rat: Albi only claims it once it is fresh again")
	check(swallows.filter(func(x): return int(x["id"]) == fc).size() == 1, "frozen rat: swallowed and paid once")
	# ---- 3. alternate digestion through sorting
	var mc: Array = s.meal_log.filter(func(x): return x["what"] == "maw_claim")
	var alt: Array = mc.filter(func(x): return x["dest"] == "alternate")
	check(alt.size() >= 1, "a fresh roach killed by the Wide Maw while Albi eats is sorted to Alternate Digestion")
	var maw_pays: Array = ev.filter(func(x): return x["fx"] == "swallow" and x["who"] == "wide_maw")
	check(maw_pays.size() == mc.size() and maw_pays.size() >= 2, "the Wide Maw digests every sorted meal once (%d)" % maw_pays.size())
	if not alt.is_empty():
		var aid: int = int(alt[0]["id"])
		var p: Array = s.meal_log.filter(func(x): return x["what"] == "swallow" and int(x["id"]) == aid)
		check(p.size() == 1 and absf(float(p[0]["food"]) - float(s.cfg["prey"]["roach"]["swallow"]) * 0.5) < 0.01, "alternate meal pays the Maw's half yield once (%.1f of %.1f)" % [float(p[0]["food"]) if p.size() > 0 else -1.0, float(s.cfg["prey"]["roach"]["swallow"])])
	var sp: Array = mc.filter(func(x): return x["dest"] == "spoiled")
	check(sp.size() == 1 and int(sp[0]["id"]) == int(ids["roach_d"]), "the old roach spoils, shows Spoiled first and goes to the Maw")
	# ---- 4. backup mouth while the root is cut, then reconnect
	var ll: Array = s.link_log
	var sev: Array = ll.filter(func(x): return x["what"] == "severing")
	var lnk: Array = ll.filter(func(x): return x["what"] == "linked")
	check(sev.size() == 1 and sev[0]["why"] == "gnawed", "a rat gnawing the root link severs it")
	var stops: Array = ll.filter(func(x): return x["what"] == "pulse_stopped")
	check(stops.size() >= 2 and pulses_while_cut == 0, "supply pulses stop at the near edge of the cut (%d stopped, %d crossed while cut)" % [stops.size(), pulses_while_cut])
	var bk: Array = ev.filter(func(x): return x["fx"] == "swallow" and x["who"] == "backup")
	var bkt: float = float(bk[0]["t"]) if not bk.is_empty() else -1.0
	check(bk.size() == 1 and bkt > float(sev[0]["t"]) and (lnk.is_empty() or bkt < float(lnk[0]["t"])), "the backup mouth eats a local meal while disconnected (%.1f s)" % bkt)
	check(not bk.is_empty() and absf(float(bk[0]["food"]) - 3.0 * float(s.cfg["albi"]["swallow_mult"]) * 0.5) < 0.01, "backup meal pays 50%% of Albi's swallow value (%.1f of 3)" % (float(bk[0]["food"]) if not bk.is_empty() else -1.0))
	check(lnk.size() == 1, "the root regrows and gameplay confirms the reconnection")
	if lnk.size() == 1:
		var cross: Array = ll.filter(func(x): return x["what"] == "pulse_arrived" and float(x["t"]) > float(lnk[0]["t"]))
		check(cross.size() >= 1, "a supply pulse crosses again after reconnection (%.1f s)" % (float(cross[0]["t"]) if not cross.is_empty() else -1.0))
	# ---- 5. reactions chosen by gameplay
	var rx: Array = s.meal_log.filter(func(x): return String(x["what"]).begins_with("react_")).map(func(x): return x["what"])
	for r: String in ["react_cheek_puff", "react_crunch", "react_seconds", "react_side_eye"]:
		check(rx.has(r), "reaction played: " + r.substr(6))
	check(rx.count("react_crunch") <= 3 and rx.count("react_seconds") <= 2, "Crunch! and Seconds? stay rare (%d / %d)" % [rx.count("react_crunch"), rx.count("react_seconds")])
	# ---- 6. every swallowed meal pays once
	var paid: Array = s.stats["paid_ids"]
	var uniq: Dictionary = {}
	for id2 in paid:
		uniq[id2] = true
	check(uniq.size() == paid.size() and s.double_pay == 0, "every meal paid exactly once (%d paid, %d double attempts)" % [paid.size(), s.double_pay])
	var sw_ids: Array = ev.filter(func(x): return x["fx"] == "swallow").map(func(x): return x)
	check(sw_ids.size() == swallows.size(), "one swallow event per payout (%d)" % sw_ids.size())
	print("meals_checks: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
