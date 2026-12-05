extends "res://scripts/rt/rt_game.gd"
## Isolated sunlight-specialist test (catalog 77.14/77.15): the real-time prototype with RtSim's sun test
## switched on. Adds placeholder lit patches on B1F, a common Sprout to buy, and "Evolve: Sunfan" on a
## selected Sprout (shown but disabled with "Requires sunlight" outside a lit patch). Placeholder art only:
## existing sprout sprite, the Sunfan is the same sprite tinted warm with a leaf-fan halo. Every number
## comes from data/rt_sunlight_test_v1.json and is experimental. The prototype scene and builds are untouched.
##
## Scope label: this validates sunlight PRODUCTION only. Defending B1F's supply cannot be validated until
## the 10-HP rooted clone and connection-loss behaviour exist.


func new_run(inherited: Dictionary) -> void:
	super.new_run(inherited)
	sim.enable_sun_test()
	sim.say("SUNLIGHT TEST (placeholder art, experimental numbers): grow a Sprout in a sunlit patch, then evolve it into a Sunfan.")
	_refresh_ui()


func _build_ui() -> void:
	super._build_ui()
	_section("SUNLIGHT TEST")
	_btn("sprout", "", func() -> void: _aim_plant("sprout", "buy"))
	_btn("evolve", "", func() -> void: _cmd(sim.evolve(selected, "sunfan")))


func _refresh_ui() -> void:
	super._refresh_ui()
	if sim == null or not sim.sun_test:
		return
	var playing: bool = sim.phase == "play" and not viewing_garden
	buttons["sprout"].text = "Sprout  (%d food)" % sim.price("sprout")
	buttons["sprout"].disabled = not playing or sim.food < sim.price("sprout")
	var f: Dictionary = sim.fl()
	var sel: Dictionary = sim.plant_by_id(f, selected) if selected >= 0 and not viewing_garden else {}
	var show: bool = not sel.is_empty() and (sel["species"] == "sprout")
	buttons["evolve"].visible = show
	if show:
		var why: String = sim.why_not_evolve(sel, "sunfan")
		buttons["evolve"].text = "Evolve: Sunfan  (%d food)" % sim.price("evolve_sunfan") if why == "" else "Sunfan: %s" % why
		buttons["evolve"].disabled = why != "" or not playing
	var sun: float = float(sim.stats.get("food_sun", 0.0))
	var hunt: float = float(sim.stats["food_swallowed"]) + float(sim.stats["food_digested"])
	top.text += "   |   Sun %.1f  vs  hunt %.1f" % [sun, hunt]


func _inspector(c: Dictionary) -> void:
	if c.is_empty() or (c["species"] != "sprout" and c["species"] != "sunfan"):
		super._inspector(c)
		return
	var f: Dictionary = sim.garden() if viewing_garden else sim.fl()
	var state: String = "growing %d%%" % roundi(float(c["grow"]) * 100) if float(c["grow"]) < 1.0 else "rooted"
	var lit: bool = sim.is_lit(f, c["pos"])
	var conn: bool = sim.is_connected_to_heart(f, c)
	var extra: String
	if c["species"] == "sprout":
		extra = "In sunlight: can evolve into a Sunfan." if lit else "In shade. Sunfan requires sunlight."
	else:
		extra = "Making food: %s\nLit %s   connected %s\nsunlight food so far %.1f" % ["yes" if c.get("producing", false) else "no",
				"yes" if lit else "no", "yes" if conn else "no", float(c.get("sun_food", 0.0))]
	inspector.text = "[b]%s[/b]\n%s, %s\nHP %d/%d\n%s" % [c["name"], sim.cfg["plants"][c["species"]]["label"], state,
			ceili(float(c["hp"])), int(c["max_hp"]), extra]


func _draw_creep(f: Dictionary, reveal: bool) -> void:
	# sunlit patches (B1F only): warm pools, drawn whether or not anything grows in them
	for pa: Dictionary in sim.sun_patches(f):
		var c: Vector2 = Vector2(pa["pos"][0], pa["pos"][1])
		_ground_circle(c, float(pa["r"]), Color(1.0, 0.86, 0.5, 0.20))
		_ground_circle(c, float(pa["r"]) * 0.6, Color(1.0, 0.9, 0.6, 0.12))
		var top_p: Vector2 = P(c) + Vector2(0, -260)
		draw_colored_polygon(PackedVector2Array([top_p + Vector2(-20, 0), top_p + Vector2(20, 0), P(c) + Vector2(60, 0), P(c) + Vector2(-60, 0)]), Color(1.0, 0.9, 0.6, 0.06))
	super._draw_creep(f, reveal)


func _plant_sprite(c: Dictionary, end: Dictionary) -> Dictionary:
	if c["species"] != "sprout" and c["species"] != "sunfan":
		return super._plant_sprite(c, end)
	var p: Vector2 = P(end["pos"])
	var grow: float = float(c["grow"])
	var t: Texture2D = tex["sprout"]
	var base: float = 0.34 if c["species"] == "sprout" else 0.44
	var sc: float = base * (0.45 + 0.55 * grow)
	var mod: Color = Color(1, 1, 1) if c["species"] == "sprout" else Color(1.25, 1.1, 0.7)
	var size: Vector2 = t.get_size() * sc
	return {"tex": t, "rect": Rect2(Vector2(-size.x / 2.0, -size.y + 10), size), "mod": mod, "xf": Transform2D(0.0, Vector2(1, 1), 0.0, p)}


func _draw_plant_end(c: Dictionary, end: Dictionary) -> void:
	if c["species"] != "sprout" and c["species"] != "sunfan":
		super._draw_plant_end(c, end)
		return
	var g: Vector2 = end["pos"]
	var p: Vector2 = P(g)
	if selected == int(c["id"]):
		_ground_arc(g, 48, GOLD, 3)
	_shadow(g, 30)
	if c["species"] == "sunfan" and float(c["grow"]) >= 1.0:
		# placeholder leaf fan: a few fixed fronds behind the sprite; no shimmer
		for i in 5:
			var a: float = PI + 0.25 + i * (PI - 0.5) / 4.0
			draw_line(p + Vector2(0, -18), p + Vector2(0, -18) + Vector2.from_angle(a) * 34, Color(0.95, 0.78, 0.3, 0.9), 5.0)
	var ps: Dictionary = _plant_sprite(c, end)
	draw_set_transform_matrix(ps["xf"])
	draw_texture_rect(ps["tex"], ps["rect"], false, ps["mod"])
	draw_set_transform(Vector2.ZERO)
	var label: String = ""
	var col: Color = GOLD
	if c["species"] == "sunfan":
		if float(c["grow"]) < 1.0:
			label = "evolving"
		elif c.get("producing", false):
			label = "+%.1f/s" % float(sim.cfg["plants"]["sunfan"]["sun_rate"])
		else:
			label = "idle: no sun or link"
			col = Color(0.8, 0.8, 0.75)
	elif float(c["grow"]) >= 1.0:
		label = "sunlit" if sim.is_lit(sim.fl(), g) else "shade"
	if label != "":
		draw_string_outline(font, p + Vector2(-70, 52), label, HORIZONTAL_ALIGNMENT_CENTER, 140, 15, 4, Color(0, 0, 0, 0.8))
		draw_string(font, p + Vector2(-70, 52), label, HORIZONTAL_ALIGNMENT_CENTER, 140, 15, col)
	if float(c["hp"]) < float(c["max_hp"]):
		var fr: float = float(c["hp"]) / float(c["max_hp"])
		draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48, 5)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(p + Vector2(-24, 14), Vector2(48 * fr, 5)), FRESH if fr > 0.5 else Color(1, 0.4, 0.3))
