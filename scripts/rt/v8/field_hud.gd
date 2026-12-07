class_name FieldHud
extends PaperHud
## 77.56 Selected Reference HUD + Field Notebook (catalog 77.56).
##
## Art: albi_photo_hud (Selected_HUD_Art) and albi_field_notebook (Field_Notebook_Plate). Both masters are 16:9
## canvases; they are box-downsampled once to the 480 x 270 native grid (Selected_HUD_Art_480.png,
## Field_Notebook_Plate_480.png) and drawn 1:1 with nearest filtering from native AtlasTextures (atlas_native/*.tres,
## regions = layout.json native_rect). The native SubViewports are shown at exact integer scale (x2 at 960 x 540,
## x4 at 1920 x 1080).
##
## Text: every live label is Roboto Condensed (the pack's variable font at wght 600 labels / 700 headings) drawn in a
## 4x text layer (1920 x 1080) on top of its native art layer, positioned by native slot x 4, so labels stay legible
## instead of being blown up from 9 px. Labels shrink to fit their slot (down to 72 %) before they ellipsize;
## `clipped_labels()` reports any that still do (tests).
##
## Layers, bottom to top: HUD art (proot) > HUD text > notebook art (dim + plate + controls) > notebook text.
## Commands, compost confirmation, evolve / buy calls and key routing are the PaperHud ones (same sim APIs).

const HUDP := "res://albi_photo_hud/"
const BOOKP := "res://albi_field_notebook/"
const TS := 4  # text layer scale
const F_INK := Color("2f2417")
const F_INK_SOFT := Color("5b4a35")
const LEAF := Color("365f28")
const F_RED := Color("9b3a2a")
const GOLDC := Color("86591a")
const FADE := Color("8c8270")
const HP_FILL := Color("86b843")
const HP_LOW := Color("c4543a")
const DIG_FILL := Color("8fbf55")
const MANA_FILL := Color("8b63c6")
const UPG_ROWS := 4

var L: Dictionary = {}  # slot name -> native Rect2 (layout.json label_slots + regions)
var f600: FontVariation
var f700: FontVariation
var htxt_sv: SubViewport
var htxt: Control
var htxt_view: TextureRect
var bk_sv: SubViewport
var bk: Control
var bk_view: TextureRect
var btxt_sv: SubViewport
var btxt: Control
var btxt_view: TextureRect

var w: Dictionary = {}  # HUD labels
var fills: Dictionary = {}  # name -> {rect: ColorRect, w: float}
var hb: Dictionary = {}  # HUD buttons
var care_root: TextureRect
var care_txt: Control
var care_pic: Control
var dock_pic: Control
var pause_patch: Panel
var floor_btn_nodes: Array = []  # [{btn, lbl}]
var dig_max: float = 0.0
# 77.66 unit (micro) upgrades: a Sprout Care paper pop-up above the care card for the selected plant
const MICRO_RECT := Rect2(291, 79, 179, 74)
const MICRO_ROWS := 3
var micro_root: TextureRect
var micro_txt: Control
var micro_rows: Array = []  # [{bg, btn, name, rank, next, blbl, id}]
var micro_open: bool = true  # Esc closes it; selecting a plant opens it again
var micro_armed: String = ""  # "<plant id>:<upgrade id>" waiting for the confirm tap
var scopes: Dictionary = {}  # macro upgrade id -> who it affects
# 77.67 progression pilot (only when the sim is RtSimPilot): bulk-buy amount shared by the notebook and the pop-up
const BULKS: Array = [1, 5, 10, -1]
var bulk_n: int = 1
var pilot_merged: bool = false

# notebook
var prev_paused: bool = false
## 77.62 (Will: "when in menu, game should still be running in background"): the arena keeps running, dimmed, while
## the notebook is open. Clicks and keys still belong to the book; the player's own pause / speed are left as they were.
const BOOK_PAUSES: bool = false
var prev_speed: float = 1.0
var book_on: bool = false
var bw: Dictionary = {}  # book widgets
var evo_rows: Array = []
var upg_cats: Array = []  # plant group chips
var upg_subs: Array = []  # sub-pages of the selected group (Albie: Hunt / Hold / Feed)
var groups: Array = []  # data/rt_upgrade_groups_v8.json groups
var lists: Dictionary = {}  # list name -> [upgrade ids]
var upg_rows: Array = []
var upg_scroll: int = 0
## 77.64 touch: the list only jumps to the picked row when the pick itself moved (open, arrows), never after a
## scroll, so the wheel, a finger drag and the ▲▼ buttons can all page past the pick.
var upg_snap: bool = true
var touch_ui: bool = false  # a touchscreen is present (or RT_TOUCH=1): hints say tap, a cancel strip shows
var drag: Dictionary = {}  # finger / mouse drag on the upgrade list: {start, scroll0, active}
const UPG_LIST := Rect2(58, 121, 171, 104)  # the four rows, book coords
const UPG_ROW_H := 26.0
const DRAG_START := 4.0  # book px (16 screen px at 1080p) before a press becomes a scroll
var evo_page_root: Control
var evo_page_txt: Control
var upg_page_root: Control
var upg_page_txt: Control
var book_sig: String = ""


# ======================= build =======================

func _build_paper() -> void:
	_load_field()
	touch_ui = DisplayServer.is_touchscreen_available() or OS.has_environment("RT_TOUCH")
	var layer: Node = view.get_parent()
	# HUD text layer above the HUD art (pview was added by PaperHud._build)
	var ht: Array = _text_layer(layer)
	htxt_sv = ht[0]
	htxt = ht[1]
	htxt_view = ht[2]
	# notebook: native art layer + its text layer, above everything else
	bk_sv = SubViewport.new()
	bk_sv.size = Vector2i(480, 270)
	bk_sv.transparent_bg = true
	bk_sv.disable_3d = true
	bk_sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	bk_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bk_sv.snap_2d_transforms_to_pixel = true
	bk_sv.snap_2d_vertices_to_pixel = true
	layer.add_child(bk_sv)
	bk = Control.new()
	bk.size = Vector2(480, 270)
	bk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bk_sv.add_child(bk)
	bk_view = TextureRect.new()
	bk_view.texture = bk_sv.get_texture()
	bk_view.size = Vector2(1920, 1080)
	bk_view.stretch_mode = TextureRect.STRETCH_SCALE
	bk_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bk_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bk_view)
	var bt: Array = _text_layer(layer)
	btxt_sv = bt[0]
	btxt = bt[1]
	btxt_view = bt[2]
	_build_hud()
	_build_book()
	_set_book_visible(false)


func _load_field() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HUDP + "layout.json"))
	for k: String in data["regions"]:
		var r: Array = data["regions"][k]["native_rect"]
		L[k] = Rect2(r[0], r[1], r[2], r[3])
	for k2: String in data["label_slots"]:
		var r2: Array = data["label_slots"][k2]["native_rect"]
		L[k2] = Rect2(r2[0], r2[1], r2[2], r2[3])
	var gd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rt_upgrade_groups_v8.json"))
	groups = gd["groups"]
	lists = gd["lists"]
	scopes = gd.get("scope", {})
	upg_tab = "Hunt"
	var base: FontFile = load(HUDP + "fonts/RobotoCondensed-Variable.ttf")
	# 77.64: Roboto has no arrows / triangles; desktop borrowed them from system fonts, the web build has none.
	# A tiny DejaVu subset (arrows, ▲▼, ✓✕) fills in everywhere.
	var sym: FontFile = load(HUDP + "fonts/DejaVuSansCondensed-Bold-arrows.ttf")
	if sym != null and not (sym in base.fallbacks):
		base.fallbacks = base.fallbacks + [sym]
	f600 = FontVariation.new()
	f600.base_font = base
	f600.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	f700 = FontVariation.new()
	f700.base_font = base
	f700.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}


func _text_layer(layer: Node) -> Array:
	var sv := SubViewport.new()
	sv.size = Vector2i(480 * TS, 270 * TS)
	sv.transparent_bg = true
	sv.disable_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_disable_input = true
	layer.add_child(sv)
	var r := Control.new()
	r.size = Vector2(480 * TS, 270 * TS)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(r)
	var v := TextureRect.new()
	v.texture = sv.get_texture()
	v.size = Vector2(1920, 1080)
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(v)
	return [sv, r, v]


# ---------- small builders ----------

func art(parent: Control, region: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(HUDP + "atlas_native/%s.tres" % region)
	tr.position = L[region].position
	tr.size = L[region].size
	tr.stretch_mode = TextureRect.STRETCH_KEEP
	tr.mouse_filter = Control.MOUSE_FILTER_STOP  # clicks on HUD art never reach the arena
	parent.add_child(tr)
	return tr


## A live label in a 4x text layer, placed by its native rect. size_px is the native font size.
func tl(parent: Control, r: Rect2, size_px: float, bold: bool = false, col: Color = F_INK, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.position = (r.position * TS).round()
	l.size = (r.size * TS).round()
	l.add_theme_font_override("font", f700 if bold else f600)
	l.add_theme_font_size_override("font_size", roundi(size_px * TS))
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", -roundi(size_px * TS * 0.18))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	else:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.set_meta("fs", roundi(size_px * TS))
	l.set_meta("wrap", wrap)
	parent.add_child(l)
	return l


## Set a label's text and shrink it (down to 72 %) until it fits its slot; remember if it still overflows.
func st(l: Label, text: String, col: Variant = null) -> void:
	if col != null:
		l.add_theme_color_override("font_color", col)
	if l.text == text and l.has_meta("fit_for") and String(l.get_meta("fit_for")) == text:
		return
	l.text = text
	var f: Font = l.get_theme_font("font")
	var base: int = int(l.get_meta("fs"))
	var fs: int = base
	var minfs: int = int(base * 0.72)
	var wrap: bool = bool(l.get_meta("wrap"))
	while fs > minfs and not _fits(f, text, fs, l.size, wrap):
		fs -= 2
	l.add_theme_font_size_override("font_size", fs)
	l.set_meta("over", not _fits(f, text, fs, l.size, wrap))
	l.set_meta("fit_for", text)


func _fits(f: Font, text: String, fs: int, box: Vector2, wrap: bool) -> bool:
	if text == "":
		return true
	if wrap:
		return f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, box.x, fs).y <= box.y + 2.0
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= box.x


## Every visible label (HUD and book) that still overflows its slot after shrinking.
func clipped_labels() -> Array:
	var out: Array = []
	for root2: Control in [htxt, btxt]:
		for l: Node in root2.find_children("*", "Label", true, false):
			var lb: Label = l
			if lb.is_visible_in_tree() and lb.text != "" and bool(lb.get_meta("over", false)):
				out.append(lb.text)
	return out


func flat(fill: Color, border: Color = Color(0, 0, 0, 0), bw2: int = 0, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(bw2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = false
	return sb


## A native, text-less button (its label lives in the text layer). Hover shows a soft ink edge.
func nb(parent: Control, r: Rect2, cb: Callable) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", flat(Color(1, 1, 1, 0.10), Color(0.18, 0.14, 0.09, 0.55), 1, 3))
	b.add_theme_stylebox_override("pressed", flat(Color(0.18, 0.14, 0.09, 0.15), Color(0.18, 0.14, 0.09, 0.7), 1, 3))
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func skin(b: Button, normal: StyleBox) -> void:
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("disabled", normal)


func fill_bar(parent: Control, r: Rect2, col: Color) -> Dictionary:
	var c := ColorRect.new()
	c.position = r.position
	c.size = r.size
	c.color = col
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var hl := ColorRect.new()
	hl.position = Vector2(0, 0)
	hl.size = Vector2(r.size.x, 1)
	hl.color = Color(1, 1, 1, 0.28)
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(hl)
	return {"rect": c, "w": r.size.x, "hl": hl}


func set_fill(b: Dictionary, frac: float, col: Variant = null) -> void:
	var cr: ColorRect = b["rect"]
	cr.size.x = roundf(float(b["w"]) * clampf(frac, 0.0, 1.0))
	(b["hl"] as ColorRect).size.x = cr.size.x
	if col != null:
		cr.color = col


## A box that draws a texture (a plant's live sprite frame) centered on its opaque pixels, at the largest integer
## scale up to `max_scale` that fits; crops (top-anchored) when even 1x is larger than the box.
func sprite_box(parent: Control, r: Rect2, max_scale: int, head: bool = false) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("max", max_scale)
	c.set_meta("head", head)
	c.draw.connect(func() -> void: _draw_sprite_box(c))
	parent.add_child(c)
	return c


var _used_cache: Dictionary = {}


func _used_rect(t2: Texture2D) -> Rect2i:
	var key: String = str(t2.get_rid()) + (str((t2 as AtlasTexture).region) if t2 is AtlasTexture else "")
	if not _used_cache.has(key):
		var img: Image = t2.get_image()
		if img == null:
			_used_cache[key] = Rect2i(0, 0, t2.get_width(), t2.get_height())
		else:
			if img.is_compressed():
				img.decompress()
			var u: Rect2i = img.get_used_rect()
			_used_cache[key] = u if u.size.x > 0 else Rect2i(0, 0, t2.get_width(), t2.get_height())
	return _used_cache[key]


func _draw_sprite_box(c: Control) -> void:
	var t2: Texture2D = c.get_meta("tex") if c.has_meta("tex") else null
	if t2 == null:
		return
	var u: Rect2i = _used_rect(t2)
	var sc: int = 1
	for k in range(int(c.get_meta("max")), 0, -1):
		if u.size.x * k <= c.size.x and u.size.y * k <= c.size.y:
			sc = k
			break
	var dst_size: Vector2 = Vector2(u.size) * sc
	var off: Vector2 = ((c.size - dst_size) / 2.0).floor()
	if bool(c.get_meta("head")) or dst_size.y > c.size.y:
		off.y = 0.0 if dst_size.y > c.size.y else off.y
	c.draw_texture_rect_region(t2, Rect2(off, dst_size), Rect2(u), c.get_meta("mod", Color.WHITE))


func set_sprite(c: Control, t2: Texture2D, mod: Color = Color.WHITE) -> void:
	var cur: Variant = c.get_meta("tex") if c.has_meta("tex") else null
	if cur != t2 or c.get_meta("mod", Color.WHITE) != mod:
		c.set_meta("tex", t2)
		c.set_meta("mod", mod)
		c.queue_redraw()


## The live sprite frame of a plant (or of a form it could become), from the game's own plant renderer.
func plant_tex(c: Dictionary, species: String = "") -> Array:
	if c.is_empty():
		return [null, Color.WHITE]
	var probe: Dictionary = c
	if species != "" and species != String(c["species"]):
		probe = {"id": c["id"], "species": species, "grow": 1.0, "graft": {}, "pos": c["pos"], "hp": 1.0, "max_hp": 1.0}
	var d: Dictionary = game._plant_sprite(probe, {"pos": probe["pos"], "end": "only"})
	var mod: Color = d.get("mod", Color.WHITE)
	mod.a = 1.0
	return [d.get("tex"), mod]


# ---------- HUD ----------

func _build_hud() -> void:
	# art, in the selected reference's placement
	for reg: String in ["health_and_vine", "floor_banner", "receipt_and_upkeep", "bottom_dock"]:
		art(proot, reg)
	care_root = art(proot, "sprout_care")
	# meter fills (native, over the baked wells)
	fills["hp"] = fill_bar(proot, L["health_fill"], HP_FILL)
	fills["dig"] = fill_bar(proot, L["digestion_fill"], DIG_FILL)
	fills["mana"] = fill_bar(proot, L["mana_fill"], MANA_FILL)
	# labels
	w["hp"] = tl(htxt, L["albi_health"], 10.5, true)
	w["dig"] = tl(htxt, L["digestion"].grow_individual(0, 1, 2, 1), 7.5, true, F_INK_SOFT)
	w["vine"] = tl(htxt, L["vine_status"].grow_individual(0, 1, 2, 1), 8, true)
	w["floor"] = tl(htxt, L["floor_title"].grow_individual(0, 1, 18, 1), 11, true)
	w["obj"] = tl(htxt, L["floor_objective"].grow_individual(0, 0, 8, 0), 7.5, true, F_INK_SOFT)
	w["speed"] = tl(htxt, L["speed"], 8, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["morsels"] = tl(htxt, L["morsels"], 12.5, true)
	w["sun"] = tl(htxt, L["sun"], 7, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["dungeon"] = tl(htxt, L["dungeon"], 7, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["plants"] = tl(htxt, L["plants"], 7, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["upkeep"] = tl(htxt, L["upkeep"].grow_individual(0, 0, 14, 0), 8.5, true)
	w["toast"] = tl(htxt, Rect2(140, 46, 210, 11), 8.5, true, Color("fff3d6"), HORIZONTAL_ALIGNMENT_CENTER)
	(w["toast"] as Label).add_theme_constant_override("outline_size", 12)
	(w["toast"] as Label).add_theme_color_override("font_outline_color", Color("1d1710"))
	# pause / speed (buttons over the baked wells)
	hb["pause"] = nb(proot, Rect2(297, 16, 17, 17), func() -> void: _toggle_pause())
	pause_patch = Panel.new()
	pause_patch.position = Vector2(299, 18)
	pause_patch.size = Vector2(13, 13)
	pause_patch.add_theme_stylebox_override("panel", flat(Color("f1d8a6"), Color("2f2417"), 1, 2))
	pause_patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	proot.add_child(pause_patch)
	var play := TextureRect.new()
	play.texture = t("resume")
	play.position = Vector2(-2, -2)
	play.size = Vector2(16, 16)
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_patch.add_child(play)
	hb["speed"] = nb(proot, Rect2(317, 16, 17, 17), func() -> void: _cycle_speed())
	hb["cancel"] = nb(proot, Rect2(140, 45, 210, 13), func() -> void: cancel_aim("tap"))
	(hb["cancel"] as Button).visible = false
	# floor actions (stability check, descend, garden, water) under the banner
	for i in 2:
		var r: Rect2 = Rect2(150 + i * 96, 59, 92, 12)
		var b: Button = nb(proot, r, func() -> void: _floor_btn(i))
		skin(b, flat(Color("f3e1b9"), Color("6b5136"), 1, 3))
		var lbl: Label = tl(htxt, r, 7.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
		floor_btn_nodes.append({"btn": b, "lbl": lbl})
	# Sprout Care card
	care_txt = Control.new()
	care_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	care_txt.size = Vector2(1920, 1080)
	htxt.add_child(care_txt)
	care_pic = sprite_box(proot, L["sprout_portrait"], 1, true)
	w["care_title"] = tl(care_txt, L["care_title"].grow_individual(0, 0, 14, 0), 10.5, true)
	w["care_due"] = tl(care_txt, L["care_due"], 8.5, true)
	w["care_hp"] = tl(care_txt, Rect2(296, 213, 46, 9), 7, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	hb["move"] = nb(proot, Rect2(345, 200, 50, 32), func() -> void: press_move())
	hb["compost"] = nb(proot, Rect2(400, 200, 60, 32), func() -> void: press_compost())
	w["move"] = tl(care_txt, L["move"].grow_individual(4, 1, 4, 1), 8, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["compost"] = tl(care_txt, L["compost"].grow_individual(4, 1, 4, 1), 8, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_build_micro()
	# bottom dock
	w["mana"] = tl(htxt, L["mana"].grow_individual(0, 1, 4, 0), 8.5, true)
	w["heal_key"] = tl(htxt, L["nature_heal_key"].grow_individual(1, 1, 1, 1), 7.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["heal"] = tl(htxt, L["nature_heal"].grow_individual(0, 0, 2, 0), 8, true)
	hb["heal"] = nb(proot, Rect2(111, 243, 73, 22), func() -> void: press_heal())
	dock_pic = sprite_box(proot, Rect2(188, 243, 20, 22), 1, true)
	w["sel"] = tl(htxt, Rect2(209, 244, 70, 21), 8.5, true)
	w["plant_key"] = tl(htxt, L["plant_key"].grow_individual(1, 1, 1, 1), 7.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["plant"] = tl(htxt, L["plant"].grow_individual(0, 0, 3, 0), 8.5, true)
	hb["plant"] = nb(proot, Rect2(283, 243, 59, 22), func() -> void: press_plant())
	w["evolve"] = tl(htxt, Rect2(347, 246, 49, 17), 8.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	hb["evolve"] = nb(proot, Rect2(345, 244, 53, 20), func() -> void: _dock_book("evolve"))
	w["upg_key"] = tl(htxt, L["upgrades_key"].grow_individual(1, 1, 1, 1), 7.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	w["upgrades"] = tl(htxt, L["upgrades"].grow_individual(0, 0, 2, 0), 8.5, true)
	hb["upgrades"] = nb(proot, Rect2(404, 243, 70, 22), func() -> void: _dock_book("upgrades"))
	st(w["heal_key"], "H")
	st(w["plant_key"], "1")
	st(w["upg_key"], "U")


## 77.66: the unit-upgrade pop-up. Paper built from the Sprout Care card's own border and stitching
## (albi_photo_hud/art/unit_upgrade_panel.png); fixed inside the 480x270 frame so it never leaves the viewport;
## STOP filter so a click on it never reaches the arena.
func _build_micro() -> void:
	micro_root = TextureRect.new()
	micro_root.texture = load(HUDP + "art/unit_upgrade_panel.png")
	micro_root.position = MICRO_RECT.position
	micro_root.size = MICRO_RECT.size
	micro_root.stretch_mode = TextureRect.STRETCH_KEEP
	micro_root.mouse_filter = Control.MOUSE_FILTER_STOP
	proot.add_child(micro_root)
	micro_txt = Control.new()
	micro_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	micro_txt.size = Vector2(1920, 1080)
	htxt.add_child(micro_txt)
	var o: Vector2 = MICRO_RECT.position
	w["mu_title"] = tl(micro_txt, Rect2(o + Vector2(8, 4), Vector2(112, 10)), 8, true)
	w["mu_head"] = tl(micro_txt, Rect2(o + Vector2(118, 4), Vector2(54, 10)), 6, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	w["mu_empty"] = tl(micro_txt, Rect2(o + Vector2(9, 19), Vector2(161, 46)), 7, false, F_INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, true)
	st(w["mu_head"], "UNIT UPGRADES")
	hb["mu_bulk"] = nb(proot, Rect2(o + Vector2(130, 3), Vector2(43, 11)), func() -> void: _cycle_bulk())
	(hb["mu_bulk"] as Button).visible = false
	for i in MICRO_ROWS:
		var rr := Rect2(o + Vector2(5, 16 + i * 18), Vector2(169, 17))
		var bg := Panel.new()
		bg.position = rr.position - MICRO_RECT.position
		bg.size = rr.size
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_theme_stylebox_override("panel", flat(Color(1, 0.97, 0.88, 0.4), Color("7c6a4e"), 1, 3))
		micro_root.add_child(bg)
		var br := Rect2(rr.position + Vector2(122, 1), Vector2(46, 15))
		var ii: int = i
		var b: Button = nb(proot, br, func() -> void: _micro_press(ii))
		var bl: Label = tl(micro_txt, br.grow_individual(-1, 0, -1, 0), 6.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER, true)
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		micro_rows.append({
			"bg": bg, "btn": b, "blbl": bl, "id": "",
			"name": tl(micro_txt, Rect2(rr.position + Vector2(3, 0.5), Vector2(92, 8.5)), 7, true),
			"rank": tl(micro_txt, Rect2(rr.position + Vector2(94, 0.5), Vector2(26, 8.5)), 6.5, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_RIGHT),
			"next": tl(micro_txt, Rect2(rr.position + Vector2(3, 8.5), Vector2(117, 8)), 6, false, F_INK_SOFT),
		})


func is_pilot() -> bool:
	return s7() != null and s7().has_method("buy_micro_bulk")


func bulk_label() -> String:
	return "BUY ×%d" % bulk_n if bulk_n > 0 else "BUY MAX"


func _cycle_bulk() -> void:
	bulk_n = BULKS[(BULKS.find(bulk_n) + 1) % BULKS.size()]
	micro_armed = ""
	paper_log.append({"what": "bulk", "n": bulk_n})
	book_sig = ""
	upg_sig = ""
	refresh()


## Pilot notebook rows (Hunter's Focus, Root Network) join their lists once, with their scope lines.
func _pilot_merge() -> void:
	if pilot_merged or not is_pilot():
		return
	pilot_merged = true
	var pl: Dictionary = s7().pilot_lists()
	for l: String in pl:
		if lists.has(l):
			for id: String in pl[l]:
				if not (id in (lists[l] as Array)):
					(lists[l] as Array).append(id)
				scopes[id] = s7().pilot_scope(id)


func _show_micro(on: bool) -> void:
	micro_root.visible = on
	micro_txt.visible = on
	(hb["mu_bulk"] as Button).visible = on and is_pilot()
	for row: Dictionary in micro_rows:
		(row["btn"] as Button).visible = on and String(row["id"]) != ""


func micro_visible() -> bool:
	return micro_root != null and micro_root.visible


func _refresh_micro(s: RtSim7, c: Dictionary) -> void:
	var form: String = String(s.cfg["plants"][c["species"]].get("label", c["species"]))
	var pilot: bool = is_pilot()
	var pk: Array = s.parked(c) if pilot else []
	st(w["mu_title"], "%s · %s%s" % [String(c["name"]).to_upper(), form, (" · %d parked" % pk.size()) if not pk.is_empty() else ""])
	st(w["mu_head"], bulk_label() if pilot else "UNIT UPGRADES", F_INK if pilot else F_INK_SOFT)
	var ids: Array = s.micro_ids(c)
	(w["mu_empty"] as Label).visible = ids.is_empty()
	st(w["mu_empty"], "No unit upgrades approved for the %s yet. (Waiting on design.)" % form if ids.is_empty() else "")
	for i in MICRO_ROWS:
		var row: Dictionary = micro_rows[i]
		var on: bool = i < ids.size()
		row["id"] = String(ids[i]) if on else ""
		for k: String in ["bg", "btn", "name", "rank", "next", "blbl"]:
			(row[k] as CanvasItem).visible = on
		if not on:
			continue
		var id: String = ids[i]
		var d: Dictionary = s.micro_def(id)
		var stt: Dictionary = s.micro_state(c, id)
		var kind: String = stt["kind"]
		var key: String = "%d:%s" % [int(c["id"]), id]
		if micro_armed == key and kind != "ok" and not kind.begins_with("confirm"):
			micro_armed = ""
		var armed: bool = micro_armed == key
		var prov: bool = String(d.get("status", "")) == "placeholder"
		var path: bool = pilot and s.is_path(id)
		var conf: bool = kind.begins_with("confirm")
		st(row["name"], String(d["label"]) + ("  ·  primary" if path and String(s.path_state(c, String(s.path_def(id)["family"])).get("primary", "")) == id else ""), F_INK if kind in ["ok", "unaffordable", "max"] or conf else FADE)
		st(row["rank"], "R%d/%d" % [int(stt["rank"]), int(stt["max"])])
		var change: String = "%s (max)" % stt["now"]
		if kind != "max":
			var sp: Array = _split_effect(String(stt["now"]), String(stt["next"]))
			change = ("%s %s → %s" % sp).strip_edges()
		if path and kind == "locked":
			change = String(stt["why"])
		elif conf:
			change = String(stt.get("short", stt["why"]))
		st(row["next"], change + (" · provisional" if prov else ""), F_RED if conf else F_INK_SOFT)
		var b: Button = row["btn"]
		b.disabled = kind != "ok" and not conf
		match kind:
			"confirm_primary", "confirm_spec":
				st(row["blbl"], ("CONFIRM %d" if armed else ("CHOOSE %d" if kind == "confirm_primary" else "SPEC %d")) % int(stt["cost"]), F_RED)
				skin(b, flat(Color(0.75, 0.3, 0.2, 0.18), F_RED, 1, 3))
			"ok":
				st(row["blbl"], ("CONFIRM %d" if armed else "BUY %d") % int(stt["cost"]), F_RED if armed else F_INK)
				skin(b, flat(Color(0.75, 0.3, 0.2, 0.18), F_RED, 1, 3) if armed else flat(Color("cfe0ad"), Color("355d29"), 1, 3))
			"unaffordable":
				st(row["blbl"], "NEED %d" % int(stt["cost"]), F_RED)
				skin(b, flat(Color(0.95, 0.86, 0.8, 0.5), Color(0.61, 0.23, 0.16, 0.6), 1, 3))
			"max":
				st(row["blbl"], "MAX", GOLDC)
				skin(b, flat(Color(0.93, 0.86, 0.65, 0.55), GOLDC, 1, 3))
			_:
				st(row["blbl"], "LOCKED" if path else String(stt["why"]), FADE)
				skin(b, flat(Color(0.85, 0.81, 0.72, 0.5), Color(0.55, 0.51, 0.44, 0.7), 1, 3))


## First tap arms the row ("CONFIRM n"), the second buys. The sim revalidates the unit and price at that moment.
func _micro_press(i: int) -> void:
	var c: Dictionary = sel_plant()
	var id: String = String(micro_rows[i]["id"])
	if c.is_empty() or id == "":
		return
	var key: String = "%d:%s" % [int(c["id"]), id]
	var s: RtSim7 = s7()
	var kind: String = String(s.micro_state(c, id)["kind"])
	if micro_armed != key:
		micro_armed = key
		paper_log.append({"what": "micro_arm", "plant": int(c["id"]), "id": id, "kind": kind})
		if kind.begins_with("confirm"):
			flash_note(String(s.micro_state(c, id)["why"]).to_upper())  # the exact lock, before the confirm tap
		refresh()
		return
	micro_armed = ""
	var why: String = ""
	if is_pilot() and kind.begins_with("confirm"):
		why = s.buy_micro_confirmed(int(c["id"]), id)
		paper_log.append({"what": "micro_confirm", "plant": int(c["id"]), "id": id, "kind": kind, "why": why})
	elif is_pilot() and bulk_n != 1:
		var res: Dictionary = s.buy_micro_bulk(int(c["id"]), id, bulk_n)
		paper_log.append({"what": "micro_bulk", "plant": int(c["id"]), "id": id, "n": bulk_n, "bought": res["bought"], "stop": res["stop"]})
		flash_note(("BOUGHT %d" % int(res["bought"])) + ("  ·  " + String(res["stop"]).to_upper() if String(res["stop"]) != "" else ""))
	else:
		why = s.buy_micro(int(c["id"]), id)
		paper_log.append({"what": "micro_buy", "plant": int(c["id"]), "id": id, "why": why})
	if why != "":
		s.say(why)
	refresh()


# ---------- Field Notebook ----------

func _build_book() -> void:
	var dim := ColorRect.new()
	dim.size = Vector2(480, 270)
	dim.color = Color(0.04, 0.06, 0.05, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # the arena behind never sees a click
	bk.add_child(dim)
	var plate := TextureRect.new()
	plate.texture = load(BOOKP + "atlas_native/notebook_plate.tres")
	plate.size = Vector2(480, 270)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bk.add_child(plate)
	# tabs
	bw["tab_evolve_hl"] = _hl_panel(bk, Rect2(71, 29, 68, 19), flat(Color("a8c67a"), Color("3a632c"), 1, 3))
	bw["tab_upg_hl"] = _hl_panel(bk, Rect2(145, 29, 66, 19), flat(Color("a8c67a"), Color("3a632c"), 1, 3))
	bw["tab_evolve"] = nb(bk, Rect2(71, 29, 68, 19), func() -> void: _book_tab("evolve"))
	bw["tab_upg"] = nb(bk, Rect2(145, 29, 66, 19), func() -> void: _book_tab("upgrades"))
	bw["esc"] = nb(bk, Rect2(391, 39, 25, 14), func() -> void: open_panel(""))
	bw["tab_evolve_l"] = tl(btxt, Rect2(71, 29, 68, 19), 11, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	bw["tab_upg_l"] = tl(btxt, Rect2(145, 29, 66, 19), 11, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	bw["esc_l"] = tl(btxt, Rect2(391, 39, 25, 14), 8, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	st(bw["tab_evolve_l"], "Evolve")
	st(bw["tab_upg_l"], "Upgrades")
	st(bw["esc_l"], "Esc")
	bw["ltitle"] = tl(btxt, Rect2(89, 63, 118, 19), 13.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	bw["rtitle"] = tl(btxt, Rect2(279, 63, 115, 19), 13.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	# the shared confirm action (Evolve / Buy)
	bw["confirm"] = nb(bk, Rect2(255, 193, 163, 32), func() -> void: _book_confirm())
	bw["confirm_l"] = tl(btxt, Rect2(259, 194, 155, 19), 11.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	bw["confirm_sub"] = tl(btxt, Rect2(259, 211, 155, 11), 7, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	bw["hint"] = tl(btxt, Rect2(253, 226, 167, 8), 5.8, false, F_INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	bw["focus"] = _hl_panel(bk, Rect2(0, 0, 10, 10), flat(Color(0, 0, 0, 0), Color("d9a43a"), 1, 3))
	_build_evo_pages()
	_build_upg_pages()


func _hl_panel(parent: Control, r: Rect2, sb: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _page(parent: Control) -> Control:
	var c := Control.new()
	c.size = parent.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _build_evo_pages() -> void:
	evo_page_root = _page(bk)
	evo_page_txt = _page(btxt)
	# left: the selected plant
	_hl_panel(evo_page_root, Rect2(101, 92, 84, 66), flat(Color("eadcb7"), Color("8b7756"), 1, 2))
	bw["evo_photo"] = sprite_box(evo_page_root, Rect2(104, 95, 78, 52), 2)
	bw["evo_state"] = tl(evo_page_txt, Rect2(101, 147, 84, 10), 7.5, true, LEAF, HORIZONTAL_ALIGNMENT_CENTER)
	bw["evo_empty"] = tl(evo_page_txt, Rect2(64, 100, 160, 120), 9, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, true)
	for i in 8:  # 77.60: 2 x 4 (a Sprout can offer 7 forms with Wide Maw)
		var r: Rect2 = Rect2(59 + (i % 2) * 86, 162 + (i / 2) * 19, 84, 18)
		var b: Button = nb(evo_page_root, r, func() -> void: _evo_select(i))
		var pic: Control = sprite_box(evo_page_root, Rect2(r.position + Vector2(2, 1), Vector2(16, 16)), 1, true)
		var nm: Label = tl(evo_page_txt, Rect2(r.position + Vector2(20, 0), Vector2(62, 18)), 8, true)
		evo_rows.append({"btn": b, "pic": pic, "name": nm})
	# right: the chosen form
	bw["evo_preview"] = sprite_box(evo_page_root, Rect2(256, 95, 64, 82), 2)
	bw["evo_box1"] = _hl_panel(evo_page_root, Rect2(323, 93, 96, 52), flat(Color(1, 0.97, 0.88, 0.35), Color("7c6a4e"), 1, 3))
	bw["evo_box2"] = _hl_panel(evo_page_root, Rect2(323, 148, 96, 28), flat(Color(1, 0.97, 0.88, 0.35), Color("7c6a4e"), 1, 3))
	bw["evo_chg_h"] = tl(evo_page_txt, Rect2(327, 94, 90, 10), 7, true, F_INK_SOFT)
	bw["evo_chg"] = tl(evo_page_txt, Rect2(327, 104, 90, 40), 7.5, true, F_INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	bw["evo_req_h"] = tl(evo_page_txt, Rect2(327, 148, 90, 9), 7, true, F_INK_SOFT)
	bw["evo_req"] = tl(evo_page_txt, Rect2(327, 157, 90, 18), 7, true, LEAF, HORIZONTAL_ALIGNMENT_LEFT, true)
	bw["evo_cost"] = tl(evo_page_txt, Rect2(256, 178, 162, 13), 9.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	st(bw["evo_chg_h"], "What changes")
	st(bw["evo_req_h"], "Requires")


func _build_upg_pages() -> void:
	upg_page_root = _page(bk)
	upg_page_txt = _page(btxt)
	# plant group chips (77.57: upgrades by plant) and the selected group's sub-pages / blurb
	for i in groups.size():
		var r: Rect2 = Rect2(58 + i * 32, 92, 31, 13)  # 77.70: three chips (Albie, Hive, Gardens)
		var hl: Panel = _hl_panel(upg_page_root, r, flat(Color(1, 0.97, 0.88, 0.45), Color("7c6a4e"), 1, 3))
		var gi: int = i
		var b: Button = nb(upg_page_root, r, func() -> void: _upg_group(gi))
		var l: Label = tl(upg_page_txt, r.grow_individual(0, 0, 0, 0), 6.5, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
		st(l, String(groups[i]["label"]))
		upg_cats.append({"btn": b, "hl": hl, "lbl": l, "name": String(groups[i]["id"])})
	for j in 3:
		var r3: Rect2 = Rect2(58 + j * 57, 107, 56, 12)
		var hl3: Panel = _hl_panel(upg_page_root, r3, flat(Color(1, 0.97, 0.88, 0.45), Color("7c6a4e"), 1, 3))
		var jj: int = j
		var b3: Button = nb(upg_page_root, r3, func() -> void: _upg_sub(jj))
		var l3: Label = tl(upg_page_txt, r3, 7, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
		upg_subs.append({"btn": b3, "hl": hl3, "lbl": l3, "list": ""})
	bw["upg_blurb"] = tl(upg_page_txt, Rect2(58, 107, 171, 12), 7, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	for i in UPG_ROWS:
		var r2: Rect2 = Rect2(58, 121 + i * 26, 171, 25)
		var b2: Button = nb(upg_page_root, r2, func() -> void: _upg_row_click(i))
		var ic := TextureRect.new()
		ic.position = r2.position + Vector2(2, 1)
		ic.size = Vector2(24, 24)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		upg_page_root.add_child(ic)
		var mor := TextureRect.new()
		mor.texture = t("morsels")
		mor.position = r2.position + Vector2(134, 5)
		mor.size = Vector2(16, 16)
		mor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		upg_page_root.add_child(mor)
		var lk := TextureRect.new()
		lk.texture = t("lock")
		lk.position = r2.position + Vector2(134, 5)
		lk.size = Vector2(16, 16)
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		upg_page_root.add_child(lk)
		var nm: Label = tl(upg_page_txt, Rect2(r2.position + Vector2(29, 0), Vector2(103, 25)), 9, true)
		var pr: Label = tl(upg_page_txt, Rect2(r2.position + Vector2(149, 0), Vector2(18, 25)), 9.5, true, F_INK, HORIZONTAL_ALIGNMENT_RIGHT)
		upg_rows.append({"btn": b2, "icon": ic, "mor": mor, "lock": lk, "name": nm, "price": pr, "id": ""})
	bw["upg_more"] = tl(upg_page_txt, Rect2(120, 226, 110, 8), 5.8, false, F_INK_SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	# 77.64: ▲ / ▼ page the list for fingers (and anyone without a wheel)
	for k in 2:
		var d: int = -1 if k == 0 else 1
		var rr: Rect2 = Rect2(60 + k * 30, 226, 28, 10)
		var hl4: Panel = _hl_panel(upg_page_root, rr, flat(Color(1, 0.97, 0.88, 0.55), Color("7c6a4e"), 1, 3))
		var b4: Button = nb(upg_page_root, rr, func() -> void: upg_scroll_by(d))
		var l4: Label = tl(upg_page_txt, rr, 7, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
		st(l4, "▲" if d < 0 else "▼")
		bw["upg_up" if d < 0 else "upg_down"] = {"btn": b4, "hl": hl4, "lbl": l4}
	# right page
	var big := TextureRect.new()
	big.position = Vector2(258, 94)
	big.size = Vector2(48, 48)
	big.stretch_mode = TextureRect.STRETCH_SCALE
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_page_root.add_child(big)
	bw["upg_big"] = big
	bw["upg_desc"] = tl(upg_page_txt, Rect2(310, 99, 108, 44), 7.5, false, F_INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	bw["upg_scope"] = tl(upg_page_txt, Rect2(310, 90, 108, 8), 7, true, LEAF)
	var br: Rect2 = Rect2(383, 225, 36, 10)
	bw["bulk_hl"] = _hl_panel(upg_page_root, br, flat(Color(1, 0.97, 0.88, 0.6), Color("7c6a4e"), 1, 3))
	bw["bulk"] = nb(upg_page_root, br, func() -> void: _cycle_bulk())
	bw["bulk_l"] = tl(upg_page_txt, br, 6.2, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_hl_panel(upg_page_root, Rect2(255, 146, 100, 43), flat(Color(1, 0.97, 0.88, 0.35), Color("7c6a4e"), 1, 3))
	_hl_panel(upg_page_root, Rect2(358, 146, 60, 43), flat(Color(1, 0.97, 0.88, 0.35), Color("7c6a4e"), 1, 3))
	bw["upg_eff_h"] = tl(upg_page_txt, Rect2(258, 147, 94, 11), 7.5, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	bw["upg_eff"] = tl(upg_page_txt, Rect2(258, 158, 94, 28), 10, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	bw["upg_rank_h"] = tl(upg_page_txt, Rect2(360, 147, 56, 11), 7.5, true, F_INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	bw["upg_rank"] = tl(upg_page_txt, Rect2(360, 157, 56, 16), 11, true, F_INK, HORIZONTAL_ALIGNMENT_CENTER)
	st(bw["upg_rank_h"], "Rank")
	var pips := HBoxContainer.new()
	pips.position = Vector2(361, 177)
	pips.size = Vector2(54, 9)
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 0)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_page_root.add_child(pips)
	bw["upg_pips"] = pips


func _set_book_visible(on: bool) -> void:
	bk_view.visible = on
	btxt_view.visible = on
	bk.visible = on
	bk_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	btxt_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


# ======================= notebook state =======================

func book_open() -> bool:
	return panel == "evolve" or panel == "upgrades"


func _dock_book(tab: String) -> void:
	cancel_compost(tab)
	open_panel("" if panel == tab else tab)


func _book_tab(tab: String) -> void:
	if panel != tab:
		open_panel(tab)


## Opening / closing the shared book. The arena pauses under it (it covers most threats) and the previous pause and
## speed come back on close, whatever happened while it was open.
func open_panel(p: String) -> void:
	if p == "history":
		p = ""
	var was: bool = book_open()
	if p != panel:
		cancel_compost("panel")
	panel = p
	evo_sig = ""
	upg_sig = ""
	book_sig = ""
	if p == "evolve":
		evo_pick = _default_evo_pick()
	upg_snap = true
	drag = {}
	if p == "upgrades" and (not was or panel != "upgrades"):
		# 77.66: the book is macro only (Albie / Hive). U always opens it on the last macro page, selected plant or
		# not; a plant's own upgrades live on its pop-up.
		if upg_tab == "" or not lists.has(upg_tab) or not (upg_tab in all_lists()):
			upg_tab = "Hunt"
		if upg_pick == "" or not (upg_pick in (lists[upg_tab] as Array)):
			var nodes: Array = _upg_nodes()
			upg_pick = String(nodes[0]["id"]) if not nodes.is_empty() else ""
			upg_scroll = 0
	var now: bool = book_open()
	if now and not was:
		prev_paused = game.paused
		prev_speed = game.speed
		if BOOK_PAUSES:
			game.paused = true
		book_on = true
		paper_log.append({"what": "book_open", "tab": p, "prev_paused": prev_paused, "prev_speed": prev_speed})
	elif was and not now:
		game.paused = prev_paused
		game.speed = prev_speed
		book_on = false
		paper_log.append({"what": "book_close", "paused": game.paused, "speed": game.speed})
	paper_log.append({"what": "open", "panel": p})
	refresh()


func _default_evo_pick() -> int:
	var opts: Array = _evo_opts()
	for i in opts.size():
		if String(opts[i]["why"]) == "":
			return i
	return 0 if not opts.is_empty() else -1


func _evo_select(i: int) -> void:
	if i < _evo_opts().size():
		evo_pick = i
		book_sig = ""
		paper_log.append({"what": "evo_pick", "i": i})
		refresh()


# ---------- upgrades by plant (77.57) ----------

## The notebook's upgrade pages: one list per page, from data/rt_upgrade_groups_v8.json, built from the live catalog.
func _upg_nodes() -> Array:
	var s: RtSim7 = s7()
	if s == null:
		return []
	if upg_tab == "Gardens":
		return s.garden_summary().map(func(r: Dictionary) -> Dictionary: return {"id": "garden:" + String(r["id"]), "label": String(r["label"]), "row": r})
	var out: Array = []
	for id: String in lists.get(upg_tab, []):
		var t2: Dictionary = s.tile(id)
		if not t2.is_empty():
			out.append(t2)
	return out


func all_lists() -> Array:
	var out: Array = []
	for g: Dictionary in groups:
		out.append_array(g["lists"])
	return out


func group_of(list_name: String) -> int:
	for i in groups.size():
		if list_name in (groups[i]["lists"] as Array):
			return i
	return 0


## The group that owns a plant species ("tank_hook" -> Tank, "dewcup" -> Growers); Albie when none.
func group_for_species(sp: String) -> int:
	for i in groups.size():
		if sp in (groups[i]["species"] as Array):
			return i
	return 0


func _upg_group(i: int) -> void:
	_upg_tab_book(String(groups[i]["lists"][0]))


func _upg_sub(j: int) -> void:
	var nm: String = String(upg_subs[j]["list"])
	if nm != "":
		_upg_tab_book(nm)


func _upg_tab_book(name: String) -> void:
	_upg_tab(name)  # PaperHud: picks the first tile of the tab and refreshes
	upg_scroll = 0
	book_sig = ""
	refresh()


func _upg_row_click(slot: int) -> void:
	var id: String = String(upg_rows[slot]["id"])
	if id == "":
		return
	upg_pick = id
	book_sig = ""
	paper_log.append({"what": "inspect", "id": id})
	refresh()


func _upg_move(d: int) -> void:
	var ids: Array = _upg_nodes().map(func(n: Dictionary) -> String: return String(n["id"]))
	if ids.is_empty():
		return
	var i: int = clampi(maxi(0, ids.find(upg_pick)) + d, 0, ids.size() - 1)
	upg_pick = ids[i]
	upg_snap = true
	if i < upg_scroll:
		upg_scroll = i
	elif i >= upg_scroll + UPG_ROWS:
		upg_scroll = i - UPG_ROWS + 1
	book_sig = ""
	refresh()


## 77.64: leave planting / moving without Esc or right-click (the toast strip, or the same dock button again).
func cancel_aim(why: String) -> void:
	if game.mode == "":
		return
	game.mode = ""
	paper_log.append({"what": "aim_cancel", "why": why})
	refresh()


func press_move() -> void:
	if game.mode == "graft":
		cancel_aim("move again")
		return
	super.press_move()


## Scrolls the upgrade list by whole rows; the pick stays where it is (it may scroll out of view).
func upg_scroll_by(d: int) -> void:
	var n: int = _upg_nodes().size()
	var to: int = clampi(upg_scroll + d, 0, maxi(0, n - UPG_ROWS))
	if to == upg_scroll:
		return
	upg_scroll = to
	upg_snap = false
	book_sig = ""
	paper_log.append({"what": "upg_scroll", "to": to})
	refresh()


## Pilot: confirmations (primary at 13, specialization at 25) and bulk buys; everything else is PaperHud.buy_pick.
func buy_pick() -> void:
	var s: RtSim7 = s7()
	if upg_pick.begins_with("garden:"):
		return  # 77.70: the Gardens page is information only
	if s == null or upg_pick == "" or not is_pilot():
		super.buy_pick()
		return
	var kind: String = String(s.buy_state(upg_pick)["kind"])
	if kind.begins_with("confirm"):
		var why: String = s.buy_upgrade_confirmed(upg_pick)
		paper_log.append({"what": "buy_confirm", "id": upg_pick, "kind": kind, "why": why})
		flash_note(why.to_upper() if why != "" else "%s  RANK %d" % [String(s.tile(upg_pick)["label"]).to_upper(), s.rank(upg_pick)])
	elif kind == "ok" and bulk_n != 1:
		var res: Dictionary = s.buy_upgrade_bulk(upg_pick, bulk_n)
		paper_log.append({"what": "buy_bulk", "id": upg_pick, "n": bulk_n, "bought": res["bought"], "stop": res["stop"]})
		flash_note(("BOUGHT %d" % int(res["bought"])) + ("  ·  " + String(res["stop"]).to_upper() if String(res["stop"]) != "" else ""))
	else:
		super.buy_pick()
		return
	upg_sig = ""
	book_sig = ""
	refresh()


func _book_confirm() -> void:
	if panel == "evolve":
		if evo_pick >= 0:
			_evo_commit(evo_pick)  # PaperHud: one sim.evolve_option call; closes the book on success
	elif panel == "upgrades":
		buy_pick()  # PaperHud: one sim.buy_upgrade call when buy_state is ok
	book_sig = ""
	refresh()


# ======================= input =======================

func route_mouse(event: InputEvent) -> bool:
	if book_open():
		var e: InputEvent = event.duplicate()
		var pos: Vector2 = game.get_canvas_transform().affine_inverse() * event.position / 4.0
		e.position = pos
		e.global_position = pos
		if e is InputEventMouseMotion:
			e.relative = event.relative / 4.0
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and panel == "upgrades":
			upg_scroll_by(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			return true
		if _list_drag(e):
			return true
		bk_sv.push_input(e, true)
		if event is InputEventMouseButton and event.pressed:
			paper_log.append({"what": "book_click", "pos": pos, "ui": bk_sv.is_input_handled()})
		return true  # nothing reaches the arena while the book is open
	return super.route_mouse(event)


## 77.64: drag the upgrade rows up / down with a finger (touch arrives as left-button mouse events) or the mouse.
## A press on a row still goes to the row; once it travels DRAG_START it turns into a scroll, the row's press is
## released off-row (so it never fires) and the rest of the gesture only scrolls. Returns true when it ate the event.
func _list_drag(e: InputEvent) -> bool:
	if panel != "upgrades":
		drag = {}
		return false
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag = {"start": e.position, "scroll0": upg_scroll, "active": false} if UPG_LIST.has_point(e.position) else {}
			return false
		var was: bool = bool(drag.get("active", false))
		drag = {}
		return was  # a finished scroll never clicks the row under the finger
	if e is InputEventMouseMotion and not drag.is_empty() and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var dy: float = e.position.y - Vector2(drag["start"]).y
		if not drag["active"]:
			if absf(dy) < DRAG_START:
				return false
			drag["active"] = true
			# let go of the row the finger started on, away from every button: move off it first (the row only fires
			# when the release is still "inside"), then release there
			var away := InputEventMouseMotion.new()
			away.position = Vector2(-50, -50)
			away.global_position = away.position
			away.button_mask = MOUSE_BUTTON_MASK_LEFT
			bk_sv.push_input(away, true)
			var off := InputEventMouseButton.new()
			off.button_index = MOUSE_BUTTON_LEFT
			off.pressed = false
			off.position = away.position
			off.global_position = off.position
			bk_sv.push_input(off, true)
			paper_log.append({"what": "upg_drag"})
		var n: int = _upg_nodes().size()
		var to: int = clampi(int(drag["scroll0"]) - roundi(dy / UPG_ROW_H), 0, maxi(0, n - UPG_ROWS))
		if to != upg_scroll:
			upg_scroll = to
			upg_snap = false
			book_sig = ""
			refresh()
		return true
	return false


func _over_paper(native_pos: Vector2) -> bool:
	for c: Control in proot.get_children():
		if c.visible and c.mouse_filter == Control.MOUSE_FILTER_STOP and Rect2(c.position, c.size).has_point(native_pos):
			return true
	return false


func paper_key(event: InputEventKey) -> bool:
	if not book_open():
		# 77.66: Esc closes the unit-upgrade pop-up first (the plant stays selected); a second Esc deselects
		if event.keycode == KEY_ESCAPE and armed_id < 0 and game.mode == "" and micro_visible():
			micro_open = false
			micro_armed = ""
			paper_log.append({"what": "micro_close", "why": "esc"})
			refresh()
			return true
		return super.paper_key(event)
	var k: int = event.keycode
	match k:
		KEY_ESCAPE:
			open_panel("")
		KEY_E:
			open_panel("" if panel == "evolve" else "evolve")
		KEY_U:
			open_panel("" if panel == "upgrades" else "upgrades")
		KEY_TAB:
			open_panel("upgrades" if panel == "evolve" else "evolve")
		KEY_ENTER, KEY_KP_ENTER:
			_book_confirm()
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			var d: int = -1 if k in [KEY_LEFT, KEY_UP] else 1
			if panel == "upgrades":
				if k in [KEY_LEFT, KEY_RIGHT]:
					var names: Array = all_lists()
					_upg_tab_book(names[posmod(names.find(upg_tab) + d, names.size())])
				else:
					_upg_move(d)
			else:
				var n: int = _evo_opts().size()
				if n > 0:
					var step: int = d * (2 if k in [KEY_UP, KEY_DOWN] else 1)
					evo_pick = clampi((evo_pick if evo_pick >= 0 else 0) + step, 0, n - 1)
					book_sig = ""
					refresh()
		_:
			# F-keys (save / load / debug) still reach the game; everything else is the book's while it's open
			return not (k >= KEY_F1 and k <= KEY_F12)
	return true


# ======================= refresh =======================

func _paper_refresh(s: RtSim7) -> void:
	_pilot_merge()
	var playing: bool = s.phase == "play"  # 77.60: a viewed garden takes commands too
	var f: Dictionary = s.fl()
	if game.selected != last_sel:
		if armed_id >= 0:
			cancel_compost("selection changed")
		last_sel = game.selected
		book_sig = ""
		micro_open = true  # 77.66: selecting a plant (re)opens its unit upgrades
		micro_armed = ""
		if panel == "evolve":
			evo_pick = _default_evo_pick()
	var c: Dictionary = sel_plant()
	if game.selected >= 0 and c.is_empty():
		game.selected = -1
		last_sel = -1
	if book_open() and not playing:
		open_panel("")
		return
	# --- Albie
	var hp: float = float(s.albi["hp"])
	var mx: float = float(s.albi["max_hp"])
	var low: bool = hp / mx < 0.35
	st(w["hp"], "ALBIE  %d/%d" % [ceili(hp), int(mx)], F_RED if low else F_INK)
	set_fill(fills["hp"], hp / mx, HP_LOW if low else HP_FILL)
	# --- digestion / meal
	var dtxt: String
	var dfrac: float = 0.0
	if not s.meal.is_empty():
		var names: Dictionary = {"extend": "REACHING", "grip": "GRIPPING", "drag": "DRAGGING", "local": "EATING", "chew": "CHEWING", "gulp": "SWALLOWING"}
		dtxt = String(names.get(String(s.meal["phase"]), String(s.meal["phase"]).to_upper()))
		dfrac = 1.0
	elif s.digest_left > 0.0:
		dig_max = maxf(dig_max, s.digest_left)
		dtxt = "DIGESTING %.1fs" % s.digest_left
		dfrac = s.digest_left / maxf(0.01, dig_max)
	else:
		dig_max = 0.0
		dtxt = "READY TO EAT"
	st(w["dig"], dtxt)
	set_fill(fills["dig"], dfrac)
	var rr: float = s.vine_range()
	var vn: int = s.vine_capacity()
	st(w["vine"], "%d VINE%s · %s" % [vn, "" if vn == 1 else "S", "MAP" if rr == INF else str(roundi(rr))])
	# --- floor banner
	st(w["floor"], _floor_name(f).replace("  /  ", " / ").to_upper())
	var obj: String = ("PAUSED · NOTEBOOK OPEN" if book_open() else "PAUSED") if game.paused else s.objective().to_upper()
	st(w["obj"], obj, GOLDC if game.paused else F_INK_SOFT)
	pause_patch.visible = game.paused
	st(w["speed"], "x%d" % int(game.speed))
	# --- receipt
	st(w["morsels"], "MORSELS %d" % floori(s.food))
	st(w["sun"], "SUN %d" % floori(s.sun))
	st(w["dungeon"], "DUNGEON %d" % floori(s.mana))
	st(w["plants"], "PLANTS %d/%d" % [s.slots_used(f), s.capacity(f)])
	var due: int = s.upkeep_total()
	var owed: int = s.owed_total()
	var short: bool = owed > 0 or (due > 0 and due > floori(s.food) and s.upkeep_left < 10.0)
	if owed > 0:
		st(w["upkeep"], "DEBT %d · ASLEEP" % owed, F_RED)
	elif due > 0:
		st(w["upkeep"], "UPKEEP %d · %ds" % [due, ceili(maxf(0.0, s.upkeep_left))], F_RED if short else F_INK)
	else:
		st(w["upkeep"], "NO UPKEEP", F_INK_SOFT)
	# --- toast
	var tt2: String = ""
	if Time.get_ticks_msec() < note_until:
		tt2 = note
	elif game.mode == "plant":
		tt2 = "TAP LIT CREEP TO PLANT · TAP HERE TO CANCEL" if touch_ui else "CLICK LIT CREEP TO PLANT · ESC CANCELS"
	elif game.mode == "graft":
		tt2 = "TAP A GREEN SPOT TO MOVE · TAP HERE TO CANCEL" if touch_ui else "CLICK A GREEN SPOT TO MOVE · ESC CANCELS"
	elif playing and low:
		tt2 = "ALBIE IS HURT · H NATURE HEAL"
	elif playing and owed > 0:
		tt2 = "UPKEEP UNPAID · SPROUTS ASLEEP"
	st(w["toast"], tt2.to_upper())
	# 77.64: while aiming a plant / move the toast strip is a cancel button (fingers have no Esc or right-click)
	(hb["cancel"] as Button).visible = game.mode in ["plant", "graft"]
	# --- floor actions
	var keys: Array = floor_keys.keys()
	keys.sort()
	for i in 2:
		var fb: Dictionary = floor_btn_nodes[i]
		var on: bool = i < keys.size() and not book_open()
		(fb["btn"] as Button).visible = on
		(fb["lbl"] as Label).visible = on
		if on:
			var lb: Button = floor_btns[floor_keys[keys[i]]]
			(fb["btn"] as Button).disabled = lb.disabled
			(fb["btn"] as Button).position.y = 59 if tt2 == "" else 59
			st(fb["lbl"], lb.text.to_upper().replace("  /  ", " / "), FADE if lb.disabled else F_INK)
	# --- dock
	var mmx: float = float(s.cfg["mage"]["mana_max"])
	st(w["mana"], "MAGE MANA %d/%d" % [floori(s.mage_mana), int(mmx)])
	set_fill(fills["mana"], s.mage_mana / mmx)
	var hwhy: String = s.why_not_heal()
	(hb["heal"] as Button).disabled = not playing or hwhy != ""
	st(w["heal"], "NATURE HEAL" if s.heal_cd <= 0.0 else "HEAL %.1fs" % s.heal_cd, F_INK if hwhy == "" else FADE)
	var pwhy: String = s.why_not_plant("sprout")
	(hb["plant"] as Button).disabled = not playing or (pwhy != "" and game.mode != "plant")
	st(w["plant"], ("PLANT FREE" if s.has_free_seed() else "PLANT %d" % s.price("sprout")), LEAF if game.mode == "plant" else (F_INK if pwhy == "" else FADE))
	if c.is_empty():
		st(w["sel"], "NO SPROUT", FADE)
		set_sprite(dock_pic, null)
	else:
		st(w["sel"], String(c["name"]).to_upper(), F_INK)
		var pt: Array = plant_tex(c)
		set_sprite(dock_pic, pt[0], pt[1])
	st(w["evolve"], "E  EVOLVE", F_INK)
	st(w["upgrades"], "UPGRADES", F_INK)
	(hb["evolve"] as Button).disabled = not playing
	(hb["upgrades"] as Button).disabled = not playing
	# --- Sprout Care card (one overlay at a time: hidden under the book)
	var show_care: bool = not book_open() and not c.is_empty() and playing
	care_root.visible = show_care
	care_txt.visible = show_care
	care_pic.visible = show_care
	(hb["move"] as Button).visible = show_care
	(hb["compost"] as Button).visible = show_care
	if show_care:
		_refresh_care(c)
	var show_micro: bool = show_care and micro_open and game.mode == ""
	if show_micro:
		_refresh_micro(s, c)
	_show_micro(show_micro)
	# --- notebook
	if book_open() != bk.visible:
		_set_book_visible(book_open())
	if book_open():
		_refresh_book(s, c)


func _refresh_care(c: Dictionary) -> void:
	var s: RtSim7 = s7()
	st(w["care_title"], String(c["name"]).to_upper())
	var pt: Array = plant_tex(c)
	set_sprite(care_pic, pt[0], pt[1])
	st(w["care_hp"], "HP %d/%d" % [ceili(float(c["hp"])), int(c["max_hp"])], F_RED if float(c["hp"]) < float(c["max_hp"]) * 0.5 else F_INK_SOFT)
	if not c["graft"].is_empty():
		st(w["care_due"], "MOVING %d%%" % roundi(float(c["graft"]["p"]) * 100.0), F_INK)
	elif s.is_dormant(c):
		st(w["care_due"], "OWES %d · ASLEEP" % int(c.get("owed", 0)), F_RED)
	elif float(c["grow"]) < 1.0:
		st(w["care_due"], s.growth_label(c) if s.has_method("growth_label") else "GROWING %d%%" % roundi(float(c["grow"]) * 100.0), F_INK)
	elif s.charged(c):
		st(w["care_due"], "DUE %d IN %ds" % [s.upkeep_of(c), ceili(maxf(0.0, s.upkeep_left))], F_INK)
	else:
		st(w["care_due"], "NO UPKEEP YET" if String(c["species"]) != "bulb" else "BULB · NO UPKEEP", F_INK_SOFT)
	var mwhy: String = _move_why(c)
	(hb["move"] as Button).disabled = mwhy != "" and game.mode != "graft"
	st(w["move"], ("CANCEL" if touch_ui else "ESC BACK") if game.mode == "graft" else "G  MOVE %d" % s.price("graft"), F_INK if mwhy == "" or game.mode == "graft" else FADE)
	var cwhy: String = s.why_not_compost(c)
	var armed: bool = armed_id == int(c["id"])
	(hb["compost"] as Button).disabled = cwhy != ""
	st(w["compost"], ("CONFIRM +%d" if armed else "K  COMPOST +%d") % s.compost_return(c), F_RED if armed else (F_INK if cwhy == "" else FADE))
	skin(hb["compost"], flat(Color(0.75, 0.3, 0.2, 0.18), F_RED, 1, 3) if armed else StyleBoxEmpty.new())


# ---------- notebook pages ----------

func _refresh_book(s: RtSim7, c: Dictionary) -> void:
	var ev: bool = panel == "evolve"
	(bw["tab_evolve_hl"] as Panel).visible = ev
	(bw["tab_upg_hl"] as Panel).visible = not ev
	evo_page_root.visible = ev
	evo_page_txt.visible = ev
	upg_page_root.visible = not ev
	upg_page_txt.visible = not ev
	if ev:
		_refresh_evo_book(s, c)
	else:
		_refresh_upg_book(s)


func _confirm_state(ok: bool, main: String, sub: String, tone: String) -> void:
	var b: Button = bw["confirm"]
	b.visible = main != ""
	b.disabled = not ok
	var sb: StyleBoxFlat
	match tone:
		"ok":
			sb = flat(Color("a9c97b"), Color("355d29"), 2, 4)
		"short":
			sb = flat(Color("ecd2bf"), F_RED, 1, 4)
		"max":
			sb = flat(Color("e9d8a6"), GOLDC, 1, 4)
		_:
			sb = flat(Color("d9cfb9"), FADE, 1, 4)
	skin(b, sb)
	b.add_theme_stylebox_override("hover", flat(sb.bg_color.lightened(0.12), sb.border_color, maxi(1, sb.border_width_left), 4) if ok else sb)
	b.add_theme_stylebox_override("pressed", flat(sb.bg_color.darkened(0.1), sb.border_color, maxi(1, sb.border_width_left), 4) if ok else sb)
	st(bw["confirm_l"], main, F_INK if ok else (F_RED if tone == "short" else F_INK_SOFT))
	st(bw["confirm_sub"], sub, LEAF if ok else (F_RED if tone == "short" else F_INK_SOFT))
	(bw["confirm_l"] as Label).visible = main != ""
	(bw["confirm_sub"] as Label).visible = main != ""


func _focus_on(r: Rect2) -> void:
	var p: Panel = bw["focus"]
	p.visible = r.size.x > 0
	p.position = r.position - Vector2(1, 1)
	p.size = r.size + Vector2(2, 2)


func _cost_title(cost: String) -> String:
	return cost.to_lower().capitalize().replace("Morsels", "Morsels")


func _refresh_evo_book(s: RtSim7, c: Dictionary) -> void:
	var opts: Array = _evo_opts()
	var sig: String = "%d|%s|%s|%d|%d|%d|%s" % [int(c.get("id", -1)), String(c.get("species", "")), str(opts.map(func(o: Dictionary) -> String: return String(o["id"]) + String(o["why"]))), evo_pick, floori(s.food), roundi(float(c.get("grow", 0.0)) * 20.0), str(c.get("hp", 0))]
	if sig == book_sig:
		return
	book_sig = sig
	var has: bool = not c.is_empty()
	(bw["evo_photo"] as Control).get_parent().get_child(0).visible = has
	(bw["evo_photo"] as Control).visible = has
	(bw["evo_state"] as Label).visible = has
	(bw["evo_empty"] as Label).visible = not has or opts.is_empty()
	st(bw["hint"], "Tap a form · tap Evolve · Esc closes" if touch_ui else "Arrows choose · Enter evolves · Tab Upgrades · Esc closes")
	if not has:
		st(bw["ltitle"], "No Sprout selected")
		st(bw["evo_empty"], "Close the book (Esc), click a Sprout in the arena, then press E to see its forms.")
		st(bw["rtitle"], "Evolve")
		for row: Dictionary in evo_rows:
			(row["btn"] as Button).visible = false
			(row["pic"] as Control).visible = false
			(row["name"] as Label).visible = false
		_right_evo_visible(false)
		_confirm_state(false, "Select a Sprout first", "Nothing to evolve yet", "locked")
		_focus_on(Rect2())
		return
	st(bw["ltitle"], String(c["name"]))
	var pt: Array = plant_tex(c)
	set_sprite(bw["evo_photo"], pt[0], pt[1])
	var state: String = "Grown" if float(c["grow"]) >= 1.0 else "Growing %d%%" % roundi(float(c["grow"]) * 100.0)
	if String(c["species"]) != "sprout" and float(c["grow"]) >= 1.0:
		state = String(s.cfg["plants"][String(c["species"])]["label"])
	st(bw["evo_state"], "%s · %d/%d HP" % [state, ceili(float(c["hp"])), int(c["max_hp"])])
	if opts.is_empty():
		st(bw["evo_empty"], "\n\n\n\n\n\n\n" + ("Still growing. Its forms show here once it's grown." if float(c["grow"]) < 1.0 else "No further evolutions for this plant."))
	for i in evo_rows.size():
		var row: Dictionary = evo_rows[i]
		var on: bool = i < opts.size()
		(row["btn"] as Button).visible = on
		(row["pic"] as Control).visible = on
		(row["name"] as Label).visible = on
		if not on:
			continue
		var o: Dictionary = opts[i]
		var why: String = String(o["why"])
		var ptx: Array = plant_tex(c, String(o["id"]) if String(o["kind"]) != "bulb" else "bulb")
		set_sprite(row["pic"], ptx[0], ptx[1] if why == "" else ptx[1] * Color(0.75, 0.75, 0.72))
		st(row["name"], String(o["label"]), F_INK if why == "" else FADE)
		var sb: StyleBox
		if i == evo_pick:
			sb = flat(Color("b3cf87"), Color("355d29"), 2, 3)
		elif why == "":
			sb = flat(Color(1, 0.97, 0.88, 0.45), Color("7c6a4e"), 1, 3)
		else:
			sb = flat(Color(0.85, 0.81, 0.72, 0.5), Color(0.55, 0.51, 0.44, 0.7), 1, 3)
		skin(row["btn"], sb)
	if opts.is_empty() or evo_pick < 0:
		st(bw["rtitle"], "Evolve")
		_right_evo_visible(false)
		_confirm_state(false, "Nothing to evolve", "", "locked")
		_focus_on(Rect2())
		return
	evo_pick = clampi(evo_pick, 0, opts.size() - 1)
	var o2: Dictionary = opts[evo_pick]
	var why2: String = String(o2["why"])
	_right_evo_visible(true)
	st(bw["rtitle"], String(o2["label"]))
	var target: String = String(o2["id"]) if String(o2["kind"]) != "bulb" else "bulb"
	var pv: Array = plant_tex(c, target)
	set_sprite(bw["evo_preview"], pv[0], pv[1])
	st(bw["evo_chg"], _evo_changes(s, c, o2))
	st(bw["evo_req"], "Ready" if why2 == "" else why2.trim_suffix("."), LEAF if why2 == "" else F_RED)
	var cost: String = _cost_title(String(o2["cost"]))
	st(bw["evo_cost"], "Cost: %s" % cost)
	if why2 == "":
		_confirm_state(true, "Evolve · %s" % cost, "Tap to confirm" if touch_ui else "Click or Enter to confirm", "ok")
	else:
		_confirm_state(false, "Can't evolve yet", why2.get_slice(" (", 0).trim_suffix("."), "short" if why2.begins_with("Needs") else "locked")
	var r: Rect2 = (evo_rows[evo_pick]["btn"] as Button).get_rect()
	_focus_on(r)


func _right_evo_visible(on: bool) -> void:
	for k: String in ["evo_preview", "evo_box1", "evo_box2", "evo_chg_h", "evo_chg", "evo_req_h", "evo_req", "evo_cost"]:
		(bw[k] as CanvasItem).visible = on


## What a form changes, from the live plant table (not the mockup's sample numbers).
func _evo_changes(s: RtSim7, c: Dictionary, o: Dictionary) -> String:
	var lines: PackedStringArray = []
	var a: Dictionary = s.cfg["plants"][String(c["species"])]
	if String(o["kind"]) == "bulb":
		lines.append("Capacity +%d" % int(s.cfg["capacity"]["bulb_bonus"]))
		lines.append("Grows %.0f s, holds its slot" % s.bulb_time())
		lines.append("No attack, no upkeep")
		return "\n".join(lines)
	var b: Dictionary = s.cfg["plants"][String(o["id"])]
	for key: Array in [["hp", "HP"], ["damage", "Damage"], ["reach", "Reach"], ["range", "Range"], ["targets", "Targets"]]:
		var k: String = key[0]
		if b.has(k) or a.has(k):
			var va: Variant = a.get(k, 0)
			var vb: Variant = b.get(k, 0)
			if str(va) != str(vb):
				lines.append("%s %s → %s" % [key[1], _num(va), _num(vb)])
	match String(b.get("kind", "")):
		"sun":
			lines.append("Makes sunlight")
		"mana":
			lines.append("Makes dungeon energy")
		"water":
			lines.append("Catches water")
		"ranged":
			lines.append("Shoots from range")
	if bool(b.get("taunt", false)) and not bool(a.get("taunt", false)):
		lines.append("Draws vermin to itself")
	if lines.is_empty():
		lines.append(String(o.get("sub", "")).capitalize())
	return "\n".join(lines.slice(0, 4))


func _num(v: Variant) -> String:
	var f: float = float(v)
	return str(int(f)) if is_equal_approx(f, roundf(f)) else "%.1f" % f


## 77.70: the Gardens page. One row per held floor (status on the right); the right page shows its Heartbud,
## income since it was held, and its upkeep bill (half while quiet). Nothing here can be bought.
func _refresh_gardens_book(s: RtSim7) -> void:
	var nodes: Array = _upg_nodes()
	if upg_pick == "" or not nodes.any(func(n: Dictionary) -> bool: return String(n["id"]) == upg_pick):
		upg_pick = String(nodes[0]["id"]) if not nodes.is_empty() else ""
	var sig: String = "G|%s|%s" % [upg_pick, str(nodes.map(func(n: Dictionary) -> String: return "%s%d%d%d" % [n["row"]["status"], int(n["row"]["earned"]), int(n["row"]["upkeep"]), int(n["row"]["heartbud"])]))]
	if sig == book_sig:
		return
	book_sig = sig
	st(bw["ltitle"], "Held Gardens")
	st(bw["hint"], "Tap a floor · Esc closes" if touch_ui else "←→ tab · ↑↓ choose · Esc closes")
	for k3: String in ["bulk", "bulk_hl", "bulk_l"]:
		(bw[k3] as CanvasItem).visible = false
	var gi: int = group_of(upg_tab)
	for i in upg_cats.size():
		(upg_cats[i]["hl"] as Panel).add_theme_stylebox_override("panel", flat(Color("b3cf87"), Color("355d29"), 2, 3) if i == gi else flat(Color(1, 0.97, 0.88, 0.45), Color("7c6a4e"), 1, 3))
	(bw["upg_blurb"] as Label).visible = true
	st(bw["upg_blurb"], String(groups[gi]["blurb"]) if not nodes.is_empty() else "No held floors yet: descend to leave a garden")
	for sb2: Dictionary in upg_subs:
		for k4: String in ["btn", "hl", "lbl"]:
			(sb2[k4] as CanvasItem).visible = false
		sb2["list"] = ""
	upg_scroll = clampi(upg_scroll, 0, maxi(0, nodes.size() - UPG_ROWS))
	for slot in UPG_ROWS:
		var row: Dictionary = upg_rows[slot]
		var i: int = upg_scroll + slot
		var on: bool = i < nodes.size()
		for k: String in ["btn", "icon", "name", "price"]:
			(row[k] as CanvasItem).visible = on
		(row["mor"] as CanvasItem).visible = false
		(row["lock"] as CanvasItem).visible = false
		if not on:
			row["id"] = ""
			continue
		var n: Dictionary = nodes[i]
		var g: Dictionary = n["row"]
		row["id"] = String(n["id"])
		(row["icon"] as TextureRect).texture = load("res://ui/upgrade_grid/icons/heartbud.png")
		(row["icon"] as TextureRect).modulate = Color(1, 1, 1) if String(g["status"]) != "cut" else Color(0.6, 0.6, 0.56)
		st(row["name"], String(g["label"]), F_INK if String(g["status"]) != "cut" else FADE)
		(row["price"] as Label).position.x = (58 + 125) * TS
		(row["price"] as Label).size.x = 42 * TS
		st(row["price"], String(g["status"]).to_upper(), LEAF if String(g["status"]) == "live" else (F_RED if String(g["status"]) == "cut" else F_INK_SOFT))
		skin(row["btn"], flat(Color("b3cf87"), Color("355d29"), 2, 3) if String(n["id"]) == upg_pick else flat(Color(1, 0.97, 0.88, 0.45), Color("7c6a4e"), 1, 3))
	st(bw["upg_more"], "")
	for nm2: String in ["upg_up", "upg_down"]:
		for k2: String in ["btn", "hl", "lbl"]:
			(bw[nm2][k2] as CanvasItem).visible = false
	for ch: Node in (bw["upg_pips"] as HBoxContainer).get_children():
		ch.queue_free()
	_confirm_state(false, "", "", "locked")
	if upg_pick == "":
		st(bw["rtitle"], "Gardens")
		st(bw["upg_scope"], "")
		st(bw["upg_desc"], "When Albi descends, the floor he leaves keeps its plants as a held garden with a Heartbud.")
		(bw["upg_big"] as TextureRect).texture = load("res://ui/upgrade_grid/icons/heartbud.png")
		st(bw["upg_eff_h"], "Upkeep / 30 s")
		st(bw["upg_eff"], "-")
		st(bw["upg_rank_h"], "Heartbud")
		st(bw["upg_rank"], "-")
		_focus_on(Rect2())
		return
	var gr: Dictionary = {}
	for n2: Dictionary in nodes:
		if String(n2["id"]) == upg_pick:
			gr = n2["row"]
	st(bw["rtitle"], String(gr["label"]))
	var stat_txt: String = {"live": "Live: still gets arrivals", "quiet": "Quiet: no arrivals · half upkeep", "cut": "Cut off: Heartbud lost"}.get(String(gr["status"]), "")
	st(bw["upg_scope"], stat_txt)
	(bw["upg_big"] as TextureRect).texture = load("res://ui/upgrade_grid/icons/heartbud.png")
	st(bw["upg_desc"], "%d plant%s. Income %.1f Morsels/min since held (%d in all)." % [int(gr["plants"]), "" if int(gr["plants"]) == 1 else "s", float(gr["per_min"]), int(gr["earned"])])
	st(bw["upg_eff_h"], "Upkeep / %d s" % int(gr["period"]))
	st(bw["upg_eff"], "%d Morsels" % int(gr["upkeep"]))
	st(bw["upg_rank_h"], "Heartbud")
	st(bw["upg_rank"], "%d / %d" % [ceili(float(gr["heartbud"])), int(gr["heartbud_max"])] if String(gr["status"]) != "cut" else "lost")
	_focus_on(Rect2())


func _refresh_upg_book(s: RtSim7) -> void:
	if upg_tab == "Gardens":
		_refresh_gardens_book(s)
		return
	var nodes: Array = _upg_nodes()
	if upg_pick == "" or not nodes.any(func(n: Dictionary) -> bool: return String(n["id"]) == upg_pick):
		upg_pick = String(nodes[0]["id"]) if not nodes.is_empty() else ""
	var states: Array = nodes.map(func(n: Dictionary) -> String: return String(s.buy_state(n["id"])["kind"]))
	var sig: String = "%s|%s|%d|%d|%s|%s|%d" % [upg_tab, upg_pick, upg_scroll, floori(s.food), str(s.ranks), str(states), bulk_n]
	if sig == book_sig:
		return
	book_sig = sig
	st(bw["ltitle"], "Albie's Upgrades" if group_of(upg_tab) == 0 else "%s Upgrades" % String(groups[group_of(upg_tab)]["label"]))
	st(bw["hint"], "Tap a row · tap Buy · Esc closes" if touch_ui else "←→ tab · ↑↓ choose · Enter buys · Esc closes")
	var pil: bool = is_pilot()
	for k3: String in ["bulk", "bulk_hl", "bulk_l"]:
		(bw[k3] as CanvasItem).visible = pil
	if pil:
		st(bw["bulk_l"], bulk_label())
		(bw["hint"] as Label).size.x = 128 * TS
	var gi: int = group_of(upg_tab)
	for i in upg_cats.size():
		var cat: Dictionary = upg_cats[i]
		var sel: bool = i == gi
		(cat["hl"] as Panel).add_theme_stylebox_override("panel", flat(Color("b3cf87"), Color("355d29"), 2, 3) if sel else flat(Color(1, 0.97, 0.88, 0.45), Color("7c6a4e"), 1, 3))
	var subs: Array = groups[gi]["lists"]
	var multi: bool = subs.size() > 1
	(bw["upg_blurb"] as Label).visible = not multi
	st(bw["upg_blurb"], String(groups[gi]["blurb"]))
	for j in upg_subs.size():
		var sb2: Dictionary = upg_subs[j]
		var on2: bool = multi and j < subs.size()
		(sb2["btn"] as Button).visible = on2
		(sb2["hl"] as Panel).visible = on2
		(sb2["lbl"] as Label).visible = on2
		sb2["list"] = String(subs[j]) if on2 else ""
		if on2:
			st(sb2["lbl"], String(subs[j]))
			(sb2["hl"] as Panel).add_theme_stylebox_override("panel", flat(Color("cfe0ad"), Color("355d29"), 1, 3) if String(subs[j]) == upg_tab else flat(Color(1, 0.97, 0.88, 0.3), Color("9a8a6c"), 1, 3))
	upg_scroll = clampi(upg_scroll, 0, maxi(0, nodes.size() - UPG_ROWS))
	var pick_i: int = nodes.map(func(n: Dictionary) -> String: return String(n["id"])).find(upg_pick)
	if upg_snap and pick_i >= 0 and (pick_i < upg_scroll or pick_i >= upg_scroll + UPG_ROWS):
		upg_scroll = clampi(pick_i - UPG_ROWS + 1 if pick_i >= upg_scroll + UPG_ROWS else pick_i, 0, maxi(0, nodes.size() - UPG_ROWS))
	upg_snap = false
	for slot in UPG_ROWS:
		var row: Dictionary = upg_rows[slot]
		var i: int = upg_scroll + slot
		var on: bool = i < nodes.size()
		for k: String in ["btn", "icon", "name", "price", "mor", "lock"]:
			(row[k] as CanvasItem).visible = on
		if not on:
			row["id"] = ""
			continue
		var n: Dictionary = nodes[i]
		var id: String = n["id"]
		row["id"] = id
		var kind: String = s.buy_state(id)["kind"]
		(row["icon"] as TextureRect).texture = load("res://ui/upgrade_grid/icons/%s.png" % s.icon_id(id))
		(row["icon"] as TextureRect).modulate = Color(1, 1, 1) if kind in ["ok", "owned", "unaffordable"] else Color(0.6, 0.6, 0.56)
		st(row["name"], String(n["label"]), F_INK if kind in ["ok", "owned", "unaffordable", "confirm_primary", "confirm_spec"] else FADE)
		(row["mor"] as TextureRect).visible = kind in ["ok", "unaffordable", "confirm_primary", "confirm_spec"]
		(row["lock"] as TextureRect).visible = kind in ["locked", "pending", "gone"]
		match kind:
			"owned":
				st(row["price"], "MAX", GOLDC)
				(row["price"] as Label).position.x = (58 + 129) * TS
				(row["price"] as Label).size.x = 40 * TS
			"locked", "pending", "gone":
				st(row["price"], "")
			_:
				(row["price"] as Label).position.x = (58 + 149) * TS
				(row["price"] as Label).size.x = 18 * TS
				st(row["price"], str(s.upgrade_cost(id)), F_RED if kind == "unaffordable" else F_INK)
		var sb: StyleBox
		if id == upg_pick:
			sb = flat(Color("b3cf87"), Color("355d29"), 2, 3)
		else:
			match kind:
				"ok", "confirm_primary", "confirm_spec":
					sb = flat(Color(1, 0.97, 0.88, 0.45), Color("7c6a4e"), 1, 3)
				"unaffordable":
					sb = flat(Color(0.95, 0.86, 0.8, 0.5), Color(0.61, 0.23, 0.16, 0.6), 1, 3)
				"owned":
					sb = flat(Color(0.93, 0.86, 0.65, 0.55), GOLDC, 1, 3)
				_:
					sb = flat(Color(0.85, 0.81, 0.72, 0.5), Color(0.55, 0.51, 0.44, 0.7), 1, 3)
		skin(row["btn"], sb)
	var paged: bool = nodes.size() > UPG_ROWS
	st(bw["upg_more"], ("%d–%d of %d · %s" % [upg_scroll + 1, mini(nodes.size(), upg_scroll + UPG_ROWS), nodes.size(), "drag to scroll" if touch_ui else "wheel / drag scrolls"]) if paged else "")
	for nm2: String in ["upg_up", "upg_down"]:
		var sbtn: Dictionary = bw[nm2]
		var can: bool = paged and (upg_scroll > 0 if nm2 == "upg_up" else upg_scroll < nodes.size() - UPG_ROWS)
		for k2: String in ["btn", "hl", "lbl"]:
			(sbtn[k2] as CanvasItem).visible = paged
		(sbtn["btn"] as Button).disabled = not can
		(sbtn["lbl"] as Label).add_theme_color_override("font_color", F_INK if can else FADE)
	# right page: the picked upgrade
	if upg_pick == "":
		st(bw["rtitle"], "Upgrades")
		st(bw["upg_scope"], "")
		_confirm_state(false, "", "", "locked")
		_focus_on(Rect2())
		return
	var u: Dictionary = s.upg[upg_pick]
	var tile: Dictionary = s.tile(upg_pick)
	var label: String = String(tile["label"])
	var r2: int = s.rank(upg_pick)
	var mx2: int = int(u["max"])
	var st2: Dictionary = s.buy_state(upg_pick)
	var kind2: String = st2["kind"]
	st(bw["rtitle"], label)
	st(bw["upg_scope"], "Affects: %s" % String(scopes.get(upg_pick, "Albi only")))
	(bw["upg_big"] as TextureRect).texture = load("res://ui/upgrade_grid/icons/%s.png" % s.icon_id(upg_pick))
	st(bw["upg_desc"], String(tile["description"]))
	if not bool(u["live"]):
		st(bw["upg_eff_h"], "Effect")
		st(bw["upg_eff"], "Not in this build yet")
	else:
		var now: String = s.effect_text(upg_pick)
		if r2 >= mx2:
			var sp: Array = _split_effect(now, now)
			st(bw["upg_eff_h"], sp[0] if sp[0] != "" else "Effect")
			st(bw["upg_eff"], sp[1] + "  (max)")
		else:
			var sp2: Array = _split_effect(now, s.effect_text(upg_pick, r2 + 1))
			st(bw["upg_eff_h"], sp2[0] if sp2[0] != "" else "Effect")
			st(bw["upg_eff"], "%s → %s" % [sp2[1], sp2[2]])
	st(bw["upg_rank_h"], "Rank")
	st(bw["upg_rank"], "%d / %d" % [r2, mx2])
	var pips: HBoxContainer = bw["upg_pips"]
	for ch: Node in pips.get_children():
		ch.queue_free()
	for p in mini(mx2, 6):
		var pr := TextureRect.new()
		pr.texture = t("pip_full" if p < r2 else ("pip_next" if p == r2 and kind2 == "ok" else "pip_empty"))
		pr.custom_minimum_size = Vector2(8, 8)
		pr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(pr)
	var cost: int = s.upgrade_cost(upg_pick)
	if upg_pick == "hunters_focus" and s.has_method("hit_chance"):
		var rd: float = float(s.P["dodge"]["prey"]["roach"]["dodge"])
		var fl2: float = float(s.P["dodge"]["hit_floor"])
		st(bw["upg_desc"], "%s Hit chance vs roach: %d%% → %d%%." % [String(tile["description"]), roundi(maxf(fl2, 1.0 - rd * (1.0 - s.albi_accuracy(r2))) * 100.0), roundi(maxf(fl2, 1.0 - rd * (1.0 - s.albi_accuracy(mini(r2 + 1, mx2)))) * 100.0)])
	match kind2:
		"confirm_primary":
			_confirm_state(true, "Choose path · %d Morsels" % cost, "Rival stops at rank %d · its ranks stay" % int(s.P["macro"]["support_cap"]), "ok")
		"confirm_spec":
			_confirm_state(true, "Specialize · %d Morsels" % cost, "Rank %d specialization" % (r2 + 1), "ok")
		"ok":
			_confirm_state(true, "Buy · %d Morsels" % cost if bulk_n == 1 or not is_pilot() else "%s · from %d Morsels" % [bulk_label().capitalize(), cost], "Rank %d → %d" % [r2, r2 + 1], "ok")
		"unaffordable":
			_confirm_state(false, "Need %d Morsels" % cost, "You have %d" % floori(s.food), "short")
		"owned":
			_confirm_state(false, "Max rank", String(st2["why"]).trim_suffix(".") if String(st2["why"]).begins_with("Three") else "Fully grown", "max")
		"pending":
			_confirm_state(false, "Coming later", "Not in this build yet", "locked")
		_:
			_confirm_state(false, "Locked", String(st2["why"]).trim_suffix("."), "locked")
	var ri: int = pick_i - upg_scroll
	_focus_on((upg_rows[ri]["btn"] as Button).get_rect() if ri >= 0 and ri < UPG_ROWS else Rect2())


## "Vine reach 60 px" / "Vine reach 75 px" -> ["Vine reach", "60 px", "75 px"] (shared leading words become the heading).
func _split_effect(a: String, b: String) -> Array:
	var wa: PackedStringArray = a.split(" ")
	var wb: PackedStringArray = b.split(" ")
	var n: int = 0
	while n < mini(wa.size(), wb.size()) - 1 and wa[n] == wb[n] and not wa[n].is_valid_float():
		n += 1
	if a == b:
		n = 0
		while n < wa.size() - 1 and not wa[n].is_valid_float() and not wa[n].begins_with("x"):
			n += 1
	var head: String = " ".join(wa.slice(0, n))
	return [head, " ".join(wa.slice(n)), " ".join(wb.slice(n))]
