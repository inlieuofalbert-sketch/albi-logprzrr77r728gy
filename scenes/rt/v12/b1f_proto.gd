extends "res://scenes/rt/v12/feeding_sequence.gd"
## 77.87-77.90 B1F prototype: the feeding sequence world (RtSimMeals) with
##   - Lantern Roaches: the existing roach sprite plus a soft additive glow; each one carries a PointLight2D that casts
##     real 2D shadows (LightOccluder2D footprints on Albi, plants, vermin) onto the floor layer only. World layer,
##     behind every HUD layer. Dead lantern roaches keep glowing and fade.
##   - blood: bites (melee plants, Albi) and meals (Albi's grip, the Wide Maw, the backup mouth) throw blood hits,
##     droplets and floor splats from the Goddot2 effects kit.
##   - the four B1F views from Will's ivy mockups: Combat (Plant / Heal / Feeding), Selected Plant (Unit Pinwheel +
##     side panel), Feeding Routes, Evolution (Sprout over Needle / Thorn / Seed boards).
## Text is Roboto Condensed (medium 500 for descriptions, semibold 600 for headings, costs and ranks) drawn at the
## 2x display resolution so it stays sharp; every pixel-art piece stays nearest-filtered and snapped to whole native px.
## Keys: Esc back / close, 1 Plant, H Heal, F Feeding Routes, Space pause, R restart. B1F_SHOTS=<dir> saves frames,
## B1F_SCRIPT=1 runs the verification walkthrough (two selections, one purchase, an unaffordable try, locked hover,
## maxed inspect, an edge selection, Feeding Routes, branch switching, Evolve).

const PWK := "res://art/ui_pinwheel_v1/"
const IVY := "res://art/ui_ivy_v1/"
const FX := "res://art/goddot2_kit_v1/fx/"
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

var mode := "combat"            # combat | plant | feeding | evolve
var sel_id := -1                # selected plant id
var sel_petal := 0
var hover_petal := -1
var pressed := {}               # petal index -> time pressed
var evo_pick := 0               # 0 needle, 1 thorn, 2 seed
var placing := ""
var ui: Control
var fm: FontVariation           # medium 500
var fs: FontVariation           # semibold 600
var PWJ: Dictionary = {}
var hit: Array = []             # [Rect2, action] for this frame (display px)
var mouse := Vector2(-99, -99)
var note := ""
var note_t := -9.0
var lights: Array = []          # PointLight2D pool
var occl: Array = []            # LightOccluder2D pool
var glow_n: Node2D
var blood: Array = []           # {kind, frames, pos, t0, fps}
var splats: Array = []          # {name, pos, t0}
var fx_tex: Dictionary = {}
var fx_meta: Dictionary = {}
var script_on := false
var steps: Array = []
var step_i := 0
var step_t := 0.0
var cursor := Vector2(-99, -99)
var spent_log: Array = []
var lost_marks: Array = []
var road_ticks: int = 0
var picker := false
var flower_i := 0
const FLOWERS := ["flower_pink", "flower_hearts", "flower_sun", "flower_puffs", "flower_bells", "flower_stars", "flower_trumpets", "flower_roses"]
const BLOOMS := ["bloom_needle", "bloom_thorn", "bloom_seed", "bloom_bark"]


func _label(sp: String) -> String:
	return String(sim.pc_of(sp).get("label", sp)) if sp != "sprout" else "Sprout"


func _ready() -> void:
	script_on = OS.has_environment("B1F_SCRIPT")
	super._ready()
	shots_dir = OS.get_environment("B1F_SHOTS")
	if OS.has_environment("B1F_END"):
		end_t = float(OS.get_environment("B1F_END"))
	var base: FontFile = load(FONT)
	fm = FontVariation.new()
	fm.base_font = base
	fm.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
	fs = FontVariation.new()
	fs.base_font = base
	fs.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	PWJ = JSON.parse_string(FileAccess.get_file_as_string(PWK + "pinwheel_regions.json"))
	tex["pw"] = load(PWK + "pinwheel_atlas.png")
	tex["ivy_tl"] = load(IVY + "ivy_top_left.png")
	tex["ivy_br"] = load(IVY + "ivy_bottom_right.png")
	tex["rat_king"] = load("res://art/lairs_v1/rat_king_native.png")
	J["lantern"] = JSON.parse_string(FileAccess.get_file_as_string("res://art/lantern_tree_v1/lantern_tree.json"))
	for tk: String in ["lesser", "greater"]:
		tex[tk + "_body"] = load("res://art/lantern_tree_v1/%s_body.png" % tk)
		tex[tk + "_flame"] = load("res://art/lantern_tree_v1/%s_flame.png" % tk)
	J["garden"] = JSON.parse_string(FileAccess.get_file_as_string("res://art/heartbloom_garden_v1/sprites.json"))
	for k: String in J["garden"]:
		tex[k] = load("res://art/heartbloom_garden_v1/%s.png" % k)
	fx_meta = JSON.parse_string(FileAccess.get_file_as_string(FX + "fx.json"))
	for n: String in ["hit_1", "hit_2", "hit_3", "hit_4", "droplets_1", "droplets_2", "droplets_3", "droplets_4", "splat_small", "splat_wide", "splat_scatter"]:
		fx_tex[n] = load(FX + n + ".png")
	hud.visible = false
	_setup_lighting()
	_attach_roots()
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ui.draw.connect(_draw_ui)
	layer.add_child(ui)
	if script_on:
		if OS.get_environment("B1F_SCRIPT") == "lantern":
			_build_lantern_script()
		elif OS.get_environment("B1F_SCRIPT") == "ants":
			_build_ants_script()
		elif OS.get_environment("B1F_SCRIPT") == "roots":
			_build_roots_script()
		elif OS.get_environment("B1F_SCRIPT") == "factions":
			_build_factions_script()
		elif OS.get_environment("B1F_SCRIPT") == "garden":
			_build_garden_script()
		else:
			_build_script()


func use_garden() -> bool:
	return true


func gsim() -> RtSimGarden:
	return sim as RtSimGarden


func bsim() -> RtSimB1F:
	return sim as RtSimB1F


func rsim() -> RtSimRoots:
	return sim as RtSimRoots


func asim() -> RtSimAnts:
	return sim as RtSimAnts


func lsim() -> RtSimLantern:
	return sim as RtSimLantern


var logi_mode: String = ""   # "" | "mark" | "order"


var fog_node: RootFog
var fog_layer: CanvasLayer
var rn_host: Node2D


## Put the sim's root network (routes + growth, owned by the simulation) under the plants, and the fog above
## the world art and below every HUD layer. Called after every restart (a new sim has a new network).
func _attach_roots() -> void:
	if rn_host == null:
		rn_host = Node2D.new()
		rn_host.light_mask = 1
		vp.add_child(rn_host)
		vp.move_child(rn_host, world.get_index() + 1)
		fog_layer = CanvasLayer.new()
		fog_layer.layer = 2
		vp.add_child(fog_layer)
		fog_node = RootFog.new()
		fog_layer.add_child(fog_node)
	for ch in rn_host.get_children():
		rn_host.remove_child(ch)
	var r: RtSimRoots = rsim()
	if r != null:
		r.rn.light_mask = 1
		r.rn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rn_host.add_child(r.rn)
	fog_layer.visible = r != null and r.fog_on


func _update_fog() -> void:
	var r: RtSimRoots = rsim()
	if r == null or not r.fog_on:
		return
	if r.fog_dirty:
		r.fog_dirty = false
		fog_node.set_mask(r.fog_size, r.fog, int(r.RD["fog"]["sample_px"]))


func seen(n: Vector2) -> bool:
	var r: RtSimRoots = rsim()
	return r == null or r.fog_at(n) == 2


func _restart() -> void:
	super._restart()
	sim.force_lantern = 1          # the roach that walks to the Wide Maw is a lantern roach
	var nd: Dictionary = MealScenario.put(sim, "needle", Vector2(214, 132))   # a Needle the player can evolve
	nd["micro"] = {"m_needle_range": 6, "m_needle_skin": 50}   # one maxed petal to inspect
	nd["max_hp"] = float(nd["max_hp"]) + float(sim.micro_def("m_needle_skin")["values"][50])
	nd["hp"] = nd["max_hp"]
	sim.sun = 12.0
	sim.mage_mana = 8.0
	sim.food = 60.0
	waves_done = {}
	var scr: String = OS.get_environment("B1F_SCRIPT")
	bsim().lairs_on = scr == "" or scr == "factions" or scr == "roots"
	rsim().fog_on = scr == "" or scr == "roots"
	if scr == "ants":
		_setup_ants_test()
	if scr == "lantern":
		_setup_lantern_test()
	if vp != null:
		_attach_roots()
	mode = "combat"
	sel_id = -1


# ============================ lighting: lantern roaches on the world layer ============================

func _setup_lighting() -> void:
	var cm := CanvasModulate.new()
	var a: Array = sim.M["lantern"]["ambient"]
	cm.color = Color(a[0], a[1], a[2])
	vp.add_child(cm)
	glow_n = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_n.material = mat
	glow_n.light_mask = 0
	glow_n.draw.connect(_draw_glow)
	vp.add_child(glow_n)
	vp.move_child(glow_n, act.get_index() + 1)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	tex["light"] = gt


func _light(i: int) -> Array:
	while lights.size() <= i:
		var floor_l := PointLight2D.new()
		floor_l.texture = tex["light"]
		floor_l.range_item_cull_mask = 1       # the floor: takes the shadows
		floor_l.shadow_enabled = true
		floor_l.shadow_item_cull_mask = 1
		floor_l.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		floor_l.shadow_filter_smooth = 2.0
		floor_l.shadow_color = Color(0, 0, 0, 0.55)
		vp.add_child(floor_l)
		var act_l := PointLight2D.new()
		act_l.texture = tex["light"]
		act_l.range_item_cull_mask = 2         # actors: lit, but they don't shadow themselves
		vp.add_child(act_l)
		lights.append([floor_l, act_l])
	return lights[i]


func _occluder(i: int) -> LightOccluder2D:
	while occl.size() <= i:
		var o := LightOccluder2D.new()
		o.occluder_light_mask = 1
		var poly := OccluderPolygon2D.new()
		poly.cull_mode = OccluderPolygon2D.CULL_DISABLED
		o.occluder = poly
		vp.add_child(o)
		occl.append(o)
	return occl[i]


func _foot(o: LightOccluder2D, p: Vector2, w: float) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a: float = TAU * k / 10.0
		pts.append(Vector2(cos(a) * w * 0.5, sin(a) * w * 0.22 - 1.0))
	o.occluder.polygon = pts
	o.position = p
	o.visible = true


func _update_lights() -> void:
	var f: Dictionary = sim.fl()
	var L: Dictionary = sim.M["lantern"]
	var col: Color = Color(L["color"][0], L["color"][1], L["color"][2])
	var srcs: Array = []
	for e: Dictionary in f["enemies"]:
		if sim.lantern_glow(e) > 0.0 and seen(sim.native_of(e["pos"])):
			srcs.append([sim.native_of(e["pos"]) + Vector2(0, -5), 1.0, int(e["id"])])
	for b: Dictionary in f["bodies"]:
		var g: float = sim.lantern_glow(b)
		if g > 0.0:
			srcs.append([sim.native_of(b["pos"]) + Vector2(0, -3), g, int(b["id"])])
	var ls: RtSimLantern = lsim()
	if ls != null:
		for c: Dictionary in f["plants"]:
			if String(c["species"]) == "root_node" and float(c["grow"]) > 0.05:
				var Lc: Dictionary = ls.light_of(c)
				srcs.append([sim.native_of(c["pos"]) + Vector2(0, -20 if ls.tier_of(c) >= 1 else -6), float(Lc["energy"]) / float(L["energy"]) * 0.85, int(c["id"]), float(Lc["range"]) if ls.tier_of(c) < 1 else maxf(float(Lc["range"]), float(Lc["reveal"])), Color(1.0, 0.78, 0.42) if ls.tier_of(c) >= 1 else Color(0.75, 0.9, 0.6)])
	for i in lights.size():
		lights[i][0].visible = false
		lights[i][1].visible = false
	for i in srcs.size():
		var pair: Array = _light(i)
		var fl_k: float = 1.0 + float(L["flicker"]) * (sin(t * 11.0 + float(srcs[i][2])) * 0.6 + sin(t * 23.7 + float(srcs[i][2]) * 3.1) * 0.4)
		for li: PointLight2D in pair:
			li.visible = true
			li.position = srcs[i][0]
			li.color = srcs[i][4] if (srcs[i] as Array).size() > 4 else col
			li.energy = float(L["energy"]) * float(srcs[i][1]) * fl_k
			li.texture_scale = (float(srcs[i][3]) if (srcs[i] as Array).size() > 3 else float(L["range_native"])) * 2.0 / 256.0
		pair[1].energy *= 0.7
	# shadow casters: Albi, plants, vermin (not the light's own roach)
	var n: int = 0
	_foot(_occluder(n), Vector2(240, 167), 34.0)
	n += 1
	for c: Dictionary in f["plants"]:
		_foot(_occluder(n), sim.native_of(c["pos"]) + Vector2(0, 1), 16.0 if String(c["species"]) != "wide_maw" else 24.0)
		n += 1
	for e2: Dictionary in f["enemies"]:
		if sim.lantern_glow(e2) > 0.0:
			continue
		_foot(_occluder(n), sim.native_of(e2["pos"]), 10.0)
		n += 1
	_foot(_occluder(n), sim.nv(sim.M["backup"]["pos_native"]), 30.0)
	n += 1
	for i2 in range(n, occl.size()):
		occl[i2].visible = false


func _draw_glow() -> void:
	var f: Dictionary = sim.fl()
	var L: Dictionary = sim.M["lantern"]
	var col: Color = Color(L["color"][0], L["color"][1], L["color"][2])
	var list: Array = []
	for e: Dictionary in f["enemies"]:
		if sim.lantern_glow(e) > 0.0 and seen(sim.native_of(e["pos"])):
			list.append([sim.native_of(e["pos"]) + Vector2(0, -4), 1.0, int(e["id"])])
	for b: Dictionary in f["bodies"]:
		if sim.lantern_glow(b) > 0.0 and int(sim.backup["body"]) != int(b["id"]):
			list.append([sim.native_of(b["pos"]) + Vector2(0, -2), sim.lantern_glow(b), int(b["id"])])
	for it: Array in list:
		var p: Vector2 = it[0]
		var k: float = float(it[1]) * (0.85 + 0.15 * sin(t * 6.0 + float(it[2])))
		# soft bloom (not pixel art): wide halo + hot core on the roach's abdomen
		glow_n.draw_texture_rect(tex["light"], Rect2(p - Vector2(26, 18), Vector2(52, 36)), false, Color(col.r, col.g * 0.9, col.b * 0.5, 0.35 * k))
		glow_n.draw_texture_rect(tex["light"], Rect2(p - Vector2(8, 6), Vector2(16, 12)), false, Color(1.0, 0.95, 0.7, 0.85 * k))
		glow_n.draw_texture_rect(tex["light"], Rect2(p - Vector2(3, 2.5), Vector2(6, 5)), false, Color(1, 1, 0.9, k))


func _draw_mob(w: Node2D, e: Dictionary) -> void:
	if not seen(sim.native_of(e["pos"])):
		return   # unknown units stay hidden (fog of war)
	if bool(e.get("stealth", false)) and not bool(e.get("revealed", false)):
		return   # stealth vermin: invisible until a Lantern Tree reveals them
	super._draw_mob(w, e)
	if bool(e.get("stealth", false)):
		var p: Vector2 = sim.native_of(e["pos"]).round()
		w.draw_arc(p + Vector2(0, -5), 8.0, 0, TAU, 16, Color(1.0, 0.85, 0.45, 0.5 + 0.3 * sin(t * 9.0)), 1.0)


func _draw_icon(w: Node2D, f: Dictionary, b: Dictionary) -> void:
	if not seen(sim.native_of(b["pos"])):
		return
	super._draw_icon(w, f, b)


func _draw_plant(w: Node2D, c: Dictionary) -> void:
	var sp: String = c["species"]
	if sp == "root_node" and lsim() != null and lsim().tier_of(c) >= 1:
		var tk2: String = "lesser" if lsim().tier_of(c) == 1 else "greater"
		var m3: Dictionary = J["lantern"][tk2]
		var lp: Vector2 = sim.native_of(c["pos"]).round()
		_shadow(w, lp, float(m3["size"][0]) * 0.8)
		w.draw_texture(tex[tk2 + "_body"], lp - Vector2(m3["pivot"][0], m3["pivot"][1]))   # bark, leaves and bowl stay still
		var fc: Vector2 = Vector2(m3["flame_cell"][0], m3["flame_cell"][1])
		var frn: int = int(t * 7.0 + float(c["id"])) % int(m3["flame_frames"])
		var wk: Vector2 = (lp + Vector2(m3["wick_from_pivot"][0], m3["wick_from_pivot"][1])).round()
		w.draw_texture_rect_region(tex[tk2 + "_flame"], Rect2(wk - Vector2(m3["flame_pivot"][0], m3["flame_pivot"][1]), fc), Rect2(frn * fc.x, 0, fc.x, fc.y))
		return
	if sp == "root_node":
		var rp: Vector2 = sim.native_of(c["pos"]).round()
		var g3: float = clampf(float(c["grow"]), 0.0, 1.0)
		var SA: Texture2D = rsim().rn.SURFACE_ATLAS
		_shadow(w, rp, 18)
		# stand-in body from the surface atlas: moss bed, a root knot and two leaves (Lantern Tree art replaces it)
		w.draw_texture_rect_region(SA, Rect2(rp - Vector2(12, 14), Vector2(24, 24)), Rect2(0, 72, 24, 24))
		w.draw_texture_rect_region(SA, Rect2(rp - Vector2(12, 14 + 4 * g3), Vector2(24, 24)), Rect2(120, 0, 24, 24))
		if g3 >= 1.0:
			w.draw_texture_rect_region(SA, Rect2(rp - Vector2(16, 24), Vector2(24, 24)), Rect2(0, 24, 24, 24))
			w.draw_texture_rect_region(SA, Rect2(rp - Vector2(6, 22), Vector2(24, 24)), Rect2(24, 24, 24, 24))
		return
	if sp == "flower_fruit":
		var fp: Vector2 = sim.native_of(c["pos"]).round()
		var fm2: Dictionary = J["garden"]["flower_puffs"]
		var gk: float = 0.5 + 0.5 * clampf(float(c["grow"]), 0.0, 1.0)
		var fsz: Vector2 = Vector2(fm2["size"][0], fm2["size"][1]) * gk
		_shadow(w, fp, fsz.x * 0.8)
		w.draw_texture_rect(tex["flower_puffs"], Rect2((fp - Vector2(fm2["pivot"][0], fm2["pivot"][1]) * gk).round(), fsz.round()), false, Color(1.0, 0.85, 0.75))
		return
	if sp == "bloom_ant":
		var ap: Vector2 = sim.native_of(c["pos"]).round()
		if not tex.has("ant_bloom"):
			tex["ant_bloom"] = load("res://art/root_surface_v1/Ant_Bloom.png")
		_shadow(w, ap, 16)
		w.draw_texture(tex["ant_bloom"], ap - Vector2(16, 24), Color(1, 1, 1) if float(c["grow"]) >= 1.0 else Color(0.75, 0.85, 0.75))
		return
	if sp == "albi_clone":
		var cp: Vector2 = sim.native_of(c["pos"]).round()
		var g2: float = clampf(float(c["grow"]), 0.0, 1.0)
		var k2: float = 0.5 * (0.5 + 0.5 * g2)
		_shadow(w, cp, 22.0 * g2 + 6.0)
		w.draw_texture_rect_region(tex["rat_body"], Rect2((cp - Vector2(61, 38) * k2).round(), (Vector2(80, 56) * k2).round()), Rect2(0, 0, 80, 56), Color(0.92, 1.0, 0.92) if g2 >= 1.0 else Color(0.7, 0.85, 0.7))
		return
	if J.has("garden") and J["garden"].has(sp):
		var gp: Vector2 = sim.native_of(c["pos"]).round()
		var gm: Dictionary = J["garden"][sp]
		var g: float = clampf(float(c["grow"]), 0.0, 1.0)
		var sc: float = 0.45 + 0.55 * g      # grows in place, anchor fixed on the ground
		var sz: Vector2 = Vector2(gm["size"][0], gm["size"][1]) * sc
		var pv: Vector2 = Vector2(gm["pivot"][0], gm["pivot"][1]) * sc
		_shadow(w, gp, sz.x * 0.8)
		w.draw_texture_rect(tex[sp], Rect2((gp - pv).round(), sz.round()), false, Color(1, 1, 1) if g >= 1.0 else Color(0.8, 0.9, 0.8))
		return
	if J["forms"].has(sp) and sp != "needle":
		var p: Vector2 = sim.native_of(c["pos"]).round()
		var m: Dictionary = J["forms"][sp]
		if not tex.has("form_" + sp):
			tex["form_" + sp] = load("res://art/sprout_forms_v1/%s.png" % sp)
		_shadow(w, p, 14)
		w.draw_texture(tex["form_" + sp], p - Vector2(m["pivot"][0], m["pivot"][1]))
		return
	super._draw_plant(w, c)


var waves_done: Dictionary = {}


func _lantern_waves() -> void:
	for wv: Array in [[1.0, 2, Vector2(470, 150)], [30.0, 3, Vector2(470, 225)]]:
		var key: String = str(wv[0])
		if t >= float(wv[0]) and not waves_done.has(key):
			waves_done[key] = true
			sim.force_lantern += int(wv[1])
			for k in int(wv[1]):
				var e: Dictionary = sim.spawn_at("roach", sim.native_to_ground(wv[2] + Vector2(k * 10, k * 14)))
				e["aware"] = true
				e["wander"] = false


# ============================ blood ============================

const BITERS := ["sprout", "wide_maw", "tank", "tank_pads", "tank_hook", "tank_jaws", "bristle", "shield", "anchor"]


func _blood(p: Vector2, big: bool, splat: bool = true) -> void:
	blood.append({"frames": ["hit_1", "hit_2", "hit_3", "hit_4"], "pos": p, "t0": t, "fps": 20.0})
	if big:
		blood.append({"frames": ["droplets_1", "droplets_2", "droplets_3", "droplets_4"], "pos": p + Vector2(0, -4), "t0": t, "fps": 12.0})
	if splat:
		splats.append({"name": ["splat_small", "splat_wide", "splat_scatter"][randi() % 3] if big else "splat_small", "pos": p + Vector2(0, 2), "t0": t})
		if splats.size() > 14:
			splats.pop_front()


func _fx_draw(w: Node2D, name: String, p: Vector2, a: float = 1.0) -> void:
	var m: Dictionary = fx_meta[name]
	var pv: Vector2 = Vector2(m["cell_pivot"][0], m["cell_pivot"][1]) - Vector2(0, 24)
	w.draw_texture(fx_tex[name], (p - pv * 0.5).round(), Color(1, 1, 1, a))


func _draw_floor_extra(w: Node2D) -> void:
	for s0: Dictionary in splats:
		var age: float = t - float(s0["t0"])
		_fx_draw(w, s0["name"], s0["pos"], clampf(1.4 - age / 12.0, 0.0, 0.9))


func _draw_top(w: Node2D) -> void:
	super._draw_top(w)
	var g: RtSimGarden = gsim()
	if g == null:
		return
	var f: Dictionary = sim.fl()
	# buffed units: a small sparkle over every unit a live Heartbloom is boosting
	for c: Dictionary in f["plants"]:
		var bk: String = g.bloom_for(c)
		if bk != "":
			var p: Vector2 = sim.native_of(c["pos"]).round() + Vector2(7, -26)
			var a: float = 0.6 + 0.4 * sin(t * 4.0 + float(c["id"]))
			var col: Color = {"bloom_needle": Color("d8f070"), "bloom_thorn": Color("ff8a6a"), "bloom_seed": Color("ffd050"), "bloom_bark": Color("c89a62")}[bk]
			w.draw_line(p + Vector2(-2, 0), p + Vector2(2, 0), Color(col.r, col.g, col.b, a), 1.0)
			w.draw_line(p + Vector2(0, -2), p + Vector2(0, 2), Color(col.r, col.g, col.b, a), 1.0)
	var rr: RtSimRoots = rsim()
	if rr != null and rr.ant_bonus() > 0.0:
		for a: Dictionary in sim.ants:
			if float(a.get("road_mult", 1.0)) > 1.0:
				var ap: Vector2 = sim.native_of(a["pos"]).round() + Vector2(-6, -14)
				w.draw_string_outline(ThemeDB.fallback_font, ap, "+%d%%" % int(round((float(a["road_mult"]) - 1.0) * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 2, Color(0, 0, 0))
				w.draw_string(ThemeDB.fallback_font, ap, "+%d%%" % int(round((float(a["road_mult"]) - 1.0) * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("e9b25e"))
	for m: Dictionary in lost_marks.duplicate():
		var age: float = t - float(m["t0"])
		if age > 3.0:
			lost_marks.erase(m)
			continue
		var q: Vector2 = (m["pos"] as Vector2) + Vector2(-20, -30 - age * 4)
		w.draw_string_outline(ThemeDB.fallback_font, q.round(), m["label"] + " lost", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color(0, 0, 0, 1.0 - age / 3.0))
		w.draw_string(ThemeDB.fallback_font, q.round(), m["label"] + " lost", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.55, 0.45, 1.0 - age / 3.0))


func _draw_lairs(w: Node2D) -> void:
	var b: RtSimB1F = bsim()
	if b == null or not b.lairs_on:
		return
	for lr: Dictionary in b.lairs:
		var p: Vector2 = sim.native_of(lr["pos"]).round()
		var pulse: float = clampf(1.0 - float(lr["spawn_left"]) / float(lr["every"]), 0.0, 1.0)
		_shadow(w, p, 44)
		if String(lr["id"]) == "rat_king":
			var fr: int = int(t * 6.0) % 8
			w.draw_texture_rect_region(tex["rat_king"], Rect2(p - Vector2(32, 52), Vector2(64, 55)), Rect2(fr * 64, 0, 64, 55))
		else:
			# Roach Queen stand-in: the roach sprite at 2x with a royal tint (no Queen sheet yet)
			var d: Dictionary = anim["vermin"]["roach"]
			var c: int = int(d["cell"][0])
			var fr2: int = int(t * 8.0) % int(d["actions"]["walk"]["frames"])
			w.draw_texture_rect_region(tex["walk_roach"], Rect2(p - Vector2(d["pivot"][0], d["pivot"][1]) * 2.0, Vector2(c, c) * 2.0), Rect2(fr2 * c, 2 * c, c, c), Color(1.0, 0.72, 1.05))
			w.draw_line(p + Vector2(-6, -27), p + Vector2(6, -27), Color("e9b25e"), 2.0)
			for k in 3:
				w.draw_line(p + Vector2(-5 + k * 5, -27), p + Vector2(-5 + k * 5, -31), Color("e9b25e"), 1.0)
		# breeding pulse
		w.draw_arc(p + Vector2(0, -2), 10.0 + 8.0 * pulse, 0, TAU, 20, Color(1, 0.8, 0.5, 0.35 * pulse), 1.0)


func _draw_floor_extra2(w: Node2D) -> void:
	pass


func _draw_logistics(w: Node2D) -> void:
	var a: RtSimAnts = asim()
	if a == null:
		return
	var SA: Texture2D = a.rn.SURFACE_ATLAS
	var LR: Dictionary = {"leaf_ivy_lobed": Rect2(0, 24, 24, 24), "leaf_heart": Rect2(24, 24, 24, 24), "leaf_oak": Rect2(48, 24, 24, 24), "leaf_willow": Rect2(72, 24, 24, 24)}
	for it: Dictionary in a.items:
		if not String(it["state"]) in ["ripe", "dropped", "carried"] or not seen(it["pos"]):
			continue
		var p: Vector2 = (it["pos"] as Vector2).round()
		if String(it["kind"]) == "fruit":
			w.draw_circle(p + Vector2(0, 1), 2.6, Color(0, 0, 0, 0.5))
			w.draw_circle(p, 2.2, Color("e2702f"))
			w.draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), Color("ffd08a"))
			w.draw_rect(Rect2(p + Vector2(0, -3), Vector2(1, 1)), Color("4f7a2a"))
		else:
			w.draw_texture_rect_region(SA, Rect2(p - Vector2(6, 7), Vector2(12, 12)), LR.get(String(it["type"]), Rect2(0, 24, 24, 24)))
		if String(it["state"]) == "dropped":
			w.draw_arc(p, 4.0, 0, TAU, 10, Color(1, 0.85, 0.4, 0.6 + 0.4 * sin(t * 6.0)), 1.0)
	var aw: Dictionary = J["ant_walk"]
	for m: Dictionary in a.medics:
		var p2: Vector2 = sim.native_of(m["pos"]).round()
		var dn: String = String(RtSimMeals.DIRS[int(m.get("face", 0))]).to_lower()
		var frames: Array = aw["animations"]["walk_" + dn]
		var moving: bool = String(m["state"]) in ["go", "carry"]
		var rr: Array = frames[int(float(m["t"]) * 10.0) % frames.size()] if moving else frames[0]
		w.draw_texture_rect_region(tex["ant_walk"], Rect2(p2 - Vector2(8, 10), Vector2(16, 16)), Rect2(rr[0], rr[1], rr[2], rr[3]), Color(1.25, 1.2, 1.15))
		# medic mark: a tiny white cross on a red dot
		w.draw_rect(Rect2(p2 + Vector2(-1, -10), Vector2(3, 3)), Color("c83b3b"))
		w.draw_rect(Rect2(p2 + Vector2(0, -10), Vector2(1, 3)), Color.WHITE)
		w.draw_rect(Rect2(p2 + Vector2(-1, -9), Vector2(3, 1)), Color.WHITE)
		if String(m["state"]) == "work":
			var a0: float = 0.5 + 0.5 * sin(t * 10.0)
			w.draw_circle(p2 + Vector2(0, -14), 1.5, Color(0.6, 1.0, 0.7, a0))
	for n: Vector2 in a.designated:
		w.draw_arc(n, 5.0, 0, TAU, 12, Color(0.95, 0.75, 0.35, 0.8), 1.0)
		w.draw_line(n + Vector2(-2, 0), n + Vector2(2, 0), Color(0.95, 0.75, 0.35), 1.0)
		w.draw_line(n + Vector2(0, -2), n + Vector2(0, 2), Color(0.95, 0.75, 0.35), 1.0)


func _draw_act_extra(w: Node2D) -> void:
	_draw_lairs(w)
	_draw_logistics(w)
	for b0: Dictionary in blood.duplicate():
		var k: int = int((t - float(b0["t0"])) * float(b0["fps"]))
		if k >= (b0["frames"] as Array).size():
			blood.erase(b0)
			continue
		_fx_draw(w, b0["frames"][k], b0["pos"])


func _tick() -> void:
	_lantern_waves()
	super._tick()
	var f: Dictionary = sim.fl()
	for e: Dictionary in sim.events:
		match String(e["fx"]):
			"plant_bite":
				if String(e.get("species", "")) in BITERS or String(e.get("species", "")) == "":
					var cp: Variant = e.get("contact", e["pos"])
					_blood(sim.native_of(cp if cp is Vector2 else e["pos"]), false, randf() < 0.5)
			"albi_bite":
				_blood(sim.native_of(e["pos"]), false)
			"kill":
				if String(e.get("by", "")) in ["albi", "plant"]:
					_blood(sim.native_of(e["pos"]), true)
			"swallow":
				match String(e["who"]):
					"albi":
						_blood(Vector2(240, 156), true, false)
					"wide_maw":
						_blood(sim.native_of(e["pos"]), true)
					"backup":
						_blood(sim.nv(sim.M["backup"]["mouth_native"]), true)
	for e2: Dictionary in sim.events:
		if String(e2["fx"]) == "bloom_lost":
			_note("%s lost: %d %s unit%s lose the buff" % [String(e2["label"]), int(e2["affected"]), String(e2["specialty"]), "" if int(e2["affected"]) == 1 else "s"])
			lost_marks.append({"pos": sim.native_of(e2["pos"]), "t0": t, "label": String(e2["label"])})
			if script_on:
				var nd1: Dictionary = {}
				for c5: Dictionary in sim.fl()["plants"]:
					if String(c5["species"]) == "needle":
						nd1 = c5
				if String(e2["species"]) == "bloom_ant":
					log_check("Ant Bloom lost -> ant road bonus now %.2f" % rsim().ant_bonus())
				else:
					log_check("%s lost (affected %d) -> a Needle's cooldown back to %.2f s" % [String(e2["label"]), int(e2["affected"]), float(sim.unit_pc(nd1)["cooldown"]) if not nd1.is_empty() else -1.0])
		elif String(e2["fx"]) == "war_bite":
			_blood(sim.native_of(e2["pos"]), false, randf() < 0.3)
		elif String(e2["fx"]) == "joint_raid":
			_note("The Rat King and the Roach Queen raid together!")
			if script_on:
				log_check("joint raid: %d rats + roaches head for Albi" % sim.fl()["enemies"].filter(func(e3: Dictionary) -> bool: return bool(e3.get("raid", false))).size())
		elif String(e2["fx"]) == "clone_lost":
			_note("An Albi Clone was eaten")
		elif String(e2["fx"]) == "flower_lost":
			_note("A garden flower was eaten: its draw is gone")
			if script_on:
				log_check("flower %d eaten; garden range now %.0f" % [int(e2["id"]), float(gsim().garden_draw()["range"])])
	# the rootvine's grip on the prey (close-up frame 26) draws blood at the grip
	if not sim.meal.is_empty() and String(sim.meal["phase"]) == "local" and int(sim.meal["tick"]) == 26:
		_blood(sim.stage_native(String(sim.meal["sock"])) + Vector2(0, -2), false, true)
	if script_on and dmg_on_carry and asim() != null and not asim().medics.is_empty() and String(asim().medics[0]["state"]) == "carry":
		dmg_on_carry = false
		var a9: RtSimAnts = asim()
		var rid9: StringName = a9.roads.keys()[0]
		a9.damage_road(rid9, float(a9.RD["roads"]["hp"]) * 0.7, "rat")
		log_check("road hit to %.0f hp while the medic carries item %d" % [float(a9.roads[rid9]["hp"]), int(a9.medics[0]["carry"])])
		_note("The root road is hit during the delivery!")
	for sw: Dictionary in stealth_watch:
		var se: Dictionary = sw["e"]
		if float(sw["first"]) < 0.0 and sim.fl()["enemies"].has(se) and bool(se.get("revealed", false)):
			sw["first"] = sim.native_of(se["pos"]).x
			log_check("stealth roach revealed at x %.0f (tree tier %d, %.1f s after entering); now targetable" % [float(sw["first"]), int(sw["tier"]), t - float(sw["t0"])])
			_note("Revealed by the lantern!")
	if script_on:
		_run_script()
		for a: Dictionary in sim.ants:
			if float(a.get("road_mult", 1.0)) > 1.0:
				road_ticks += 1


func _process(d: float) -> void:
	super._process(d)
	_update_fog()
	_update_lights()
	glow_n.queue_redraw()
	if note != "" and t - note_t > 3.0:
		note = ""
	ui.queue_redraw()


# ============================ coordinates ============================

func S(n: Vector2) -> Vector2:
	return view.position + n * view.scale.x


func N(sp: Vector2) -> Vector2:
	return (sp - view.position) / view.scale.x


func K() -> float:
	return view.scale.x


func sel() -> Dictionary:
	return sim.plant_anywhere(sel_id) if sel_id >= 0 else {}


# ============================ input (UI first, then the map) ============================

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse = e.position
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		click(e.position)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		placing = ""
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				back()
			KEY_1:
				if mode == "combat":
					placing = "sprout"
			KEY_H:
				_heal()
			KEY_F:
				mode = "feeding" if mode != "feeding" else "combat"
			KEY_SPACE:
				paused = not paused
			KEY_R:
				_restart()


func back() -> void:
	picker = false
	match mode:
		"evolve":
			mode = "plant"
		"plant", "feeding", "albi":
			mode = "combat"
			sel_id = -1
	placing = ""


## One click: the UI's hit rects first (consumed), then the map.
func click(at: Vector2) -> String:
	mouse = at
	_draw_hits_only()
	for i in range(hit.size() - 1, -1, -1):
		var r: Rect2 = hit[i][0]
		if r.has_point(at):
			var act_s: String = hit[i][1]
			_do(act_s)
			return act_s
	# nothing of the UI under the cursor: outside click closes menus, else a map action
	if picker:
		picker = false
		return "outside"
	match mode:
		"plant", "albi":
			mode = "combat"
			sel_id = -1
			return "outside"
		"feeding":
			if asim() != null and logi_mode != "":
				return _logi_click(N(at))
			return "blocked"
		"evolve":
			return "blocked"
	return _map_click(N(at))


func _logi_click(n: Vector2) -> String:
	var a: RtSimAnts = asim()
	if logi_mode == "mark":
		if not a.near_live_road(n):
			_note("Mark spots beside a live root road")
			return "mark:refused"
		a.designate(n.round())
		_note("Spot marked for a Fruit Flower (%d marked)" % a.designated.size())
		return "mark"
	# order: nearest item, then plant, then road
	for it: Dictionary in a.items:
		if String(it["state"]) in ["ripe", "dropped"] and (it["pos"] as Vector2).distance_to(n) < 8.0:
			var w0: String = a.order("item", int(it["id"]))
			_note(w0 if w0 != "" else "A medic will fetch that %s" % String(it["kind"]))
			logi_mode = ""
			return "order:item"
	for c: Dictionary in sim.fl()["plants"]:
		if (a.anchor_n(c) + Vector2(0, -6)).distance_to(n) < 12.0:
			var w1: String = a.order("plant", int(c["id"]))
			_note(w1 if w1 != "" else "A medic will tend the %s" % _label(String(c["species"])))
			logi_mode = ""
			return "order:plant"
	for id: StringName in a.roads:
		if a.rn.on_exposed(id, n, 6.0):
			var w2: String = a.order("road", String(id))
			_note(w2 if w2 != "" else "A medic will repair that road")
			logi_mode = ""
			return "order:road"
	return "order:none"


func _map_click(n: Vector2) -> String:
	var f: Dictionary = sim.fl()
	if placing != "":
		var why: String
		if placing == "sprout":
			why = sim.plant(placing, sim.native_to_ground(n))
		else:
			why = gsim().plant_special(placing, sim.native_to_ground(n))
		_note(why if why != "" else "%s planted." % _label(placing))
		if why == "":
			if placing.begins_with("flower_"):
				flower_i = (flower_i + 1) % FLOWERS.size()
				placing = ""
			else:
				placing = ""
		return "plant:" + why
	if n.distance_to(Vector2(240, 150)) < 22.0:
		mode = "albi"
		sel_id = -1
		return "albi"
	var best: Dictionary = {}
	var bd: float = 14.0
	for c: Dictionary in f["plants"]:
		var d: float = (sim.native_of(c["pos"]) + Vector2(0, -8)).distance_to(n)
		if d < bd:
			bd = d
			best = c
	if not best.is_empty():
		_select(int(best["id"]))
		return "select"
	return "map"


func _select(id: int) -> void:
	sel_id = id
	mode = "plant"
	sel_petal = 0
	hover_petal = -1


func _note(s: String) -> void:
	note = s
	note_t = t


func _heal() -> void:
	var why: String = sim.nature_heal()
	_note(why if why != "" else "Nature Heal cast.")


func _do(a: String) -> void:
	var c: Dictionary = sel()
	if a.begins_with("petal:"):
		var i: int = int(a.substr(6))
		sel_petal = i
		pressed[i] = t
		_buy(i)
		return
	match a:
		"plant":
			picker = not picker
			placing = ""
		"heal":
			_heal()
		"feeding":
			mode = "feeding"
		"pause":
			paused = not paused
		"back":
			back()
		"close":
			mode = "combat"
			sel_id = -1
		"upgrade":
			_buy(sel_petal)
		"evolution", "evolve_btn":
			if not c.is_empty():
				mode = "evolve"
				evo_pick = _default_pick(c)
		"lantern_up":
			if not c.is_empty():
				var wl: String = lsim().upgrade_lantern(int(c["id"]))
				_note(wl if wl != "" else "Grown into a %s" % String(lsim().tier_row(c)["label"]))
				if script_on:
					log_check("lantern upgrade -> %s (tier %d, reveal %d)" % [wl if wl != "" else "ok", lsim().tier_of(c), int(lsim().light_of(c)["reveal"])])
		"clone":
			if not c.is_empty():
				var opt: Dictionary = {}
				for o: Dictionary in sim.evolve_options(c):
					if String(o["id"]) == "albi_clone":
						opt = o
				var why2: String = sim.evolve_option(int(c["id"]), opt) if not opt.is_empty() else "No clone option."
				_note(why2 if why2 != "" else "Albi is cloning himself here (no upkeep).")
				if script_on:
					log_check("clone -> %s (next clone costs %s)" % [why2 if why2 != "" else "ok", str(bsim().clone_cost())])
		"graft":
			_note("Graft: pick a spot on creep (same flow as the field HUD).")
		"compost":
			if not c.is_empty():
				var why: String = sim.compost(int(c["id"]))
				_note(why if why != "" else "Composted.")
				if why == "":
					mode = "combat"
					sel_id = -1
		"evo0", "evo1", "evo2":
			evo_pick = int(a.substr(3))   # selection only: spends nothing
		"evolve_confirm":
			_evolve()
		"ui":
			pass
		"lock":
			asim().lock_on = not asim().lock_on
		"autoplant":
			asim().auto_plant = not asim().auto_plant
		"mark":
			logi_mode = "" if logi_mode == "mark" else "mark"
		"ordermode":
			logi_mode = "" if logi_mode == "order" else "order"
		"unlockfruit":
			var w0: String = asim().unlock_fruiting()
			_note(w0 if w0 != "" else "Fruiting Gardens unlocked: Fruit Flowers can grow along root roads")
		"leafy":
			var w1: String = asim().buy_leafy()
			_note(w1 if w1 != "" else "Leafy Roots rank %d: more and richer leaves" % asim().leafy_rank)
		"slider:fund", "slider:focus":
			var rs: Rect2 = Rect2()
			for h: Array in hit:
				if String(h[1]) == a:
					rs = (h[0] as Rect2).grow(-4)
			var fr: float = clampf((mouse.x - rs.position.x) / maxf(1.0, rs.size.x), 0.0, 1.0)
			if a == "slider:fund":
				asim().earmark = round(fr * asim().food)
			else:
				asim().medic_focus = fr
		_:
			if a.begins_with("pick:"):
				placing = a.substr(5)
				picker = false
				_note("Place the %s (click a spot)" % _label(placing))


func _buy(i: int) -> void:
	var c: Dictionary = sel()
	if c.is_empty():
		return
	var ids: Array = sim.petal_ids(c)
	if i >= ids.size():
		return
	var before: float = sim.food
	var why: String = sim.buy_petal(int(c["id"]), String(ids[i]))
	spent_log.append({"t": t, "what": "buy " + String(ids[i]), "why": why, "spent": before - sim.food})
	_note(why if why != "" else "%s rank %d" % [String(sim.micro_def(ids[i])["label"]), sim.micro_rank(c, ids[i])])


# ============================ evolution data ============================

const EVO := ["needle", "thorn", "seed"]


## The three boards from the game's own data: {id, label, role, cost, why, current}
func evo_boards(c: Dictionary) -> Array:
	var out: Array = []
	var sp: String = String(c.get("species", ""))
	var opts: Array = sim.evolve_options(c)
	for id: String in EVO:
		var pc: Dictionary = sim.pc_of(id)
		var row: Dictionary = {"id": id, "label": String(pc.get("label", id)).replace(" Cactus", "").replace(" Cannon", ""), "role": String(pc.get("role", "")), "cost": "", "why": "", "current": sp == id, "opt": {}}
		for o: Dictionary in opts:
			if String(o["id"]) == id:
				row["opt"] = o
				row["cost"] = String(o["cost"]).to_lower()
				row["why"] = String(o["why"])
		if row["current"]:
			row["why"] = "Current form"
		elif (row["opt"] as Dictionary).is_empty():
			if id == "needle":
				row["why"] = "Not a branch of this plant"
			else:
				row["why"] = "Evolve into a Needle first" if sp == "sprout" else "Not a branch of this plant"
			if id != "needle":
				row["cost"] = "%d energy" % int(sim.cfg["forms"]["cost"])
			else:
				row["cost"] = "%d energy" % int(sim.cfg["branches"].get("needle", {}).get("cost", 6))
		out.append(row)
	return out


func _default_pick(c: Dictionary) -> int:
	var b: Array = evo_boards(c)
	for i in 3:
		if String(b[i]["why"]) == "":
			return i
	return 0


func _evolve() -> void:
	var c: Dictionary = sel()
	if c.is_empty():
		return
	var b: Dictionary = evo_boards(c)[evo_pick]
	if String(b["why"]) != "":
		_note(String(b["why"]))
		return
	var before: Array = [sim.sun, sim.mana, sim.food]
	var why: String = sim.evolve_option(int(c["id"]), b["opt"])
	spent_log.append({"t": t, "what": "evolve " + String(b["id"]), "why": why, "energy": float(before[0]) + float(before[1]) - sim.sun - sim.mana})
	_note(why if why != "" else "Evolved into %s." % String(b["label"]))
	if why == "":
		mode = "plant"


# ============================ UI drawing (display px; text at 2x) ============================

func _draw_hits_only() -> void:
	# rebuild the hit list with the current state (clicks in the same frame as a state change)
	hit = []
	_layout(null)


func _draw_ui() -> void:
	hit = []
	_layout(ui)


func box(cv: Control, r: Rect2, fill: Color = C_PANEL, rim: Color = C_RIM, radius: int = 6) -> void:
	if cv == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = rim
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	cv.draw_style_box(sb, r)
	var inner := StyleBoxFlat.new()
	inner.draw_center = false
	inner.border_color = Color(rim.r, rim.g, rim.b, 0.35)
	inner.set_border_width_all(2)
	inner.set_corner_radius_all(maxi(0, radius - 2))
	cv.draw_style_box(inner, r.grow(-3))


func txt(cv: Control, p: Vector2, s: String, size: int, col: Color = C_TEXT, bold: bool = false, align := HORIZONTAL_ALIGNMENT_LEFT, w: float = -1) -> void:
	if cv == null:
		return
	var font: Font = fs if bold else fm
	var q: Vector2 = p
	if w < 0.0 and align != HORIZONTAL_ALIGNMENT_LEFT:
		var sw: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		q.x -= sw * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
		align = HORIZONTAL_ALIGNMENT_LEFT
	elif w > 0.0:
		while size > 11 and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
			size -= 1
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			q.x -= w * 0.5
	cv.draw_string_outline(font, q.round(), s, align, w, size, 4, Color(0.03, 0.06, 0.05, 0.85))
	cv.draw_string(font, q.round(), s, align, w, size, col)


func button(cv: Control, r: Rect2, label: String, action: String, key := "", primary := false, enabled := true, icon := "") -> void:
	hit.append([r, action])
	if cv == null:
		return
	var hov: bool = r.has_point(mouse)
	var fill: Color = (Color("9fbe6d") if hov else Color("8dab5d")) if primary else (C_PANEL_HI if hov else C_PANEL)
	if not enabled:
		fill = Color("2a3430")
	box(cv, r, fill, C_LEAF if hov and enabled else C_RIM, 8)
	var tc: Color = Color("132017") if primary and enabled else (C_TEXT if enabled else Color("7d8a7a"))
	var x0: float = r.position.x + 12
	if icon != "":
		_icon(cv, icon, Vector2(r.position.x + 9, r.position.y + (r.size.y - 22) / 2.0), 1.4, Color(1, 1, 1) if enabled else Color(0.6, 0.6, 0.6))
		x0 += 26
	txt(cv, Vector2(x0, r.position.y + r.size.y / 2.0 + 6), label, 17, tc, true)
	if key != "":
		txt(cv, Vector2(r.end.x - 20, r.position.y + 12), key, 10, Color(tc.r, tc.g, tc.b, 0.75), true)


func _pw_region(r: Array) -> Rect2:
	return Rect2(r[0], r[1], r[2], r[3])


## A 32x32 kit icon (native atlas) drawn at `scale` display px per art px (1.0 = half native size).
func _icon(cv: Control, name: String, at: Vector2, scale: float = 1.0, mod: Color = Color.WHITE) -> void:
	if cv == null:
		return
	var rows: Array = PWJ["icons"]
	for ry in rows.size():
		var cx: int = (rows[ry] as Array).find(name)
		if cx >= 0:
			var o: Vector2 = Vector2(PWJ["icon_origin"][0], PWJ["icon_origin"][1]) + Vector2(cx * float(PWJ["icon_step"][0]), ry * float(PWJ["icon_step"][1]))
			cv.draw_texture_rect_region(tex["pw"], Rect2(at.round(), Vector2(32, 32) * scale * 0.5), Rect2(o, Vector2(32, 32)), mod)
			return


func _layout(cv: Control) -> void:
	var W: Vector2 = Vector2(get_window().size)
	match mode:
		"combat":
			_ui_combat(cv, W)
		"plant":
			_ui_plant(cv, W)
		"feeding":
			_ui_feeding(cv, W)
		"evolve":
			_ui_evolve(cv, W)
		"albi":
			_ui_albi(cv, W)
	if cv != null and note != "":
		var a: float = clampf(3.0 - (t - note_t), 0.0, 1.0)
		var tw: float = fm.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28
		var r := Rect2(Vector2((W.x - tw) / 2.0, W.y - 96), Vector2(tw, 30))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.1, 0.08, 0.85 * a)
		sb.set_corner_radius_all(6)
		cv.draw_style_box(sb, r)
		txt(cv, r.position + Vector2(14, 21), note, 15, Color(C_TEXT.r, C_TEXT.g, C_TEXT.b, a))
	if cv != null and script_on and cursor.x > -50:
		# the walkthrough's pointer, so the capture shows where each click lands
		var pts := PackedVector2Array([cursor, cursor + Vector2(0, 18), cursor + Vector2(5, 13), cursor + Vector2(12, 13)])
		cv.draw_colored_polygon(pts, Color(1, 1, 1))
		cv.draw_polyline(pts + PackedVector2Array([cursor]), Color(0, 0, 0), 1.5)


# ---------- Combat ----------

func _ui_combat(cv: Control, W: Vector2) -> void:
	var f: Dictionary = sim.fl()
	var a: Dictionary = sim.albi
	# Albi
	var r := Rect2(16, 10, 232, 56)
	hit.append([r, "ui"])
	box(cv, r)
	if cv != null:
		cv.draw_texture_rect_region(tex["pw"], Rect2(24, 17, 22, 22), _icon_rect("heal"))
	txt(cv, Vector2(50, 36), "Albi", 22, C_TEXT, true)
	txt(cv, Vector2(232, 34), "%d/%d" % [ceili(float(a["hp"])), int(a["max_hp"])], 16, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	if cv != null:
		cv.draw_rect(Rect2(30, 46, 200, 7), Color(0.05, 0.08, 0.07))
		cv.draw_rect(Rect2(31, 47, 198 * float(a["hp"]) / maxf(1.0, float(a["max_hp"])), 5), Color("a6cf6a"))
	var status: String = "Hungry"
	if not sim.meal.is_empty():
		status = "Eating"
	elif sim.digest_left > 0.0:
		status = "Digesting  %.1fs" % sim.digest_left
	txt(cv, Vector2(22, 84), status, 14, C_DIM)
	# floor
	var r2 := Rect2(W.x / 2.0 - 136, 14, 272, 42)
	hit.append([r2, "ui"])
	box(cv, r2)
	txt(cv, Vector2(W.x / 2.0, 42), "B1F  /  Upper Sewer", 21, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
	txt(cv, Vector2(W.x / 2.0, 80), _objective(), 15, C_TEXT, false, HORIZONTAL_ALIGNMENT_CENTER, -1)
	# morsels
	var r3 := Rect2(W.x - 252, 10, 236, 56)
	hit.append([r3, "ui"])
	box(cv, r3)
	if cv != null:
		cv.draw_texture_rect_region(tex["pw"], Rect2(r3.position + Vector2(10, 18), Vector2(24, 24)), _icon_rect("seed"))
	txt(cv, r3.position + Vector2(40, 18), "MORSELS", 11, C_DIM, true)
	txt(cv, r3.position + Vector2(40, 44), str(floori(sim.food)), 24, C_GOLD, true)
	var pr := Rect2(r3.end - Vector2(48, 46), Vector2(36, 36))
	hit.append([pr, "pause"])
	if cv != null:
		cv.draw_circle(pr.get_center(), 17, C_EDGE)
		cv.draw_circle(pr.get_center(), 15, C_PANEL_HI if pr.has_point(mouse) else C_PANEL)
		cv.draw_arc(pr.get_center(), 16, 0, TAU, 24, C_RIM, 2)
		if paused:
			cv.draw_colored_polygon(PackedVector2Array([pr.get_center() + Vector2(-4, -7), pr.get_center() + Vector2(-4, 7), pr.get_center() + Vector2(7, 0)]), C_TEXT)
		else:
			cv.draw_rect(Rect2(pr.get_center() + Vector2(-6, -7), Vector2(4, 14)), C_TEXT)
			cv.draw_rect(Rect2(pr.get_center() + Vector2(2, -7), Vector2(4, 14)), C_TEXT)
	txt(cv, Vector2(W.x - 18, 84), "%d/%d planted" % [f["plants"].size(), int(f["bulb_slots"])], 14, C_DIM, false, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	# quick actions
	button(cv, Rect2(28, W.y - 70, 200, 40), "Plant · %d" % sim.price("sprout"), "plant", "1", placing != "" or true, true, "evolve")
	if cv != null and placing != "":
		cv.draw_rect(Rect2(28, W.y - 70, 200, 40).grow(3), C_GOLD, false, 2)
	button(cv, Rect2(262, W.y - 66, 148, 36), "Heal", "heal", "H", false, sim.why_not_heal() == "", "heal")
	var mm: float = float(sim.cfg["mage"]["mana_max"])
	txt(cv, Vector2(432, W.y - 44), "Mana %d/%d" % [floori(sim.mage_mana), int(mm)], 14, C_DIM)
	if cv != null:
		cv.draw_rect(Rect2(432, W.y - 36, 80, 5), Color(0.05, 0.08, 0.07))
		cv.draw_rect(Rect2(432, W.y - 36, 80 * sim.mage_mana / mm, 5), Color("c98bd6"))
	button(cv, Rect2(W.x - 252, W.y - 70, 222, 40), "Feeding", "feeding", "F", false, true, "ant")
	if picker:
		_picker(cv, W)
	if cv != null and placing != "":
		txt(cv, Vector2(W.x / 2.0, W.y - 104), "Click a spot on Albi's creep to plant  ·  right-click cancels", 15, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, -1)


func _picker_items() -> Array:
	return ["sprout", "root_node"] + BLOOMS + ["bloom_ant", FLOWERS[flower_i]]


func _sprout_icon(cv: Control, cell: Rect2) -> void:
	cv.draw_texture_rect_region(tex["sprout"], Rect2(cell.get_center() - Vector2(28, 44), Vector2(56, 50)), Rect2(0, 6 * 36, 40, 36))


func _picker(cv: Control, W: Vector2) -> void:
	var items: Array = _picker_items()
	if asim() != null and asim().fruiting:
		items.append("flower_fruit")
	var r := Rect2(28, W.y - 70 - 12 - 84, 6 + 76 * items.size(), 84)
	hit.append([r, "ui"])
	box(cv, r)
	var g: RtSimGarden = gsim()
	for i in items.size():
		var sp: String = items[i]
		var cell := Rect2(r.position + Vector2(6 + 76 * i, 6), Vector2(70, 72))
		hit.append([cell, "pick:" + sp])
		var cost: int = sim.price("sprout") if sp == "sprout" else (int(asim().AD["fruit"]["plant_cost"]) if sp == "flower_fruit" else g.special_cost(sp))
		var why: String = "" if sp in ["sprout", "flower_fruit"] else g.why_not_special(sp, sim.fl()["heart"] + Vector2(0, 160))
		var blocked: bool = why.begins_with("Only") or why.begins_with("Needs")
		if cv != null:
			box(cv, cell, C_PANEL_HI if cell.has_point(mouse) else C_PANEL, C_LEAF if cell.has_point(mouse) else C_RIM, 6)
			var key: String = sp if J["garden"].has(sp) else ("flower_puffs" if sp == "flower_fruit" else "")
			if sp == "root_node" or sp == "bloom_ant":
				var tx: Texture2D = rsim().rn.SURFACE_ATLAS if sp == "root_node" else load("res://art/root_surface_v1/Ant_Bloom.png")
				var src: Rect2 = Rect2(120, 0, 24, 24) if sp == "root_node" else Rect2(0, 0, 32, 32)
				cv.draw_texture_rect_region(tx, Rect2(cell.get_center() - src.size + Vector2(0, -4), src.size * 2.0), src)
				key = "-"
			if key == "-":
				pass
			elif key != "":
				var gm: Dictionary = J["garden"][key]
				var sz: Vector2 = Vector2(gm["size"][0], gm["size"][1]) * 2.0
				cv.draw_texture_rect(tex[key], Rect2((cell.get_center() - Vector2(sz.x / 2.0, sz.y - 4) + Vector2(0, -2)).round(), sz), false, Color(1, 1, 1) if not blocked else Color(0.5, 0.5, 0.5))
			else:
				_sprout_icon(cv, cell)
		txt(cv, Vector2(cell.get_center().x, cell.end.y - 6), ("%d" % cost) if not why.begins_with("Only") else "active", 13, C_GOLD if not blocked else C_BAD, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
	var hov: String = ""
	for i2 in items.size():
		if Rect2(r.position + Vector2(6 + 76 * i2, 6), Vector2(70, 72)).has_point(mouse):
			hov = items[i2]
	if hov != "":
		var info: String = _label(hov)
		if hov.begins_with("bloom_"):
			info += "  ·  " + String(g.GD["heartblooms"]["kinds"][hov]["text"])
		elif hov.begins_with("flower_"):
			var k: Dictionary = g.GD["garden"]["kinds"][hov]
			info += "  ·  draw +%d strength, +%d range, +%.1f s persist" % [int(k["strength"]), int(k["range"]), float(k["persist"])]
		txt(cv, r.position + Vector2(8, -8), info, 14, C_TEXT, true)


func _objective() -> String:
	var f: Dictionary = sim.fl()
	for b: Dictionary in f["bodies"]:
		if sim.cond(b) == "fresh" and not b["claimed"]:
			return "Let Albi eat the " + ("roach" if String(b["kind"]).contains("roach") else "rat")
	if not sim.linked():
		return "The root link is cut: the backup mouth eats alone"
	if not f["enemies"].is_empty():
		return "Hold off the vermin"
	return "Keep Albi fed"


func _icon_rect(name: String) -> Rect2:
	var rows: Array = PWJ["icons"]
	for ry in rows.size():
		var cx: int = (rows[ry] as Array).find(name)
		if cx >= 0:
			return Rect2(Vector2(PWJ["icon_origin"][0], PWJ["icon_origin"][1]) + Vector2(cx * float(PWJ["icon_step"][0]), ry * float(PWJ["icon_step"][1])), Vector2(32, 32))
	return Rect2()


# ---------- Selected Plant: Unit Pinwheel + side panel ----------

const PETAL_R := 66.0     # display px from the ring centre to a petal centre
const PETAL_SCALE := 1.0  # display px per art px (the kit's petals at half native size, matching the mockup)


func _ui_plant(cv: Control, W: Vector2) -> void:
	var c: Dictionary = sel()
	if c.is_empty():
		mode = "combat"
		return
	button(cv, Rect2(16, 12, 150, 34), "Combat", "back", "ESC")
	var spc: String = String(c["species"])
	if spc.begins_with("bloom_") or spc.begins_with("flower_") or spc == "root_node":
		_ui_support(cv, W, c)
		return
	var anchor: Vector2 = S(sim.native_of(c["pos"]))          # the plant's ground anchor (display px)
	var centre_n: Vector2 = sim.native_of(c["pos"]) + Vector2(0, -10)
	var centre: Vector2 = S(centre_n)
	# side panel on the side with more room
	var right: bool = anchor.x < W.x * 0.6
	var panel := Rect2(Vector2(W.x - 196 if right else 12, 126), Vector2(184, 300))
	# keep the whole ring and its outer buttons on screen (the ground ring stays on the plant)
	var reach: float = PETAL_R + 66.0
	var lo := Vector2(reach + 8, reach + 52)
	var hi := Vector2(W.x - reach - 8, W.y - reach - 8)
	if right:
		hi.x = minf(hi.x, panel.position.x - reach * 0.55)
	else:
		lo.x = maxf(lo.x, panel.end.x + reach * 0.55)
	var ring_c: Vector2 = Vector2(clampf(centre.x, lo.x, maxf(lo.x, hi.x)), clampf(centre.y, lo.y, hi.y)).snapped(Vector2(K(), K()))
	if cv != null:
		# dim the scene, keep a soft hole on the plant
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.04, 0.03, 0.28))
		# floor ring at the ground anchor
		var rr: Rect2 = _pw_region(PWJ["ring"])
		cv.draw_texture_rect_region(tex["pw"], Rect2((anchor - rr.size * 0.5 * K() * Vector2(0.5, 0.5)).round(), rr.size * K() * 0.5), rr)
		# the unit itself stays visible above the dim: redraw its sprite from the world
		_redraw_plant(cv, c)
		if ring_c.distance_to(centre) > 2.0:
			cv.draw_dashed_line(centre, ring_c, Color(C_LEAF.r, C_LEAF.g, C_LEAF.b, 0.6), 2.0, 5.0)
	var ids: Array = sim.petal_ids(c)
	hover_petal = -1
	var petals: Array = []
	for i in 6:
		var ang: float = -PI / 2.0 + TAU * i / 6.0      # clockwise from the top
		var dir := Vector2(cos(ang), sin(ang))
		var pc: Vector2 = ring_c + dir * PETAL_R
		var hr := Rect2(pc - Vector2(22, 22), Vector2(44, 44))
		petals.append([i, ang, dir, pc, hr])
		hit.append([hr, "petal:%d" % i])
		if hr.has_point(mouse):
			hover_petal = i
	for p: Array in petals:
		_draw_petal(cv, c, ids, p)
	# badge (level) over the centre
	if cv != null:
		var br: Rect2 = _pw_region(PWJ["badge"])
		var bpos: Vector2 = (ring_c + Vector2(14, 10)).round()
		cv.draw_texture_rect_region(tex["pw"], Rect2(bpos - br.size * K() * 0.5, br.size * K()), br)
		txt(cv, bpos + Vector2(0, 6), str(sim.unit_level(c)), 15, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
	# Evolve + Close round buttons outside the ring
	var outer: float = PETAL_R + 44.0
	var ev_at: Vector2 = ring_c + Vector2(cos(deg_to_rad(210)), sin(deg_to_rad(210))) * outer
	var cl_at: Vector2 = ring_c + Vector2(cos(deg_to_rad(330)), sin(deg_to_rad(330))) * outer
	var can_evo: bool = not sim.evolve_options(c).is_empty() or String(c["species"]) in EVO
	if can_evo:
		_round_btn(cv, ev_at, "evolve", "evolve_btn")
	_round_btn(cv, cl_at, "close", "close")
	# side panel
	_side_panel(cv, c, ids, panel, can_evo)
	# tooltip for the hovered petal, kept on screen
	if hover_petal >= 0 and hover_petal < ids.size():
		_tooltip(cv, c, String(ids[hover_petal]), ring_c + (petals[hover_petal][2] as Vector2) * (PETAL_R + 96.0), W)


## Heartbloom / flower inspector: specialty, effect, affected units (blooms) or draw contribution (flowers).
func _ui_support(cv: Control, W: Vector2, c: Dictionary) -> void:
	var g: RtSimGarden = gsim()
	var sp: String = c["species"]
	var anchor: Vector2 = S(sim.native_of(c["pos"]))
	if cv != null:
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.04, 0.03, 0.22))
		var rr: Rect2 = _pw_region(PWJ["ring"])
		cv.draw_texture_rect_region(tex["pw"], Rect2((anchor - rr.size * 0.5 * K() * 0.5).round(), rr.size * K() * 0.5), rr)
		_redraw_plant(cv, c)
	var right: bool = anchor.x < W.x * 0.6
	var r := Rect2(Vector2(W.x - 236 if right else 12, 126), Vector2(224, 236))
	hit.append([r, "ui"])
	box(cv, r)
	txt(cv, r.position + Vector2(14, 34), _label(sp), 22, C_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28)
	if cv != null:
		cv.draw_line(r.position + Vector2(12, 46), Vector2(r.end.x - 12, r.position.y + 46), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.6), 2)
	var y: float = r.position.y + 70
	txt(cv, Vector2(r.position.x + 14, y), "HP %d/%d   ·   No upkeep" % [ceili(float(c["hp"])), int(c["max_hp"])], 14, C_DIM, true)
	y += 24
	if float(c["grow"]) < 1.0:
		txt(cv, Vector2(r.position.x + 14, y), "Growing  %d%%" % int(float(c["grow"]) * 100.0), 15, C_GOLD, true)
		y += 24
	if sp == "root_node" and lsim() != null:
		var ls: RtSimLantern = lsim()
		var Lr: Dictionary = ls.light_of(c)
		if cv != null:
			# moss-green territory (AoE) and warm-gold lantern coverage
			_ring_n(cv, anchor, float(ls.RD["root_node"]["aoe_native"]), Color(0.55, 0.75, 0.35, 0.9))
			if float(Lr["reveal"]) > 0.0:
				_ring_n(cv, S(sim.native_of(c["pos"]) + Vector2(0, -4)), float(Lr["reveal"]), Color(0.95, 0.72, 0.32, 0.95))
		txt(cv, Vector2(r.position.x + 14, y), String(ls.tier_row(c)["label"]), 16, C_LEAF, true)
		y += 22
		txt(cv, Vector2(r.position.x + 14, y), "Territory %d  ·  light %d" % [int(ls.RD["root_node"]["aoe_native"]), int(Lr["range"])], 14, C_TEXT, true)
		y += 20
		txt(cv, Vector2(r.position.x + 14, y), ("Reveals stealth vermin within %d" % int(Lr["reveal"])) if float(Lr["reveal"]) > 0.0 else "Basic light, no reveal", 14, C_GOLD if float(Lr["reveal"]) > 0.0 else C_DIM, true)
		y += 20
		txt(cv, Vector2(r.position.x + 14, y), "No damage  ·  roads + moss", 13, C_DIM)
		var nt: Dictionary = ls.next_tier(c)
		if not nt.is_empty():
			var why_u: String = ls.why_not_upgrade(c)
			button(cv, Rect2(r.position.x + 10, r.end.y - 72, r.size.x - 20, 32), "%s · %d" % [String(nt["label"]).replace(" Lantern Tree", " Lantern"), int(nt["cost"])], "lantern_up", "", true, why_u == "", "sun")
	elif sp.begins_with("bloom_"):
		var k: Dictionary = g.GD["heartblooms"]["kinds"][sp]
		txt(cv, Vector2(r.position.x + 14, y), "Specialty: " + String(k["specialty"]), 16, C_LEAF, true)
		y += 24
		for line: String in _wrap(String(k["text"]), 14, r.size.x - 28):
			txt(cv, Vector2(r.position.x + 14, y), line, 14, C_TEXT)
			y += 18
		y += 8
		var n: int = g.affected_count(sp)
		txt(cv, Vector2(r.position.x + 14, y), "Affects %d unit%s on this floor" % [n, "" if n == 1 else "s"], 16, C_GOLD, true)
		y += 22
		txt(cv, Vector2(r.position.x + 14, y), "Buff active" if float(c["grow"]) >= 1.0 else "Buff starts when grown", 14, C_LEAF if float(c["grow"]) >= 1.0 else C_DIM, true)
	else:
		var gd: Dictionary = g.garden_draw()
		var row: Dictionary = {}
		for fr: Dictionary in gd["flowers"]:
			if int(fr["id"]) == int(c["id"]):
				row = fr
		txt(cv, Vector2(r.position.x + 14, y), "Albi's garden  ·  no aggro of its own", 14, C_LEAF, true)
		y += 26
		if row.is_empty():
			txt(cv, Vector2(r.position.x + 14, y), "Not counting yet (growing or too far from Albi)", 14, C_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28)
		else:
			for key: String in ["strength", "range", "persist"]:
				txt(cv, Vector2(r.position.x + 14, y), "%s  +%s" % [key.capitalize(), ("%.1f s" % float(row[key])) if key == "persist" else str(int(round(float(row[key]))))], 15, C_TEXT, true)
				y += 20
	if g.why_not_compost(c) == "":
		hit.append([Rect2(r.end.x - 90, r.end.y - 34, 80, 26), "compost"])
		txt(cv, Vector2(r.end.x - 16, r.end.y - 14), "Compost", 15, C_BAD, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)


func _wrap(s0: String, size: int, w: float) -> Array:
	var out: Array = []
	var line: String = ""
	for word: String in s0.split(" "):
		var tryl: String = word if line == "" else line + " " + word
		if fm.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			out.append(line)
			line = word
		else:
			line = tryl
	if line != "":
		out.append(line)
	return out


## Albi's inspector: how the flower garden adds to his draw.
func _ui_albi(cv: Control, W: Vector2) -> void:
	var g: RtSimGarden = gsim()
	button(cv, Rect2(16, 12, 150, 34), "Combat", "back", "ESC")
	var gd: Dictionary = g.garden_draw()
	var caps: Dictionary = g.GD["garden"]["caps"]
	if cv != null:
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.04, 0.03, 0.22))
		var rr: Rect2 = _pw_region(PWJ["ring"])
		cv.draw_texture_rect_region(tex["pw"], Rect2((S(Vector2(240, 167)) - rr.size * K() * 0.5).round(), rr.size * K()), rr)
		# the draw radius for eligible mobs (Albi's own + the garden's range)
		var base_r: float = sim.attraction_radius() / 4.0
		var tot_r: float = base_r + float(gd["range"]) / 4.0
		var c0: Vector2 = S(Vector2(240, 166))
		for rad: float in [base_r, tot_r]:
			var pts := PackedVector2Array()
			for k in 49:
				var a: float = TAU * k / 48.0
				pts.append(c0 + Vector2(cos(a), sin(a) * 0.766) * rad * K())
			cv.draw_polyline(pts, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.35 if rad == base_r else 0.8), 2.0)
	var r := Rect2(Vector2(W.x - 262, 70), Vector2(250, 176 + 22 * maxi(1, (gd["flowers"] as Array).size())))
	hit.append([r, "ui"])
	box(cv, r)
	txt(cv, r.position + Vector2(14, 34), "Albi", 22, C_TEXT, true)
	txt(cv, Vector2(r.end.x - 14, r.position.y + 32), "Cuteness %d" % sim.cuteness, 14, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	var y: float = r.position.y + 66
	txt(cv, Vector2(r.position.x + 14, y), "Flower garden draw", 16, C_LEAF, true)
	y += 24
	for key: String in ["strength", "range", "persist"]:
		var v: float = float(gd[key])
		var raw: float = float(gd["raw_" + key])
		var shown: String = ("%.1f s" % v) if key == "persist" else str(int(round(v)))
		var cap_s: String = ("%.1f s" % float(caps[key])) if key == "persist" else str(int(caps[key]))
		txt(cv, Vector2(r.position.x + 14, y), "%s  +%s" % [key.capitalize(), shown], 15, C_TEXT, true)
		txt(cv, Vector2(r.end.x - 14, y), ("capped (" + cap_s + ")") if raw > v + 0.001 else "cap " + cap_s, 13, C_BAD if raw > v + 0.001 else C_DIM, false, HORIZONTAL_ALIGNMENT_RIGHT, -1)
		y += 20
	y += 6
	if (gd["flowers"] as Array).is_empty():
		txt(cv, Vector2(r.position.x + 14, y), "No grown flowers near Albi yet", 14, C_DIM)
	for fr: Dictionary in gd["flowers"]:
		var gm: Dictionary = J["garden"][fr["species"]]
		if cv != null:
			cv.draw_texture_rect(tex[fr["species"]], Rect2(Vector2(r.position.x + 12, y - 14), Vector2(gm["size"][0], gm["size"][1])), false)
		txt(cv, Vector2(r.position.x + 34, y), "%s  +%d / +%d / +%.1fs" % [_label(fr["species"]), int(round(float(fr["strength"]))), int(round(float(fr["range"]))), float(fr["persist"])], 13, C_DIM)
		y += 22


func _ring_n(cv: Control, centre: Vector2, radius_native: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 65:
		var a: float = TAU * k / 64.0
		pts.append(centre + Vector2(cos(a), sin(a) * 0.766) * radius_native * K())
	cv.draw_polyline(pts, Color(0, 0, 0, 0.5), 4.0)
	cv.draw_polyline(pts, col, 2.0)


func _redraw_plant(cv: Control, c: Dictionary) -> void:
	# copy the plant's pixels from the world viewport over the dim (exact same art, same scale)
	var n: Vector2 = sim.native_of(c["pos"]).round()
	var src := Rect2(n - Vector2(20, 34), Vector2(40, 40))
	cv.draw_texture_rect_region(vp.get_texture(), Rect2(S(src.position), src.size * K()), src)


func _round_btn(cv: Control, at: Vector2, icon: String, action: String) -> void:
	var nr: Rect2 = _pw_region(PWJ["button"])
	var r := Rect2((at - nr.size * 0.5 * K() * 0.75).round(), nr.size * K() * 0.75)
	hit.append([r, action])
	if cv == null:
		return
	var reg: Rect2 = _pw_region(PWJ["button_hover"] if r.has_point(mouse) else PWJ["button"])
	cv.draw_texture_rect_region(tex["pw"], r, reg)
	_icon(cv, icon, r.get_center() - Vector2(8, 10), 1.0)


func _draw_petal(cv: Control, c: Dictionary, ids: Array, p: Array) -> void:
	if cv == null:
		return
	var i: int = p[0]
	var ang: float = p[1]
	var dir: Vector2 = p[2]
	var pc: Vector2 = p[3]
	if i >= ids.size():
		return
	var id: String = ids[i]
	var st: Dictionary = sim.petal_state(c, id)
	var kind: String = st["kind"]
	var state: String = "normal"
	if kind == "locked":
		state = "locked"
	elif kind == "max":
		state = "maxed"
	var hov: bool = i == hover_petal
	var press: bool = pressed.has(i) and t - float(pressed[i]) < 0.12
	if press and state == "normal":
		state = "pressed"
	elif hov and state == "normal":
		state = "hover"
	var at: Vector2 = pc + dir * (4.0 if hov else 0.0) - dir * (2.0 if press else 0.0)
	at = at.snapped(Vector2(K(), K()))
	var reg: Rect2 = _pw_region(PWJ["petals"][state])
	var size: Vector2 = reg.size * PETAL_SCALE * 0.8
	# rotate so the leaf's tip points outward (art points up)
	cv.draw_set_transform(at, ang + PI / 2.0, Vector2.ONE)
	cv.draw_texture_rect_region(tex["pw"], Rect2(-size * 0.5, size), reg, Color(1.15, 1.15, 1.1) if hov and state != "locked" else Color.WHITE)
	# outer progress arc: track + fill revealed along the curve by rank / max (from the data)
	var tr: Rect2 = _pw_region(PWJ["arc_track"])
	var fr: Rect2 = _pw_region(PWJ["arc_fill"])
	var asz: Vector2 = tr.size * 0.8
	var ao := Vector2(-asz.x * 0.5, -size.y * 0.5 - asz.y * 0.55)
	cv.draw_texture_rect_region(tex["pw"], Rect2(ao, asz), tr)
	var prog: float = 1.0 if kind == "max" else float(st["rank"]) / maxf(1.0, float(st["max"]))
	if prog > 0.0:
		var cols: int = maxi(1, int(round(fr.size.x * prog)))
		var part := Rect2(fr.position, Vector2(cols, fr.size.y))
		cv.draw_texture_rect_region(tex["pw"], Rect2(ao, Vector2(asz.x * cols / fr.size.x, asz.y)), part, C_GOLD if kind == "max" else Color.WHITE)
	cv.draw_set_transform(Vector2.ZERO)
	var icon: String = "padlock" if kind == "locked" else String(sim.micro_def(id).get("icon", "up"))
	_icon(cv, icon, (at - Vector2(16, 16) * 0.75).round(), 1.5, Color(1, 1, 1) if kind != "locked" else Color(0.85, 0.85, 0.8))


func _tooltip(cv: Control, c: Dictionary, id: String, near: Vector2, W: Vector2) -> void:
	if cv == null:
		return
	var d: Dictionary = sim.micro_def(id)
	var st: Dictionary = sim.petal_state(c, id)
	var lines: Array = [[String(d["label"]), 17, C_TEXT, true]]
	lines.append(["Rank %d / %d" % [int(st["rank"]), int(st["max"])], 14, C_GOLD, true])
	match String(st["kind"]):
		"locked":
			lines.append([String(st["why"]), 14, C_BAD, true])
		"max":
			lines.append(["Maxed  ·  %s" % String(st["now"]), 14, C_GOLD, false])
		"placeholder":
			lines.append([String(st["why"]), 14, C_DIM, false])
		_:
			lines.append(["%s  →  %s" % [String(st["now"]), String(st["next"])], 14, C_TEXT, false])
			lines.append(["Cost %d morsels%s" % [int(st["cost"]), "" if String(st["kind"]) == "ok" else "  ·  " + String(st["why"])], 14, C_GOLD if String(st["kind"]) == "ok" else C_BAD, true])
	var w: float = 0.0
	for l: Array in lines:
		w = maxf(w, (fs if l[3] else fm).get_string_size(String(l[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(l[1])).x)
	var size := Vector2(w + 28, 14 + 20 * lines.size())
	var pos: Vector2 = near - Vector2(size.x * 0.5, size.y * 0.5)
	pos.x = clampf(pos.x, 6, W.x - size.x - 6)
	pos.y = clampf(pos.y, 52, W.y - size.y - 6)
	_nine(cv, Rect2(pos.round(), size))
	var y: float = pos.y + 24
	for l2: Array in lines:
		txt(cv, Vector2(pos.x + 14, y), String(l2[0]), int(l2[1]), l2[2], bool(l2[3]))
		y += 20


## The kit's plain tooltip frame as a nine-slice (margins in native px, drawn at display scale).
func _nine(cv: Control, r: Rect2) -> void:
	var src: Rect2 = _pw_region(PWJ["tooltip"])
	var m: float = float(PWJ["tooltip_margin"])
	var k: float = K() * 0.5 * 2.0
	var xs := [src.position.x, src.position.x + m, src.end.x - m, src.end.x]
	var ys := [src.position.y, src.position.y + m, src.end.y - m, src.end.y]
	var dx := [r.position.x, r.position.x + m * k, r.end.x - m * k, r.end.x]
	var dy := [r.position.y, r.position.y + m * k, r.end.y - m * k, r.end.y]
	for iy in 3:
		for ix in 3:
			cv.draw_texture_rect_region(tex["pw"], Rect2(Vector2(dx[ix], dy[iy]), Vector2(dx[ix + 1] - dx[ix], dy[iy + 1] - dy[iy])),
					Rect2(Vector2(xs[ix], ys[iy]), Vector2(xs[ix + 1] - xs[ix], ys[iy + 1] - ys[iy])))


func _side_panel(cv: Control, c: Dictionary, ids: Array, r: Rect2, can_evo: bool) -> void:
	hit.append([r, "ui"])
	box(cv, r)
	var name: String = String(sim.pc_of(String(c["species"])).get("label", c["species"]))
	txt(cv, r.position + Vector2(14, 34), name, 22, C_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 74)
	txt(cv, Vector2(r.end.x - 14, r.position.y + 32), "LV %d" % sim.unit_level(c), 14, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	if cv != null:
		cv.draw_line(r.position + Vector2(12, 46), Vector2(r.end.x - 12, r.position.y + 46), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.6), 2)
	var i: int = hover_petal if hover_petal >= 0 else sel_petal
	var y: float = r.position.y + 58
	if i < ids.size():
		var id: String = ids[i]
		var d: Dictionary = sim.micro_def(id)
		var st: Dictionary = sim.petal_state(c, id)
		_icon(cv, "padlock" if st["kind"] == "locked" else String(d.get("icon", "up")), Vector2(r.position.x + 12, y + 2), 1.0)
		txt(cv, Vector2(r.position.x + 36, y + 18), String(d["label"]), 19, C_TEXT, true)
		txt(cv, Vector2(r.position.x + 36, y + 40), "Rank %d/%d" % [int(st["rank"]), int(st["max"])], 15, C_GOLD, true)
		var desc: String = String(d.get("description", ""))
		if st["kind"] == "locked":
			desc = String(st["why"])
		elif st["kind"] == "max":
			desc = "Maxed: " + String(st["now"])
		elif String(st["next"]) != "":
			desc = "Next: %s → %s" % [String(st["now"]), String(st["next"])]
		txt(cv, Vector2(r.position.x + 14, y + 66), desc, 14, C_BAD if st["kind"] == "locked" else C_DIM)
		var en: bool = String(st["kind"]) == "ok"
		var lab: String = "Upgrade · %d" % int(st["cost"])
		if st["kind"] == "max":
			lab = "Maxed"
		elif st["kind"] == "locked":
			lab = "Locked"
		elif st["kind"] == "unaffordable":
			lab = "Upgrade · %d" % int(st["cost"])
		button(cv, Rect2(r.position.x + 10, y + 84, r.size.x - 20, 36), lab, "upgrade" if en else "ui", "", en, en, "up")
		if st["kind"] == "unaffordable":
			txt(cv, Vector2(r.position.x + 14, y + 140), String(st["why"]), 14, C_BAD, true)
	if can_evo:
		button(cv, Rect2(r.position.x + 10, r.end.y - 92, r.size.x - 20, 32), "Evolution", "evolution", "", false, true, "evolve")
	if String(c["species"]) == "sprout" and float(c["grow"]) >= 1.0 and bsim() != null:
		var k: Dictionary = bsim().clone_cost()
		var why_c: String = bsim().why_not_clone(c)
		button(cv, Rect2(r.position.x + 10, r.end.y - 130, r.size.x - 20, 32), "Clone Albi · %d + %.0f⚡" % [int(k["food"]), float(k["energy"])], "clone", "", false, why_c == "", "heal")
	# Graft / Compost only when this unit supports them
	var graft_ok: bool = String(c["species"]) != "bulb" and (c.get("graft", {}) as Dictionary).is_empty()
	var comp_why: String = sim.why_not_compost(c)
	if graft_ok:
		hit.append([Rect2(r.position.x + 10, r.end.y - 48, 70, 30), "graft"])
		txt(cv, Vector2(r.position.x + 16, r.end.y - 26), "Graft", 15, C_DIM, true)
	if comp_why == "":
		hit.append([Rect2(r.end.x - 90, r.end.y - 48, 80, 30), "compost"])
		txt(cv, Vector2(r.end.x - 16, r.end.y - 26), "Compost", 15, C_BAD, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)


# ---------- Feeding Routes ----------

func _ui_feeding(cv: Control, W: Vector2) -> void:
	if cv != null:
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.04, 0.03, 0.22))
		_route_overlay(cv)
	button(cv, Rect2(16, 12, 112, 34), "Back", "back", "ESC")
	txt(cv, Vector2(150, 40), "Feeding Routes", 26, C_TEXT, true)
	txt(cv, Vector2(W.x - 20, 38), "B1F / UPPER SEWER", 14, C_DIM, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	if cv != null:
		cv.draw_line(Vector2(16, 56), Vector2(W.x - 16, 56), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.5), 2)
	var rows: Array = meal_rows()
	var r := Rect2(14, 70, 290, 64 + 58 * maxi(1, mini(rows.size(), 6)))
	hit.append([r, "ui"])
	box(cv, r)
	txt(cv, r.position + Vector2(16, 32), "Meal queue", 21, C_TEXT, true)
	txt(cv, Vector2(r.end.x - 16, r.position.y + 32), str(rows.size()), 18, C_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	var y: float = r.position.y + 48
	for row: Array in rows.slice(0, 6):
		var rr := Rect2(r.position.x + 10, y, r.size.x - 20, 50)
		if cv != null:
			box(cv, rr, C_PANEL_HI if row[3] else C_PANEL, Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.7), 4)
		_icon(cv, row[0], rr.position + Vector2(8, 9), 1.0)
		txt(cv, rr.position + Vector2(40, 21), row[1], 16, C_GOLD if row[3] else C_LEAF, true)
		txt(cv, rr.position + Vector2(40, 41), row[2], 14, C_DIM)
		y += 58
	if rows.is_empty():
		txt(cv, r.position + Vector2(18, 76), "No meals on the floor", 15, C_DIM)
	# root connections legend
	var lg := Rect2(W.x / 2.0 - 180, W.y - 62, 460, 40)
	hit.append([lg, "ui"])
	box(cv, lg)
	var st: String = sim.link["state"]
	var conn: String = {"linked": "Connected", "severing": "Severed", "cut": "Cut (backup eats)", "reconnecting": "Regrowing"}[st]
	if cv != null:
		cv.draw_circle(lg.position + Vector2(22, 20), 5, C_LEAF if st == "linked" else C_BAD)
		cv.draw_circle(lg.position + Vector2(262, 20), 5, C_GOLD)
	txt(cv, lg.position + Vector2(34, 26), "Root link: " + conn, 15, C_TEXT, true)
	txt(cv, lg.position + Vector2(274, 26), "Ant routes  ·  Alternate digestion", 15, C_TEXT, false)
	if asim() != null:
		_logistics(cv, W)


func _slider(cv: Control, r: Rect2, frac: float, action: String, left: String, right: String) -> void:
	hit.append([r.grow(4), action])
	if cv == null:
		return
	cv.draw_rect(Rect2(r.position + Vector2(0, r.size.y / 2.0 - 2), Vector2(r.size.x, 4)), Color(0.05, 0.08, 0.07))
	cv.draw_rect(Rect2(r.position + Vector2(0, r.size.y / 2.0 - 2), Vector2(r.size.x * frac, 4)), C_LEAF)
	cv.draw_circle(r.position + Vector2(r.size.x * frac, r.size.y / 2.0), 7, C_GOLD)
	cv.draw_arc(r.position + Vector2(r.size.x * frac, r.size.y / 2.0), 7, 0, TAU, 16, C_EDGE, 1.5)
	if left != "":
		txt(cv, r.position + Vector2(0, r.size.y + 14), left, 12, C_DIM, true)
		txt(cv, Vector2(r.end.x, r.end.y + 14), right, 12, C_DIM, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)


func _toggle(cv: Control, r: Rect2, label: String, on: bool, action: String) -> void:
	hit.append([r, action])
	if cv == null:
		return
	box(cv, r, Color("3d5a3e") if on else C_PANEL, C_GOLD if on else C_RIM, 6)
	txt(cv, r.position + Vector2(r.size.x / 2.0, r.size.y / 2.0 + 5), label, 13, C_GOLD if on else C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, -1)


## Ant logistics: upkeep readout, flower funding (slider + Lock + Auto-plant + marked spots), medic focus, orders.
func _logistics(cv: Control, W: Vector2) -> void:
	var a: RtSimAnts = asim()
	var r := Rect2(W.x - 300, 64, 288, 368)
	hit.append([r, "ui"])
	box(cv, r)
	txt(cv, r.position + Vector2(14, 28), "Ant logistics", 20, C_TEXT, true)
	txt(cv, Vector2(r.end.x - 14, r.position.y + 28), "%d porter%s · %d medic%s" % [a.ants.size(), "" if a.ants.size() == 1 else "s", a.medics.size(), "" if a.medics.size() == 1 else "s"], 12, C_DIM, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	var b: Dictionary = a.ant_bill()
	var y: float = r.position.y + 54
	txt(cv, Vector2(r.position.x + 14, y), "Next ant upkeep: %d · Fruit covers %d · Morsels due: %d" % [int(b["bill"]), int(floor(float(b["cover"]))), int(b["due"])], 13, C_GOLD, true, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28)
	y += 18
	txt(cv, Vector2(r.position.x + 14, y), "in %.0f s  ·  delivered credit %.1f  ·  ripe waiting %.1f" % [a.ant_bill_left, a.reserve, float(b["ripe"])], 12, C_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28)
	y += 26
	txt(cv, Vector2(r.position.x + 14, y), "Flower budget  %d / %d" % [int(a.earmark), floori(a.food)], 14, C_TEXT, true)
	y += 8
	_slider(cv, Rect2(r.position.x + 16, y, r.size.x - 32, 16), clampf(a.earmark / maxf(1.0, a.food), 0.0, 1.0), "slider:fund", "0", str(floori(a.food)))
	y += 38
	_toggle(cv, Rect2(r.position.x + 14, y, 80, 26), "Lock", a.lock_on, "lock")
	_toggle(cv, Rect2(r.position.x + 102, y, 96, 26), "Auto-plant", a.auto_plant, "autoplant")
	_toggle(cv, Rect2(r.position.x + 206, y, 68, 26), "Mark", logi_mode == "mark", "mark")
	y += 40
	txt(cv, Vector2(r.position.x + 14, y), "Medic focus", 14, C_TEXT, true)
	y += 8
	_slider(cv, Rect2(r.position.x + 16, y, r.size.x - 32, 16), a.medic_focus, "slider:focus", "Care", "Harvest")
	y += 40
	_toggle(cv, Rect2(r.position.x + 14, y, 128, 26), "Order a medic", logi_mode == "order", "ordermode")
	if not a.fruiting:
		_toggle(cv, Rect2(r.position.x + 150, y, 124, 26), "Fruiting · %d" % int(a.AD["fruit"]["unlock_cost"]), false, "unlockfruit")
	else:
		var costs: Array = a.AD["leaves"]["rank_costs"]
		_toggle(cv, Rect2(r.position.x + 150, y, 124, 26), ("Leafy %d · %d" % [a.leafy_rank + 1, int(costs[a.leafy_rank])]) if a.leafy_rank < costs.size() else "Leafy max", false, "leafy")
	y += 36
	var hint: String = {"mark": "Click road-side spots for Fruit Flowers", "order": "Click a plant, a root road or a fruit / leaf"}.get(logi_mode, "Fruit Flowers grow along live root roads")
	txt(cv, Vector2(r.position.x + 14, y), hint, 12, C_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28)
	y += 18
	for m: Dictionary in a.medics:
		var j: Dictionary = m["job"]
		var what: String = "idle" if j.is_empty() else ("%s %s" % [String(j["kind"]), "(direct)" if bool(m["direct"]) else ("(urgent)" if int(j.get("prio", 9)) <= 2 else "")])
		txt(cv, Vector2(r.position.x + 14, y), "Medic %d: %s%s" % [int(m["id"]), what, "  · carrying" if int(m["carry"]) >= 0 else ""], 12, C_TEXT, false, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28)
		y += 16


## [icon, title, subtitle, highlighted] per meal on the floor, read from the simulation.
func meal_rows() -> Array:
	var f: Dictionary = sim.fl()
	var out: Array = []
	for b: Dictionary in f["bodies"]:
		var who: String = ("Lantern roach" if sim.lantern_glow(b) > 0.0 else "Roach") if String(b["kind"]).contains("roach") else "Rat"
		var id: int = int(b["id"])
		var dest: String = sim.destination(f, b)
		var cnd: String = sim.cond(b)
		var carrying: bool = sim.ants.any(func(a: Dictionary) -> bool: return int(a["body"]) == id and String(a["state"]) in ["pickup", "carry", "drop"])
		if not sim.meal.is_empty() and int(sim.meal["id"]) == id:
			out.append(["evolve", "Albi eating", who + "  ›  Albi", true])
		elif int(sim.backup["body"]) == id:
			out.append(["maw", "Backup mouth", who + "  ›  local, 50%", true])
		elif sim.maw_meals.any(func(m: Dictionary) -> bool: return int(m["body"]) == id):
			out.append(["maw", "Sort locally", who + "  ›  Digester", false])
		elif carrying:
			out.append(["ant", "Ant carrying", who + "  ›  Albi" + ("  (frozen)" if cnd in ["frozen", "thaw_start", "thaw_mid", "thaw_end"] else ""), true])
		elif cnd == "spoiled" or dest == "spoiled":
			out.append(["padlock", "Spoiled", who + "  ›  Digester", false])
		elif cnd != "fresh":
			out.append(["clock", "Thawing", who + "  ›  Albi", false])
		elif dest == "alternate":
			out.append(["maw", "Sort locally", who + "  ›  Digester", false])
		elif sim.reserved_local(b):
			out.append(["maw", "Local meal", who + "  ›  backup mouth", false])
		else:
			out.append(["sun" if sim.lantern_glow(b) > 0.0 else "seed", "Awaiting pickup", who, false])
	return out


func _route_overlay(cv: Control) -> void:
	var f: Dictionary = sim.fl()
	var gold := Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.85)
	for a: Dictionary in sim.ants:
		if int(a["body"]) >= 0 and String(a["sock"]) != "":
			var p0: Vector2 = S(sim.native_of(a["pos"]))
			var p1: Vector2 = S(sim.stage_native(String(a["sock"])))
			cv.draw_dashed_line(p0, p1, gold, 2.0, 6.0)
			cv.draw_circle(p1, 4, gold)
	for m: Dictionary in sim.maw_meals:
		var c: Dictionary = sim.plant_by_id(f, int(m["plant"]))
		if not c.is_empty():
			cv.draw_dashed_line(S(m["from"]), S(sim.native_of(c["pos"])), Color(0.85, 0.62, 0.35, 0.9), 2.0, 5.0)
	if not sim.meal.is_empty():
		var vp_pts: PackedVector2Array = sim.vine_points()
		for k in range(1, vp_pts.size()):
			cv.draw_line(S(vp_pts[k - 1]), S(vp_pts[k]), C_LEAF, 2.0)
	var lp: PackedVector2Array = sim.link_path()
	var lc: Color = C_LEAF if sim.linked() else C_BAD
	for k2 in range(1, lp.size()):
		if sim.linked():
			cv.draw_line(S(lp[k2 - 1]), S(lp[k2]), Color(lc.r, lc.g, lc.b, 0.7), 2.0)
		else:
			cv.draw_dashed_line(S(lp[k2 - 1]), S(lp[k2]), Color(lc.r, lc.g, lc.b, 0.8), 2.0, 4.0)
	_icon(cv, "maw", S(sim.nv(sim.M["backup"]["pos_native"])) + Vector2(-8, -64), 1.0)


# ---------- Evolution ----------

func _ui_evolve(cv: Control, W: Vector2) -> void:
	var c: Dictionary = sel()
	if c.is_empty():
		mode = "combat"
		return
	if cv != null:
		cv.draw_rect(Rect2(Vector2.ZERO, W), Color(0.05, 0.08, 0.07, 0.78))
	button(cv, Rect2(16, 12, 112, 34), "Back", "back", "ESC")
	var name: String = String(sim.pc_of(String(c["species"])).get("label", c["species"]))
	txt(cv, Vector2(150, 40), "Evolve " + name, 26, C_TEXT, true)
	txt(cv, Vector2(W.x - 20, 38), "CHOOSE A BRANCH", 14, C_DIM, true, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	if cv != null:
		cv.draw_line(Vector2(16, 56), Vector2(W.x - 16, 56), Color(C_RIM.r, C_RIM.g, C_RIM.b, 0.5), 2)
	var boards: Array = evo_boards(c)
	var bw: float = 148.0 * 2.0
	var gap: float = 8.0
	var x0: float = (W.x - (bw * 3 + gap * 2)) / 2.0
	var by: float = 182.0
	var root := Vector2(W.x / 2.0, 150)
	if cv != null:
		# the Sprout above the three branches (the game's sprout art, 2x native)
		cv.draw_texture_rect_region(tex["sprout"], Rect2(root - Vector2(36, 66), Vector2(80, 72)), Rect2(0, 6 * 36, 40, 36))
	for i in 3:
		var bx: float = x0 + i * (bw + gap)
		var top := Vector2(bx + bw / 2.0, by)
		var chosen: bool = i == evo_pick
		if cv != null:
			var pts := PackedVector2Array()
			for k in 13:
				var u: float = k / 12.0
				var q: Vector2 = root.lerp(top, u)
				q.y = lerpf(root.y, top.y, u * u)
				q.x = lerpf(root.x, top.x, u)
				pts.append(q)
			cv.draw_polyline(pts, Color("101a14"), 7.0)
			cv.draw_polyline(pts, C_GOLD if chosen else Color("5d6e43"), 4.0)
			if chosen:
				cv.draw_polyline(pts, Color(1, 0.9, 0.6, 0.6), 1.5)
	for i2 in 3:
		_board(cv, boards[i2], Rect2(x0 + i2 * (bw + gap), by, bw, 214), i2 == evo_pick, i2)
	var en: bool = String(boards[evo_pick]["why"]) == ""
	button(cv, Rect2(W.x / 2.0 - 130, by + 236, 260, 40), "Evolve into " + String(boards[evo_pick]["label"]), "evolve_confirm", "", true, en, "evolve")
	if not en:
		txt(cv, Vector2(W.x / 2.0, by + 300), String(boards[evo_pick]["why"]), 15, C_BAD, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
	else:
		txt(cv, Vector2(W.x / 2.0, by + 300), "Choosing a branch spends nothing; Evolve confirms (%s)." % String(boards[evo_pick]["cost"]), 14, C_DIM, false, HORIZONTAL_ALIGNMENT_CENTER, -1)


func _board(cv: Control, b: Dictionary, r: Rect2, chosen: bool, i: int) -> void:
	hit.append([r, "evo%d" % i])
	if cv == null:
		return
	var avail: bool = String(b["why"]) == ""
	var hov: bool = r.has_point(mouse)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("3d5a3e") if chosen else (Color("344a35") if avail or b["current"] else Color("2b3a2e"))
	sb.border_color = C_GOLD if chosen else (Color("aeb678") if hov else Color("101a19"))
	sb.set_border_width_all(4 if chosen else 2)
	sb.set_corner_radius_all(10)
	cv.draw_style_box(sb, r)
	if chosen:
		var glow := StyleBoxFlat.new()
		glow.draw_center = false
		glow.border_color = Color(1, 0.85, 0.5, 0.35)
		glow.set_border_width_all(2)
		glow.set_corner_radius_all(12)
		cv.draw_style_box(glow, r.grow(3))
	# ivy along the corners (Will's mockup art), at 2x native, centre left clear
	var ivy_mod := Color(1.15, 1.1, 0.85) if chosen else Color.WHITE
	cv.draw_texture_rect(tex["ivy_tl"], Rect2(r.position, Vector2(48, 40) * 2.0), false, ivy_mod)
	cv.draw_texture_rect(tex["ivy_br"], Rect2(r.end - Vector2(52, 41) * 2.0, Vector2(52, 41) * 2.0), false, ivy_mod)
	var mid: float = r.position.x + r.size.x / 2.0
	_icon(cv, b["id"], Vector2(mid - 32, r.position.y + 18), 4.0, Color.WHITE if avail or b["current"] else Color(0.7, 0.7, 0.7))
	txt(cv, Vector2(mid, r.position.y + 122), String(b["label"]), 28, C_LEAF if chosen else C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
	txt(cv, Vector2(mid, r.position.y + 150), _role_text(String(b["id"]), String(b["role"])), 15, C_TEXT, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 28)
	txt(cv, Vector2(mid, r.position.y + 176), String(b["cost"]), 16, C_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, -1)
	if not avail:
		txt(cv, Vector2(mid, r.position.y + 198), String(b["why"]), 13, C_DIM if b["current"] else C_BAD, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 20)


func _role_text(id: String, role: String) -> String:
	if role != "":
		return role.capitalize() if role.length() < 4 else role.substr(0, 1).to_upper() + role.substr(1)
	var pc: Dictionary = sim.pc_of(id)
	return "%.1f dmg every %.1f s" % [float(pc.get("damage", 0)), float(pc.get("cooldown", 0))]


# ============================ the verification walkthrough (B1F_SCRIPT=1) ============================

func _build_script() -> void:
	# [time, action, arg] in sim seconds; clicks go through the same click() path as the mouse
	steps = [
		[1.0, "say", "Combat view: Plant / Heal / Feeding"],
		[3.0, "select_species", "needle"],
		[4.2, "hover_petal", 2],
		[5.6, "hover_petal", 4],
		[7.0, "click_petal", 0],
		[8.4, "poor", 0],
		[8.6, "click_petal", 1],
		[9.8, "rich", 0],
		[10.2, "hover_petal", 5],
		[11.6, "click_outside", 0],
		[12.6, "select_species", "sprout_edge"],
		[13.6, "hover_petal", 1],
		[15.0, "hover_petal", 3],
		[16.4, "click_ui", "close"],
		[17.4, "map_click_menu_test", 0],
		[18.4, "key", "F"],
		[23.5, "key", "ESC"],
		[24.4, "select_species", "needle"],
		[25.4, "click_ui", "evolution"],
		[26.6, "click_ui", "evo0"],
		[27.6, "click_ui", "evo2"],
		[28.6, "click_ui", "evo1"],
		[29.8, "click_ui", "evolve_confirm"],
		[31.4, "key", "ESC"],
		[32.6, "say", "Lantern roaches light the floor"],
	]


func _build_garden_script() -> void:
	steps = [
		[0.6, "lure_test", 0],
		[0.8, "say", "Plant opens the picker: Sprout, four Heartblooms, a garden flower"],
		[1.6, "click_ui", "plant"],
		[2.6, "hover_ui", "pick:" + FLOWERS[0]],
		[3.4, "click_ui", "pick:" + FLOWERS[0]],
		[4.0, "click_map", Vector2(212, 204)],
		[4.6, "click_ui", "plant"],
		[5.0, "click_ui", "pick:" + FLOWERS[1]],
		[5.4, "click_map", Vector2(266, 204)],
		[5.8, "click_ui", "plant"],
		[6.2, "click_ui", "pick:" + FLOWERS[2]],
		[6.6, "click_map", Vector2(186, 202)],
		[7.0, "click_ui", "plant"],
		[7.4, "click_ui", "pick:" + FLOWERS[3]],
		[7.8, "click_map", Vector2(240, 216)],
		[11.2, "lure_test", 0],
		[11.6, "click_map", Vector2(240, 150)],
		[14.6, "key", "ESC"],
		[15.0, "click_ui", "plant"],
		[15.6, "click_ui", "pick:bloom_needle"],
		[16.2, "click_map", Vector2(262, 126)],
		[23.0, "select_species", "bloom_needle"],
		[26.0, "key", "ESC"],
		[26.2, "flower_eater", 0],
		[27.2, "bloom_raid", 0],
	]


func _build_roots_script() -> void:
	var mn: Dictionary = MealScenario.put(sim, "mender", Vector2(300, 150))   # a Mage Healer the player grew earlier
	steps = [
		[0.6, "say", "Fog of war: only what Albi and his plants can see is clear"],
		[1.4, "click_ui", "plant"],
		[2.0, "click_ui", "pick:root_node"],
		[2.6, "click_map", Vector2(170, 160)],
		[8.6, "roads_report", 0],
		[9.0, "click_ui", "plant"],
		[9.4, "click_ui", "pick:bloom_ant"],
		[9.8, "click_map", Vector2(206, 208)],
		[10.4, "west_meals", 0],
		[16.5, "ant_report", 0],
		[19.0, "ant_report", 0],
		[21.5, "ant_report", 0],
		[17.0, "click_ui", "plant"],
		[17.4, "click_ui", "pick:root_node"],
		[17.8, "click_map", Vector2(122, 170)],
		[25.0, "roads_report", 0],
		[25.4, "ant_report", 0],
		[26.0, "bloom_raid_ant", 0],
		[33.0, "ant_report", 0],
		[33.2, "roads_report", 0],
	]


var dmg_on_carry: bool = false
var stealth_watch: Array = []


func _node0() -> Dictionary:
	for c: Dictionary in sim.fl()["plants"]:
		if String(c["species"]) == "root_node":
			return c
	return {}


func _setup_lantern_test() -> void:
	var ls: RtSimLantern = lsim()
	var wn: String = ls.plant_special("root_node", sim.native_to_ground(Vector2(318, 200)))
	if wn != "":
		push_warning("lantern node: " + wn)
	sim.fl()["plants"][-1]["grow"] = 1.0
	MealScenario.put(sim, "needle", Vector2(282, 150))   # a shooter that can only fire at what it can target
	sim.food = 80.0


func _build_lantern_script() -> void:
	steps = [
		[0.5, "say", "A Root Node gives basic light; a stealth roach is coming through the dark"],
		[1.0, "stealth", 0],
		[7.5, "select_species", "root_node"],
		[8.6, "click_ui", "lantern_up"],
		[10.0, "key", "ESC"],
		[10.5, "stealth", 0],
		[19.0, "select_species", "root_node"],
		[20.0, "click_ui", "lantern_up"],
		[21.4, "key", "ESC"],
		[21.8, "stealth", 0],
		[30.0, "say", "Wider light: the Greater Tree reveals it sooner"],
	]


## B1F ant test: one porter, one medic, one vulnerable root road (Albi -> a Root Node by the nursery).
func _setup_ants_test() -> void:
	var a: RtSimAnts = asim()
	var f: Dictionary = sim.fl()
	sim.cfg["plants"]["ant_nursery"]["ants"] = 1
	var why_n: String = a.plant_special("root_node", sim.native_to_ground(Vector2(170, 160)))
	if why_n != "":
		push_warning("ants test node: " + why_n)
	f["plants"][-1]["grow"] = 1.0
	var nest: Dictionary = {}
	for c: Dictionary in f["plants"]:
		if String(c["species"]) == "ant_nursery":
			nest = c
	while sim.ants.size() > 1:
		sim.ants.pop_back()
	a.add_medic(nest, Vector2(156, 196))
	sim.food = 60.0


func _build_ants_script() -> void:
	steps = [
		[0.4, "say", "One porter, one medic, one root road. Feeding Routes holds the ant logistics."],
		[1.2, "key", "F"],
		[2.0, "click_ui", "unlockfruit"],
		[3.0, "slider_to", ["slider:fund", 0.8]],
		[3.6, "click_ui", "lock"],
		[4.2, "lock_test", 0],
		[4.8, "click_ui", "mark"],
		[5.4, "mark_road", 0],
		[6.0, "click_ui", "autoplant"],
		[6.6, "click_ui", "mark"],
		[7.2, "click_ui", "lock"],
		[8.0, "slider_to", ["slider:focus", 0.8]],
		[19.6, "logi_report", 0],
		[20.6, "logi_report", 0],
		[21.0, "arm_damage", 0],
		[30.0, "logi_report", 0],
		[34.0, "order_test", 0],
		[40.6, "logi_report", 0],
	]


func _build_factions_script() -> void:
	steps = [
		[1.0, "say", "Rat King (east) and Roach Queen (west) breed the floor's vermin"],
		[6.0, "select_species", "sprout"],
		[7.4, "click_ui", "clone"],
		[9.0, "key", "ESC"],
		[10.0, "say", "Their broods drift to the middle and fight each other"],
		[13.6, "war_report", 0],
		[20.0, "force_raid", 0],
		[24.0, "war_report", 0],
		[34.0, "war_report", 0],
	]


func _run_script() -> void:
	while step_i < steps.size() and t >= float(steps[step_i][0]):
		var s: Array = steps[step_i]
		step_i += 1
		_step(String(s[1]), s[2])


func _ui_rect(action: String) -> Rect2:
	_draw_hits_only()
	for h: Array in hit:
		if String(h[1]) == action:
			return h[0]
	return Rect2()


func _step(what: String, arg: Variant) -> void:
	var f: Dictionary = sim.fl()
	match what:
		"say":
			_note(String(arg))
		"select_species":
			var want: String = String(arg)
			var pick: Dictionary = {}
			for c: Dictionary in f["plants"]:
				var n: Vector2 = sim.native_of(c["pos"])
				if want == "sprout_edge":
					pass
				elif String(c["species"]) == want and pick.is_empty() and float(c.get("grow", 1.0)) >= 0.0:
					pick = c
			if want == "sprout_edge":
				# grow a chain of sprouts to the far west so the menu opens next to the screen's left edge
				for at_n: Vector2 in [Vector2(104, 186), Vector2(52, 182)]:
					var why: String = sim.plant("sprout", sim.native_to_ground(at_n))
					if why == "":
						pick = f["plants"][-1]
						pick["grow"] = 1.0
					else:
						log_check("edge plant at %s: %s" % [at_n, why])
			if not pick.is_empty():
				var at: Vector2 = S(sim.native_of(pick["pos"]) + Vector2(0, -8))
				cursor = at
				click(at)
				log_check("select %s -> mode %s (id %d)" % [want, mode, sel_id])
		"hover_petal":
			_draw_hits_only()
			for h: Array in hit:
				if String(h[1]) == "petal:%d" % int(arg):
					mouse = (h[0] as Rect2).get_center()
					cursor = mouse
		"click_petal":
			var r: Rect2 = _ui_rect("petal:%d" % int(arg))
			cursor = r.get_center()
			var before: float = sim.food
			var a: String = click(r.get_center())
			log_check("click %s: spent %.0f (%s)" % [a, before - sim.food, note])
		"poor":
			sim.food = 1.0
		"rich":
			sim.food = 60.0
		"click_outside":
			cursor = Vector2(60, 300)
			var a2: String = click(cursor)
			log_check("outside click -> %s, mode %s" % [a2, mode])
		"click_ui":
			var r2: Rect2 = _ui_rect(String(arg))
			if r2.size == Vector2.ZERO:
				log_check("no %s on screen" % String(arg))
				return
			cursor = r2.get_center()
			mouse = cursor
			var e0: float = sim.sun + sim.mana
			var fd: float = sim.food
			var a3: String = click(cursor)
			log_check("click %s -> mode %s, evo_pick %d, energy spent %.1f, morsels spent %.1f" % [a3, mode, evo_pick, e0 - sim.sun - sim.mana, fd - sim.food])
		"map_click_menu_test":
			# a click on the side panel over a map spot must not plant or select anything underneath
			_select(int(f["plants"][0]["id"]))
			var r3: Rect2 = _ui_rect("ui")
			var n0: int = f["plants"].size()
			placing = "sprout"
			cursor = r3.position + Vector2(24, 12)
			var a4: String = click(cursor)
			log_check("click on the panel -> %s, plants %d -> %d, mode %s" % [a4, n0, f["plants"].size(), mode])
			placing = ""
		"force_raid":
			# test: make the next raid roll succeed now (the rule itself is the data's raid_chance)
			var keep: float = float(bsim().BD["lairs"]["raid_chance"])
			bsim().BD["lairs"]["raid_chance"] = 1.0
			bsim().raid_left = 0.0
			sim.step(0.0)
			bsim().BD["lairs"]["raid_chance"] = keep
		"stealth":
			var e: Dictionary = lsim().spawn_stealth("roach", Vector2(468, 186))
			e["path_to"] = sim.native_to_ground(Vector2(262, 186))
			e["wander"] = false
			stealth_watch.append({"e": e, "t0": t, "first": -1.0, "tier": lsim().tier_of(_node0())})
			log_check("a stealth roach enters from the east (tree tier %d)" % lsim().tier_of(_node0()))
		"slider_to":
			var rs: Rect2 = _ui_rect(String(arg[0])).grow(-4)
			cursor = Vector2(rs.position.x + rs.size.x * float(arg[1]), rs.get_center().y)
			mouse = cursor
			click(cursor)
			log_check("%s -> earmark %d, focus %.2f" % [String(arg[0]), int(asim().earmark), asim().medic_focus])
		"mark_road":
			var a5: RtSimAnts = asim()
			var rid5: StringName = a5.roads.keys()[0]
			var pt: Vector2 = a5._road_point(rid5) + Vector2(-6, 10)
			cursor = S(pt)
			var r5: String = click(cursor)
			log_check("mark %s -> %s; marked %d" % [str(pt), r5, a5.designated.size()])
		"lock_test":
			var a6: RtSimAnts = asim()
			var f0: float = sim.food
			var w6: String = a6.plant_special("root_node", sim.native_to_ground(Vector2(226, 214)))
			log_check("Lock on (budget %d of %d): Root Node purchase -> '%s', Morsels %d -> %d" % [int(a6.earmark), int(f0), w6, int(f0), int(sim.food)])
			_note("Locked: " + (w6 if w6 != "" else "bought"))
		"arm_damage":
			dmg_on_carry = true
			log_check("the road will be hit during the medic's next fruit delivery")
		"order_test":
			var a7: RtSimAnts = asim()
			var tgt: Dictionary = {}
			for c7: Dictionary in f["plants"]:
				if String(c7["species"]) == "sprout":
					tgt = c7
			tgt["hp"] = float(tgt["max_hp"]) * 0.8
			logi_mode = "order"
			cursor = S(a7.anchor_n(tgt) + Vector2(0, -6))
			var r7: String = click(cursor)
			log_check("direct order on a Sprout with focus %.2f (Harvest-leaning) -> %s; medic job %s" % [a7.medic_focus, r7, str(a7.medics[0]["job"].get("kind", ""))])
		"logi_report":
			var a8: RtSimAnts = asim()
			var b8: Dictionary = a8.ant_bill()
			var ups: Array = a8.logi_log.filter(func(x): return x["what"] == "ant_upkeep")
			log_check("upkeep bills %s; next: bill %d, fruit covers %d, due %d; reserve %.1f; credited ids %s; log tail %s" % [str(ups.map(func(x): return [x["bill"], x["fruit"], x["morsels"]])), int(b8["bill"]), int(floor(float(b8["cover"]))), int(b8["due"]), a8.reserve, str(a8.credited.keys()), str(a8.logi_log.slice(-5).map(func(x): return x["what"]))])
		"roads_report":
			var r: RtSimRoots = rsim()
			var rows: Array = []
			for id: StringName in r.roads:
				var rd: Dictionary = r.roads[id]
				rows.append("%s %s hp %.0f grown %.0f/%.0f dips %d" % [String(id), String(rd["state"]), float(rd["hp"]), float(r.rn.links[id].grown), float(r.rn.links[id].length), (r.rn.links[id].dips as Array).size()])
			var fc: Array = r.fog_counts()
			log_check("roads: %s; moss %s; fog undiscovered %d explored %d visible %d" % [str(rows), str(r.moss.keys()), fc[0], fc[1], fc[2]])
		"ant_report":
			var r2: RtSimRoots = rsim()
			var rows2: Array = []
			for a: Dictionary in sim.ants:
				var n: Vector2 = sim.native_of(a["pos"])
				var where: String = "stone"
				for id2: StringName in r2.roads:
					if r2.rn.on_exposed(id2, n, 4.0):
						where = "exposed road"
				rows2.append("ant %d %s on %s x%.2f" % [int(a["id"]), String(a["state"]), where, r2.ant_speed_mult(n)])
			log_check("Ant Bloom %s: %s; ant-ticks on a boosted road so far %d" % ["alive" if r2.ant_bonus() > 0.0 else "absent", str(rows2), road_ticks])
		"west_meals":
			for q: Vector2 in [Vector2(112, 166), Vector2(104, 178)]:
				sim.add_body("rat", q)
			log_check("two rat bodies fall in the west: ants will haul them along the root road")
		"bloom_raid_ant":
			for c6: Dictionary in f["plants"]:
				if String(c6["species"]) == "bloom_ant":
					for k6 in 6:
						var ra6: Dictionary = sim.spawn_at("roach", c6["pos"] + Vector2(46 + k6 * 12, -30 + k6 * 20))
						ra6["path_to"] = c6["pos"] + Vector2(10 + k6 * 4, 4)
						ra6["wander"] = false
					log_check("roaches go for the Ant Bloom")
		"war_report":
			var wl: Array = bsim().war_log
			log_check("war so far: %d broods, %d war kills (%s), %d joint raids, clones %d" % [wl.filter(func(x): return x["what"] == "brood").size(),
					wl.filter(func(x): return x["what"] == "war_kill").size(), str(wl.filter(func(x): return x["what"] == "war_kill").map(func(x): return x["killer"] + ">" + x["victim"])),
					wl.filter(func(x): return x["what"] == "raid").size(), bsim().clones_on(f)])
		"hover_ui":
			var rh: Rect2 = _ui_rect(String(arg))
			mouse = rh.get_center()
			cursor = mouse
		"click_map":
			cursor = S(arg)
			mouse = cursor
			var am: String = click(cursor)
			log_check("map click %s -> %s (%s)" % [str(arg), am, note])
		"lure_test":
			# the same wandering rat, outside Albi's own draw but inside the garden's: is it drawn?
			var g: RtSimGarden = gsim()
			var rat: Dictionary = sim.spawn_at("rat", f["heart"] + Vector2(0.0, sim.attraction_radius() + 70.0))
			rat["aware"] = false
			rat["wander"] = true
			var gd: Dictionary = g.garden_draw()
			log_check("garden draw: strength %.0f range %.0f persist %.1f; wandering rat %.0f from Albi: %s (own radius %.0f, with garden %.0f)" % [float(gd["strength"]), float(gd["range"]), float(gd["persist"]),
					(rat["pos"] as Vector2).distance_to(f["heart"]), g._notice(f, rat), sim.attraction_radius(), g.notice_radius(rat)])
		"flower_eater":
			var fl0: Dictionary = {}
			for c2: Dictionary in f["plants"]:
				if String(c2["species"]).begins_with("flower_"):
					fl0 = c2
			if not fl0.is_empty():
				var rr2: Dictionary = sim.spawn_at("rat", fl0["pos"] + Vector2(140, 60))
				rr2["path_to"] = fl0["pos"] + Vector2(8, 0)
				rr2["wander"] = false
				log_check("a rat is routed onto flower %d (%s)" % [int(fl0["id"]), String(fl0["species"])])
		"bloom_raid":
			for c3: Dictionary in f["plants"]:
				if String(c3["species"]) == "bloom_needle":
					for k in 6:
						var ra: Dictionary = sim.spawn_at("roach", c3["pos"] + Vector2(46 + k * 12, -30 + k * 20))
						ra["path_to"] = c3["pos"] + Vector2(10 + k * 4, 4)
						ra["wander"] = false
					var nd0: Dictionary = {}
					for c4: Dictionary in f["plants"]:
						if String(c4["species"]) == "needle":
							nd0 = c4
					log_check("roaches raid the Needle Bloom; a Needle's cooldown now %.2f s" % float(sim.unit_pc(nd0)["cooldown"]))
		"key":
			var ev := InputEventKey.new()
			ev.pressed = true
			ev.keycode = KEY_ESCAPE if String(arg) == "ESC" else KEY_F
			_unhandled_input(ev)
			log_check("key %s -> mode %s" % [String(arg), mode])


var check_log: Array = []


func log_check(s: String) -> void:
	check_log.append("%5.1f  %s" % [t, s])
	print("[b1f] %5.1f  %s" % [t, s])
