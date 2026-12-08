extends "res://scenes/rt/v12/sewer_live.gd"
## 77.99 live-map UI in the B1F style (Will's ivy mockups, the Unit Pinwheel kit, Roboto Condensed 500/600).
##   Combat: Albi panel, floor + objective, Food, the Rat King vs Roach Queen war panel, and "Grow Sprout" (key 1).
##   The player only grows Sprouts. Click any plant -> its pinwheel: Upgrade / Evolve / Graft / Compost.
##     Upgrade -> the six-petal Unit Pinwheel + side panel (per-plant ranks, data/map/sewer_live.json "pinwheel")
##     Evolve  -> Evolution boards (Sprout -> Needle / Thorn / Seed / Ant Nursery; Needle -> Thorn / Seed)
##     Graft   -> click a new creep spot (paid move);  Compost -> refund half of what the plant cost.
## The UI draws at a 960x540 logical size scaled 2x onto the 1920x1080 canvas, so the B1F layouts carry over 1:1.

const PWK := "res://art/ui_pinwheel_v1/"
const IVY := "res://art/ui_ivy_v1/"
const FONT := "res://albi_photo_hud/fonts/RobotoCondensed-Variable.ttf"
const C_PANEL := Color("1d2b24")
const C_PANEL_HI := Color("263a2f")
const C_EDGE := Color("0c1512")
const C_RIM := Color("6f7f4f")
const C_TEXT := Color("e8edd6")
const C_DIM := Color("aab89c")
const C_GOLD := Color("e9b25e")
const C_LEAF := Color("b7d27f")
const C_BAD := Color("e08b78")
const US := 2.0                 # logical -> canvas px
const PETAL_R := 66.0
const ACTIONS := [["upgrade", "Upgrade", "up"], ["evolve", "Evolve", "evolve"], ["graft", "Graft", "seed"], ["compost", "Compost", "maw"]]

var mode := "combat"            # combat | pinwheel | upgrade | evolve
var sel: Dictionary = {}
var sel_petal := 0
var hover_petal := -1
var hover_act := -1
var evo_pick := 0
var grafting := false
var ui: Control
var fm: FontVariation
var fs: FontVariation
var PWJ: Dictionary = {}
var tx: Dictionary = {}
var hit: Array = []
var mouse := Vector2(-99, -99)
var note := ""
var note_t := -9.0
var ui_down := false
var pressed := {}


func _ready() -> void:
	super._ready()
	hud.visible = false
	banner.visible = false
	var base: FontFile = load(FONT)
	fm = FontVariation.new()
	fm.base_font = base
	fm.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
	fs = FontVariation.new()
	fs.base_font = base
	fs.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	PWJ = JSON.parse_string(FileAccess.get_file_as_string(PWK + "pinwheel_regions.json"))
	tx["pw"] = load(PWK + "pinwheel_atlas.png")
	tx["ivy_tl"] = load(IVY + "ivy_top_left.png")
	tx["ivy_br"] = load(IVY + "ivy_bottom_right.png")
	tx["sprout"] = load("res://art/cactus_sprout_v1/stage1_sleep/atlas.png")
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ui.scale = Vector2(US, US)
	ui.draw.connect(_draw_ui)
	layer.add_child(ui)
	if OS.get_environment("LIVE_UI") != "":
		_ui_test(OS.get_environment("LIVE_UI"))


func _say(msg: String) -> void:
	super._say(msg)
	note = msg
	note_t = t


func _process(dt: float) -> void:
	super._process(dt)
	if mode != "combat" and not _exists(sel):
		mode = "combat"
		grafting = false
	if grafting and not _exists(sel):
		grafting = false
	ui.queue_redraw()


func _exists(d: Dictionary) -> bool:
	return not d.is_empty() and (sprouts.has(d) or defenders.has(d) or nurseries.has(d) or d == albi_unit)


func LW() -> Vector2:
	return get_viewport().get_visible_rect().size / US


## world position -> logical UI px
func toui(p: Vector2) -> Vector2:
	return (get_canvas_transform() * p) / US


func ppos(d: Dictionary) -> Vector2:
	return (d["holder"] as Node2D).position if d.has("holder") else d["pos"]


func plabel(d: Dictionary) -> String:
	return String(L["plants"][String(d["kind"])]["label"])


# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		mouse = (e as InputEventMouse).position / US
	if e is InputEventKey and e.pressed and not e.echo and not over and not won:
		match e.keycode:
			KEY_1:
				_do("grow")
				return
			KEY_2, KEY_3, KEY_4, KEY_5:
				return
			KEY_ESCAPE:
				_do("back")
				return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		var act := _hit_at(mouse)
		if mb.pressed and act != "":
			ui_down = true
			return
		if not mb.pressed and ui_down:
			ui_down = false
			if act != "":
				_do(act)
			return
		if mb.pressed and mode in ["upgrade", "evolve"]:
			return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and (e as InputEventMouseButton).pressed:
		grafting = false
		if mode != "combat":
			mode = "combat"
	super._unhandled_input(e)


func _hit_at(p: Vector2) -> String:
	for i in range(hit.size() - 1, -1, -1):
		if (hit[i][0] as Rect2).has_point(p):
			return String(hit[i][1])
	return ""


func _click(p: Vector2) -> void:
	if grafting:
		var why := graft(sel, p)
		if why != "":
			_say(why)
		else:
			_say("%s grafted to its new spot" % plabel(sel))
			grafting = false
		return
	if tool == "sprout":
		var why2 := place("sprout", p)
		if why2 != "":
			_say(why2)
		return
	if p.distance_to(heart + Vector2(0, -14)) < 28.0:   # Albi: his own pinwheel
		sel = albi_unit
		mode = "upgrade"
		sel_petal = 0
		tool = ""
		return
	var best: Dictionary = {}
	var bd := 20.0
	for list: Array in [sprouts, defenders, nurseries]:
		for d: Dictionary in list:
			var dd: float = ppos(d).distance_to(p + Vector2(0, 6))
			if dd < bd:
				bd = dd
				best = d
	if best.is_empty():
		mode = "combat"
		sel = {}
		return
	sel = best
	mode = "pinwheel"
	tool = ""


func _do(a: String) -> void:
	if a == "ui" or a == "":
		return
	match a:
		"grow":
			tool = "" if tool == "sprout" else "sprout"
			grafting = false
			mode = "combat"
			if tool != "":
				_say("Grow Sprout (%d food): click on creep" % int(L["plants"]["sprout"]["cost"]))
		"back":
			if grafting:
				grafting = false
			elif sel == albi_unit:
				mode = "combat"
				sel = {}
			elif mode == "upgrade" or mode == "evolve":
				mode = "pinwheel"
			elif mode == "pinwheel":
				mode = "combat"
			else:
				tool = ""
		"close":
			mode = "combat"
			if sel == albi_unit:
				sel = {}
		"act:upgrade":
			if petals_of(sel).is_empty():
				_say("%s has no upgrades yet" % plabel(sel))
			else:
				mode = "upgrade"
				sel_petal = 0
		"act:evolve":
			if can_evolve(sel):
				mode = "evolve"
				evo_pick = 0
				var bs := evo_boards(sel)
				for i in bs.size():
					if not bs[i]["current"] and (L["evolution"][sel["kind"]] as Array).has(bs[i]["id"]):
						evo_pick = i
						break
			else:
				_say("%s is a final form" % plabel(sel))
		"act:graft":
			grafting = true
			mode = "combat"
			_say("Graft %s into sunlight on the creep (%d food)  ·  right-click cancels" % [plabel(sel), int(L["evolution"]["graft_cost"])])
		"act:compost":
			var name := plabel(sel)
			var back := compost(sel)
			mode = "combat"
			_say("%s composted: +%d food" % [name, back])
		"upgrade":
			var ids := petals_of(sel)
			if sel_petal < ids.size():
				var why := buy_petal(sel, String(ids[sel_petal]["id"]))
				if why != "":
					_say(why)
				pressed[sel_petal] = t
		"evolve_confirm":
			var into: String = evo_boards(sel)[evo_pick]["id"]
			var nm := String(L["plants"][into]["label"])
			var why2 := evolve(sel, into)
			if why2 != "":
				_say(why2)
			else:
				_say("Evolved into a %s!" % nm)
				mode = "combat"
		_:
			if a.begins_with("petal:"):
				sel_petal = int(a.substr(6))
				pressed[sel_petal] = t
			elif a.begins_with("evo"):
				evo_pick = int(a.substr(3))


# ------------------------------------------------------------------ drawing helpers (B1F style)
func box(r: Rect2, fill: Color = C_PANEL, rim: Color = C_RIM, radius: int = 6) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = rim
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	ui.draw_style_box(sb, r)
	var inner := StyleBoxFlat.new()
	inner.draw_center = false
	inner.border_color = Color(rim.r, rim.g, rim.b, 0.35)
	inner.set_border_width_all(2)
	inner.set_corner_radius_all(maxi(0, radius - 2))
	ui.draw_style_box(inner, r.grow(-3))


func txt(p: Vector2, s: String, size: int, col: Color = C_TEXT, bold: bool = false, align := HORIZONTAL_ALIGNMENT_LEFT, w: float = -1) -> void:
	var font: Font = fs if bold else fm
	var q: Vector2 = p
	if w < 0.0 and align != HORIZONTAL_ALIGNMENT_LEFT:
		var sw: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		q.x -= sw * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
		align = HORIZONTAL_ALIGNMENT_LEFT
	elif w > 0.0:
		while size > 10 and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
			size -= 1
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			q.x -= w * 0.5
	ui.draw_string_outline(font, q, s, align, w, size, 4, Color(0.03, 0.06, 0.05, 0.85))
	ui.draw_string(font, q, s, align, w, size, col)


func button(r: Rect2, label: String, action: String, key := "", primary := false, enabled := true, icon := "") -> void:
	hit.append([r, action])
	var hov: bool = r.has_point(mouse)
	var fill: Color = (Color("9fbe6d") if hov else Color("8dab5d")) if primary else (C_PANEL_HI if hov else C_PANEL)
	if not enabled:
		fill = Color("2a3430")
	box(r, fill, C_LEAF if hov and enabled else C_RIM, 8)
	var tc: Color = Color("132017") if primary and enabled else (C_TEXT if enabled else Color("7d8a7a"))
	var x0: float = r.position.x + 12
	if icon != "":
		_icon(icon, Vector2(r.position.x + 9, r.position.y + (r.size.y - 22) / 2.0), 1.4, Color(1, 1, 1) if enabled else Color(0.6, 0.6, 0.6))
		x0 += 26
	txt(Vector2(x0, r.position.y + r.size.y / 2.0 + 6), label, 17, tc, true)
	if key != "":
		txt(Vector2(r.end.x - 20, r.position.y + 12), key, 10, Color(tc.r, tc.g, tc.b, 0.75), true)


func _reg(name: String) -> Rect2:
	var r: Array = PWJ[name] if PWJ.has(name) else PWJ["petals"][name]
	return Rect2(r[0], r[1], r[2], r[3])


func _icon_rect(name: String) -> Rect2:
	var rows: Array = PWJ["icons"]
	for ry in rows.size():
		var cx: int = (rows[ry] as Array).find(name)
		if cx >= 0:
			return Rect2(Vector2(PWJ["icon_origin"][0], PWJ["icon_origin"][1]) + Vector2(cx * float(PWJ["icon_step"][0]), ry * float(PWJ["icon_step"][1])), Vector2(32, 32))
	return Rect2()


func _icon(name: String, at: Vector2, scale: float = 1.0, mod: Color = Color.WHITE) -> void:
	var src := _icon_rect(name)
	if src.has_area():
		ui.draw_texture_rect_region(tx["pw"], Rect2(at, Vector2(32, 32) * scale * 0.5), src, mod)


func _ubar(r: Rect2, k: float, col: Color) -> void:
	ui.draw_rect(r, Color(0.05, 0.08, 0.07))
	ui.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * clampf(k, 0.0, 1.0), r.size.y - 2)), col)


func _nine(r: Rect2) -> void:
	var src := _reg("tooltip")
	var m: float = float(PWJ["tooltip_margin"])
	var k := 2.0
	var xs := [src.position.x, src.position.x + m, src.end.x - m, src.end.x]
	var ys2 := [src.position.y, src.position.y + m, src.end.y - m, src.end.y]
	var dx := [r.position.x, r.position.x + m * k, r.end.x - m * k, r.end.x]
	var dy := [r.position.y, r.position.y + m * k, r.end.y - m * k, r.end.y]
	for iy in 3:
		for ix in 3:
			ui.draw_texture_rect_region(tx["pw"], Rect2(Vector2(dx[ix], dy[iy]), Vector2(dx[ix + 1] - dx[ix], dy[iy + 1] - dy[iy])),
					Rect2(Vector2(xs[ix], ys2[iy]), Vector2(xs[ix + 1] - xs[ix], ys2[iy + 1] - ys2[iy])))


func _tip(near: Vector2, lines: Array) -> void:
	var W := LW()
	var w: float = 0.0
	for l: Array in lines:
		w = maxf(w, (fs if l[3] else fm).get_string_size(String(l[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(l[1])).x)
	var size := Vector2(w + 28, 14 + 20 * lines.size())
	var pos: Vector2 = near - size * 0.5
	pos.x = clampf(pos.x, 6, W.x - size.x - 6)
	pos.y = clampf(pos.y, 52, W.y - size.y - 6)
	_nine(Rect2(pos.round(), size))
	var y: float = pos.y + 24
	for l2: Array in lines:
		txt(Vector2(pos.x + 14, y), String(l2[0]), int(l2[1]), l2[2], bool(l2[3]))
		y += 20


func _round_btn(at: Vector2, icon: String, action: String) -> void:
	var nr := _reg("button")
	var r := Rect2((at - nr.size * 0.75).round(), nr.size * 1.5)
	hit.append([r, action])
	ui.draw_texture_rect_region(tx["pw"], r, _reg("button_hover") if r.has_point(mouse) else nr)
	_icon(icon, r.get_center() - Vector2(8, 10), 1.0)


## One leaf petal pointing outward from `centre` at angle `ang`; returns its hit rect.
func _leaf(centre: Vector2, ang: float, state: String, icon: String, prog: float, gold: bool, hov: bool, press: bool) -> Vector2:
	var dir := Vector2(cos(ang), sin(ang))
	var at: Vector2 = centre + dir * (PETAL_R + (4.0 if hov else 0.0) - (2.0 if press else 0.0))
	var reg := _reg(state)
	var size: Vector2 = reg.size * 0.8
	ui.draw_set_transform(at, ang + PI / 2.0, Vector2.ONE)
	ui.draw_texture_rect_region(tx["pw"], Rect2(-size * 0.5, size), reg, Color(1.15, 1.15, 1.1) if hov and state != "locked" else Color.WHITE)
	if prog >= 0.0:
		var tr := _reg("arc_track")
		var fr := _reg("arc_fill")
		var asz: Vector2 = tr.size * 0.8
		var ao := Vector2(-asz.x * 0.5, -size.y * 0.5 - asz.y * 0.55)
		ui.draw_texture_rect_region(tx["pw"], Rect2(ao, asz), tr)
		if prog > 0.0:
			var cols: int = maxi(1, int(round(fr.size.x * prog)))
			ui.draw_texture_rect_region(tx["pw"], Rect2(ao, Vector2(asz.x * cols / fr.size.x, asz.y)), Rect2(fr.position, Vector2(cols, fr.size.y)), C_GOLD if gold else Color.WHITE)
	ui.draw_set_transform(Vector2.ZERO)
	_icon(icon, (at - Vector2(12, 12)).round(), 1.5, Color(1, 1, 1) if state != "locked" else Color(0.85, 0.85, 0.8))
	return at


func _ring_at(d: Dictionary) -> Vector2:
	var W := LW()
	var c: Vector2 = toui(ppos(d) + Vector2(0, -10))
	var reach := PETAL_R + 60.0
	return Vector2(clampf(c.x, reach, W.x - reach), clampf(c.y, reach + 40, W.y - reach))


# ------------------------------------------------------------------ views
func _draw_ui() -> void:
	hit = []
	var W := LW()
	match mode:
		"combat":
			_ui_combat(W)
		"pinwheel":
			_ui_combat(W, true)
			_ui_actions(W)
		"upgrade":
			_ui_upgrade(W)
		"evolve":
			_ui_evolve(W)
	if note != "":
		var a: float = clampf(3.0 - (t - note_t), 0.0, 1.0)
		if a > 0.0:
			var tw: float = fm.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28
			var r := Rect2(Vector2((W.x - tw) / 2.0, W.y - 112), Vector2(tw, 30))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.06, 0.1, 0.08, 0.85 * a)
			sb.set_corner_radius_all(6)
			ui.draw_style_box(sb, r)
			txt(r.position + Vector2(14, 21), note, 15, Color(C_TEXT.r, C_TEXT.g, C_TEXT.b, a))


func _objective() -> String:
	if lairs.size() == 2 and not lairs[0]["dead"] and not lairs[1]["dead"]:
		var a: float = side_score(lairs[0]) - side_score(lairs[1])
		var war := "the war is even"
		if a > float(L["bosses"]["lead_threshold"]):
			war = "the rats are winning"
		elif a < -float(L["bosses"]["lead_threshold"]):
			war = "the roaches are winning"
		return "Rooms %d / %d  ·  %s" % [conquered.size(), M["rooms"].size() - 1, war]
	return "Rooms %d / %d" % [conquered.size(), M["rooms"].size() - 1]


func _ui_combat(W: Vector2, quiet: bool = false) -> void:
	# Albi
	var r := Rect2(16, 10, 232, 56)
	hit.append([r, "ui"])
	box(r)
	ui.draw_texture_rect_region(tx["pw"], Rect2(24, 17, 22, 22), _icon_rect("heal"))
	txt(Vector2(50, 36), "Albi", 22, C_TEXT, true)
	var mh := float(P["albi"]["hp"])
	txt(Vector2(232, 34), "%d/%d" % [ceili(hp), int(mh)], 16, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_ubar(Rect2(30, 46, 200, 7), hp / mh, Color("a6cf6a"))
	txt(Vector2(22, 84), "Rooted at the heart", 14, C_DIM)
	# floor + objective
	var r2 := Rect2(W.x / 2.0 - 136, 14, 272, 42)
	hit.append([r2, "ui"])
	box(r2)
	txt(Vector2(W.x / 2.0, 42), "B1  /  Upper Sewer", 21, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	txt(Vector2(W.x / 2.0, 80), _objective(), 15, C_TEXT, false, HORIZONTAL_ALIGNMENT_CENTER)
	# food
	var r3 := Rect2(W.x - 252, 10, 236, 56)
	hit.append([r3, "ui"])
	box(r3)
	ui.draw_texture_rect_region(tx["pw"], Rect2(r3.position + Vector2(10, 18), Vector2(24, 24)), _icon_rect("seed"))
	txt(r3.position + Vector2(40, 18), "FOOD", 11, C_DIM, true)
	txt(r3.position + Vector2(40, 44), str(food), 24, C_GOLD, true)
	txt(Vector2(r3.end.x - 12, r3.position.y + 44), "%d plants  ·  %d ants" % [_plant_positions().size(), ants.size()], 13, C_DIM, false, HORIZONTAL_ALIGNMENT_RIGHT)
	# the war
	var r4 := Rect2(W.x - 252, 96, 236, 98)
	hit.append([r4, "ui"])
	box(r4, Color(C_PANEL.r, C_PANEL.g, C_PANEL.b, 0.92))
	txt(r4.position + Vector2(12, 20), "THE WAR", 11, C_DIM, true)
	for i in lairs.size():
		var lr: Dictionary = lairs[i]
		var y: float = r4.position.y + 30 + i * 32
		var fz: bool = float(lr.get("frenzy_until", 0.0)) > t
		txt(Vector2(r4.position.x + 12, y + 12), String(lr["label"]), 15, C_BAD if fz else C_TEXT, true)
		if lr["dead"]:
			txt(Vector2(r4.end.x - 12, y + 12), "slain", 14, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		txt(Vector2(r4.end.x - 12, y + 12), ("FRENZY  " if fz else "") + "%d brood" % int(lr["alive"]), 13, C_BAD if fz else C_DIM, true, HORIZONTAL_ALIGNMENT_RIGHT)
		_ubar(Rect2(r4.position.x + 12, y + 17, 150, 5), float(lr["hp"]) / float(lr["max_hp"]), Color("c4584a"))
		_ubar(Rect2(r4.position.x + 168, y + 17, 56, 5), float(lr.get("mana", 0.0)) / float(L["bosses"]["mana_max"]), Color("c98bd6"))
	if quiet:
		return
	# grow sprout
	var gr := Rect2(28, W.y - 70, 220, 40)
	button(gr, "Grow Sprout · %d" % int(L["plants"]["sprout"]["cost"]), "grow", "1", true, food >= int(L["plants"]["sprout"]["cost"]), "evolve")
	if tool == "sprout":
		ui.draw_rect(gr.grow(3), C_GOLD, false, 2)
		txt(Vector2(W.x / 2.0, W.y - 128), "Click a spot on Albi's creep to grow a Sprout  ·  right-click cancels", 15, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	elif grafting and _exists(sel):
		# sunlit pools: green where they touch creep (graftable), gold where they don't
		var gs: Dictionary = L["evolution"]["graft_sun"]
		if not (is_night and bool(gs["day_only"])):
			var z := get_canvas_transform().get_scale().x / US
			for sk: Dictionary in M.get("skylights", []):
				var sp := Vector2(sk["pos"][0], sk["pos"][1])
				var at := toui(sp)
				if at.x < -60 or at.y < -60 or at.x > W.x + 60 or at.y > W.y + 60:
					continue
				var ok2 := _on_creep(sp, sel)
				var col := Color(C_LEAF.r, C_LEAF.g, C_LEAF.b, 0.9) if ok2 else Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.6)
				ui.draw_set_transform(at, 0.0, Vector2(1.0, float(gs["radius"][1]) / float(gs["radius"][0])))
				ui.draw_arc(Vector2.ZERO, float(gs["radius"][0]) * z, 0, TAU, 40, col, 2.0)
				ui.draw_set_transform(Vector2.ZERO)
		ui.draw_dashed_line(toui(ppos(sel)), mouse, C_GOLD, 2.0, 5.0)
		var ok := why_not_graft(sel, get_global_mouse_position()) == ""
		ui.draw_arc(mouse, 8, 0, TAU, 20, C_LEAF if ok else C_BAD, 2.0)
		txt(Vector2(W.x / 2.0, W.y - 128), "Graft %s: click a sunlit spot on the creep (%d food)  ·  right-click cancels" % [plabel(sel), int(L["evolution"]["graft_cost"])], 15, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		txt(Vector2(W.x - 18, W.y - 38), "Click a plant for its pinwheel  ·  drag / WASD pan  ·  wheel zoom  ·  Space: Albi", 13, C_DIM, false, HORIZONTAL_ALIGNMENT_RIGHT)


## The plant's pinwheel: Upgrade / Evolve / Graft / Compost around it.
func _ui_actions(W: Vector2) -> void:
	var d := sel
	ui.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.04, 0.03, 0.25))
	var anchor := toui(ppos(d))
	var rr := _reg("ring")
	ui.draw_texture_rect_region(tx["pw"], Rect2((anchor - rr.size * 0.5).round(), rr.size), rr)
	var c := _ring_at(d)
	if c.distance_to(anchor) > 30.0:
		ui.draw_dashed_line(anchor, c, Color(C_LEAF.r, C_LEAF.g, C_LEAF.b, 0.6), 2.0, 5.0)
	hover_act = -1
	for i in ACTIONS.size():
		var ang: float = -PI / 2.0 + TAU * i / ACTIONS.size()
		var pc: Vector2 = c + Vector2(cos(ang), sin(ang)) * PETAL_R
		var hr := Rect2(pc - Vector2(24, 24), Vector2(48, 48))
		hit.append([hr, "act:" + String(ACTIONS[i][0])])
		if hr.has_point(mouse):
			hover_act = i
	for i2 in ACTIONS.size():
		var ang2: float = -PI / 2.0 + TAU * i2 / ACTIONS.size()
		var en := _act_ok(String(ACTIONS[i2][0]))
		var st := "normal" if en else "locked"
		if i2 == hover_act and en:
			st = "hover"
		var at := _leaf(c, ang2, st, String(ACTIONS[i2][2]) if en else "padlock", -1.0, false, i2 == hover_act, false)
		var lab_at: Vector2 = at + Vector2(cos(ang2), sin(ang2)) * 34.0
		txt(lab_at + Vector2(0, 5), String(ACTIONS[i2][1]), 14, C_TEXT if en else C_DIM, true, HORIZONTAL_ALIGNMENT_CENTER)
	# name badge in the middle
	var br := _reg("badge")
	ui.draw_texture_rect_region(tx["pw"], Rect2((c - br.size).round(), br.size * 2.0), br)
	txt(c + Vector2(0, 6), str(unit_level(d)), 15, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	txt(c + Vector2(0, -PETAL_R - 60), "%s  ·  %d/%d HP" % [plabel(d), ceili(float(d["hp"])), int(d["max_hp"])], 17, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_round_btn(c + Vector2(cos(deg_to_rad(320)), sin(deg_to_rad(320))) * (PETAL_R + 58.0), "close", "close")
	if hover_act >= 0:
		var k := String(ACTIONS[hover_act][0])
		var ang3: float = -PI / 2.0 + TAU * hover_act / ACTIONS.size()
		_tip(c + Vector2(cos(ang3), sin(ang3)) * (PETAL_R + 110.0), _act_tip(k))


func _act_ok(k: String) -> bool:
	match k:
		"upgrade":
			return not petals_of(sel).is_empty()
		"evolve":
			return can_evolve(sel)
		"graft":
			return food >= int(L["evolution"]["graft_cost"]) and not (is_night and bool(L["evolution"]["graft_sun"]["day_only"]))
	return true


func _act_tip(k: String) -> Array:
	match k:
		"upgrade":
			if petals_of(sel).is_empty():
				return [["Upgrade", 17, C_TEXT, true], ["No upgrades for this plant yet", 14, C_DIM, false]]
			return [["Upgrade", 17, C_TEXT, true], ["Six upgrade petals on this plant", 14, C_DIM, false]]
		"evolve":
			if not can_evolve(sel):
				return [["Evolve", 17, C_TEXT, true], ["Final form", 14, C_BAD, true]]
			var names: Array = (L["evolution"][sel["kind"]] as Array).map(func(x): return String(L["plants"][x]["label"]))
			return [["Evolve", 17, C_TEXT, true], ["Into " + ", ".join(names), 14, C_DIM, false]]
		"graft":
			return [["Graft", 17, C_TEXT, true], ["Move it to a sunlit spot on the creep", 14, C_DIM, false],
				["Sunlight = a daylight pool under a street grate" if not is_night else "No sunlight at night", 14, C_DIM if not is_night else C_BAD, false],
				["Cost %d food" % int(L["evolution"]["graft_cost"]), 14, C_GOLD if _act_ok("graft") else C_BAD, true]]
	return [["Compost", 17, C_TEXT, true], ["Remove it and get back %d food" % int(float(sel.get("spent", 0)) * float(L["evolution"]["refund"])), 14, C_GOLD, true]]


## Upgrade: the six-petal Unit Pinwheel + side panel (B1F 77.88 layout).
func _ui_upgrade(W: Vector2) -> void:
	var d := sel
	ui.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.04, 0.03, 0.28))
	button(Rect2(16, 12, 150, 34), "Back", "back", "ESC")
	var ids := petals_of(d)
	var anchor := toui(ppos(d))
	var right: bool = anchor.x < W.x * 0.6
	var panel := Rect2(Vector2(W.x - 196 if right else 12, 126), Vector2(184, 300))
	var c := _ring_at(d)
	if right:
		c.x = minf(c.x, panel.position.x - PETAL_R - 50)
	else:
		c.x = maxf(c.x, panel.end.x + PETAL_R + 50)
	var rr := _reg("ring")
	ui.draw_texture_rect_region(tx["pw"], Rect2((anchor - rr.size * 0.5).round(), rr.size), rr)
	if c.distance_to(anchor) > 30.0:
		ui.draw_dashed_line(anchor, c, Color(C_LEAF.r, C_LEAF.g, C_LEAF.b, 0.6), 2.0, 5.0)
	hover_petal = -1
	for i in 6:
		var ang: float = -PI / 2.0 + TAU * i / 6.0
		var pc: Vector2 = c + Vector2(cos(ang), sin(ang)) * PETAL_R
		var hr := Rect2(pc - Vector2(22, 22), Vector2(44, 44))
		hit.append([hr, "petal:%d" % i])
		if hr.has_point(mouse):
			hover_petal = i
	for i2 in mini(6, ids.size()):
		var ang2: float = -PI / 2.0 + TAU * i2 / 6.0
		var id := String(ids[i2]["id"])
		var st := petal_state(d, id)
		var state := "normal"
		if st["kind"] == "locked":
			state = "locked"
		elif st["kind"] == "max":
			state = "maxed"
		var press: bool = pressed.has(i2) and t - float(pressed[i2]) < 0.12
		if state == "normal" and press:
			state = "pressed"
		elif state == "normal" and (i2 == hover_petal or i2 == sel_petal):
			state = "hover"
		var prog: float = 1.0 if st["kind"] == "max" else float(st["rank"]) / maxf(1.0, float(st["max"]))
		_leaf(c, ang2, state, "padlock" if st["kind"] == "locked" else String(ids[i2]["icon"]), prog, st["kind"] == "max", i2 == hover_petal, press)
	var br := _reg("badge")
	ui.draw_texture_rect_region(tx["pw"], Rect2((c + Vector2(14, 10) - br.size).round(), br.size * 2.0), br)
	txt(c + Vector2(14, 16), str(unit_level(d)), 15, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_round_btn(c + Vector2(PETAL_R + 64.0, 0), "close", "close")
	# side panel
	hit.append([panel, "ui"])
	box(panel)
	txt(panel.position + Vector2(14, 34), plabel(d), 22, C_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 74)
	txt(Vector2(panel.end.x - 14, panel.position.y + 32), "LV %d" % unit_level(d), 14, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT)
	ui.draw_line(panel.position + Vector2(12, 46), Vector2(panel.end.x - 12, panel.position.y + 46), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.6), 2)
	var i3: int = hover_petal if hover_petal >= 0 else sel_petal
	var y: float = panel.position.y + 58
	if i3 < ids.size():
		var pd: Dictionary = ids[i3]
		var st2 := petal_state(d, String(pd["id"]))
		_icon("padlock" if st2["kind"] == "locked" else String(pd["icon"]), Vector2(panel.position.x + 12, y + 2), 1.0)
		txt(Vector2(panel.position.x + 36, y + 18), String(pd["label"]), 19, C_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 46)
		txt(Vector2(panel.position.x + 36, y + 40), "Rank %d/%d" % [int(st2["rank"]), int(st2["max"])], 15, C_GOLD, true)
		var desc := String(pd["description"])
		if st2["kind"] == "locked":
			desc = String(st2["why"])
		elif st2["kind"] == "max":
			desc = "Maxed: " + String(st2["now"])
		txt(Vector2(panel.position.x + 14, y + 66), desc, 14, C_BAD if st2["kind"] == "locked" else C_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 24)
		if String(st2["next"]) != "":
			txt(Vector2(panel.position.x + 14, y + 86), "%s → %s" % [String(st2["now"]), String(st2["next"])], 14, C_TEXT, false, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 24)
		var en: bool = st2["kind"] == "ok"
		var lab := "Upgrade · %d" % int(st2["cost"])
		if st2["kind"] == "max":
			lab = "Maxed"
		elif st2["kind"] == "locked":
			lab = "Locked"
		button(Rect2(panel.position.x + 10, y + 100, panel.size.x - 20, 36), lab, "upgrade" if en else "ui", "", en, en, "up")
		if st2["kind"] == "unaffordable":
			txt(Vector2(panel.position.x + 14, y + 156), String(st2["why"]), 14, C_BAD, true)
	txt(Vector2(panel.position.x + 14, panel.end.y - 20), "%d / %d HP" % [ceili(float(d["hp"])), int(d["max_hp"])], 14, C_DIM)
	if hover_petal >= 0 and hover_petal < ids.size():
		var pd2: Dictionary = ids[hover_petal]
		var st3 := petal_state(d, String(pd2["id"]))
		var lines: Array = [[String(pd2["label"]), 17, C_TEXT, true], ["Rank %d / %d" % [int(st3["rank"]), int(st3["max"])], 14, C_GOLD, true]]
		match String(st3["kind"]):
			"locked":
				lines.append([String(st3["why"]), 14, C_BAD, true])
			"max":
				lines.append(["Maxed  ·  %s" % String(st3["now"]), 14, C_GOLD, false])
			_:
				lines.append(["%s  →  %s" % [String(st3["now"]), String(st3["next"])], 14, C_TEXT, false])
				lines.append(["Cost %d food%s" % [int(st3["cost"]), "" if st3["kind"] == "ok" else "  ·  " + String(st3["why"])], 14, C_GOLD if st3["kind"] == "ok" else C_BAD, true])
		var ang4: float = -PI / 2.0 + TAU * hover_petal / 6.0
		_tip(c + Vector2(cos(ang4), sin(ang4)) * (PETAL_R + 96.0), lines)


## Evolution: the Sprout above the branch boards (ivy corners), the chosen one glows gold, Evolve confirms.
func _ui_evolve(W: Vector2) -> void:
	var d := sel
	ui.draw_rect(Rect2(Vector2.ZERO, W), Color(0.05, 0.08, 0.07, 0.8))
	button(Rect2(16, 12, 112, 34), "Back", "back", "ESC")
	txt(Vector2(150, 40), "Evolve " + plabel(d), 26, C_TEXT, true)
	txt(Vector2(W.x - 20, 38), "CHOOSE A BRANCH", 14, C_DIM, true, HORIZONTAL_ALIGNMENT_RIGHT)
	ui.draw_line(Vector2(16, 56), Vector2(W.x - 16, 56), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.5), 2)
	var boards := evo_boards(d)
	var n := boards.size()
	var gap := 8.0
	var bw: float = minf(220.0, (W.x - 40.0 - gap * (n - 1)) / n)
	var x0: float = (W.x - (bw * n + gap * (n - 1))) / 2.0
	var by := 182.0
	var root := Vector2(W.x / 2.0, 150)
	ui.draw_texture_rect_region(tx["sprout"], Rect2(root - Vector2(40, 56), Vector2(80, 56)), Rect2(0, 0, 80, 56))
	for i in n:
		var top := Vector2(x0 + i * (bw + gap) + bw / 2.0, by)
		var chosen := i == evo_pick
		var pts := PackedVector2Array()
		for k in 13:
			var u: float = k / 12.0
			pts.append(Vector2(lerpf(root.x, top.x, u), lerpf(root.y, top.y, u * u)))
		ui.draw_polyline(pts, Color("101a14"), 7.0)
		ui.draw_polyline(pts, C_GOLD if chosen else Color("5d6e43"), 4.0)
	for i2 in n:
		_board(boards[i2], Rect2(x0 + i2 * (bw + gap), by, bw, 214), i2 == evo_pick, i2)
	var b: Dictionary = boards[evo_pick]
	var en: bool = String(b["why"]) == ""
	button(Rect2(W.x / 2.0 - 130, by + 236, 260, 40), "Evolve into " + String(b["label"]), "evolve_confirm", "", true, en, "evolve")
	if not en:
		txt(Vector2(W.x / 2.0, by + 300), String(b["why"]), 15, C_BAD, true, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		txt(Vector2(W.x / 2.0, by + 300), "Choosing a branch spends nothing; Evolve confirms (%s)." % String(b["cost"]), 14, C_DIM, false, HORIZONTAL_ALIGNMENT_CENTER)


func _board(b: Dictionary, r: Rect2, chosen: bool, i: int) -> void:
	hit.append([r, "evo%d" % i])
	var avail: bool = String(b["why"]) == ""
	var hov: bool = r.has_point(mouse)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("3d5a3e") if chosen else (Color("344a35") if avail or b["current"] else Color("2b3a2e"))
	sb.border_color = C_GOLD if chosen else (Color("aeb678") if hov else Color("101a19"))
	sb.set_border_width_all(4 if chosen else 2)
	sb.set_corner_radius_all(10)
	ui.draw_style_box(sb, r)
	var ivy_mod := Color(1.15, 1.1, 0.85) if chosen else Color.WHITE
	var s := minf(1.0, r.size.x / 220.0)
	ui.draw_texture_rect(tx["ivy_tl"], Rect2(r.position, Vector2(48, 40) * 2.0 * s), false, ivy_mod)
	ui.draw_texture_rect(tx["ivy_br"], Rect2(r.end - Vector2(52, 41) * 2.0 * s, Vector2(52, 41) * 2.0 * s), false, ivy_mod)
	var mid: float = r.position.x + r.size.x / 2.0
	var icon := "ant" if b["id"] == "nursery" else String(b["id"])
	_icon(icon, Vector2(mid - 32, r.position.y + 18), 4.0, Color.WHITE if avail or b["current"] else Color(0.7, 0.7, 0.7))
	txt(Vector2(mid, r.position.y + 122), String(b["label"]), 26, C_LEAF if chosen else C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16)
	txt(Vector2(mid, r.position.y + 150), String(b["role"]), 15, C_TEXT, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 20)
	txt(Vector2(mid, r.position.y + 176), String(b["cost"]), 16, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	if not avail:
		txt(Vector2(mid, r.position.y + 198), String(b["why"]), 13, C_DIM if b["current"] else C_BAD, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 20)


# ------------------------------------------------------------------ LIVE_UI=<view>: set up a view for a screenshot
func _ui_test(v: String) -> void:
	food = 60
	var p := heart + Vector2(70, 30)
	place("sprout", p)
	sprouts[-1]["t"] = 99.0
	sel = sprouts[-1]
	match v:
		"pinwheel":
			mode = "pinwheel"
			mouse = toui(ppos(sel) + Vector2(0, -10)) + Vector2(0, -PETAL_R)
		"upgrade":
			sel["ranks"] = {"s_reach": 4, "s_hardy": 2}
			mode = "upgrade"
			sel_petal = 0
		"evolve":
			mode = "evolve"
			evo_pick = 0
		"needle":
			evolve(sel, "needle")
			sel = defenders[-1]
			sel["ranks"] = {"p_range": 6, "p_barbs": 3}
			mode = "upgrade"
			mouse = Vector2(-99, -99)
		"combat":
			tool = "sprout"
		"feed":   # two bodies near Albi for the rootvines + one live rat for the bite
			sel = {}
			for k2 in [["rat", Vector2(-90, 30)], ["roach", Vector2(80, 50)]]:
				var mm := _make_mob(String(k2[0]), heart + (k2[1] as Vector2), 1, -1, [])
				_kill_mob(mm)
		"albi":
			sel = albi_unit
			albi_unit["ranks"] = {"a_bite": 6, "a_hide": 2}
			_apply_albi()
			mode = "upgrade"
			sel_petal = 0
		"graft":
			grafting = true
			mode = "combat"
			for k in 3:
				place("sprout", heart + Vector2(-60 - k * 40, -60))
				sprouts[-1]["t"] = 99.0
			mouse = toui(Vector2(M["skylights"][0]["pos"][0], M["skylights"][0]["pos"][1]))
			if OS.get_environment("LIVE_LOG") == "1":
				print("graft check: plain creep -> '%s'" % why_not_graft(sel, heart + Vector2(40, 50)))
				print("graft check: sunlit pool on creep -> '%s'" % why_not_graft(sel, Vector2(3216, 1580)))
				set_time(true)
				print("graft check: same pool at night -> '%s'" % why_not_graft(sel, Vector2(3216, 1580)))
				set_time(false)
