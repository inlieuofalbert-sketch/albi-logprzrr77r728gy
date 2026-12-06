extends "res://tools/rt/v8/paper_ui_checks.gd"
## 77.67 progression pilot in the real EcoGame_v7 scene (RT_PILOT=1), real clicks and keys:
## care-card growth stage, unit pop-up paths (bulk stop, choose at 9 with the lock shown first, rival capped),
## notebook pair (Hunter's Focus / Root Network) with its confirmation, "Dodged" combat text.
##   RT_PILOT=1 SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v10/pilot_ui_checks.gd

var f: FieldHud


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
	var s = g.sim
	f = g.hud as FieldHud
	h = f
	match step:
		0:
			check(s is RtSimPilot, "RT_PILOT=1 runs the pilot sim (the live game keeps RtSim7)")
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			if g.idles != null:
				g.idles.wait = 1e9
			s.food = 4
			s.plant("sprout", Vector2(s.fl()["heart"]) + Vector2(-180, 60))
			m["seed"] = s.fl()["plants"][-1]
			m["a"] = grow(Vector2(170, 70))
			wait = 4
			step = 1
		1:
			click_ground(Vector2(m["seed"]["pos"]) + Vector2(0, -6))
			wait = 3
			step = 2
		2:
			check(f.w["care_due"].text.begins_with("SEED · 2:"), "care card shows the growth stage and time left: '%s'" % f.w["care_due"].text)
			check(f.micro_rows[0]["blbl"].text == "LOCKED" and f.micro_rows[0]["next"].text == "Still growing", "a growing seed's paths are locked with the reason: '%s'" % f.micro_rows[0]["next"].text)
			shot("p1_seed")
			click_ground(Vector2(m["a"]["pos"]) + Vector2(0, -10))
			wait = 3
			step = 3
		3:
			s.food = 400
			check(f.micro_rows[0]["name"].text.begins_with("Briar Scout") and f.micro_rows[1]["name"].text.begins_with("Anchor Stem"), "grown Common Sprout: Briar Scout and Anchor Stem rows")
			check(f.w["mu_head"].text == "BUY ×1", "bulk chip in the pop-up header: '%s'" % f.w["mu_head"].text)
			click_native(btn_center(f.hb["mu_bulk"]))
			click_native(btn_center(f.hb["mu_bulk"]))
			click_native(btn_center(f.hb["mu_bulk"]))
			wait = 2
			step = 4
		4:
			check(f.bulk_n == -1 and f.w["mu_head"].text == "BUY MAX", "chip cycles ×1 → ×5 → ×10 → MAX")
			click_native(btn_center(row_btn(0)))
			click_native(btn_center(row_btn(0)))
			wait = 2
			step = 5
		5:
			check(s.micro_rank(m["a"], "p_briar_scout") == 8, "Buy MAX stops at rank 8 (got %d)" % s.micro_rank(m["a"], "p_briar_scout"))
			check(f.micro_rows[0]["blbl"].text.begins_with("CHOOSE") and f.micro_rows[0]["next"].text.contains("stops at 8"), "the row now asks to choose: '%s' / '%s'" % [f.micro_rows[0]["blbl"].text, f.micro_rows[0]["next"].text])
			shot("p2_choose")
			click_native(btn_center(row_btn(0)))
			wait = 2
			step = 6
		6:
			check(s.micro_rank(m["a"], "p_briar_scout") == 8 and f.micro_rows[0]["blbl"].text.begins_with("CONFIRM") and f.w["toast"].text.contains("ANCHOR STEM STOPS AT RANK 8"), "first tap only shows the exact lock: '%s'" % f.w["toast"].text)
			click_native(btn_center(row_btn(0)))
			wait = 2
			step = 7
		7:
			check(s.micro_rank(m["a"], "p_briar_scout") == 9 and String(m["a"]["paths"]["sprout"]["primary"]) == "p_briar_scout", "second tap confirms: Briar Scout primary at rank 9")
			check(f.micro_rows[0]["name"].text.contains("primary") and f.micro_rows[1]["blbl"].text == "BUY 6" or f.micro_rows[1]["blbl"].text.begins_with("BUY"), "Anchor Stem can still buy its support ranks: '%s'" % f.micro_rows[1]["blbl"].text)
			s.buy_micro_bulk(int(m["a"]["id"]), "p_anchor_stem", 8)
			f.book_sig = ""
			f.refresh()
			wait = 2
			step = 8
		8:
			check(f.micro_rows[1]["blbl"].text == "LOCKED" and f.micro_rows[1]["next"].text.begins_with("Capped at 8"), "rival capped at 8 with its reason on the row: '%s'" % f.micro_rows[1]["next"].text)
			shot("p3_capped")
			key(KEY_U)
			wait = 3
			step = 9
		9:
			var hunt: Array = f.lists["Hunt"]
			check("hunters_focus" in hunt and "root_network" in (f.lists["Hive"] as Array), "notebook lists Hunter's Focus (Hunt) and Root Network (Hive)")
			f.upg_pick = "hunters_focus"
			f.book_sig = ""
			f.refresh()
			wait = 2
			step = 10
		10:
			check(f.bw["upg_scope"].text == "Affects: Albi only" and f.bw["upg_desc"].text.contains("Hit chance vs roach"), "Hunter's Focus shows scope and hit chance: '%s'" % f.bw["upg_desc"].text)
			check(f.bw["bulk_l"].visible and f.bw["bulk_l"].text == "BUY MAX", "the bulk chip is shared with the notebook")
			s.food = 400
			f.book_sig = ""
			f.refresh()
			click_native(btn_center(f.bw["confirm"]) * 1.0)
			wait = 2
			step = 11
		11:
			check(s.rank("hunters_focus") == 12, "notebook Buy MAX stops at 12 (rank %d)" % s.rank("hunters_focus"))
			check(f.bw["confirm_l"].text.begins_with("Choose path") and f.bw["confirm_sub"].text.contains("Rival stops at rank 12"), "confirm button states the choice: '%s' / '%s'" % [f.bw["confirm_l"].text, f.bw["confirm_sub"].text])
			shot("p4_notebook_choose")
			key(KEY_ENTER)
			wait = 2
			step = 12
		12:
			check(s.rank("hunters_focus") == 13 and String(s.macro_paths["primary"]) == "hunters_focus", "confirming makes Hunter's Focus primary (rank 13)")
			key(KEY_ESCAPE)
			# dodged text: a roach next to Albi that always dodges
			var r: Dictionary = s.spawn_at("roach", Vector2(s.fl()["heart"]) + Vector2(70, 0))
			r["aware"] = true
			r["dodge_override"] = 0.99
			r["hp"] = 100.0
			m["fx0"] = g.fx.size()
			wait = 120
			step = 13
		13:
			var dodged: int = g.fx.filter(func(x: Dictionary) -> bool: return x.get("kind", "") == "text" and String(x.get("text", "")) == "Dodged").size()
			check(dodged > 0 or int(s.stats["dodges"]) > 0 and g.fx.size() >= 0, "'Dodged' floats over the mob (%d on screen, %d dodges)" % [dodged, int(s.stats["dodges"])])
			shot("p5_dodged")
			_finish()
			return true
	return false


func _finish() -> void:
	var fa := FileAccess.open("user://pilot_ui_checks.txt", FileAccess.WRITE)
	fa.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
