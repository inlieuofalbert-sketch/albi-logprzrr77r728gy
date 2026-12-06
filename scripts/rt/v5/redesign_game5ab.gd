extends "res://scripts/rt/v5/redesign_game5.gd"
## Feed A/B build (77.41, branch feed-ab-pld-v1): the v5 rootvine game with two feeding presentations on the
## same simulation. F7 switches the profile for the NEXT claim (a meal in progress keeps its own):
##   A  v5                  - the 96-frame close-up clip, then the closed-mouth chew (64 / Quick Chew 32), gulp, settle
##   B  Polite Little Diner - the pack's 106-tick score: wrap, slow limp pull, pause, open/hold/snap with both tooth
##                            rows, then its own cheek bump and gulp (played once: no second chew, gulp or settle)
## Grab, routing, holds, release, the single payout (at each profile's art prey-clear tick) and digestion are the
## simulation's, shared by both. Rat-left is the authored PLD route; other routes and roach reuse the same score
## on their own atlases (review only).

const DATA_AB := "res://data/rt_balance_v5ab.json"
var last_variant: String = "v5"


func _cfg_v2() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_AB))


func new_run(inherited: Dictionary) -> void:
	var keep: String = OS.get_environment("RT_FEED") if OS.has_environment("RT_FEED") else ""
	if sim != null and sim is RtSim5:
		keep = s5().feed_variant
	super.new_run(inherited)
	var sd: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else int(Time.get_ticks_usec() % 100000)
	sim = RtSim5.new(_cfg_v2(), sd, _load_hive())
	if keep in ["v5", "pld", "auto"]:
		s5().feed_variant = keep  # otherwise the data default (auto: PLD on rat-left, v5 elsewhere)
	bridge = FeedV5Bridge.new("vine", native)
	vw = bridge.rt.view()
	settle_t = -1
	_refresh_ui()


func set_variant(v: String) -> void:
	s5().feed_variant = v
	hud.flash_note("FEED %s  /  NEXT MEAL" % variant_name(v).to_upper())


static func variant_name(v: String) -> String:
	match v:
		"pld":
			return "B  Polite Little Diner (all routes, review)"
		"auto":
			return "AUTO  rat-left B Polite Little Diner, others A v5"
	return "A  v5 feed (all routes)"


func sim_tick() -> void:
	if not s5().meal.is_empty():
		last_variant = String(s5().meal.get("variant", "v5"))
	super.sim_tick()
	if last_variant == "pld" and settle_t >= 0:
		settle_t = -1  # PLD ends on its own idle pose: no v5 settle after it


func rv_state() -> Dictionary:
	var s: RtSim5 = s5()
	if s == null or sim.phase != "play" or viewing_garden or s.meal.is_empty() or String(s.meal.get("variant", "v5")) != "pld":
		return super.rv_state()
	var sp: String = FeedV2Bridge.species_of(String(s.meal["kind"]))
	last_sp = sp
	var sock: String = String(s.meal["sock"])
	var k: int = int(s.meal["tick"])
	var pv: Dictionary = s.rv()["variants"]["pld"]
	match String(s.meal["phase"]):
		"local":
			var sc: Dictionary = PldScore.local(k)
			return {"mode": "pld_local", "frame": k, "sp": sp, "sock": sock, "vine": sc["vine"], "mouth": sc["mouth"],
					"body_path": RV + "shared/%s_body.png" % sp, "body_frame": sc["body"]}
		"chew":
			var poses: Array = pv["quick_cheek_poses"] if s.rank("quick_chew") > 0 else pv["cheek_poses"]
			var i: int = clampi(k, 0, poses.size() - 1)
			return {"mode": "pld_chew", "frame": i, "sp": sp, "sock": sock, "vine": 64 + i * (14 / poses.size()), "mouth": -1,
					"body_path": RV + "shared/normal_chew.png", "body_frame": int(poses[i])}
		"gulp":
			var g2: Array = pv["gulp_poses"]
			var j: int = clampi(k, 0, g2.size() - 1)
			return {"mode": "pld_gulp", "frame": j, "sp": sp, "sock": sock, "vine": 77, "mouth": -1,
					"body_path": RV + "shared/gulp.png", "body_frame": int(g2[j])}
	return super.rv_state()


func _body_layer(st: Dictionary) -> Array:
	if st.has("body_path"):
		return [st["body_path"], int(st["body_frame"])]
	return super._body_layer(st)


## A defensive bite during a held close-up (before the mouth opens): Albi's body plays the 24-frame defensive
## bite, the mouth track is hidden, and the roots and prey stay on the held frame. Frame = the sim's bite clock.
func defensive_frame() -> int:
	var s: RtSim5 = s5()
	if s == null or s.meal.is_empty() or String(s.meal["phase"]) != "local" or int(s.meal.get("bite_hold", 0)) <= 0:
		return -1
	return clampi(int(s.rv().get("bite_recover_ticks", 24)) - int(s.meal["bite_hold"]), 0, 23)


func _heart_sprite(f: Dictionary) -> Dictionary:
	var df: int = defensive_frame()
	if df < 0 or legacy_view or f["garden"]:
		return super._heart_sprite(f)
	return {"tex": _atlas(RV + "shared/defensive_bite.png", df), "rect": Rect2(P(f["heart"]) + (CELL_ORIGIN - Vector2(240, 166)) * S, BODY_CELL * S),
			"mod": Color(1, 1, 1), "xf": Transform2D.IDENTITY}


func _draw_heart(f: Dictionary) -> void:
	var st: Dictionary = rv_state()
	var df: int = defensive_frame()
	if df >= 0 and not legacy_view and not f["garden"]:
		var vine: int = int(st.get("vine", st.get("frame", 0)))
		draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
		_cell(rv_tex(RV + "shared/defensive_bite.png"), df, CELL_ORIGIN, BODY_CELL)
		var pre0: String = RV + "%s/%s/" % [st["sp"], st["sock"]]
		var pm0: Color = look_fx(meal_look())[0]  # 77.65: the prey layer keeps the meal's variant look
		for layer: String in ["rear", "prey", "front"]:
			_cell(rv_tex(pre0 + layer + ".png"), vine, ROUTE_ORIGIN, ROUTE_CELL, pm0 if layer == "prey" else Color.WHITE)
		draw_set_transform(Vector2.ZERO)
		if log_draw:
			rv_draw_log.append({"t": sim.t, "mode": "defensive", "frame": df, "vine": vine})
		return
	if not String(st["mode"]).begins_with("pld") or legacy_view or f["garden"]:
		super._draw_heart(f)
		return
	draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	_cell(rv_tex(String(st["body_path"])), int(st["body_frame"]), CELL_ORIGIN, BODY_CELL)
	var pre: String = RV + "%s/%s/" % [st["sp"], st["sock"]]
	var pm: Color = look_fx(meal_look())[0]  # 77.65: the prey layer keeps the meal's variant look
	for layer: String in ["rear", "prey", "front"]:
		_cell(rv_tex(pre + layer + ".png"), int(st["vine"]), ROUTE_ORIGIN, ROUTE_CELL, pm if layer == "prey" else Color.WHITE)
	if int(st["mouth"]) >= 0:
		_cell(rv_tex(RV + "shared/%s_mouth.png" % st["sp"]), int(st["mouth"]), CELL_ORIGIN, BODY_CELL)
	draw_set_transform(Vector2.ZERO)
	if log_draw:
		rv_draw_log.append({"t": sim.t, "mode": st["mode"], "frame": st["frame"], "vine": st["vine"]})


func _draw() -> void:
	super._draw()
	if sim == null or legacy_view or viewing_garden:
		return
	if get("paper_ui") == true:
		return  # 77.54: the paper HUD keeps the floor clean; the feed style shows in its F7 toast
	var txt: String = "FEED " + variant_name(s5().feed_variant)
	if not s5().meal.is_empty():
		txt += "   /   this meal: %s" % ("B PLD" if String(s5().meal.get("variant", "v5")) == "pld" else "A v5")
	draw_string_outline(font, Vector2(760, 230), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, WORLD_LABEL, 6, Color.BLACK)
	draw_string(font, Vector2(760, 230), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, WORLD_LABEL, Color("e5ddae"))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7 and sim != null:
		var order: Array = ["auto", "v5", "pld"]
		set_variant(order[(order.find(s5().feed_variant) + 1) % order.size()])
		return
	super._unhandled_input(event)
