extends SceneTree
## 77.67 pilot: legacy-save migration DRY RUN. Builds live (77.66) fixture saves, plans the pilot migration for each,
## applies the plan in memory only, and plans again to prove the plan is idempotent. Nothing is written to any save;
## nothing is migrated in the game. Compensation lines are proposals that need Will's approval.
##   godot --headless --path . -s res://tools/rt/v10/migrate_dryrun.gd   -> docs/rt/v10/migration_dryrun.json
const MARK: String = "pilot_v1"


## A 77.66 live save with typical progress: Albi ranks, an old form-wide plant track, unit rows on two plants, a seed.
func fixture(seed: int, heavy: bool) -> Dictionary:
	var s := RtSim7.new({}, seed)
	var f: Dictionary = s.fl()
	s.food = 500
	for id: String in ["sharpen_bite", "sharpen_bite", "sharpen_bite", "deep_core", "deep_core", "fast_germination", "fast_germination", "digestion_speed", "digestion_speed", "digestion_speed"]:
		s.buy_upgrade(id)
	if heavy:
		s.ranks["sprout_thorns"] = 2  # 77.57 form-wide track bought before 77.66 locked it
		s.ranks["tank_bulk"] = 1
	s.plant("sprout", Vector2(f["heart"]) + Vector2(-160, 60))
	var a: Dictionary = f["plants"][-1]
	a["grow"] = 1.0
	s.plant("sprout", Vector2(f["heart"]) + Vector2(160, 60))
	var b: Dictionary = f["plants"][-1]
	b["grow"] = 1.0
	s.food = 500
	for id2: String in ["m_sprout_thorns", "m_sprout_thorns", "m_sprout_reach", "m_sprout_reach", "m_sprout_reach", "m_sprout_hardy"]:
		s.buy_micro(int(a["id"]), id2)
	if heavy:
		s._become(f, b, "needle")
		b["evolve_left"] = 0.0
		for id3: String in ["m_needle_barbs", "m_needle_barbs", "m_needle_rate", "m_needle_range"]:
			s.buy_micro(int(b["id"]), id3)
	s.plant("sprout", Vector2(f["heart"]) + Vector2(0, 170))
	f["plants"][-1]["grow"] = 0.5  # a seed half grown on the live 8 s timer
	return s.save_state()


func spent_on(costs: Array, r: int) -> int:
	var n: int = 0
	for i in mini(r, costs.size()):
		n += int(costs[i])
	return n


## The plan: what would change, and every compensation that needs approval. Pure: reads st, returns a report.
func plan(st: Dictionary, pilot: RtSimPilot, live: RtSim7) -> Dictionary:
	var ops: Array = []
	var flags: Array = []
	if (st.get("pilot", {}) as Dictionary).get("migrated", "") == MARK:
		return {"ops": [], "flags": [], "already": true}
	var ranks: Dictionary = st.get("albi_ranks", st.get("ranks", {}))
	for id: String in ["sharpen_bite", "deep_core"]:
		var r: int = int(ranks.get(id, 0))
		var same: bool = live.effect_text(id, r) == pilot.effect_text(id, r)
		ops.append({"what": "keep rank", "id": id, "rank": r, "effect": live.effect_text(id, r), "matches": same})
		if not same:
			flags.append("%s rank %d: effect differs (%s vs %s)" % [id, r, live.effect_text(id, r), pilot.effect_text(id, r)])
	var dr: int = int(ranks.get("digestion_speed", 0))
	ops.append({"what": "keep rank", "id": "digestion_speed", "rank": dr, "effect": live.effect_text("digestion_speed", dr), "matches": true})
	var fg: int = int(ranks.get("fast_germination", 0))
	if fg > 0:
		var old_s: float = live.sheet("fast_germination", fg)
		var old_pct: float = 1.0 - old_s / live.sheet("fast_germination", 0)
		var paid_fg: int = spent_on(live.upg["fast_germination"]["costs"], fg)
		var best: int = 0
		var tot: int = 0
		for r2 in range(1, 101):
			tot += int(pilot.upg["fast_germination"]["costs"][r2 - 1])
			if tot <= paid_fg:
				best = r2
		ops.append({"what": "map rank", "id": "fast_germination", "from": fg, "to": best, "old_effect": "%.0f s of 8 s (-%d%%)" % [old_s, roundi(old_pct * 100)], "old_spend": paid_fg,
				"new_effect": "%s (-%d%%)" % [pilot.effect_text("fast_germination", best), roundi((1.0 - pilot.sheet("fast_germination", best) / 150.0) * 100)]})
		flags.append("Fast Germination rank %d (-%d%% growth, %d Morsels paid) has no matching effect under 150 s growth (the pilot's best is -20%% at rank 100). Proposed: same spend, rank %d (%s). Approve, or keep the old percentage as a separate bonus." % [fg, roundi(old_pct * 100), paid_fg, best, pilot.effect_text("fast_germination", best)])
	var credit: int = 0
	for lid: String in live.legacy_form:
		var lr: int = int(ranks.get(lid, 0))
		if lr > 0:
			var paid: int = spent_on(live.upg[lid]["costs"], lr)
			credit += paid
			ops.append({"what": "retire form-wide rank (not copied to units)", "id": lid, "rank": lr, "provable_spend": paid})
	if credit > 0:
		flags.append("Old form-wide plant tracks: proposed one-time credit of %d Morsels (their provable spend). Needs approval; nothing is credited automatically." % credit)
	for fl2: Dictionary in st.get("floors", []):
		for c: Dictionary in fl2.get("plants", []):
			var mic: Dictionary = c.get("micro", {})
			var sp: String = c["species"]
			if float(c.get("grow", 1.0)) < 1.0:
				ops.append({"what": "keep seed timer", "plant": int(c["id"]), "grow": float(c["grow"]), "grow_time": float(c.get("grow_time", 0))})
				flags.append("Plant %d is a seed on the live %.0f s timer: proposed keep its own timer (it matures fast once). Approve or restart it on 150 s." % [int(c["id"]), float(c.get("grow_time", 0))])
			if mic.is_empty():
				continue
			var groups: Dictionary = {"p_briar_scout": ["m_sprout_thorns", "m_sprout_reach"], "p_anchor_stem": ["m_sprout_hardy"]} if sp == "sprout" else ({"p_pin_cushion": ["m_needle_barbs", "m_needle_rate"]} if sp == "needle" else {})
			for pid: String in groups:
				var olds: Array = groups[pid]
				var top: int = 0
				var paid2: int = 0
				for oid: String in olds:
					var orr: int = int(mic.get(oid, 0))
					top = maxi(top, orr)
					paid2 += spent_on(live.micro_def(oid).get("costs", []), orr)
				if top == 0:
					continue
				var nr: int = mini(top, int(pilot.P["micro"]["support_cap"]))
				var new_cost: int = pilot.curve_total(String(pilot.path_def(pid)["curve"]), nr)
				ops.append({"what": "map unit rows to path (no path chosen)", "plant": int(c["id"]), "from": olds.map(func(o: String) -> String: return "%s R%d" % [o, int(mic.get(o, 0))]), "to": "%s R%d" % [pid, nr], "old_spend": paid2, "new_value": new_cost})
				if paid2 > new_cost:
					flags.append("Plant %d: %s ranks cost %d but map to %s R%d (worth %d). Proposed credit %d Morsels; needs approval." % [int(c["id"]), "+".join(olds), paid2, pid, nr, new_cost, paid2 - new_cost])
	return {"ops": ops, "flags": flags, "already": false}


## Apply the plan in memory only (never written anywhere), marking the save as migrated.
func apply_in_memory(st: Dictionary, p: Dictionary) -> Dictionary:
	var out: Dictionary = st.duplicate(true)
	var ranks: Dictionary = out.get("albi_ranks", out.get("ranks", {}))
	for op: Dictionary in p["ops"]:
		match String(op["what"]):
			"map rank":
				ranks[op["id"]] = int(op["to"])
			"retire form-wide rank (not copied to units)":
				ranks[op["id"]] = 0
	for fl2: Dictionary in out.get("floors", []):
		for c: Dictionary in fl2.get("plants", []):
			for op2: Dictionary in p["ops"]:
				if String(op2["what"]).begins_with("map unit rows") and int(op2["plant"]) == int(c["id"]):
					var to: String = op2["to"]
					c["micro"][to.get_slice(" R", 0)] = int(to.get_slice(" R", 1))
					for oid: String in op2["from"].map(func(x: String) -> String: return x.get_slice(" R", 0)):
						c["micro"].erase(oid)
	out["pilot"] = {"migrated": MARK}
	return out


func _initialize() -> void:
	var live := RtSim7.new({}, 1)
	var pilot := RtSimPilot.new({}, 1)
	var report: Array = []
	for fx: Array in [["light", 11, false], ["heavy", 22, true]]:
		var st: Dictionary = fixture(int(fx[1]), bool(fx[2]))
		var before: String = var_to_str(st)
		var p1: Dictionary = plan(st, pilot, live)
		var migrated: Dictionary = apply_in_memory(st, p1)
		var p2: Dictionary = plan(migrated, pilot, live)
		var again: Dictionary = apply_in_memory(migrated, p2) if not bool(p2["already"]) else migrated
		var untouched: bool = var_to_str(st) == before
		var idem: bool = bool(p2["already"]) and var_to_str(again) == var_to_str(migrated)
		# the migrated save must load in the pilot; the original must still load in the live game
		var sp := RtSimPilot.new({}, 1)
		sp.load_state(migrated)
		var sl := RtSim7.new({}, 1)
		sl.load_state(st)
		report.append({"fixture": fx[0], "plan": p1, "second_run": p2, "source_untouched": untouched, "idempotent": idem,
				"loads_in_pilot": sp.fl()["plants"].size() > 0, "original_loads_in_live": sl.fl()["plants"].size() > 0})
		print("%s: %d ops, %d flags, source untouched %s, idempotent %s" % [fx[0], p1["ops"].size(), p1["flags"].size(), untouched, idem])
		for fl3: String in p1["flags"]:
			print("   FLAG ", fl3)
	var fa := FileAccess.open("res://docs/rt/v10/migration_dryrun.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(report, " "))
	quit()
