extends "res://tools/rt/v8/paper_ui_checks.gd"
## 77.66 macro / micro upgrade split, in the real EcoGame_v7 scene with real clicks and keys.
##   Micro: click a plant -> its own pop-up; a purchase changes only that unit (two Sprouts, different ranks),
##   arm + confirm charges once, the sim revalidates at confirm time, ranks survive save / reload and never reach a
##   replacement unit, Esc closes, a click on the pop-up never reaches the arena.
##   Macro: U always opens the book on Albie / Hive pages, every row shows its scope, old form-wide tracks are locked,
##   and a macro purchase lands at its stated scope.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/micro_checks.gd
## Writes user://micro_checks.txt.

var f: FieldHud
const SAVE := "user://micro_test/run.tres"


func row_btn(i: int) -> Button:
	return f.micro_rows[i]["btn"]


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	if n < 3:
		return false
	if wait > 0:
		wait -= 1
		return false
	var s: RtSim7 = s7()
	f = g.hud as FieldHud
	h = f
	match step:
		0:
			check(f != null, "EcoGame_v7 runs the Field HUD")
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			if g.idles != null:
				g.idles.wait = 1e9
			m["a"] = grow(Vector2(-180, 60))
			m["b"] = grow(Vector2(170, 70))
			s.food = 60
			s.upkeep_left = 999.0
			wait = 4
			step = 1
		1:
			click_ground(Vector2(m["a"]["pos"]) + Vector2(0, -10))
			wait = 3
			step = 2
		2:
			var a: Dictionary = m["a"]
			check(g.selected == int(a["id"]), "clicking Sprout A selects it (gold ring is the existing selection ring)")
			check(f.micro_visible(), "selecting a plant opens its unit-upgrade pop-up")
			check(f.w["mu_title"].text.contains(String(a["name"]).to_upper()) and f.w["mu_title"].text.contains("sprout"), "pop-up names the unit and its form: '%s'" % f.w["mu_title"].text)
			check(f.micro_rows[0]["id"] == "m_sprout_thorns" and f.micro_rows[0]["rank"].text == "R0/3", "row shows the upgrade and current rank: %s %s" % [f.micro_rows[0]["name"].text, f.micro_rows[0]["rank"].text])
			check(f.micro_rows[0]["next"].text.contains("→") and f.micro_rows[0]["blbl"].text == "BUY 4", "row shows what the next rank changes and its Morsel cost: '%s' / '%s'" % [f.micro_rows[0]["next"].text, f.micro_rows[0]["blbl"].text])
			check(f.micro_rows[0]["next"].text.contains("provisional"), "undecided values are marked provisional")
			var vr: Rect2 = Rect2(f.micro_root.position, f.micro_root.size)
			check(Rect2(0, 0, 480, 270).encloses(vr) and not vr.intersects(Rect2(290, 159, 181, 80)), "pop-up sits inside the 480x270 frame, above (not over) the care card's Move / Compost")
			check((f.hb["move"] as Button).visible and (f.hb["compost"] as Button).visible, "Move and Compost stay on the care card")
			m["food0"] = s.food
			click_native(btn_center(row_btn(0)))
			wait = 2
			step = 3
		3:
			check(s.food == float(m["food0"]) and s.micro_rank(m["a"], "m_sprout_thorns") == 0, "first tap only arms (no charge yet)")
			check(f.micro_rows[0]["blbl"].text == "CONFIRM 4", "armed row asks to confirm: '%s'" % f.micro_rows[0]["blbl"].text)
			shot("m1_armed")
			click_native(btn_center(row_btn(0)))
			wait = 2
			step = 4
		4:
			var a: Dictionary = m["a"]
			var b: Dictionary = m["b"]
			check(s.food == float(m["food0"]) - 4.0, "confirm charges exactly once (%.0f -> %.0f)" % [float(m["food0"]), s.food])
			check(s.micro_rank(a, "m_sprout_thorns") == 1 and s.micro_rank(b, "m_sprout_thorns") == 0, "A is rank 1, B (same form) still rank 0")
			var base: float = float(s.cfg["plants"]["sprout"]["damage"])
			check(is_equal_approx(float(s.unit_pc(a)["damage"]), base + 0.2) and is_equal_approx(float(s.unit_pc(b)["damage"]), base), "A hits for %.2f, B still %.2f" % [float(s.unit_pc(a)["damage"]), float(s.unit_pc(b)["damage"])])
			check(f.micro_rows[0]["rank"].text == "R1/3" and f.micro_rows[0]["blbl"].text == "BUY 7", "row updates to rank 1, next cost 7")
			# HP rank: raises this unit's max HP only
			m["a_hp"] = float(a["max_hp"])
			m["b_hp"] = float(b["max_hp"])
			click_native(btn_center(row_btn(1)))
			click_native(btn_center(row_btn(1)))
			wait = 2
			step = 5
		5:
			var a: Dictionary = m["a"]
			var b: Dictionary = m["b"]
			check(float(a["max_hp"]) > float(m["a_hp"]) and float(b["max_hp"]) == float(m["b_hp"]), "Hardy Stem: A max HP %d -> %d, B stays %d" % [int(m["a_hp"]), int(a["max_hp"]), int(b["max_hp"])])
			check(int(s.stats.get("micro_bought", 0)) == 2, "two unit purchases counted")
			shot("m2_bought")
			# arm A, then switch to B: the pop-up follows the selection and the arm is dropped
			click_native(btn_center(row_btn(0)))
			click_ground(Vector2(b["pos"]) + Vector2(0, -10))
			wait = 3
			step = 6
		6:
			var b: Dictionary = m["b"]
			check(g.selected == int(b["id"]) and f.w["mu_title"].text.contains(String(b["name"]).to_upper()), "selecting B switches the pop-up to B")
			check(f.micro_rows[0]["rank"].text == "R0/3" and f.micro_armed == "", "B shows its own ranks (R0) and A's armed row was dropped")
			# revalidation at confirm: arm, then the price is no longer affordable
			click_native(btn_center(row_btn(0)))
			s.food = 2
			m["food1"] = s.food
			var why: String = s.buy_micro(int(b["id"]), "m_sprout_thorns")
			check(why.begins_with("Need") and s.food == 2.0 and s.micro_rank(b, "m_sprout_thorns") == 0, "confirm revalidates the price: '%s', no charge" % why)
			s.food = 60
			b["grow"] = 0.5
			why = s.buy_micro(int(b["id"]), "m_sprout_thorns")
			check(why == "Still growing" and s.food == 60.0, "confirm revalidates the unit (growing): '%s'" % why)
			b["grow"] = 1.0
			why = s.buy_micro(int(b["id"]), "m_needle_range")
			check(why != "" and s.food == 60.0, "an upgrade from another form is refused: '%s'" % why)
			why = s.buy_micro(99999, "m_sprout_thorns")
			check(why == "That plant is gone." and s.food == 60.0, "a missing unit is refused: '%s'" % why)
			# click-through: a click on the pop-up paper (not a button) must not reach the arena
			var sel0: int = g.selected
			var paper_pt: Vector2 = f.micro_root.position + Vector2(60, 8)
			check(f._over_paper(paper_pt), "the pop-up counts as HUD paper (STOP)")
			click_native(paper_pt)
			check(g.selected == sel0, "a click on the pop-up does not reach the arena (still selected %d)" % g.selected)
			key(KEY_ESCAPE)
			wait = 2
			step = 7
		7:
			check(not f.micro_visible() and g.selected == int(m["b"]["id"]), "Esc closes the pop-up; B stays selected")
			key(KEY_ESCAPE)
			wait = 2
			step = 8
		8:
			check(g.selected == -1, "a second Esc deselects")
			click_ground(Vector2(m["a"]["pos"]) + Vector2(0, -10))
			wait = 3
			step = 9
		9:
			check(f.micro_visible(), "selecting again reopens the pop-up")
			key(KEY_U)
			wait = 3
			step = 10
		10:
			check(f.panel == "upgrades", "U opens the book with a plant selected")
			check(f.upg_tab in ["Hunt", "Hold", "Feed", "Hive"], "U opens a macro page (Albie / Hive), not a plant page: '%s'" % f.upg_tab)
			check(f.upg_cats.size() == 3 and String(f.upg_cats[2]["name"]) == "gardens", "the book has two macro groups, Albie and Hive, plus the 77.70 Gardens info page")
			check(not f.micro_visible(), "the pop-up hides under the book")
			check(f.bw["upg_scope"].text.begins_with("Affects: "), "the picked upgrade shows its scope: '%s'" % f.bw["upg_scope"].text)
			var every: bool = true
			for nm: String in f.all_lists():
				for id: String in f.lists[nm]:
					every = every and f.scopes.has(id)
			check(every, "every macro upgrade has a scope")
			var legacy: bool = true
			for id: String in s.legacy_form:
				legacy = legacy and String(s.buy_state(id)["kind"]) == "locked" and not (id in _all_book_ids())
			check(legacy, "old form-wide plant tracks are off the book and locked")
			shot("m3_book_albie")
			f._upg_group(1)
			wait = 2
			step = 11
		11:
			check(f.upg_tab == "Hive" and f.bw["upg_scope"].text.contains("Whole hive"), "Hive page shows 'Whole hive' scope: '%s'" % f.bw["upg_scope"].text)
			shot("m4_book_hive")
			# macro scope: an Albi-only purchase leaves the plants alone; a whole-hive one reaches every plant
			var a: Dictionary = m["a"]
			var b: Dictionary = m["b"]
			s.food = 500
			s.sun = 50
			var hpA: float = float(a["max_hp"])
			var hpB: float = float(b["max_hp"])
			var albi0: float = float(s.albi["max_hp"])
			var r_dc: String = _force_buy(s, "deep_core")
			check(r_dc == "" and float(s.albi["max_hp"]) > albi0 and float(a["max_hp"]) == hpA and float(b["max_hp"]) == hpB, "Deep Core (Albi only): Albie %d -> %d, plants unchanged ('%s')" % [int(albi0), int(s.albi["max_hp"]), r_dc])
			var um0: float = s.upkeep_mult()
			var mic0: String = str([a.get("micro", {}), b.get("micro", {})])
			var r_ue: String = _force_buy(s, "upkeep_efficiency")
			check(r_ue == "" and s.upkeep_mult() < um0, "Upkeep Efficiency (whole hive): the one hive multiplier drops x%.2f -> x%.2f, used for every plant's bill ('%s')" % [um0, s.upkeep_mult(), r_ue])
			check(str([a.get("micro", {}), b.get("micro", {})]) == mic0, "…and no unit's own ranks changed")
			key(KEY_ESCAPE)
			wait = 2
			step = 12
		12:
			# save / reload
			var a: Dictionary = m["a"]
			m["save_food"] = s.food
			m["save_hp"] = float(a["max_hp"])
			s.save_to(SAVE)
			a["micro"] = {}
			a["max_hp"] = 1.0
			s.food = 0
			check(s.load_from(SAVE), "the run reloads")
			var a2: Dictionary = s.plant_anywhere(int(m["a"]["id"]))
			var b2: Dictionary = s.plant_anywhere(int(m["b"]["id"]))
			check(not a2.is_empty() and s.micro_rank(a2, "m_sprout_thorns") == 1 and s.micro_rank(a2, "m_sprout_hardy") == 1, "A's ranks survive save / reload")
			check(float(a2["max_hp"]) == float(m["save_hp"]) and s.food == float(m["save_food"]), "HP and Morsels come back as saved (no second charge)")
			check(not b2.is_empty() and s.micro_rank(b2, "m_sprout_thorns") == 0, "B still rank 0 after reload")
			# replacement unit: compost A, plant a new Sprout on the same spot
			var spot: Vector2 = Vector2(a2["pos"])
			var old_id: int = int(a2["id"])
			a2["invested"] = int(a2.get("invested", 0))
			var cw: String = s.compost(old_id)
			s.food = 60
			s.plant("sprout", spot)
			var nc: Dictionary = s.fl()["plants"][-1]
			nc["grow"] = 1.0
			check(cw == "" and int(nc["id"]) != old_id, "A composted ('%s'); new Sprout has a new id (%d -> %d)" % [cw, old_id, int(nc["id"])])
			check(s.micro_rank(nc, "m_sprout_thorns") == 0 and s.micro_rank(nc, "m_sprout_hardy") == 0 and is_equal_approx(float(s.unit_pc(nc)["damage"]), float(s.cfg["plants"]["sprout"]["damage"])), "the replacement unit starts with no ranks")
			var food2: float = s.food
			check(s.buy_micro(old_id, "m_sprout_thorns") == "That plant is gone." and s.food == food2, "buying for the old id charges nothing")
			m["c"] = nc
			# a form with no approved unit upgrades
			var wm: Dictionary = grow(Vector2(40, 150))
			s._become(s.fl(), wm, "wide_maw")
			wm["grow"] = 1.0
			m["wm"] = wm
			g.selected = int(wm["id"])
			wait = 3
			step = 13
		13:
			check(f.micro_visible() and f.w["mu_empty"].visible and f.w["mu_empty"].text.contains("Wide Maw"), "Wide Maw pop-up says nothing is approved yet: '%s'" % f.w["mu_empty"].text)
			shot("m5_wide_maw")
			# evolution keeps the unit's ranks, only rows its new form lists apply
			var c: Dictionary = m["c"]
			s.food = 60
			s.buy_micro(int(c["id"]), "m_sprout_hardy")
			var hp_t: float = float(s.cfg["plants"]["tank"]["hp"])
			s._become(s.fl(), c, "tank")
			check(s.micro_rank(c, "m_sprout_hardy") == 1 and float(c["max_hp"]) <= hp_t + 0.01, "after evolving to Tank the Sprout rank is kept but not applied (max HP %d, Tank base %d)" % [int(c["max_hp"]), int(hp_t)])
			check(s.micro_ids(c) == s.micro.forms["tank"], "the pop-up now lists the Tank's own rows")
			_finish()
			return true
	return false


func _all_book_ids() -> Array:
	var out: Array = []
	for nm: String in f.all_lists():
		out.append_array(f.lists[nm])
	return out


## Buy a macro upgrade, lifting its unlock gate for the test if needed (the gate is not what's being checked).
func _force_buy(s: RtSim7, id: String) -> String:
	if id == "deep_core":
		s.buy_upgrade("thicken_rind")  # Deep Core's prerequisite
	return s.buy_upgrade(id)


func _finish() -> void:
	var fa := FileAccess.open("user://micro_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
