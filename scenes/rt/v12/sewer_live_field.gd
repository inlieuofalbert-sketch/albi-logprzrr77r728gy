extends "res://scenes/rt/v12/sewer_live_ui.gd"
## 77.101 (Will: "bring back older ui but now incorporate pinwheel"): the Field Notes HUD (77.56 Selected Reference,
## albi_photo_hud) on the live map, with the plant pinwheel kept for Upgrade / Evolve / Graft / Compost.
##   Parchment art: Selected_HUD_Art_480.png, regions + label slots from albi_photo_hud/layout.json (native 480x270,
##   drawn x2 on the 960x540 logical UI). Labels: Roboto Condensed 600 / 700 on an unscaled text layer, shrink-to-fit.
##   Top left  ALBIE hp + bar · next lane wave + timer · plants / ants chip
##   Top       B1 / UPPER SEWER · objective · pause · speed
##   Top right FOOD · rat brood / roach brood / rooms · alert chip (Frenzy, big push, Albi hurt)
##   Card      the selected plant (Sprout Care): portrait, HP / level, G Graft, K Compost
##   Dock      next big push bar · H Find Albi · selected plant · 1 Plant · E Evolve · U Upgrades
## Clicking a plant opens its pinwheel (Upgrade / Evolve / Graft / Compost) and the card.

const HUDP := "res://albi_photo_hud/"
const F_INK := Color("2f2417")
const F_INK_SOFT := Color("5b4a35")
const F_RED := Color("9b3a2a")
const HP_FILL := Color("86b843")
const HP_LOW := Color("c4543a")
const WAVE_FILL := Color("8fbf55")
const PUSH_FILL := Color("8b63c6")

var LY: Dictionary = {}
var f700: FontVariation
var tl: Control
var speed_i := 0
const SPEEDS := [1.0, 2.0, 3.0]
var paused_live := false


func _ready() -> void:
	super._ready()
	LY = JSON.parse_string(FileAccess.get_file_as_string(HUDP + "layout.json"))
	tx["hud"] = load(HUDP + "art/Selected_HUD_Art_480.png")
	f700 = FontVariation.new()
	f700.base_font = fm.base_font
	f700.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	fs.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	tl = Control.new()
	tl.set_anchors_preset(Control.PRESET_FULL_RECT)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.draw.connect(_draw_text_layer)
	ui.get_parent().add_child(tl)


func _process(dt: float) -> void:
	super._process(dt)
	tl.queue_redraw()


# ------------------------------------------------------------------ layout helpers
## Each HUD piece keeps its own anchor on wide / tall screens: Albie panel top-left, floor banner top-centre,
## food receipt top-right, Sprout Care bottom-right, dock bottom-centre (its leather ends go to the screen edges).
func _shift(region: String) -> Vector2:
	var W := LW()
	match region:
		"floor_banner", "bottom_dock":
			return Vector2((W.x - 960.0) * 0.5, (W.y - 540.0) if region == "bottom_dock" else 0.0)
		"receipt_and_upkeep":
			return Vector2(W.x - 960.0, 0.0)
		"sprout_care":
			return Vector2(W.x - 960.0, W.y - 540.0)
	return Vector2.ZERO


func _region_of(nr: Array) -> String:
	var c := Vector2(float(nr[0]) + float(nr[2]) * 0.5, float(nr[1]) + float(nr[3]) * 0.5)
	for k: String in ["sprout_care", "bottom_dock", "floor_banner", "receipt_and_upkeep", "health_and_vine"]:
		var r: Array = LY["regions"][k]["native_rect"]
		if Rect2(r[0], r[1], r[2], r[3]).has_point(c):
			return k
	return "health_and_vine"


func _place(nr: Array, region: String = "") -> Rect2:
	if region == "":
		region = _region_of(nr)
	return Rect2(Vector2(nr[0], nr[1]) * 2.0 + _shift(region), Vector2(nr[2], nr[3]) * 2.0)


func slot(n: String) -> Rect2:
	return _place(LY["label_slots"][n]["native_rect"])


func _region(n: String) -> void:
	var nr: Array = LY["regions"][n]["native_rect"]
	var src := Rect2(nr[0], nr[1], nr[2], nr[3])
	var dst := _place(nr, n)
	if n == "bottom_dock" and LW().x > 960.0:   # paper band across the screen, leather ends at the edges, dock centred
		var W := LW()
		var cap := 8.0
		var plain := Rect2(src.position + Vector2(230, 0), Vector2(6, src.size.y))
		ui.draw_texture_rect_region(tx["hud"], Rect2(Vector2(cap * 2, dst.position.y), Vector2(W.x - cap * 4, dst.size.y)), plain)
		ui.draw_texture_rect_region(tx["hud"], Rect2(Vector2(0, dst.position.y), Vector2(cap * 2, dst.size.y)), Rect2(src.position, Vector2(cap, src.size.y)))
		ui.draw_texture_rect_region(tx["hud"], Rect2(Vector2(W.x - cap * 2, dst.position.y), Vector2(cap * 2, dst.size.y)), Rect2(Vector2(src.end.x - cap, src.position.y), Vector2(cap, src.size.y)))
		var trim := 14.0
		ui.draw_texture_rect_region(tx["hud"], Rect2(dst.position + Vector2(trim * 2, 0), Vector2(dst.size.x - trim * 4, dst.size.y)), Rect2(src.position + Vector2(trim, 0), Vector2(src.size.x - trim * 2, src.size.y)))
		return
	ui.draw_texture_rect_region(tx["hud"], dst, src)


func _fill(n: String, k: float, col: Color) -> void:
	var r := slot(n)
	ui.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), col)


var _texts: Array = []   # [rect (logical), text, size, color, bold, align]


func ftxt(n: String, s: String, size: int = 13, col: Color = F_INK, bold: bool = true, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_texts.append([slot(n), s, size, col, bold, align])


func ftxt_r(r: Rect2, s: String, size: int = 13, col: Color = F_INK, bold: bool = true, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_texts.append([r, s, size, col, bold, align])


func _draw_text_layer() -> void:
	for e: Array in _texts:
		var r: Rect2 = e[0]
		var font: Font = f700 if e[4] else fs
		var size: int = int(e[2]) * int(US)
		var box := r.size * US
		while size > 10 and font.get_string_size(String(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > box.x:
			size -= 1
		var asc := font.get_ascent(size) - font.get_descent(size)
		var pos := Vector2(r.position.x * US, r.position.y * US + (box.y + asc) * 0.5)
		tl.draw_string(font, pos, String(e[1]), e[5], box.x, size, e[3])
	_texts = []


# ------------------------------------------------------------------ the Field Notes HUD (combat view)
func _ui_combat(W: Vector2, quiet: bool = false) -> void:
	for n: String in ["health_and_vine", "floor_banner", "receipt_and_upkeep", "bottom_dock"]:
		_region(n)
		hit.append([_place(LY["regions"][n]["native_rect"], n), "ui"])
	var dk := _place(LY["regions"]["bottom_dock"]["native_rect"], "bottom_dock")
	hit.append([Rect2(0, dk.position.y, W.x, dk.size.y), "ui"])
	var mh := float(P["albi"]["hp"])
	# Albie
	ftxt("albi_health", "ALBIE  %d/%d" % [ceili(hp), int(mh)], 14)
	_fill("health_fill", hp / mh, HP_FILL if hp / mh >= 0.5 else HP_LOW)
	var lane_left := maxf(0.0, lane_next - t)
	ftxt("digestion", "WAVE  %ds" % ceili(lane_left), 11)
	_fill("digestion_fill", 1.0 - lane_left / float(L["waves"]["lane_every"]), WAVE_FILL)
	ftxt("vine_status", "%d PLANTS · %d ANTS" % [_plant_positions().size(), ants.size()], 11)
	# floor
	ftxt("floor_title", "B1 / UPPER SEWER", 15)
	ftxt("floor_objective", _objective().to_upper(), 10, F_INK_SOFT)
	var spd := slot("speed")
	var pz := Rect2(spd.position - Vector2(spd.size.x + 7, 0), spd.size)
	hit.append([pz, "pause"])
	hit.append([spd, "speed"])
	ftxt_r(pz, "▶" if paused_live else "", 12, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	if paused_live:   # cover the printed pause bars with the paper colour, then a play mark
		ui.draw_rect(pz.grow(-5), Color("e9d3a7"))
	ftxt("speed", "x%d" % int(SPEEDS[speed_i]), 12, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	# food + war
	ftxt("morsels", "FOOD  %d" % food, 16)
	var rat: Dictionary = lairs[0] if lairs.size() > 0 else {}
	var roach: Dictionary = lairs[1] if lairs.size() > 1 else {}
	ftxt("sun", "RAT %s" % ("✕" if rat.is_empty() or rat["dead"] else str(int(rat["alive"]))), 10, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	ftxt("dungeon", "ROACH %s" % ("✕" if roach.is_empty() or roach["dead"] else str(int(roach["alive"]))), 10, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	ftxt("plants", "ROOMS %d" % conquered.size(), 10, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	ftxt("upkeep", _alert(), 11, F_RED)
	# dock
	var push_left := maxf(0.0, push_next - t)
	ftxt("mana", "BIG PUSH  %d:%02d" % [int(push_left) / 60, int(push_left) % 60], 12)
	_fill("mana_fill", 1.0 - push_left / float(L["waves"]["push_every"]), PUSH_FILL)
	ftxt("nature_heal_key", "H", 10, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	ftxt("nature_heal", "FIND ALBI", 11)
	hit.append([slot("nature_heal").merge(slot("nature_heal_key")).grow(4), "find"])
	hit.append([_place(LY["regions"]["health_and_vine"]["native_rect"], "health_and_vine"), "albi_wheel"])
	var ss := slot("selected_sprout")
	var shown: Dictionary = sel if _exists(sel) and sel != albi_unit else {}
	_thumb(shown, Rect2(ss.position, Vector2(ss.size.y, ss.size.y)).grow(2))
	ftxt_r(Rect2(ss.position + Vector2(ss.size.y + 6, 0), Vector2(ss.size.x - ss.size.y - 6, ss.size.y)), plabel(shown).to_upper() if not shown.is_empty() else "SPROUT", 12)
	ftxt("plant_key", "1", 10, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	ftxt("plant", "PLANT %d" % int(L["plants"]["sprout"]["cost"]), 12, F_INK if food >= int(L["plants"]["sprout"]["cost"]) else F_RED)
	hit.append([slot("plant").merge(slot("plant_key")).grow(4), "grow"])
	if tool == "sprout":
		ui.draw_rect(slot("plant").merge(slot("plant_key")).grow(5), Color("86591a"), false, 2.0)
	ftxt("evolve", "E  EVOLVE", 12, F_INK if not shown.is_empty() and can_evolve(shown) else F_INK_SOFT)
	hit.append([slot("evolve").grow(4), "dock:evolve"])
	ftxt("upgrades_key", "U", 10, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	ftxt("upgrades", "UPGRADES", 12, F_INK if not shown.is_empty() and not petals_of(shown).is_empty() else F_INK_SOFT)
	hit.append([slot("upgrades").merge(slot("upgrades_key")).grow(4), "dock:upgrade"])
	# Sprout Care card for the selected plant
	if not shown.is_empty():
		_care(shown)
	# placing / grafting hints (above the dock)
	if tool == "sprout":
		_hint("Click a spot on Albi's creep to grow a Sprout  ·  right-click cancels")
	elif grafting and _exists(sel):
		var gs: Dictionary = L["evolution"]["graft_sun"]
		if not (is_night and bool(gs["day_only"])):
			var z := get_canvas_transform().get_scale().x / US
			for sk: Dictionary in M.get("skylights", []):
				var sp := Vector2(sk["pos"][0], sk["pos"][1])
				var at := toui(sp)
				if at.x < -60 or at.y < -60 or at.x > W.x + 60 or at.y > W.y + 60:
					continue
				var col := Color(0.55, 0.85, 0.4, 0.9) if _on_creep(sp, sel) else Color(0.95, 0.75, 0.35, 0.6)
				ui.draw_set_transform(at, 0.0, Vector2(1.0, float(gs["radius"][1]) / float(gs["radius"][0])))
				ui.draw_arc(Vector2.ZERO, float(gs["radius"][0]) * z, 0, TAU, 40, col, 2.0)
				ui.draw_set_transform(Vector2.ZERO)
		ui.draw_dashed_line(toui(ppos(sel)), mouse, Color("e9b25e"), 2.0, 5.0)
		_hint("Graft %s: click a sunlit spot on the creep (%d food)  ·  right-click cancels" % [plabel(sel), int(L["evolution"]["graft_cost"])])


func _alert() -> String:
	for lr: Dictionary in lairs:
		if not lr["dead"] and float(lr.get("frenzy_until", 0.0)) > t:
			return "FRENZY · " + String(lr["label"]).to_upper()
	if hp < float(P["albi"]["hp"]) * 0.5:
		return "ALBIE HURT!"
	if push_next - t < 20.0:
		return "BIG PUSH SOON"
	if is_night:
		return "NIGHT · NO SUN"
	return "WAR · %d BROOD" % (int(lairs[0]["alive"]) + int(lairs[1]["alive"])) if lairs.size() == 2 else "WAR"


func _hint(s: String) -> void:
	var W := LW()
	var dock := _place(LY["regions"]["bottom_dock"]["native_rect"], "bottom_dock")
	var tw: float = fs.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 28
	var r := Rect2(Vector2((W.x - tw) / 2.0, dock.position.y - 40), Vector2(tw, 28))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ead4a8")
	sb.border_color = Color("8a6a3f")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	ui.draw_style_box(sb, r)
	ftxt_r(r.grow_individual(-12, 0, -12, 0), s, 13, F_INK, true, HORIZONTAL_ALIGNMENT_CENTER)


## The plant's picture: its own sprite art, fitted into `r`.
func _thumb(d: Dictionary, r: Rect2) -> void:
	var kind := "sprout" if d.is_empty() else String(d["kind"])
	var tex: Texture2D
	var src: Rect2
	match kind:
		"sprout":
			tex = tx["sprout"]
			src = Rect2(47, 17, 29, 26)
		"nursery":
			tex = load("res://art/plant_concepts_v1/ant_nursery_gameplay_test.png")
			src = Rect2(Vector2.ZERO, tex.get_size())
		"needle":
			tex = load("res://art/needle_cactus_8d_v1/needle_cactus_8d.png")
			src = Rect2(0, 6 * 36, 40, 36)
		_:
			tex = load("res://art/sprout_forms_v1/%s.png" % kind)
			src = Rect2(Vector2.ZERO, tex.get_size())
	var k := minf(r.size.x / src.size.x, r.size.y / src.size.y)
	var sz := src.size * k
	ui.draw_texture_rect_region(tex, Rect2(r.position + (r.size - sz) * 0.5, sz), src)


func _care(d: Dictionary) -> void:
	_region("sprout_care")
	var card := _place(LY["regions"]["sprout_care"]["native_rect"], "sprout_care")
	hit.append([card, "ui"])
	ftxt("care_title", "%s  ·  LV %d" % [plabel(d).to_upper(), unit_level(d)], 15)
	_thumb(d, slot("sprout_portrait").grow(-1))
	ftxt("care_due", "HP %d/%d%s" % [ceili(float(d["hp"])), int(d["max_hp"]), "  ·  CREEP" if d["kind"] == "sprout" or d.has("creep_r") else ""], 12)
	var gok := food >= int(L["evolution"]["graft_cost"]) and not (is_night and bool(L["evolution"]["graft_sun"]["day_only"]))
	ftxt("move", "G  GRAFT %d" % int(L["evolution"]["graft_cost"]), 12, F_INK if gok else F_INK_SOFT)
	hit.append([slot("move").grow_individual(6, 34, 6, 6), "act:graft"])
	ftxt("compost", "K  COMPOST +%d" % int(float(d.get("spent", 0)) * float(L["evolution"]["refund"])), 12)
	hit.append([slot("compost").grow_individual(6, 34, 6, 6), "act:compost"])


func _draw_ui() -> void:
	super._draw_ui()
	# re-style the toast as a paper slip (the base drew nothing over the dock area)


# ------------------------------------------------------------------ actions + keys
func _do(a: String) -> void:
	match a:
		"pause":
			paused_live = not paused_live
			Engine.time_scale = 0.0 if paused_live else float(SPEEDS[speed_i])
		"speed":
			speed_i = (speed_i + 1) % SPEEDS.size()
			if not paused_live:
				Engine.time_scale = float(SPEEDS[speed_i])
		"find":
			cam_target = heart + Vector2(0, -12)
		"albi_wheel":
			cam_target = heart + Vector2(0, -12)
			sel = albi_unit
			mode = "upgrade"
			sel_petal = 0
		"dock:evolve", "dock:upgrade":
			if not _exists(sel):
				_say("Click a plant first, then %s" % ("Evolve" if a == "dock:evolve" else "Upgrades"))
				return
			super._do("act:" + a.substr(5))
		_:
			super._do(a)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and not over and not won:
		match e.keycode:
			KEY_E:
				_do("dock:evolve")
				return
			KEY_U:
				if not _exists(sel):
					_do("albi_wheel")
				else:
					_do("dock:upgrade")
				return
			KEY_G:
				if _exists(sel):
					_do("act:graft")
				else:
					super._unhandled_input(e)   # no plant selected: G still opens / closes the gates
				return
			KEY_K:
				if _exists(sel):
					_do("act:compost")
				return
			KEY_H:
				_do("find")
				return
			KEY_SPACE:
				_do("pause")
				return
	super._unhandled_input(e)
