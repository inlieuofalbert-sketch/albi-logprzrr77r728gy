extends "res://tools/rt/v8/paper_ui_checks.gd"
## 77.55: Move (G / card button) for every plant species through real clicks, including hovering the ghost.
## Before the fix, hovering a Move destination with a Tank / Needle / Suncabbage / Dew Cup / Mana Wick threw a script
## error every frame. Pass = every species moves to the clicked spot AND the run log has no "SCRIPT ERROR".
var sp_list: Array = ["tank", "tank_pads", "tank_hook", "tank_jaws", "needle", "suncabbage", "manawick", "dewcup", "sprout"]
var idx := 0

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
	h = g.hud as PaperHud
	match step:
		0:
			s.fl()["first_done"] = true
			s.fl()["next_arrival"] = 1e9
			step = 1
		1:
			if idx >= sp_list.size():
				print("%d ok, %d failed" % [ok, bad]); quit(); return false
			var c: Dictionary = grow(Vector2(-180 + idx * 10, 60))
			c["species"] = sp_list[idx]
			var pc: Dictionary = s.cfg["plants"][sp_list[idx]]
			if pc.has("hp"):
				c["hp"] = float(pc["hp"]); c["max_hp"] = float(pc["hp"])
			m["c"] = c
			s.food = 100
			print("SPECIES ", sp_list[idx])
			wait = 3; step = 2
		2:
			click_ground(Vector2(m["c"]["pos"]) + Vector2(0, -10)); wait = 3; step = 3
		3:
			# the Move button of whichever HUD runs (77.56 Sprout Care card, or the 77.54 paper Field Card)
			var mb: Button = (h as FieldHud).hb["move"] if h is FieldHud else h.card_move
			click_native(mb.get_global_rect().get_center()); wait = 3; step = 4
		4:
			print(" mode=", g.mode)
			var spots: Array = s.move_spots(m["c"])
			print(" spots=", spots.size())
			m["to"] = spots[spots.size() / 3]
			m["from"] = m["c"]["pos"]
			var ev := InputEventMouseMotion.new()
			var at: Vector2 = ((g.get_canvas_transform() * g.P(m["to"])) / 4.0) / Vector2(480, 270) * Vector2(DisplayServer.window_get_size())
			ev.position = at; ev.global_position = at
			Input.parse_input_event(ev); Input.flush_buffered_events()
			wait = 3; step = 40
		40:
			if idx in [0, 4]:
				shot("ghost_%s" % sp_list[idx])
			click_ground(m["to"])
			wait = 260; step = 5
		5:
			check(m["c"]["graft"].is_empty() and s.fl()["plants"].has(m["c"]) and Vector2(m["c"]["pos"]).distance_to(m["to"]) < 1.0, "%s: Move via the card button + hovered ghost lands on the clicked spot" % sp_list[idx])
			key(KEY_ESCAPE); key(KEY_ESCAPE)
			idx += 1; wait = 3; step = 1
	return false
