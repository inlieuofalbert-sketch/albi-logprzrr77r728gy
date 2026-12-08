extends Node2D
## 77.72 proposal: Goddot2 water test (art direction 2026-12-07). One canal: a straight run under the north wall,
## a stone bridge, a bend past a warm wall lantern, an iron catwalk near the corner with a stone support in the
## current and an eddy behind it. All pixel art is Will's Goddot2 sheets; the water is a separate full-resolution
## layer (water_real.gdshader) masked by the sheets' #FF00FF channels, driven by one continuous flow field.
## Capture: B1F_SHOT=<file.png>  (WATER_FRAMES=<n> to save a short sequence instead).

const K1 := "res://art/goddot2_kit_v1/native/"
const K3 := "res://art/goddot2_kit_v1/native3/"
const RIG := "res://data/lighting/water_test.json"
const FIELD_ORIGIN := Vector2(-64, -64)
const FIELD_SIZE := Vector2i(640, 420)
const Y0 := 2.0          # canal run top (bank) y
const CORNER_X := 320.0
const NS_X := 328.0

var eng: LightEngine
var water: Sprite2D
var water_mat: ShaderMaterial
var lantern_light: PointLight2D
var lantern_glow: Sprite2D
var mask_img: Image
var support_rect := Rect2(344, 126, 16, 16)
var bridge_rect := Rect2(96, -3, 32, 47)
var catwalk_pos := Vector2(325, 98)
var t := 0.0
var shot := ""
var seq := 0
var frames := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color(0.01, 0.012, 0.015))
	shot = OS.get_environment("B1F_SHOT")
	seq = int(OS.get_environment("WATER_FRAMES")) if OS.get_environment("WATER_FRAMES") != "" else 0
	eng = LightEngine.new()
	add_child(eng)
	eng.setup(RIG)
	_wall()
	var pieces := _canal_pieces()
	_build_water(pieces)
	_ground()
	_depth_pass()
	for p: Array in pieces:
		# banks: stone caps catch light (auto normals + a small lift so they separate from the floor)
		var b := _flat(K3 + String(p[0]) + ".png", p[1], -28)
		b.texture = eng.lit_texture(b.texture, 1.6)
		b.self_modulate = Color(1.18, 1.14, 1.08)
	# above the water, crisp: bridge, support, catwalk
	_flat(K3 + "bridge_ns.png", bridge_rect.position, -26)
	_flat(K3 + "cut_door_left.png", support_rect.position, -27)
	_flat(K3 + "catwalk_ew.png", catwalk_pos, -26)
	_lantern(Vector2(305, -74))
	_actors()
	for def: Dictionary in eng.rig["lights"]:
		var l := eng.add_light(def)
		if def.get("id", "") == "lantern":
			lantern_light = l
	eng.add_post(self)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4, 4)
	cam.position = Vector2(232, 106)
	add_child(cam)
	cam.make_current()


func _flat(path: String, pos: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.position = pos
	s.z_index = z
	s.light_mask = LightEngine.FLOOR_MASK
	add_child(s)
	return s


## Seamless ground (Will's references 2026-12-07: no tile grid). One world-space surface mixing four of Will's
## seamless textures per native pixel; zones come from the room itself. Then Will's soft overlays and decals on top.
func _ground() -> void:
	var W := FIELD_SIZE.x
	var H := FIELD_SIZE.y
	var outside := PackedByteArray()
	outside.resize(W * H)
	for y in H:
		for x in W:
			outside[y * W + x] = 0 if mask_img.get_pixel(x, y).a > 0.5 else 1
	var dwater := _chamfer(outside, W, H)   # distance from the water, for everything that is not water
	var zone := Image.create(W, H, false, Image.FORMAT_RGB8)
	for y in H:
		for x in W:
			var p := Vector2(x, y) + FIELD_ORIGIN
			var dw: float = dwater[y * W + x]
			var grime := clampf(1.0 - (dw - 6.0) / 6.0, 0.0, 1.0) * 0.8           # wet stain hugging the banks
			var foot := clampf(1.0 - p.y / 14.0, 0.0, 1.0)                        # damp wall foot
			var moss := foot * (1.0 if p.x > CORNER_X + 60.0 else 0.35)
			moss = maxf(moss, clampf(1.0 - (p - Vector2(-40, 300)).length() / 90.0, 0.0, 1.0))   # damp far corner
			var silt := foot * (0.9 if p.x < CORNER_X - 40.0 else 0.0)
			zone.set_pixel(x, y, Color(grime, moss, silt))
	var g := Sprite2D.new()
	var base: Texture2D = load(K3 + "ground_paving.png")
	g.texture = PlaceholderTexture2D.new()
	(g.texture as PlaceholderTexture2D).size = Vector2(W, H)
	g.centered = false
	g.position = FIELD_ORIGIN
	g.z_index = -30
	g.light_mask = LightEngine.FLOOR_MASK
	var m := ShaderMaterial.new()
	m.shader = load("res://scenes/rt/v12/ground.gdshader")
	m.set_shader_parameter("tex_base", base)
	m.set_shader_parameter("tex_silt", load(K3 + "ground_silt.png"))
	m.set_shader_parameter("tex_grime", load(K3 + "ground_grime.png"))
	m.set_shader_parameter("tex_moss", load(K3 + "ground_moss.png"))
	m.set_shader_parameter("zone_tex", ImageTexture.create_from_image(zone))
	m.set_shader_parameter("field_origin", FIELD_ORIGIN)
	m.set_shader_parameter("field_size", Vector2(W, H))
	m.set_shader_parameter("fringe", 0.07)
	g.material = m
	add_child(g)
	# (dressing moved to _depth_pass: small purposeful groups, open centre)


## Art-direction pass 2026-12-07: depth at the canal edge, light hierarchy, purposeful dressing, readable route.
func _depth_pass() -> void:
	var lin := func(sp: Sprite2D) -> void: sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# 1. walkable route: worn stone from the bridge landing along the south bank to the catwalk, across, and on
	for o: Array in [["ov_path_ew", Vector2(96, 50)], ["ov_path_ew", Vector2(158, 52)], ["ov_path_ew", Vector2(218, 51)],
			["ov_path_ns", Vector2(298, 70)], ["ov_path_ns", Vector2(298, 100)], ["ov_path_ew", Vector2(376, 104)],
			["ov_path_ns", Vector2(390, 130)], ["ov_path_ns", Vector2(298, 140)]]:
		lin.call(_flat(K3 + String(o[0]) + ".png", o[1], -27))
	# 2. bank height: contact shade on the floor beside each bank (curb drops onto the floor), lit side stays bright
	eng.add_ao(Rect2(-64, 43, CORNER_X + 64, 7), "down", 0.55)          # south of the straight run
	eng.add_ao(Rect2(NS_X - 7, 49, 7, 380), "left", 0.5)                # west of the south run
	eng.add_ao(Rect2(NS_X + 48, 49, 7, 380), "right", 0.45)             # east of the south run
	eng.add_ao(Rect2(CORNER_X + 56, 0, 9, 49), "right", 0.35)           # east of the bend
	# 3. contact shadows where bridge / catwalk / lantern bracket meet the masonry
	_soft_shadow(Vector2(bridge_rect.get_center().x, bridge_rect.end.y + 1), 38, 7, 0.75)    # bridge landing
	_soft_shadow(Vector2(bridge_rect.get_center().x, 2), 36, 5, 0.6)                          # bridge foot on north bank
	_soft_shadow(Vector2(catwalk_pos.x + 27, catwalk_pos.y + 31), 58, 6, 0.7)                # catwalk landing
	_soft_shadow(Vector2(catwalk_pos.x + 4, catwalk_pos.y + 16), 8, 22, 0.55)                # catwalk ends on the banks
	_soft_shadow(Vector2(catwalk_pos.x + 50, catwalk_pos.y + 16), 8, 22, 0.55)
	var lb := _soft_shadow(Vector2(305 + 50, -44), 18, 26, 0.55)                              # bracket plate on the wall
	lb.z_index = -19
	_soft_shadow(Vector2(305 + 20, 6), 28, 5, 0.5)                                            # lantern body over the bank
	# 4. dressing in groups
	#    plumbing east of the bend: pipe on the wall, mineral streak + drip under it, damp stain + puddle grime below
	_wallp("wp_pipe_elbow", Vector2(412, -46))
	_wallp("wd_00", Vector2(428, -16))
	_wallp("wd_09", Vector2(440, -10))
	lin.call(_flat(K3 + "ov_bank_damp.png", Vector2(404, 2), -27))
	lin.call(_flat(K3 + "ov_puddle_grime.png", Vector2(412, 10), -27))
	#    plumbing west: straight pipe over the canal, rust streak + tide mark running down to the water
	_wallp("wp_pipe_straight", Vector2(150, -42))
	_wallp("wd_02", Vector2(170, -22))
	_wallp("wd_01", Vector2(140, -8))
	#    silt + gravel washed into the inner bend
	lin.call(_flat(K3 + "ov_wall_silt.png", Vector2(258, 44), -27))
	lin.call(_flat(K3 + "ov_gravel_fan.png", Vector2(266, 52), -27))
	_flat(K3 + "fd2_02.png", Vector2(300, 48), -26)
	#    scuffs where people step off the bridge and the catwalk
	_flat(K3 + "fd2_09.png", Vector2(100, 48), -26)
	_flat(K3 + "fd2_01.png", Vector2(116, 58), -26)
	_flat(K3 + "fd2_09.png", Vector2(300, 112), -26)
	_flat(K3 + "fd2_09.png", Vector2(384, 112), -26)
	#    damp far corner: moss, rat tracks along the wall foot east
	lin.call(_flat(K3 + "ov_corner_moss.png", Vector2(-48, 290), -27))
	lin.call(_flat(K3 + "ov_corner_moss.png", Vector2(440, 4), -27))
	_flat(K3 + "fd2_08.png", Vector2(430, 30), -26)


## Readability check: Albi on the walkway by the bridge landing, a rat on the east bank (existing sprites).
func _actors() -> void:
	var ys := Node2D.new()
	ys.y_sort_enabled = true
	add_child(ys)
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/albi_idles_v2/manifest.json"))
	var albi := _actor(ys, Vector2(176, 84), load("res://art/albi_idles_v2/albi_cute_idles_v2_atlas.png"),
		Rect2(Vector2.ZERO, Vector2(man["cell"][0], man["cell"][1])), Vector2(man["anchor_local"][0], man["anchor_local"][1]))
	eng.add_caster(albi.get_parent(), albi, 30)
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	var d: Dictionary = anim["vermin"]["rat"]
	var c: int = int(d["cell"][0])
	var rat := _actor(ys, Vector2(420, 150), load(String(d["actions"]["walk"]["atlas"])), Rect2(3 * c, 6 * c, c, c), Vector2(d["pivot"][0], d["pivot"][1]))
	eng.add_caster(rat.get_parent(), rat, 14)


func _actor(parent: Node2D, foot: Vector2, tex: Texture2D, region: Rect2, anchor: Vector2) -> Sprite2D:
	var h := Node2D.new()
	h.position = foot
	parent.add_child(h)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.region_enabled = true
	sp.region_rect = region
	sp.offset = -anchor
	sp.light_mask = LightEngine.RAISED_MASK
	h.add_child(sp)
	return sp


func _wallp(n: String, pos: Vector2) -> void:
	var w := _flat(K3 + n + ".png", pos, -19)
	w.light_mask = LightEngine.RAISED_MASK


func _soft_shadow(center: Vector2, w: float, h: float, strength: float) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = eng.falloff("tight")
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sp.modulate = Color(0, 0, 0, strength)
	sp.scale = Vector2(w / 256.0 * 1.7, h / 256.0 * 1.7)
	sp.position = center
	sp.z_index = -25
	sp.light_mask = 0
	add_child(sp)
	return sp


func _wall() -> void:
	for x in range(-64, 560, 64):
		var s := _flat(K3 + ("nwall_mid" if x != 128 else "nwall_vent") + ".png", Vector2(x, -56), -20)
		s.light_mask = LightEngine.RAISED_MASK
	eng.add_ao(Rect2(-64, 0, 640, 6), "down", 0.6)


## Straight run west -> east under the wall, bend (west + south openings), then south.
## Pieces are aligned by their water openings (see the canal sheet): run water rows 7..33, corner south opening
## cols 16..47, south run water cols 8..39.
func _canal_pieces() -> Array:
	var out: Array = []
	for x in range(-64, int(CORNER_X), 64):
		out.append(["canal_ew", Vector2(x, Y0)])
	out.append(["canal_sw", Vector2(CORNER_X, Y0)])
	for i in 6:
		out.append(["canal_ns", Vector2(NS_X, Y0 + 47 + i * 53)])
	return out


func _lantern(pos: Vector2) -> void:
	var s := _flat(K1 + "unlit_wall_lantern_civic.png", pos, -19)
	s.light_mask = LightEngine.RAISED_MASK
	lantern_glow = Sprite2D.new()
	lantern_glow.texture = load(K1 + "ember_core_glow.png")
	lantern_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	lantern_glow.material = gm
	lantern_glow.position = pos + Vector2(17, 58)
	lantern_glow.scale = Vector2(0.34, 0.40)
	lantern_glow.modulate = Color(1.0, 0.72, 0.36, 1.0)
	lantern_glow.z_index = -18
	add_child(lantern_glow)


# ------------------------------------------------------------------ the water field
func _build_water(pieces: Array) -> void:
	var W := FIELD_SIZE.x
	var H := FIELD_SIZE.y
	mask_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	for p: Array in pieces:
		var wpath := K3 + String(p[0]) + "__water.png"
		var wi: Image = (load(wpath) as Texture2D).get_image()
		wi.convert(Image.FORMAT_RGBA8)
		var at: Vector2 = (p[1] as Vector2) - FIELD_ORIGIN
		for y in wi.get_height():
			for x in wi.get_width():
				if wi.get_pixel(x, y).r > 0.5 or wi.get_pixel(x, y).a > 0.5 and wi.get_pixel(x, y).r > 0.1:
					var X := int(at.x) + x
					var Y := int(at.y) + y
					if X >= 0 and X < W and Y >= 0 and Y < H:
						mask_img.set_pixel(X, Y, Color(1, 1, 1, 1))
	var flow_img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var shade_img := Image.create(W, H, false, Image.FORMAT_RGB8)
	var inside := PackedByteArray()
	inside.resize(W * H)
	for y in H:
		for x in W:
			inside[y * W + x] = 1 if mask_img.get_pixel(x, y).a > 0.5 else 0
	var dist := _chamfer(inside, W, H)
	# current: one centreline through the whole canal (west -> east, bend, south)
	var cy := Y0 + 20.0
	var line := PackedVector2Array([Vector2(-80, cy), Vector2(CORNER_X + 8, cy), Vector2(CORNER_X + 22, cy + 6),
		Vector2(CORNER_X + 30, cy + 20), Vector2(NS_X + 24, cy + 34), Vector2(NS_X + 24, 420)])
	var sup_c := support_rect.get_center()
	var eddies: Array = [  # [centre, radius, spin (+ = clockwise on screen), strength]
		[sup_c + Vector2(-5, 17), 6.0, 1.0, 0.9], [sup_c + Vector2(5, 17), 6.0, -1.0, 0.9],   # wake pair behind the support
		[Vector2(CORNER_X + 17, cy + 22), 6.0, -1.0, 0.6],                                    # inner corner of the bend
		[Vector2(bridge_rect.position.x + 40, cy + 9), 5.0, 1.0, 0.35],                       # behind the bridge pier side
	]
	for y in H:
		for x in W:
			var i := y * W + x
			if inside[i] == 0:
				continue
			var p := Vector2(x, y) + FIELD_ORIGIN
			var tan := _tangent(line, p)
			var d: float = dist[i]
			var v := tan * clampf(0.25 + d / 9.0, 0.25, 1.0)
			# flow around the support: push sideways in front, slow right behind
			var to := p - sup_c
			var r := to.length()
			if r < 18.0:
				var radial := to / maxf(r, 0.01)
				var k := clampf(1.0 - (r - 8.0) / 10.0, 0.0, 1.0)
				v += Vector2(radial.x, 0.0) * k * 0.9
				if to.y > 0.0:
					v *= lerpf(1.0, 0.35, k)
			var eddy_foam := 0.0
			for e: Array in eddies:
				var ec: Vector2 = e[0]
				var er: float = e[1]
				var dd := p - ec
				var g := exp(-dd.length_squared() / (er * er))
				eddy_foam = maxf(eddy_foam, g * float(e[3]) * 0.45)   # trapped scum makes the spin visible
				var perp := Vector2(-dd.y, dd.x).normalized() * float(e[2])
				v = v * (1.0 - g * 0.75) + perp * g * float(e[3])
			if support_rect.grow(-1).has_point(p):
				v = Vector2.ZERO
			v = v.limit_length(1.0)
			# foam: water striking the support's upstream face, a thin wake, churn on the bend's outer bank
			var foam := eddy_foam
			if r < 13.0 and to.y < 2.0:
				foam = maxf(foam, clampf(1.0 - (r - 7.0) / 6.0, 0.0, 1.0))
			if to.y > 0.0 and to.y < 34.0 and absf(to.x) < 11.0:
				foam = maxf(foam, (1.0 - to.y / 34.0) * 0.8 * clampf(1.0 - absf(absf(to.x) - 7.0) / 4.0, 0.0, 1.0))
			var outer := Vector2(CORNER_X + 52, cy - 10)
			foam = maxf(foam, clampf(1.0 - (p - outer).length() / 16.0, 0.0, 1.0) * 0.45 * clampf(1.0 - d / 5.0, 0.0, 1.0))
			flow_img.set_pixel(x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, clampf(d / 24.0, 0.0, 1.0), clampf(foam, 0.0, 1.0)))
	# shade from the things above the water: the bridge deck (solid) and the catwalk grating (holes let light in)
	var cw: Image = (load(K3 + "catwalk_ew.png") as Texture2D).get_image()
	cw.convert(Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var p2 := Vector2(x, y) + FIELD_ORIGIN
			var s := 0.0
			if Rect2(bridge_rect.position + Vector2(0, 3), bridge_rect.size).has_point(p2):
				s = 0.85
			var cl := p2 - catwalk_pos - Vector2(0, 3)   # the catwalk's shadow lands a few px below it
			if cl.x >= 0 and cl.y >= 0 and cl.x < cw.get_width() and cl.y < cw.get_height():
				s = maxf(s, 0.75 if cw.get_pixel(int(cl.x), int(cl.y)).a > 0.5 else 0.2)
			if support_rect.grow(2).has_point(p2 - Vector2(0, 3)):
				s = maxf(s, 0.6)
			# lip: water just below a NORTH bank sits under that bank's short south face -> darker band
			var lip := 0.0
			if inside[y * W + x] == 1:
				for k in range(1, 5):
					if y - k >= 0 and inside[(y - k) * W + x] == 0:
						lip = 1.0 - float(k - 1) / 4.0
						break
			shade_img.set_pixel(x, y, Color(s, lip, 0.0))
	shade_img.resize(W * 2, H * 2, Image.INTERPOLATE_BILINEAR)   # slight softening of the cast shade
	water = Sprite2D.new()
	water.texture = ImageTexture.create_from_image(mask_img)
	water.centered = false
	water.position = FIELD_ORIGIN
	water.z_index = -29
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://scenes/rt/v12/water_real.gdshader")
	water_mat.set_shader_parameter("mask_tex", water.texture)
	water_mat.set_shader_parameter("flow_tex", ImageTexture.create_from_image(flow_img))
	water_mat.set_shader_parameter("shade_tex", ImageTexture.create_from_image(shade_img))
	water_mat.set_shader_parameter("field_origin", FIELD_ORIGIN)
	var w: Dictionary = eng.rig.get("water", {})
	for k in w.keys():
		var val = w[k]
		if val is Array:
			val = Vector3(val[0], val[1], val[2])
		water_mat.set_shader_parameter(k, val)
	water.material = water_mat
	add_child(water)


func _tangent(line: PackedVector2Array, p: Vector2) -> Vector2:
	var best := INF
	var tan := Vector2.RIGHT
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var ab := b - a
		var u := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var dd := p.distance_squared_to(a + ab * u)
		if dd < best:
			best = dd
			tan = ab.normalized()
	return tan


func _chamfer(inside: PackedByteArray, W: int, H: int) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(W * H)
	for i in W * H:
		d[i] = 0.0 if inside[i] == 0 else 1e6
	for y in H:
		for x in W:
			var i := y * W + x
			if d[i] == 0.0:
				continue
			var m := d[i]
			if x > 0: m = minf(m, d[i - 1] + 1.0)
			if y > 0:
				m = minf(m, d[i - W] + 1.0)
				if x > 0: m = minf(m, d[i - W - 1] + 1.414)
				if x < W - 1: m = minf(m, d[i - W + 1] + 1.414)
			d[i] = m
	for y in range(H - 1, -1, -1):
		for x in range(W - 1, -1, -1):
			var i := y * W + x
			if d[i] == 0.0:
				continue
			var m := d[i]
			if x < W - 1: m = minf(m, d[i + 1] + 1.0)
			if y < H - 1:
				m = minf(m, d[i + W] + 1.0)
				if x < W - 1: m = minf(m, d[i + W + 1] + 1.414)
				if x > 0: m = minf(m, d[i + W - 1] + 1.414)
			d[i] = m
	return d


func _process(dt: float) -> void:
	t += dt
	frames += 1
	# the water reflects the lantern exactly as it burns this frame (same flicker as the scene light)
	if lantern_light and water_mat:
		var lp := lantern_light.position
		water_mat.set_shader_parameter("light_count", 1)
		water_mat.set_shader_parameter("light_pos", [Vector4(lp.x, lp.y + 18.0, 30.0, 260.0)])
		var c := lantern_light.color
		water_mat.set_shader_parameter("light_col", [Vector4(c.r, c.g, c.b, lantern_light.energy * 1.1)])
		lantern_glow.modulate.a = clampf(lantern_light.energy / 1.4, 0.7, 1.0)
	if shot != "":
		var step := int(OS.get_environment("WATER_STEP")) if OS.get_environment("WATER_STEP") != "" else 6
		if seq > 0 and frames >= 40 and frames < 40 + seq * step and (frames - 40) % step == 0:
			get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_%02d.png" % ((frames - 40) / step)))
		if seq == 0 and frames == 40:
			get_viewport().get_texture().get_image().save_png(shot)
			get_tree().quit()
		if seq > 0 and frames >= 40 + seq * step:
			get_tree().quit()
