extends "res://scenes/rt/v12/forms_playtest.gd"
## 77.83 Mukbang Mode playtest: the sprout-forms encounter with heavier waves. Kills fill Albi's limit-break meter;
## when full he goes MUKBANG (M, auto in captures): he becomes Will's Split Maw v4 (art/albi_split_maw_v4, layered:
## foundation, inner mouth, lower jaw, vines + prey, upper jaw), all three root vines fetch map-wide and each sweeps up
## to 3 bodies, and the maw chews them down from the parked stacks.

const MAW := "res://art/albi_split_maw_v4/"
var maw: Dictionary = {}
var maw_meta: Dictionary
var chew_meal := -1
var chew_f := 0.0
var chew_clip := 48
var flash_t := -9.0
var peak := 0


func _ready() -> void:
	super._ready()
	for n in ["foundation", "inner_mouth", "lower_jaw", "upper_jaw"]:
		maw[n] = load(MAW + "Albi_Split_Maw_v4_%s.png" % n)
	maw_meta = JSON.parse_string(FileAccess.get_file_as_string(MAW + "animation.json"))
	tex["corpse_rat"] = tex["walk_rat"]
	end_t = 52.0
	sim.ranks["long_vine"] = 2   # demo Albi: Long Vine rank 2 (130 px), so his vines reach the tank line
	tex["ant"] = load("res://art/ant_worker_v1/Albi_Ant_Walk_8D.png")
	tex["ant_nursery"] = load("res://art/plant_concepts_v1/ant_nursery_gameplay_test.png")
	meta["ant_nursery"] = {"size": [30, 28], "pivot": [15, 26]}
	var f: Dictionary = sim.fl()
	f["bulb_slots"] = int(f["bulb_slots"]) + 1
	_put("ant_nursery", Vector2(232, 228))
	waves = [[3.0, "e", [["rat", 5], ["roach", 2]]], [7.0, "w", [["rat", 5]]], [11.0, "e", [["rat", 5], ["roach", 2]]],
		[17.0, "w", [["rat", 4], ["drain_rat", 1]]], [22.0, "e", [["rat", 5], ["roach", 2]]], [28.0, "w", [["rat", 4]]]]


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_M:
		var r: String = sim.start_mukbang()
		if r == "":
			flash_t = t
		heal_text.append("%5.1f s  M: %s" % [t, r if r != "" else "MUKBANG MODE"])
		return
	super._unhandled_input(e)


func _process(d: float) -> void:
	super._process(d)
	if shots_dir != "" and sim.muk_meter >= 0.999 and not sim.mukbang_on():
		sim.start_mukbang()   # captures: trigger as soon as it is full
		flash_t = t
		heal_text.append("%5.1f s  MUKBANG MODE: all 3 vines, 3 bodies each" % t)
	for ev: Dictionary in sim.events:
		if String(ev["fx"]) == "mukbang_end":
			heal_text.append("%5.1f s  Mukbang ends (peak %d bodies on the vines)" % [t, peak])
	peak = maxi(peak, sim.bundle_count())


func _hud() -> void:
	super._hud()
	var bar := ""
	var n := int(sim.muk_meter * 20.0)
	for i in 20:
		bar += "|" if i < n else "."
	hud.text += "\nMUKBANG %s" % ("ACTIVE %.1f s   bodies on vines %d" % [sim.muk_left, sim.bundle_count()] if sim.mukbang_on() else "[%s] %d%%" % [bar, int(sim.muk_meter * 100.0)])


func _draw_body(b: Dictionary) -> void:
	var p := nat(b["pos"]).round()
	var tx: Texture2D = tex["corpse_rat"]
	_ellipse(p, 6.0, Color(0, 0, 0, 0.35), 0.4)
	draw_set_transform(p, PI * 0.5, Vector2.ONE)
	draw_texture_rect_region(tx, Rect2(Vector2(-32, -39), Vector2(64, 64)), Rect2(0, 2 * 64, 64, 64), Color(0.55, 0.45, 0.42))
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	super._draw()
	for a: Dictionary in sim.ants:
		var p := nat(a["pos"]).round()
		var last: Vector2 = walk_ft.get(-int(a["id"]), [p, 0.0, 0])[0]
		var ft: float = walk_ft.get(-int(a["id"]), [p, 0.0, 0])[1]
		var row: int = walk_ft.get(-int(a["id"]), [p, 0.0, 0])[2]
		var mv := p - last
		if mv.length() > 0.05:
			ft += DT
			row = posmod(int(round((fposmod(atan2(mv.y, mv.x) * 180.0 / PI, 360.0) - 90.0) / 45.0)), 8)
		walk_ft[-int(a["id"])] = [p, ft, row]
		draw_texture_rect_region(tex["ant"], Rect2(p - Vector2(8, 10), Vector2(16, 16)), Rect2((int(ft * 10.0) % 8) * 16, row * 16, 16, 16))


func _vines() -> void:
	var lines: Array = []
	for fe: Dictionary in sim.fetches:
		lines.append(sim.fetch_vine(fe))
	lines.append(sim.vine_points())
	for pts: PackedVector2Array in lines:
		if pts.size() < 2:
			continue
		draw_polyline(pts, Color(0.12, 0.16, 0.06), 4.0)
		draw_polyline(pts, Color(0.42, 0.55, 0.18), 2.0)
		draw_circle(pts[-1], 2.0, Color(0.55, 0.7, 0.25))


func _draw_albi() -> void:
	if not sim.mukbang_on() and t - flash_t > 0.5 and sim.fetches.size() == 0 and chew_meal < 0:
		super._draw_albi()
		_vines()
		return
	# the Split Maw: chew clip while a meal is in the mouth, else its ready pose
	var m: Dictionary = sim.meal
	if not m.is_empty() and String(m["phase"]) in ["local", "chew", "gulp"]:
		if int(m["id"]) != chew_meal:
			chew_meal = int(m["id"])
			chew_f = 0.0
			chew_clip = 120 if String(m["sock"]) == "right" else 48   # the quick bite / chew clips
		chew_f = minf(23.0, chew_f + DT * float(maw_meta["fps"]) * float(sim.mk()["chew_speed"]))
	else:
		chew_meal = -1 if m.is_empty() else chew_meal
		chew_f = 23.0
	var idx: int = chew_clip + int(chew_f)
	var cs := Vector2(maw_meta["frame_size"][0], maw_meta["frame_size"][1])
	var cols: int = int(maw_meta["columns"])
	var src := Rect2(Vector2(idx % cols, idx / cols) * cs, cs)
	var at := Vector2(240, 166) - Vector2(maw_meta["root_contact"][0], maw_meta["root_contact"][1])
	_shadow(Vector2(240, 166), 60.0)
	var grow := clampf((t - flash_t) / 0.4, 0.0, 1.0)
	for n in ["foundation", "inner_mouth", "lower_jaw"]:
		draw_texture_rect_region(maw[n], Rect2(at, cs), src)
	_vines()   # the rootvine passes over the lower jaw ...
	draw_texture_rect_region(maw["upper_jaw"], Rect2(at, cs), src)   # ... and under the upper jaw
	if grow < 1.0:
		_ring(Vector2(240, 140), 10.0 + grow * 60.0, Color(1.0, 0.6, 0.75, 1.0 - grow))
	_hpbar(Vector2(240, 166) + Vector2(0, -72), float(sim.albi["hp"]) / maxf(1.0, float(sim.albi["max_hp"])), 30.0, Color(0.95, 0.75, 0.3))
