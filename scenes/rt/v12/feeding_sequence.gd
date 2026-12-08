extends Node
## 77.86 B1F feeding sequence (playable): RtSimMeals + MealScenario drawn at B1F's 480 x 270 native grid, shown at
## exact 2x (960 x 540) with nearest filtering and the fixed 50 deg camera art. Every pose below is read from the
## simulation; the GIFs in the packs were only staging references.
##   ant delivery  - ant_worker_v1 walk while unloaded; meal_flow_v1 pickup / backward carry / set-down while loaded,
##                   the corpse a separate sprite (its route's floor pose) at the ant's grip, ant drawn in front
##   handoff       - the same corpse lands on the socket's staging grip; Albi's existing rootvine close-up
##                   (art/rootvine_v1) takes it from tick 0 (frames 0-28 = that floor pose: no snap, no duplicate)
##   prey states   - fresh / frozen / thaw steps / spoiled overlays on the floor pose, carried and dragged with it;
##                   off once the close-up starts moving the prey (frame 29)
##   sorting icons - Feed Albi / Alternate Digestion / Spoiled from sim.destination(), Spoiled first
##   root link     - splice at the break (linked / sever / hold 7 / reconnect), supply pulses from the sim
##   backup mouth  - 16-pose meal from the sim's backup clock; pays once at pose 8 (sim)
##   reactions     - cheek-puff chew, side-eye, seconds peek, Crunch! / Seconds? pop-ups from sim "react" events
## Keys: Space pause, C cut the root link (test), R restart, F fast-forward x4. MEALS_SHOTS=<dir> saves frames.

var NW := 480   # 77.114: variable so the big-map host can zoom (the arena scenes keep 480 x 270)
var NH := 270
const RV := "res://art/rootvine_v1/"
const MF := "res://art/meal_flow_v1/"
const ENV := "res://art/env_b1f_v6/floors/b1/"
const ROUTE_ORIGIN := Vector2(176, 122)
const BODY_ORIGIN := Vector2(179, 128)
const DT := 1.0 / 60.0

var sim: RtSimMeals
var sc: MealScenario
var t := 0.0
var paused := false
var fast := false
var world: Node2D
var act: Node2D
var top: Node2D
var vp: SubViewport
var view: TextureRect
var hud: Label
var tex: Dictionary = {}
var J: Dictionary = {}            # atlas json per pack
var anim: Dictionary = {}
var walk_ft: Dictionary = {}
var react: Dictionary = {}        # {what, t0}
var popups: Array = []            # {what, t0}
var floaters: Array = []          # {txt, pos, t0, col}
var log_lines: Array = []
var shots_dir := ""
var frame_no := 0
var end_t := 1e9


func _ready() -> void:
	shots_dir = OS.get_environment("MEALS_SHOTS")
	if OS.has_environment("MEALS_END"):
		end_t = float(OS.get_environment("MEALS_END"))
	# exact 2x: the 480 x 270 native viewport drawn at integer scale, never stretched
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if not OS.has_feature("web"):   # on the web the page sizes the canvas (forcing 960x540 left it in a corner)
		get_window().size = Vector2i(NW * 2, NH * 2)
	vp = SubViewport.new()
	vp.size = Vector2i(NW, NH)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	# world layers: floor (lit, takes floor shadows), actors (lit, no shadows on themselves), top (unlit UI-ish marks)
	world = Node2D.new()
	world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.light_mask = 1
	world.draw.connect(func() -> void: _draw_floor(world))
	vp.add_child(world)
	act = Node2D.new()
	act.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	act.light_mask = 2
	act.draw.connect(func() -> void: _draw_act(act))
	vp.add_child(act)
	var over := CanvasLayer.new()
	over.layer = 3
	vp.add_child(over)
	top = Node2D.new()
	top.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.draw.connect(func() -> void: _draw_top(top))
	over.add_child(top)
	view = TextureRect.new()
	view.texture = vp.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(view)
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Label.new()
	hud.position = Vector2(8, 4)
	hud.add_theme_font_size_override("font_size", 13)
	hud.add_theme_color_override("font_color", Color(0.95, 0.92, 0.8))
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 4)
	ui.add_child(hud)
	_load()
	_restart()


func _load() -> void:
	for n in ["00_architecture", "01_floor", "02_foreground"]:
		tex[n] = load(ENV + n + ".png")
	tex["ant_walk"] = load("res://art/ant_worker_v1/Albi_Ant_Walk_8D.png")
	J["ant_walk"] = JSON.parse_string(FileAccess.get_file_as_string("res://art/ant_worker_v1/atlas_regions.json"))
	tex["ant_load"] = load(MF + "ant_delivery/Albi_Ant_Meal_Delivery.png")
	J["ant_load"] = JSON.parse_string(FileAccess.get_file_as_string(MF + "ant_delivery/atlas_regions.json"))
	tex["prey_states"] = load(MF + "prey_states/Albi_Prey_State_Overlays.png")
	J["prey_states"] = JSON.parse_string(FileAccess.get_file_as_string(MF + "prey_states/atlas_regions.json"))
	tex["icons"] = load(MF + "sort_icons/Albi_Meal_Sorting_Icons.png")
	J["icons"] = JSON.parse_string(FileAccess.get_file_as_string(MF + "sort_icons/atlas_regions.json"))
	J["root"] = JSON.parse_string(FileAccess.get_file_as_string(MF + "root_link/atlas_regions.json"))
	for k in ["Albi_Root_Link", "Albi_Root_Pulse", "Albi_Backup_Mouth_Feed"]:
		tex[k] = load(MF + "root_link/" + k + ".png")
	tex["react"] = load(MF + "mukbang_reactions/Albi_Mukbang_Reactions.png")
	tex["popups"] = load(MF + "mukbang_reactions/Albi_Mukbang_Popups.png")
	J["react"] = JSON.parse_string(FileAccess.get_file_as_string(MF + "mukbang_reactions/atlas_regions.json"))
	for sp in ["rat", "roach"]:
		for s in ["left", "right", "front"]:
			for layer in ["ground", "rear", "prey", "front"]:
				tex["%s_%s_%s" % [sp, s, layer]] = load(RV + "%s/%s/%s.png" % [sp, s, layer])
		tex[sp + "_body"] = load(RV + "shared/%s_body.png" % sp)
		tex[sp + "_mouth"] = load(RV + "shared/%s_mouth.png" % sp)
	for k2 in ["normal_chew", "quick_chew", "gulp", "settle"]:
		tex[k2] = load(RV + "shared/" + k2 + ".png")
	tex["needle"] = load("res://art/sprout_forms_v1/needle.png")
	J["forms"] = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_forms_v1/forms.json"))
	tex["sprout"] = load("res://art/sprout_idle_loops_v1/needle_cactus_idle.png")
	tex["ant_nursery"] = load("res://art/plant_concepts_v1/ant_nursery_gameplay_test.png")
	tex["wide_maw"] = load("res://art/wide_maw_8d_v1/wide_maw_8d.png")
	J["wide_maw"] = JSON.parse_string(FileAccess.get_file_as_string("res://art/wide_maw_8d_v1/wide_maw_8d.json"))
	anim = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	for vk: String in anim["vermin"]:
		tex["walk_" + vk] = load(String(anim["vermin"][vk]["actions"]["walk"]["atlas"]))


func _restart() -> void:
	sim = MealScenario.make(7, use_garden())
	sc = MealScenario.new()
	sc.setup(sim)
	t = 0.0
	react = {}
	popups = []
	floaters = []
	log_lines = []


func use_garden() -> bool:
	return false


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				paused = not paused
			KEY_C:
				if sim.cut_link("player"):
					_log("You cut the root link")
			KEY_R:
				_restart()
			KEY_F:
				fast = not fast


func _process(_d: float) -> void:
	var s: int = int(get_window().size.x / NW)
	s = maxi(1, mini(s, int(get_window().size.y / NH)))
	view.scale = Vector2(s, s)
	view.size = Vector2(NW, NH)
	view.position = ((Vector2(get_window().size) - Vector2(NW, NH) * s) / 2.0).floor()
	if not paused:
		for i in (4 if fast else 1):
			_tick()
	world.queue_redraw()
	act.queue_redraw()
	top.queue_redraw()
	_hud()
	if shots_dir != "":
		frame_no += 1
		if frame_no % 2 == 0 and frame_no > 2:
			get_viewport().get_texture().get_image().save_png("%s/f_%05d.png" % [shots_dir, frame_no / 2])
	if t >= end_t:
		get_tree().quit()


func _tick() -> void:
	sc.tick(sim, t)
	sim.events.clear()
	sim.step(DT)
	t += DT
	for e: Dictionary in sim.events:
		match String(e["fx"]):
			"react":
				var w: String = e["what"]
				if w in ["crunch"]:
					popups.append({"what": "crunch", "t0": t})
				elif w == "seconds":
					popups.append({"what": "seconds", "t0": t + 0.35})
					react = {"what": "seconds_peek", "t0": t}
				elif w == "cheek_puff":
					react = {"what": "cheek_puff_chew", "t0": t}
				elif w == "side_eye" and react.is_empty():
					react = {"what": "bad_meal_side_eye", "t0": t}
				_log("Albi: " + {"crunch": "Crunch!", "seconds": "Seconds?", "cheek_puff": "cheek-puff chew", "side_eye": "side-eye"}.get(w, w))
			"swallow":
				var who: String = e["who"]
				floaters.append({"txt": "+%s" % _num(float(e["food"])), "pos": sim.native_of(e["pos"]) if who != "albi" else Vector2(240, 128), "t0": t,
						"col": {"albi": Color(0.6, 1, 0.45), "backup": Color(1, 0.8, 0.35), "wide_maw": Color(0.85, 0.65, 0.35)}.get(who, Color.WHITE)})
				_log({"albi": "Albi swallows", "backup": "Backup mouth eats (50%)", "wide_maw": "Wide Maw digests"}.get(who, who) + " +" + _num(float(e["food"])))
			"ant_grab":
				_log("Ant picks up a meal")
			"ant_drop":
				_log("Ant sets it on the rootvine's grip")
			"prey_cond":
				_log("Meal is " + String(e["cond"]).replace("_", " "))
			"root_severing":
				_log("Root link severed")
			"root_linked":
				_log("Root link reconnected")
			"backup_start":
				_log("Backup mouth takes a local meal")


func _num(x: float) -> String:
	return str(int(x)) if absf(x - round(x)) < 0.01 else "%.1f" % x


func _log(s: String) -> void:
	log_lines.append("%5.1f  %s" % [t, s])
	if log_lines.size() > 7:
		log_lines = log_lines.slice(log_lines.size() - 7)


func _hud() -> void:
	var L: String = String(sim.link["state"])
	hud.text = "B1F feeding sequence  t %.1f s   Morsels from meals +%s   Root link: %s   paid meals %d (double %d)%s\n%s" % [t, _num(float(sim.stats["food_swallowed"]) + float(sim.stats["food_digested"])), L,
		(sim.stats["paid_ids"] as Array).size(), sim.double_pay, "   PAUSED" if paused else "", "\n".join(log_lines)]


# ============================ drawing (native px inside the 480 x 270 viewport) ============================

func _draw_floor(w: Node2D) -> void:
	w.draw_texture(tex["00_architecture"], Vector2.ZERO)
	w.draw_texture(tex["01_floor"], Vector2.ZERO)
	_draw_link(w)
	_draw_floor_extra(w)


func _draw_floor_extra(_w: Node2D) -> void:
	pass


func _draw_act(w: Node2D) -> void:
	var f: Dictionary = sim.fl()
	var items: Array = []
	for c: Dictionary in f["plants"]:
		items.append([sim.native_of(c["pos"]).y, "plant", c])
	for e: Dictionary in f["enemies"]:
		items.append([sim.native_of(e["pos"]).y, "mob", e])
	for b: Dictionary in f["bodies"]:
		items.append([sim.native_of(b["pos"]).y - 4.0, "body", b])
	for a: Dictionary in sim.ants:
		items.append([sim.native_of(a["pos"]).y + 0.1, "ant", a])
	items.append([166.0, "albi", {}])
	items.append([float(sim.M["backup"]["pos_native"][1]), "backup", {}])
	items.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	for it: Array in items:
		match String(it[1]):
			"plant":
				_draw_plant(w, it[2])
			"mob":
				_draw_mob(w, it[2])
			"body":
				_draw_body(w, f, it[2])
			"ant":
				_draw_ant(w, f, it[2])
			"albi":
				_draw_albi(w, f)
			"backup":
				_draw_backup(w, f)
	_draw_shots(w, f)
	_draw_act_extra(w)
	w.draw_texture(tex["02_foreground"], Vector2.ZERO)


func _draw_act_extra(_w: Node2D) -> void:
	pass


func _draw_top(w: Node2D) -> void:
	var f: Dictionary = sim.fl()
	# sort icons on top of the scene
	for b2: Dictionary in f["bodies"]:
		_draw_icon(w, f, b2)
	_draw_popups(w)
	for fl0: Dictionary in floaters.duplicate():
		var age: float = t - float(fl0["t0"])
		if age > 1.2:
			floaters.erase(fl0)
			continue
		var p: Vector2 = (fl0["pos"] as Vector2) + Vector2(-8, -20 - age * 10)
		w.draw_string_outline(ThemeDB.fallback_font, p.round(), fl0["txt"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color(0, 0, 0, 1.0 - age / 1.2))
		w.draw_string(ThemeDB.fallback_font, p.round(), fl0["txt"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(fl0["col"].r, fl0["col"].g, fl0["col"].b, 1.0 - age / 1.2))


func _shadow(w: Node2D, p: Vector2, wd: float) -> void:
	w.draw_set_transform(p, 0.0, Vector2(1, 0.45))
	w.draw_circle(Vector2.ZERO, wd * 0.5, Color(0, 0, 0, 0.28))
	w.draw_set_transform(Vector2.ZERO)


func _draw_plant(w: Node2D, c: Dictionary) -> void:
	var sp: String = c["species"]
	var p: Vector2 = sim.native_of(c["pos"]).round()
	match sp:
		"needle":
			var m: Dictionary = J["forms"]["needle"]
			_shadow(w, p, 14)
			w.draw_texture(tex["needle"], p - Vector2(m["pivot"][0], m["pivot"][1]))
		"ant_nursery":
			_shadow(w, p, 22)
			w.draw_texture(tex["ant_nursery"], p - Vector2(15, 26))
		"wide_maw":
			var wm: Dictionary = J["wide_maw"]
			var cs: Vector2 = Vector2(wm["cell_size"][0], wm["cell_size"][1])
			var row: int = 6   # south
			var ra: Array = wm["root_anchors"][row]
			var eating: bool = sim.maw_meals.any(func(m2: Dictionary) -> bool: return int(m2["plant"]) == int(c["id"]))
			var fr: int = 0
			if eating:
				fr = int(t * 10.0) % 13
			_shadow(w, p, 26)
			w.draw_texture_rect_region(tex["wide_maw"], Rect2(p - Vector2(ra[0], ra[1]), cs), Rect2(Vector2(fr, row) * cs, cs))
		_:
			_shadow(w, p, 12)
			w.draw_texture_rect_region(tex["sprout"], Rect2(p - Vector2(18, 29), Vector2(40, 36)), Rect2(0, 6 * 36, 40, 36))


func _draw_mob(w: Node2D, e: Dictionary) -> void:
	var kind: String = e["kind"]
	var vk: String = kind if anim["vermin"].has(kind) else ("rat" if kind.contains("rat") else "roach")
	var d: Dictionary = anim["vermin"][vk]
	var c: int = int(d["cell"][0])
	var p: Vector2 = sim.native_of(e["pos"]).round()
	var st: Array = walk_ft.get(int(e["id"]), [p, 0.0, 0])
	var mv: Vector2 = p - (st[0] as Vector2)
	var ft: float = st[1]
	var row: int = st[2]
	if mv.length() > 0.05 or bool(e.get("gnawing", false)):
		ft += DT
		if mv.length() > 0.05:
			row = posmod(int(round((fposmod(atan2(mv.y, mv.x) * 180.0 / PI, 360.0) - 90.0) / 45.0)), 8)
	walk_ft[int(e["id"])] = [p, ft, row]
	var fr: int = int(ft / 0.065) % int(d["actions"]["walk"]["frames"])
	_shadow(w, p, 12)
	w.draw_texture_rect_region(tex["walk_" + vk], Rect2(p - Vector2(d["pivot"][0], d["pivot"][1]), Vector2(c, c)), Rect2(fr * c, row * c, c, c))
	if float(e["hp"]) < float(e["max_hp"]):
		w.draw_rect(Rect2(p + Vector2(-6, -16), Vector2(12, 1)), Color(0, 0, 0, 0.7))
		w.draw_rect(Rect2(p + Vector2(-6, -16), Vector2(12.0 * float(e["hp"]) / float(e["max_hp"]), 1)), Color(0.9, 0.3, 0.25))


## 77.109 shots use Will's projectile pack (art/projectile_fx_v1): Needle / Thorn / Seed travel art (8 directions,
## 4 poses) from the sim's release, and the matching impact at the collision point when the shot lands.
const PFX := "res://art/projectile_fx_v1/"
var pfx: Dictionary = {}
var shot_last: Dictionary = {}      # fxid -> [native pos, kind]
var impacts: Array = []             # {pos, kind, t0}
var _fxid := 0


func _shot_kind(sh: Dictionary) -> String:
	var c: Dictionary = sim.plant_anywhere(int(sh.get("plant", -1))) if sim.has_method("plant_anywhere") else {}
	var sp: String = String(c.get("species", "needle"))
	if sp in ["seed"]:
		return "seed"
	if sp in ["thorn", "sap_lobber", "bristle"]:
		return "thorn"
	return "needle"


func _draw_shots(w: Node2D, f: Dictionary) -> void:
	if pfx.is_empty():
		pfx = JSON.parse_string(FileAccess.get_file_as_string(PFX + "atlas_regions.json"))
		for k in ["needle", "thorn", "seed"]:
			tex["pfx_" + k] = load(PFX + "Albi_%s_Travel.png" % k.capitalize())
		tex["pfx_impacts"] = load(PFX + "Albi_Projectile_Impacts.png")
	var dirs: Array = pfx["directions"]
	var alive: Dictionary = {}
	for sh: Dictionary in f["shots"]:
		if not sh.has("fxid"):
			_fxid += 1
			sh["fxid"] = _fxid
		var a: Vector2 = sh["from"]
		var to: Vector2 = sh["to"]
		var total: float = maxf(1.0, a.distance_to(to))
		var k: float = clampf(1.0 - float(sh["eta"]) * 650.0 / total, 0.0, 1.0)
		var p2: Vector2 = sim.native_of(a.lerp(to, k))
		var dir: Vector2 = (sim.native_of(to) - sim.native_of(a)).normalized()
		var kind: String = _shot_kind(sh)
		alive[sh["fxid"]] = true
		shot_last[sh["fxid"]] = [sim.native_of(to), kind, bool(sh.get("hit", true))]
		var ang := fposmod(rad_to_deg(dir.angle()), 360.0)
		var row: String = dirs[posmod(int(round((ang - 90.0) / 45.0)), 8)]
		var tr: Dictionary = pfx["travel"][kind]
		var fr: Array = tr["frames"][row][int(t * 14.0 + float(sh["fxid"])) % 4]
		var pv: Array = tr["pivot"]
		w.draw_texture_rect_region(tex["pfx_" + kind], Rect2((p2 - Vector2(pv[0], pv[1])).round(), Vector2(fr[2], fr[3])), Rect2(fr[0], fr[1], fr[2], fr[3]))
	for id in shot_last.keys():
		if not alive.has(id):
			var last: Array = shot_last[id]
			impacts.append({"pos": last[0], "kind": last[1], "t0": t, "hit": last[2]})
			shot_last.erase(id)
	var imp: Dictionary = pfx["impacts"]
	var fps: float = float(imp["fps_suggestion"])
	for im: Dictionary in impacts.duplicate():
		var fi: int = int((t - float(im["t0"])) * fps)
		if fi >= 8:
			impacts.erase(im)
			continue
		var fr2: Array = imp["frames"][im["kind"]][fi]
		var pv2: Array = imp["pivot"]
		w.draw_texture_rect_region(tex["pfx_impacts"], Rect2(((im["pos"] as Vector2) - Vector2(pv2[0], pv2[1])).round(), Vector2(fr2[2], fr2[3])), Rect2(fr2[0], fr2[1], fr2[2], fr2[3]),
				Color(1, 1, 1, 1.0 if im["hit"] else 0.6))


# ---------- corpses: route floor pose + condition overlay ----------

func body_sock(b: Dictionary) -> String:
	return String(b.get("delivered", b.get("rv_sock", "left")))


## Draw a corpse's floor pose (its route's ground.png) anchored at native `n`, plus its condition overlay.
func _corpse(w: Node2D, kind: String, sock: String, n: Vector2, cnd: String, alpha: float = 1.0, lift: float = 0.0) -> void:
	var sp: String = sim.species_of(kind)
	var at: Vector2 = (ROUTE_ORIGIN + n - sim.stage_native(sock) - Vector2(0, lift)).round()
	w.draw_texture(tex["%s_%s_ground" % [sp, sock]], at, Color(1, 1, 1, alpha))
	_overlay(w, sp, sock, at, cnd, alpha)


func _overlay(w: Node2D, sp: String, sock: String, route_at: Vector2, cnd: String, alpha: float = 1.0) -> void:
	var mp: Dictionary = J["prey_states"]["mappings"]["%s_%s" % [sp, sock]]
	var key: String = cnd
	if cnd == "spoiled":
		key = "spoiled_%d" % (1 + int(t / 0.2) % 3)
	var r: Array = mp["status_regions"][key]
	var crop: Array = mp["source_crop_xywh"]
	var o: Vector2 = route_at + Vector2(crop[0], crop[1]) - Vector2(11, 10)
	w.draw_texture_rect_region(tex["prey_states"], Rect2(o, Vector2(48, 32)), Rect2(r[0], r[1], r[2], r[3]), Color(1, 1, 1, alpha))


func _draw_body(w: Node2D, f: Dictionary, b: Dictionary) -> void:
	var id: int = int(b["id"])
	var n: Vector2 = sim.native_of(b["pos"])
	var cnd: String = sim.cond(b)
	# Albi's meal: the vine phases draw the corpse on the route; the close-up draws it from the local clip
	if not sim.meal.is_empty() and int(sim.meal["id"]) == id:
		var ph: String = sim.meal["phase"]
		if ph in ["extend", "grip", "drag"]:
			_draw_vine(w, sim.vine_points())
			_corpse(w, b["kind"], String(sim.meal["sock"]), n, cnd)
		return
	for fe: Dictionary in sim.fetches:
		if int(fe["id"]) == id:
			_draw_vine(w, sim.fetch_vine(fe))
	# carried by an ant: the ant draws it (cargo behind the ant)
	for a: Dictionary in sim.ants:
		if int(a["body"]) == id and String(a["state"]) in ["pickup", "carry", "drop"] and (String(a["state"]) != "pickup" or bool(a.get("gripped", false))):
			return
	# the backup mouth / Wide Maw draw their own meal
	if int(sim.backup["body"]) == id:
		return
	for m: Dictionary in sim.maw_meals:
		if int(m["body"]) == id:
			var c: Dictionary = sim.plant_by_id(f, int(m["plant"]))
			var k: float = clampf(float(m["t"]) / float(sim.M["sorting"]["alt_swallow_time"]), 0.0, 1.0)
			var to: Vector2 = sim.native_of(c["pos"]) + Vector2(0, -6) if not c.is_empty() else n
			_corpse(w, b["kind"], String(m["sock"]), (m["from"] as Vector2).lerp(to, k * k), cnd, 1.0 - maxf(0.0, k - 0.7) / 0.3)
			return
	_corpse(w, b["kind"], body_sock(b), n, cnd)


func _draw_icon(w: Node2D, f: Dictionary, b: Dictionary) -> void:
	if not sim.meal.is_empty() and int(sim.meal["id"]) == int(b["id"]) and not String(sim.meal["phase"]) in ["extend", "grip", "drag"]:
		return
	if int(sim.backup["body"]) == int(b["id"]):
		return
	var dest: String = sim.destination(f, b)
	if sim.cond(b) == "spoiled":
		dest = "spoiled"   # Spoiled first
	var key: String = {"feed_albi": "feed_albi", "alternate": "alternate_digestion", "spoiled": "spoiled"}[dest]
	var r: Array = J["icons"]["regions"][key]
	var sock: String = body_sock(b)
	var n: Vector2 = sim.native_of(b["pos"])
	for m: Dictionary in sim.maw_meals:
		if int(m["body"]) == int(b["id"]):
			# the sorted meal keeps its badge while the Wide Maw pulls it in
			var k: float = clampf(float(m["t"]) / float(sim.M["sorting"]["alt_swallow_time"]), 0.0, 1.0)
			if k > 0.6:
				return
			var c: Dictionary = sim.plant_by_id(f, int(m["plant"]))
			key = "spoiled" if String(m["dest"]) == "spoiled" else "alternate_digestion"
			r = J["icons"]["regions"][key]
			sock = String(m["sock"])
			n = (m["from"] as Vector2).lerp(sim.native_of(c["pos"]) + Vector2(0, -6) if not c.is_empty() else n, k * k)
	var lift: float = 0.0
	for a: Dictionary in sim.ants:
		if int(a["body"]) == int(b["id"]) and bool(a.get("gripped", false)):
			lift = _ant_lift(a)
	var pr: Rect2 = sim.prey_rect(b["kind"], sock)
	var top: Vector2 = (n + pr.position).round() + Vector2(round(pr.size.x / 2.0), -lift)
	var anchor: Vector2 = top + Vector2(0, -3)
	w.draw_texture_rect_region(tex["icons"], Rect2(anchor - Vector2(8, 15), Vector2(16, 16)), Rect2(r[0], r[1], r[2], r[3]))


# ---------- ants ----------

func _ant_frame(a: Dictionary) -> Dictionary:
	var st: String = a["state"]
	var fps: float = float(J["ant_load"]["fps"])
	var dirn: String = RtSimMeals.DIRS[int(a["face"])]
	var A: Dictionary = J["ant_load"]["animations"][dirn]
	match st:
		"pickup":
			return A["pickup"][mini(int(float(a["t"]) * fps), 5)]
		"carry":
			return A["carry"][int(float(a["t"]) * fps) % 8]
		"drop":
			return A["drop"][mini(int(float(a["t"]) * fps), 5)]
	return {}


func _ant_lift(a: Dictionary) -> float:
	var fr: Dictionary = _ant_frame(a)
	return float(fr.get("prey_lift_px", 0))


func _draw_ant(w: Node2D, f: Dictionary, a: Dictionary) -> void:
	var p: Vector2 = sim.native_of(a["pos"]).round()
	var fr: Dictionary = _ant_frame(a)
	if fr.is_empty():
		var aw: Dictionary = J["ant_walk"]
		var dn: String = String(RtSimMeals.DIRS[int(a["face"])]).to_lower()
		var frames: Array = aw["animations"]["walk_" + dn]
		var moving: bool = String(a["state"]) in ["to", "home"]
		var r: Array = frames[int(float(a["t"]) * 10.0) % frames.size()] if moving else frames[0]
		w.draw_texture_rect_region(tex["ant_walk"], Rect2(p - Vector2(8, 10), Vector2(16, 16)), Rect2(r[0], r[1], r[2], r[3]))
		return
	var b: Dictionary = sim._body_by_id(f, int(a["body"]))
	if not b.is_empty() and bool(fr["gripping"]) and (String(a["state"]) != "pickup" or bool(a.get("gripped", false))):
		# the cargo: its own sprite at its anchor (gameplay keeps anchor = pivot + grip - prey grip), lifted visually
		_corpse(w, b["kind"], String(a["sock"]), sim.native_of(b["pos"]), sim.cond(b), 1.0, float(fr["prey_lift_px"]))
	var rg: Array = fr["region"]
	w.draw_texture_rect_region(tex["ant_load"], Rect2(p - Vector2(8, 10), Vector2(16, 16)), Rect2(rg[0], rg[1], rg[2], rg[3]))


# ---------- vines, root link, pulses, backup mouth ----------

func _draw_vine(w: Node2D, pts: PackedVector2Array) -> void:
	if pts.size() < 2:
		return
	w.draw_polyline(pts, Color("25301b"), 3.0)
	w.draw_polyline(pts, Color("637a33"), 1.6)
	var hi := PackedVector2Array()
	for q: Vector2 in pts:
		hi.append(q + Vector2(0, -1))
	w.draw_polyline(hi, Color("a0a247"), 1.0)


func _draw_link(w: Node2D) -> void:
	var R: Dictionary = J["root"]["root"]
	var path: PackedVector2Array = sim.link_path()
	var bp: Vector2 = sim.nv(sim.M["link"]["break_native"])
	# the route outside the 64 px splice, then the splice art centred on the break (pivot 32,12)
	var before := PackedVector2Array()
	var after := PackedVector2Array()
	for q: Vector2 in path:
		if q.x <= bp.x - 32.0:
			before.append(q)
		elif q.x >= bp.x + 32.0:
			after.append(q)
	before.append(bp + Vector2(-31, 0))
	after.insert(0, bp + Vector2(31, 0))
	for seg: PackedVector2Array in [before, after]:
		w.draw_polyline(seg, Color("3b2716"), 3.0)
		w.draw_polyline(seg, Color("8a5a2b"), 1.6)
		var hi := PackedVector2Array()
		for q2: Vector2 in seg:
			hi.append(q2 + Vector2(0, -1))
		w.draw_polyline(hi, Color("c08a45"), 1.0)
	var st: String = sim.link["state"]
	var lt: float = float(sim.link["t"])
	var reg: Array
	match st:
		"severing":
			reg = R["regions"]["sever"][mini(int(lt * 1000.0 / float(R["sever_ms_per_pose"])), 7)]
		"cut":
			reg = R["regions"]["sever"][int(R["cut_hold_frame"])]
		"reconnecting":
			reg = R["regions"]["reconnect"][mini(int(lt * 1000.0 / float(R["reconnect_ms_per_pose"])), 7)]
		_:
			reg = R["regions"]["linked"][0]
	w.draw_texture_rect_region(tex["Albi_Root_Link"], Rect2((bp - Vector2(32, 12)).round(), Vector2(64, 24)), Rect2(reg[0], reg[1], reg[2], reg[3]))
	# supply pulses (positions from the sim)
	var P: Dictionary = J["root"]["pulse"]
	for pu: Dictionary in sim.pulses:
		var at: Vector2 = RtSimMeals.path_at(path, float(pu["d"]))
		var k: int = int(float(pu["t"]) * 12.0) % 6
		if String(pu["state"]) == "fizzle":
			k = 6 + mini(1, int(float(pu["t"]) / 0.1))
		var pr: Array = P["regions"]["pulse"][k]
		w.draw_texture_rect_region(tex["Albi_Root_Pulse"], Rect2((at - Vector2(6, 4)).round(), Vector2(12, 9)), Rect2(pr[0], pr[1], pr[2], pr[3]))


func _draw_backup(w: Node2D, f: Dictionary) -> void:
	var B: Dictionary = J["root"]["backup_mouth"]
	var base: Vector2 = sim.nv(sim.M["backup"]["pos_native"])
	var pose: int = 0
	var bk: Dictionary = sim.backup
	if String(bk["state"]) == "eat":
		pose = mini(int(float(bk["t"]) * 1000.0 / float(B["suggested_ms_per_pose"])), 15)
		# stage the prey toward the authored mouth target until the swallow pose
		if pose < int(B["swallow_art_frame"]):
			var b: Dictionary = sim._body_by_id(f, int(bk["body"]))
			var tgt: Vector2 = base - Vector2(22, 30) + sim.nv(B["mouth_target_by_frame"][pose])
			var pr: Rect2 = sim.prey_rect(String(bk["kind"]), String(bk["sock"]))
			var k: float = clampf(float(pose) / 6.0, 0.0, 1.0)
			var anchor_to: Vector2 = tgt - pr.get_center()
			var cnd: String = "fresh" if b.is_empty() else sim.cond(b)
			_corpse(w, bk["kind"], bk["sock"], (bk["from"] as Vector2).lerp(anchor_to, k * k), cnd)
	_shadow(w, base, 30)
	var r: Array = B["regions"]["bite_and_swallow"][pose]
	w.draw_texture_rect_region(tex["Albi_Backup_Mouth_Feed"], Rect2((base - Vector2(22, 30)).round(), Vector2(44, 36)), Rect2(r[0], r[1], r[2], r[3]))


# ---------- Albi: rootvine close-up + reactions ----------

func _cell(w: Node2D, tx: Texture2D, frame: int, at: Vector2, size: Vector2) -> void:
	w.draw_texture_rect_region(tx, Rect2(at, size), Rect2(Vector2(frame % 8, frame / 8) * size, size))


func _draw_albi(w: Node2D, f: Dictionary) -> void:
	var bc := Vector2(80, 56)
	_shadow(w, Vector2(240, 168), 40)
	var m: Dictionary = sim.meal
	var sp: String = "rat"
	if not m.is_empty():
		sp = sim.species_of(String(m["kind"]))
	var ph: String = "" if m.is_empty() else String(m["phase"])
	var rx: Dictionary = _reaction_frame()
	if ph == "local":
		var k: int = int(m["tick"])
		k = clampi(k, 0, 95)
		var body_f: int = k
		var sock: String = m["sock"]
		_cell(w, tex[sp + "_body"], body_f, BODY_ORIGIN, bc)
		_cell(w, tex["%s_%s_rear" % [sp, sock]], k, ROUTE_ORIGIN, Vector2(128, 96))
		_cell(w, tex["%s_%s_prey" % [sp, sock]], k, ROUTE_ORIGIN, Vector2(128, 96))
		if k < 29:
			# frames 0-28 are the floor pose: keep the condition overlay on it until the rootvine moves the prey
			var b: Dictionary = sim._body_by_id(f, int(m["id"]))
			_overlay(w, sp, sock, ROUTE_ORIGIN, "fresh" if b.is_empty() else sim.cond(b))
		_cell(w, tex["%s_%s_front" % [sp, sock]], k, ROUTE_ORIGIN, Vector2(128, 96))
		_cell(w, tex[sp + "_mouth"], body_f, BODY_ORIGIN, bc)
		return
	if not rx.is_empty():
		_cell(w, tex["rat_body"], 0, BODY_ORIGIN, bc)
		var r: Array = rx["region"]
		w.draw_texture_rect_region(tex["react"], Rect2(BODY_ORIGIN + Vector2(41, 5), Vector2(40, 40)), Rect2(r[0], r[1], r[2], r[3]))
		return
	if ph == "chew":
		_cell(w, tex["normal_chew"], clampi(int(m["tick"]), 0, 63), BODY_ORIGIN, bc)
	elif ph == "gulp":
		_cell(w, tex["gulp"], clampi(int(m["tick"]) / 3, 0, 8), BODY_ORIGIN, bc)
	else:
		_cell(w, tex["rat_body"], 0, BODY_ORIGIN, bc)   # idle smile (= reaction frame 0)


## The current reaction cel ({} when none): plays once on its authored timing, then Albi returns to idle.
func _reaction_frame() -> Dictionary:
	if react.is_empty():
		return {}
	var R: Dictionary = J["react"]["reactions"]
	var what: String = react["what"]
	var ms: float = (t - float(react["t0"])) * 1000.0
	if ms < 0.0:
		return {}
	var acc: float = 0.0
	var times: Array = R["timing_ms"][what]
	for i in times.size():
		acc += float(times[i])
		if ms < acc:
			return {"region": R["regions"][what][i], "i": i}
	react = {}
	return {}


func _draw_popups(w: Node2D) -> void:
	var P: Dictionary = J["react"]["popups"]
	for pp: Dictionary in popups.duplicate():
		var age: float = t - float(pp["t0"])
		if age > 1.1:
			popups.erase(pp)
			continue
		if age < 0.0:
			continue
		var r: Array = P["regions"][pp["what"]]
		var at: Vector2 = Vector2(240, 124 - mini(3, int(age * 12.0))) - Vector2(P["anchor_px"][0], P["anchor_px"][1])
		var a: float = 1.0 if age < 0.85 else 1.0 - (age - 0.85) / 0.25
		w.draw_texture_rect_region(tex["popups"], Rect2(at.round(), Vector2(48, 16)), Rect2(r[0], r[1], r[2], r[3]), Color(1, 1, 1, a))
