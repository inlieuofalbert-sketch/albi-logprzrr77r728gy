extends "res://tools/rt/v8/paper_ui_checks.gd"
## 77.69 in the real EcoGame_v7 scene: Keen Eye / Steady Aim rows in the Field Notebook, the B4F stand-in floor
## with the four new mobs, a 'Dodged' float, and Shift+4.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v11/floors_ui_checks.gd

var f: FieldHud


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
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			if g.idles != null:
				g.idles.wait = 1e9
			s.food = 200
			for id: String in ["keen_eye", "keen_eye", "keen_eye", "steady_aim", "steady_aim"]:
				s.buy_upgrade(id)
			check(s.rank("keen_eye") == 3 and s.rank("steady_aim") == 2, "Keen Eye and Steady Aim can be bought (ranks %d / %d)" % [s.rank("keen_eye"), s.rank("steady_aim")])
			key(KEY_U)
			wait = 3
			step = 1
		1:
			f.upg_tab = "Hunt"
			f.upg_pick = "keen_eye"
			g._refresh_ui()
			wait = 2
			step = 2
		2:
			check(f.panel == "upgrades" and "keen_eye" in (f.lists["Hunt"] as Array), "the Hunt page lists Keen Eye")
			check(f.bw["upg_scope"].text.contains("Albi only"), "Keen Eye's scope: '%s'" % f.bw["upg_scope"].text)
			shot("a1_book_keen_eye")
			f._upg_group(1)
			f.upg_pick = "steady_aim"
			g._refresh_ui()
			wait = 2
			step = 3
		3:
			check(f.upg_tab == "Hive" and f.bw["upg_scope"].text.contains("every plant"), "the Hive page lists Steady Aim: '%s'" % f.bw["upg_scope"].text)
			shot("a2_book_steady_aim")
			key(KEY_ESCAPE)
			wait = 2
			step = 4
		4:
			key(KEY_4, true)
			wait = 3
			step = 5
		5:
			check(String(s.fl()["id"]) == "b4f" and String(s.fl()["label"]) == "B4F Sluice Foundry", "Shift+4 opens B4F (%s)" % String(s.fl()["label"]))
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			s.fl()["enemies"].clear()
			var heart: Vector2 = s.fl()["heart"]
			var row: Array = ["rat", "soot_rat", "roach", "root_roach", "rivet_roach", "sluice_beetle"]
			for i in row.size():
				var e: Dictionary = s.spawn_at(row[i], heart + Vector2(-500 + i * 200, 230))
				e["speed"] = 0.0
				e["aware"] = false
			wait = 12
			step = 51
		51:
			g.paused = true
			g.queue_redraw()
			wait = 2
			step = 6
		6:
			check(s.fl()["enemies"].size() == 6, "lineup: rat, Soot Rat, roach, Root Roach, Rivet Runner, Sluiceback")
			shot("b1_b4f_lineup")
			s.fl()["enemies"].clear()
			s.albi["hp"] = 1e6
			s.albi["max_hp"] = 1e6
			var e2: Dictionary = s.spawn_at("rivet_roach", Vector2(s.fl()["heart"]) + Vector2(70, 10))
			e2["aware"] = true
			e2["dodge_override"] = 0.99
			m["d0"] = int(s.stats["dodges"])
			g.paused = false
			wait = 50
			step = 7
		7:
			check(int(s.stats["dodges"]) > int(m["d0"]), "Albi's bites at a 99%%-dodge fixture miss (%d dodged so far)" % (int(s.stats["dodges"]) - int(m["d0"])))
			shot("b2_dodged_float")
			_finish()
			return true
	return false


func _finish() -> void:
	var summary: String = "%d ok, %d failed" % [ok, bad]
	print(summary)
	lines.append(summary)
	var fo := FileAccess.open("res://docs/rt/v11/floors_ui_checks.txt", FileAccess.WRITE)
	if fo != null:
		fo.store_string("\n".join(lines) + "\n")
	quit()
