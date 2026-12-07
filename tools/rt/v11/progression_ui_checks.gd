extends "res://tools/rt/v8/paper_ui_checks.gd"
## 77.70 in the real EcoGame_v7 scene: the dock reads PLANT FREE on a new floor, and the Field Notebook's Gardens
## page lists the held floors with status, income, upkeep and Heartbud.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v11/progression_ui_checks.gd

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
			for off: Vector2 in [Vector2(-230, 40), Vector2(230, 40)]:
				grow(off)
			s.fl()["cleared"] = true
			check(s.descend() == "", "descend to B2F")
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			wait = 4
			step = 1
		1:
			check(String(f.w["plant"].text) == "PLANT FREE", "the dock shows the starter seed: '%s'" % f.w["plant"].text)
			shot("p1_plant_free")
			grow(Vector2(-230, 40))
			check(not s.has_free_seed() and bool(s.fl()["plants"][-1].get("starter_seed", false)), "the first Sprout on B2F used the free seed")
			s.fl()["cleared"] = true
			check(s.descend() == "", "descend to B3F (B1F goes quiet)")
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			wait = 3
			step = 2
		2:
			key(KEY_U)
			wait = 3
			step = 3
		3:
			f._upg_group(2)
			wait = 3
			step = 4
		4:
			check(f.upg_tab == "Gardens" and f.upg_rows[0]["name"].text.begins_with("B1F") and f.upg_rows[1]["name"].text.begins_with("B2F"), "the Gardens page lists B1F and B2F: '%s', '%s'" % [f.upg_rows[0]["name"].text, f.upg_rows[1]["name"].text])
			check(f.upg_rows[0]["price"].text == "QUIET" and f.upg_rows[1]["price"].text == "LIVE", "status: B1F %s, B2F %s" % [f.upg_rows[0]["price"].text, f.upg_rows[1]["price"].text])
			check(f.bw["upg_eff"].text.ends_with("Morsels") and f.bw["upg_rank_h"].text == "Heartbud" and f.bw["upg_desc"].text.contains("Morsels/min"), "the right page shows upkeep '%s', Heartbud '%s', income '%s'" % [f.bw["upg_eff"].text, f.bw["upg_rank"].text, f.bw["upg_desc"].text])
			check(not (f.bw["confirm"] as Button).visible, "nothing to buy on the Gardens page")
			shot("p2_gardens_b1f")
			f._upg_move(1)
			wait = 3
			step = 5
		5:
			check(f.bw["upg_scope"].text.begins_with("Live"), "B2F: '%s' · upkeep %s" % [f.bw["upg_scope"].text, f.bw["upg_eff"].text])
			shot("p3_gardens_b2f")
			f._upg_group(0)
			wait = 3
			step = 6
		6:
			check(f.bw["upg_rank_h"].text == "Rank", "back on Albie's page the rank box reads 'Rank' again")
			_finish()
			return true
	return false


func _finish() -> void:
	var summary: String = "%d ok, %d failed" % [ok, bad]
	print(summary)
	lines.append(summary)
	var fo := FileAccess.open("res://docs/rt/v11/progression_ui_checks.txt", FileAccess.WRITE)
	if fo != null:
		fo.store_string("\n".join(lines) + "\n")
	quit()
