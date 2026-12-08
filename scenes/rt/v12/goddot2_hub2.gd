extends Node2D
## 77.72 proposal frame v3: the centre hub of the locked sewer-city map, built from Will's Goddot2 sheets (Drive
## /goddot2: kit part 1 + 2 for braziers / crates / flames, the 9 part-3 module sheets for walls, corners, cut-away,
## canals, gates, floor and decals) and lit by LightEngine (data/lighting/hub_b1f.json). No art drawn by Claude.
## Hub: north main line enters through the barred outfall, west / east lines arrive as canals behind closed checkpoint
## gates, south line leaves through the near cut-away. Albi starts dead centre.
## Capture: B1F_SHOT=<file.png>.

const K1 := "res://art/goddot2_kit_v1/native/"
const K3 := "res://art/goddot2_kit_v1/native3/"
const RIG := "res://data/lighting/hub_b1f.json"
const TW := 64
const TD := 53
const ROOM_W := 416
const ROOM_D := 212
const ALBI := Vector2(208, 141)

var eng: LightEngine
var ys: Node2D
var water_shader: Shader
var flames: Array = []
var t := 0.0
var shot := ""
var frames := 0
var nstr := 2.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color(0.01, 0.012, 0.015))
	shot = OS.get_environment("B1F_SHOT")
	eng = LightEngine.new()
	add_child(eng)
	eng.setup(RIG)
	nstr = float(eng.rig.get("normal_strength", 2.0))
	ys = Node2D.new()
	ys.y_sort_enabled = true
	add_child(ys)
	_water_shader()
	_floor()
	_north_wall()
	_side_walls()
	_south_cut()
	_props()
	_actors()
	for def: Dictionary in eng.rig["lights"]:
		eng.add_light(def)
	for def: Dictionary in eng.rig.get("shafts", []):
		eng.add_shaft(def)
	for a: Dictionary in eng.rig.get("ao", []):
		var r: Array = a["rect"]
		eng.add_ao(Rect2(r[0], r[1], r[2], r[3]), a["dir"], a["strength"])
	_occluders()
	eng.add_post(self)
	var cam := Camera2D.new()
	cam.zoom = Vector2(4, 4)
	cam.position = Vector2(208, 104)
	add_child(cam)
	cam.make_current()


# ------------------------------------------------------------------ placement helpers
func _tex(path: String) -> Texture2D:
	return load(path)


## Flat floor-layer sprite (top-left placed): lit + receives cast shadows.
func _floorp(path: String, pos: Vector2, z: int = -30, lit: bool = true, region := Rect2()) -> Sprite2D:
	var s := Sprite2D.new()
	var tx := _tex(path)
	s.texture = eng.lit_texture(tx, nstr) if lit else tx
	s.centered = false
	s.position = pos
	s.z_index = z
	s.light_mask = LightEngine.FLOOR_MASK
	if region.has_area():
		s.region_enabled = true
		s.region_rect = region
	add_child(s)
	return s


## Raised sprite placed by its top-left, Y-sorted at its foot (bottom edge unless foot_y given).
func _raised(path: String, pos: Vector2, normals: bool = true, foot_y: float = INF, region := Rect2()) -> Sprite2D:
	var tx := _tex(path)
	var h := Node2D.new()
	var size := region.size if region.has_area() else Vector2(tx.get_width(), tx.get_height())
	var fy := pos.y + size.y if foot_y == INF else foot_y
	h.position = Vector2(pos.x, fy)
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = eng.lit_texture(tx, nstr) if normals else tx
	s.centered = false
	s.offset = Vector2(0, pos.y - fy)
	s.light_mask = LightEngine.RAISED_MASK
	if region.has_area():
		s.region_enabled = true
		s.region_rect = region
	h.add_child(s)
	return s


## Water under a canal piece: the piece's magenta mask drives a shader (not pixel art).
func _water(piece: String, pos: Vector2) -> void:
	var p := K3 + piece + "__water.png"
	if not ResourceLoader.exists(p):
		return
	var s := Sprite2D.new()
	s.texture = _tex(p)
	s.centered = false
	s.position = pos
	s.z_index = -29
	s.light_mask = LightEngine.FLOOR_MASK
	var m := ShaderMaterial.new()
	m.shader = water_shader
	m.set_shader_parameter("world_offset", pos)
	s.material = m
	add_child(s)


func _canal(piece: String, pos: Vector2) -> void:
	_water(piece, pos)
	_floorp(K3 + piece + ".png", pos, -28)


# ------------------------------------------------------------------ the room
func _floor() -> void:
	var variants := ["floor_plain", "floor_plain", "floor_plain", "floor_plain", "floor_cracked", "floor_plain",
		"floor_split", "floor_plain", "floor_grime", "floor_plain", "floor_mossy", "floor_plain", "floor_scratch", "floor_rubble"]
	for r in 5:
		for c in 7:
			if c * (TW - 1) >= ROOM_W:
				continue
			var h: int = posmod(c * 5 + r * 11 + c * r * 7, variants.size())
			var v: String = variants[h]
			if c == 0 and r == 3:
				v = "floor_mossy"
			if c == 1 and r == 2:
				v = "grate_rusted"    # floor grate under the west ceiling-grate light
			if c == 5 and r == 2:
				v = "drain_intact"    # drain under the east light
			if c == 4 and r == 3:
				v = "hatch_rusted"
			# neighbouring slabs share their 1 px outline (pitch 63 x 52), so seams read as one line, not a grid
			var x0 := c * (TW - 1)
			var w := mini(TW, ROOM_W - x0)
			_floorp(K3 + v + ".png", Vector2(x0, r * (TD - 1)), -30, true, Rect2(0, 0, w, TD))
	# decals: moss by the damp wall, roots near Albi, rubble, cracks, bones
	var dec := [["decal_02", Vector2(4, 8)], ["decal_03", Vector2(352, 6)], ["decal_15", Vector2(232, 160)],
		["decal_13", Vector2(118, 176)], ["decal_05", Vector2(290, 100)], ["decal_08", Vector2(350, 160)],
		["decal_00", Vector2(30, 120)], ["decal_06", Vector2(150, 60)], ["decal_14", Vector2(60, 186)]]
	for d: Array in dec:
		_floorp(K3 + String(d[0]) + ".png", d[1], -27, false)


func _north_wall() -> void:
	_raised(K3 + "nwall_corner_left.png", Vector2(-16, -56), true, 0.0)
	_raised(K3 + "nwall_mid.png", Vector2(48, -56))
	_raised(K3 + "nwall_pipe.png", Vector2(112, -56))
	# north main line: the barred outfall, its canal running into the room and ending in the canal mouth
	_water("canal_outfall", Vector2(176, -56))
	_raised(K3 + "canal_outfall.png", Vector2(176, -56), true, 0.0)
	_canal("canal_mouth", Vector2(176, 53))
	_floorp(K3 + "bridge_ew.png", Vector2(181, 14), -26)        # stone bridge over the north line
	_raised(K3 + "nwall_vent.png", Vector2(240, -56))
	_raised(K3 + "nwall_ivy.png", Vector2(304, -56))
	_raised(K3 + "nwall_corner_right.png", Vector2(368, -56), true, 0.0)
	# wall dressing on the face
	_raised(K3 + "wp_cobweb.png", Vector2(0, -40), false, 0.2)
	_raised(K3 + "wp_drip.png", Vector2(60, -30), false, 0.2)
	_raised(K3 + "wp_plate_07.png", Vector2(252, -44), false, 0.2)
	_raised(K3 + "wp_chains.png", Vector2(330, -50), false, 0.2)


func _side_walls() -> void:
	for x: float in [-16.0, ROOM_W]:
		_raised(K3 + "swall_mid.png", Vector2(x, 16))
		_raised(K3 + "swall_gap_top.png", Vector2(x, 69))
		_raised(K3 + "swall_gap_bottom.png", Vector2(x, 120))
		_raised(K3 + "swall_mid.png", Vector2(x, 130))
		_raised(K3 + "swall_mid.png", Vector2(x, 183), true, INF, Rect2(0, 0, 16, 29))
	# west / east main lines: canals arriving at closed checkpoint gates in the wall gaps
	for x: float in [-80.0, -144.0, -208.0, ROOM_W + 16, ROOM_W + 80, ROOM_W + 144]:
		_canal("canal_ew", Vector2(x, 79))
	_floorp(K3 + "catwalk_ns.png", Vector2(ROOM_W + 40, 77), -26)   # iron catwalk over the east line
	_floorp(K3 + "catwalk_ns_broken.png", Vector2(-120, 77), -26)
	_raised(K3 + "gate_ns_closed.png", Vector2(-15, 41))
	_raised(K3 + "gate_ns_closed.png", Vector2(ROOM_W + 1, 41))


func _south_cut() -> void:
	var y := float(ROOM_D)
	_raised(K3 + "cut_end_left.png", Vector2(-16, y))
	_raised(K3 + "cut_mid.png", Vector2(48, y))
	_raised(K3 + "cut_mid.png", Vector2(112, y), true, INF, Rect2(0, 0, 48, 16))
	_raised(K3 + "cut_door_left.png", Vector2(160, y))
	_raised(K3 + "cut_door_right.png", Vector2(240, y))
	_raised(K3 + "cut_mid.png", Vector2(256, y))
	_raised(K3 + "cut_mid.png", Vector2(320, y), true, INF, Rect2(16, 0, 48, 16))
	_raised(K3 + "cut_end_right.png", Vector2(368, y))
	# south main line leaves through the gap
	_canal("canal_ns", Vector2(184, y))
	_canal("canal_ns", Vector2(184, y + TD))


func _props() -> void:
	for p: Array in [["unlit_stone_brazier_forged", Vector2(88, 78)], ["unlit_stone_brazier_forged", Vector2(328, 78)]]:
		var tx := _tex(K1 + String(p[0]) + ".png")
		var foot: Vector2 = p[1]
		_raised(K1 + String(p[0]) + ".png", foot - Vector2(tx.get_width() / 2.0, tx.get_height()), false)
		eng.add_contact(foot, 56, 0.7)
		_fire(foot + Vector2(0, -60))
	for p: Array in [["wood_crate_civic", Vector2(38, 206)], ["wood_crate_salvage", Vector2(384, 206)]]:
		var tx2 := _tex(K1 + String(p[0]) + ".png")
		var foot2: Vector2 = p[1]
		_raised(K1 + String(p[0]) + ".png", foot2 - Vector2(tx2.get_width() / 2.0, tx2.get_height()), false)
		eng.add_contact(foot2, 60, 0.75)


func _fire(pos: Vector2) -> void:
	var f := Sprite2D.new()
	var arr: Array = []
	for i in range(1, 7):
		arr.append(_tex(K1 + "flame_0%d.png" % i))
	f.texture = arr[0]
	f.set_meta("frames", arr)
	f.centered = false
	f.offset = Vector2(-arr[0].get_width() / 2, -arr[0].get_height())
	f.position = pos
	f.z_index = 25
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	f.material = m
	add_child(f)
	flames.append(f)
	var g := Sprite2D.new()
	g.texture = _tex(K1 + "ember_core_glow.png")
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	g.material = gm
	g.position = pos + Vector2(0, -6)
	g.scale = Vector2(0.45, 0.45)
	g.modulate = Color(1, 0.62, 0.3, 0.85)
	g.z_index = 24
	add_child(g)


func _occluders() -> void:
	# light stops at walls; props throw floor shadows from their footprints
	eng.add_occluder(PackedVector2Array([Vector2(-16, -6), Vector2(176, -6), Vector2(176, 0), Vector2(-16, 0)]))
	eng.add_occluder(PackedVector2Array([Vector2(240, -6), Vector2(432, -6), Vector2(432, 0), Vector2(240, 0)]))
	for x: float in [-16.0, ROOM_W]:
		eng.add_occluder(PackedVector2Array([Vector2(x, 0), Vector2(x + 16, 0), Vector2(x + 16, 79), Vector2(x, 79)]))
		eng.add_occluder(PackedVector2Array([Vector2(x, 120), Vector2(x + 16, 120), Vector2(x + 16, 212), Vector2(x, 212)]))
	eng.add_occluder(PackedVector2Array([Vector2(-16, 212), Vector2(184, 212), Vector2(184, 218), Vector2(-16, 218)]))
	eng.add_occluder(PackedVector2Array([Vector2(232, 212), Vector2(432, 212), Vector2(432, 218), Vector2(232, 218)]))
	for f: Vector2 in [Vector2(88, 78), Vector2(328, 78)]:
		eng.add_footprint(f, 44, 14)
	for f: Vector2 in [Vector2(38, 206), Vector2(384, 206)]:
		eng.add_footprint(f, 56, 16)


# ------------------------------------------------------------------ actors (existing sprites)
func _actors() -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/albi_idles_v2/manifest.json"))
	var albi := _actor(ALBI, load("res://art/albi_idles_v2/albi_cute_idles_v2_atlas.png"),
		Rect2(Vector2.ZERO, Vector2(man["cell"][0], man["cell"][1])), Vector2(man["anchor_local"][0], man["anchor_local"][1]))
	eng.add_caster(albi.get_parent(), albi, 30)
	var nd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_idle_loops_v1/needle_cactus_idle.json"))
	var cell := Vector2(nd["cell_size"][0], nd["cell_size"][1])
	var row: int = (nd["directions"] as Array).find("south_east")
	var needle := _actor(Vector2(160, 168), load("res://art/sprout_idle_loops_v1/needle_cactus_idle.png"),
		Rect2(Vector2(2, row) * cell, cell), Vector2(nd["root_anchors"][row][0], nd["root_anchors"][row][1]))
	eng.add_caster(needle.get_parent(), needle, 16)
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	for v: Array in [["rat", Vector2(100, 128), 6, 3], ["roach", Vector2(318, 176), 2, 5]]:
		var d: Dictionary = anim["vermin"][v[0]]
		var c: int = int(d["cell"][0])
		var s := _actor(v[1], load(String(d["actions"]["walk"]["atlas"])), Rect2(int(v[3]) * c, int(v[2]) * c, c, c), Vector2(d["pivot"][0], d["pivot"][1]))
		eng.add_caster(s.get_parent(), s, 14)


func _actor(foot: Vector2, tex: Texture2D, region: Rect2, anchor: Vector2) -> Sprite2D:
	var h := Node2D.new()
	h.position = foot
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = region
	s.offset = -anchor
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	return s


# ------------------------------------------------------------------ water
func _water_shader() -> void:
	water_shader = Shader.new()
	water_shader.code = """
shader_type canvas_item;
// Sewer water (locked: not pixel art). Flowing teal with soft ripples; every light in the room puts a moving
// specular glint on it, so fire and grate light dance on the surface. The piece's mask texture is the shape.
uniform vec2 world_offset = vec2(0.0);
uniform vec3 deep = vec3(0.025, 0.12, 0.14);
uniform vec3 shallow = vec3(0.06, 0.30, 0.31);
uniform vec2 flow = vec2(0.0, 6.0);
varying vec2 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float sn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float ripple(vec2 p, float t) {
	return sn(p * 0.08 + vec2(0.0, -t * 0.25)) * 0.6 + sn(p * 0.21 + vec2(t * 0.18, -t * 0.4)) * 0.4;
}
void vertex() { wp = VERTEX + world_offset; }
void fragment() {
	float m = texture(TEXTURE, UV).a;
	float r = ripple(wp, TIME);
	vec3 c = mix(deep, shallow, r);
	c += vec3(0.05, 0.10, 0.10) * smoothstep(0.62, 0.8, sn(wp * 0.35 + vec2(TIME * 0.6, -TIME)));
	COLOR = vec4(c, m * 0.96);
	NORMAL_MAP = normalize(vec3((ripple(wp + vec2(1, 0), TIME) - r) * 6.0, (ripple(wp + vec2(0, 1), TIME) - r) * 6.0, 1.0)) * 0.5 + 0.5;
}
void light() {
	float ndl = max(dot(NORMAL, LIGHT_DIRECTION), 0.0);
	vec3 refl = reflect(-LIGHT_DIRECTION, NORMAL);
	float spec = pow(max(refl.z, 0.0), 24.0);
	LIGHT = vec4(COLOR.rgb * LIGHT_COLOR.rgb * (0.55 + 0.45 * ndl) + LIGHT_COLOR.rgb * spec * 0.9, LIGHT_COLOR.a);
}
"""


func _process(dt: float) -> void:
	t += dt
	frames += 1
	var fi := int(t * 10.0) % 6
	for f: Sprite2D in flames:
		f.texture = (f.get_meta("frames") as Array)[fi]
	if shot != "" and frames == 50:
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
