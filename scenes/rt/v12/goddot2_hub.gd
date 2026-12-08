extends Node2D
## 77.72 proposal frame: the centre hub of the locked sewer-city map (docs/reference/map), assembled ONLY from Will's
## Goddot2 Sewer Kit (Drive /goddot2 -> art/goddot2_kit_v1, native size via tools/art/goddot2_prep.py) plus the
## existing Albi / sprout / vermin sprites. Water is a Godot shader (locked: water is not pixel art).
## Capture: B1F_SHOT=<file.png>.

const K := "res://art/goddot2_kit_v1/native/"
const FW := 64   # floor face width
const FD := 53   # floor face depth
const ROOM_W := 416
var ys: Node2D
var water_mat: ShaderMaterial
var flames: Array = []
var fire_lights: Array = []
var albi: Sprite2D
var albi_anim: Dictionary
var t := 0.0
var shot := ""
var frames := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shot = OS.get_environment("B1F_SHOT")
	var amb := CanvasModulate.new()
	amb.color = Color(0.26, 0.29, 0.34)
	add_child(amb)
	ys = Node2D.new()
	ys.y_sort_enabled = true
	add_child(ys)
	_water_shader()
	_floor()
	_walls()
	_props()
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	_albi(ys, Vector2(208, 142))
	_needle(ys, Vector2(158, 168))
	_vermin(ys, anim, "rat", Vector2(66, 118), 6, 3)
	_vermin(ys, anim, "roach", Vector2(318, 196), 2, 5)
	_lights()
	_post()
	var cam := Camera2D.new()
	cam.zoom = Vector2(4, 4)
	cam.position = Vector2(208, 92)
	add_child(cam)
	cam.make_current()


func _kit(n: String, foot: Vector2, parent: Node = null, z: int = 0) -> Sprite2D:
	## sprite with its origin at the bottom-centre contact point (README: origin at floor contact before Y-sort)
	var tex: Texture2D = load(K + n + ".png")
	var h := Node2D.new()
	h.position = foot
	(parent if parent else ys).add_child(h)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-tex.get_width() / 2, -tex.get_height())
	s.z_index = z
	h.add_child(s)
	return s


func _flat(n: String, pos: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(K + n + ".png")
	s.centered = false
	s.position = pos
	s.z_index = z
	add_child(s)
	return s


func _floor() -> void:
	# the slab face has a dark outline on all sides; overlap 2 px so neighbouring slabs share one seam
	for r in range(0, 6):
		for c in range(-1, 9):
			_flat("floor_face" + _floor_variant(c, r), Vector2(c * (FW - 2), r * (FD - 2)), -30)


## Part 2 README: quiet pieces on long runs, cracks / patches / damp spaced apart.
func _floor_variant(c: int, r: int) -> String:
	var h: int = posmod(c * 7 + r * 13 + c * r * 3, 11)
	if h == 3:
		return "_cracked"
	if h == 7:
		return "_damp"
	if h == 9 and (c + r) % 2 == 0:
		return "_patched"
	return ""


func _walls() -> void:
	# back wall: wall_east_west run with the doorway on the north main line (centre)
	var door_x := ROOM_W / 2.0
	var wv: Array = ["wall_east_west_damp", "wall_east_west", "wall_east_west_cracked", "wall_east_west_patched"]
	var xs: Array = [42.0, 125.0, 291.0, 374.0]
	for i in xs.size():
		_kit(wv[i], Vector2(xs[i], 4))
	_kit("stone_doorway", Vector2(door_x, 4))
	# side walls: stacked piers, each one covers the previous one's face so only the caps run toward the camera;
	# row 2 is open for the west / east main lines (canals)
	for side: float in [-15.0, ROOM_W + 15.0]:
		for r in range(0, 6):
			if r == 2:
				continue
			var nv: String = ["wall_north_south", "wall_north_south_damp", "", "wall_north_south_patched", "wall_north_south_cracked", "wall_north_south"][r]
			_kit(nv, Vector2(side, (r + 1) * FD + 4))
	# west + east main lines leaving the hub: canal channels with shader water under the cut-out channel
	var cv: Array = ["canal_east_west_still", "canal_east_west_rippled", "canal_east_west_still", "canal_east_west_foamy"]
	var cx: Array = [-72.0, -156.0, ROOM_W + 72.0, ROOM_W + 156.0]
	for i in cx.size():
		_kit(cv[i], Vector2(cx[i], 3 * FD + 2), null, 0)
	for x0: float in [-200.0, ROOM_W]:
		var w := ColorRect.new()
		w.position = Vector2(x0, 2 * FD + 14)
		w.size = Vector2(200, 30)
		w.material = water_mat
		w.z_index = -28
		add_child(w)


func _props() -> void:
	_flat("floor_drain_bars", Vector2(70, 150), -27)       # the two B1F grates, kept where the live pools are
	_flat("floor_drain_lattice", Vector2(286, 178), -27)
	_kit("wood_crate_civic", Vector2(40, 52))
	_kit("wood_crate_salvage", Vector2(372, 116))
	_shadow(Vector2(372, 116), 60, 0.8)
	_kit("valve_wheel", Vector2(250, 40))
	_kit("elbow_pipe", Vector2(372, 54))
	_kit("unlit_stone_brazier_forged", Vector2(120, 62))
	_shadow(Vector2(120, 62), 60, 0.8)
	_shadow(Vector2(40, 52), 60, 0.8)
	_shadow(Vector2(372, 54), 50, 0.6)
	_shadow(Vector2(250, 40), 30, 0.7)
	_fire(Vector2(120, 62 - 66), 1.0)
	# wall lanterns on the back wall either side of the doorway
	for x: float in [146.0, 270.0]:
		var l := _kit("unlit_wall_lantern_civic", Vector2(x, -6), self, 1)
		l.scale = Vector2(0.55, 0.55)
		_fire(Vector2(x - 6, -14), 0.35)


func _fire(pos: Vector2, s: float) -> void:
	var f := Sprite2D.new()
	var frames_arr: Array = []
	for i in range(1, 7):
		frames_arr.append(load(K + "flame_0%d.png" % i))
	f.texture = frames_arr[0]
	f.set_meta("frames", frames_arr)
	f.centered = false
	f.offset = Vector2(-f.texture.get_width() / 2, -f.texture.get_height())
	f.position = pos
	f.scale = Vector2(s, s)
	f.z_index = 20
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	f.material = m
	add_child(f)
	flames.append(f)
	var g := Sprite2D.new()
	g.texture = load(K + "ember_core_glow.png")
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	g.material = _add_mat()
	g.position = pos + Vector2(0, -8 * s)
	g.scale = Vector2(0.5, 0.5) * s
	g.modulate = Color(1, 0.6, 0.25, 0.8)
	g.z_index = 19
	add_child(g)
	fire_lights.append(_light("amber_light_mask", pos + Vector2(0, -6), Color(1.0, 0.58, 0.24), 1.05 * maxf(s, 0.4), 1.7 * maxf(s, 0.45)))


func _add_mat() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m


func _shadow(foot: Vector2, w: float, strength: float = 0.7) -> void:
	var s := Sprite2D.new()
	s.texture = load(K + "soft_contact_shadow.png")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.modulate = Color(1, 1, 1, strength)
	s.scale = Vector2(w / 128.0, w * 0.45 / 64.0)
	s.position = foot + Vector2(0, -1)
	s.z_index = -22
	add_child(s)


func _light(tex: String, pos: Vector2, col: Color, energy: float, sc: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = load(K + tex + ".png")
	l.texture_scale = sc
	l.color = col
	l.energy = energy
	l.position = pos
	add_child(l)
	return l


func _lights() -> void:
	# the B1F grates stay the cool key light; the kit's light mask, tinted
	_light("amber_light_mask", Vector2(104, 184), Color(0.55, 0.78, 1.0), 1.3, 1.3)
	_light("amber_light_mask", Vector2(320, 212), Color(0.55, 0.78, 1.0), 1.0, 1.2)
	# Albi's golden creep: small warm glow on the stones next to Albi
	_light("amber_light_mask", Vector2(208, 144), Color(1.0, 0.82, 0.38), 0.7, 0.7)
	var pool := Sprite2D.new()
	pool.texture = load(K + "amber_floor_pool.png")
	pool.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pool.material = _add_mat()
	pool.modulate = Color(1, 0.7, 0.4, 0.35)
	pool.position = Vector2(120, 74)
	pool.scale = Vector2(0.6, 0.45)
	pool.z_index = -21
	add_child(pool)


func _water_shader() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
// sewer water: not pixel art (locked). Flowing teal, soft ripples, light glints, darker toward the stone edges.
uniform vec3 deep = vec3(0.03, 0.16, 0.18);
uniform vec3 shallow = vec3(0.07, 0.34, 0.36);
uniform float flow = 0.06;
float n(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float sn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(n(i), n(i + vec2(1, 0)), f.x), mix(n(i + vec2(0, 1)), n(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 uv = UV * vec2(8.0, 1.2);
	float a = sn(uv * 3.0 + vec2(TIME * flow * 10.0, 0.0));
	float b = sn(uv * 7.0 - vec2(TIME * flow * 16.0, TIME * 0.2));
	float r = a * 0.6 + b * 0.4;
	vec3 c = mix(deep, shallow, r);
	float glint = smoothstep(0.78, 0.86, b) * smoothstep(0.4, 0.7, a);
	c += vec3(0.5, 0.75, 0.8) * glint * 0.5;
	float edge = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.7, UV.y);
	c *= mix(0.45, 1.0, edge);
	COLOR = vec4(c, 1.0);
}
"""
	water_mat = ShaderMaterial.new()
	water_mat.shader = sh


func _albi(ys: Node2D, foot: Vector2) -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/albi_idles_v2/manifest.json"))
	var a0: Dictionary = man["animations"][0]
	albi_anim = {"cell": Vector2(man["cell"][0], man["cell"][1]), "cols": int(man["columns"]), "first": int(a0["first_atlas_cell"]), "per": a0["per_frame_seconds"]}
	var h := Node2D.new()
	h.position = foot
	ys.add_child(h)
	albi = Sprite2D.new()
	albi.texture = load("res://art/albi_idles_v2/albi_cute_idles_v2_atlas.png")
	albi.centered = false
	albi.region_enabled = true
	albi.offset = -Vector2(man["anchor_local"][0], man["anchor_local"][1])
	albi.region_rect = Rect2(Vector2.ZERO, albi_anim["cell"])
	h.add_child(albi)
	_shadow(foot, 34, 0.8)


func _needle(ys: Node2D, foot: Vector2) -> void:
	var nd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_idle_loops_v1/needle_cactus_idle.json"))
	var cell := Vector2(nd["cell_size"][0], nd["cell_size"][1])
	var row: int = (nd["directions"] as Array).find("south_east")
	var h := Node2D.new()
	h.position = foot
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load("res://art/sprout_idle_loops_v1/needle_cactus_idle.png")
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(2, row) * cell, cell)
	s.offset = -Vector2(nd["root_anchors"][row][0], nd["root_anchors"][row][1])
	h.add_child(s)
	_shadow(foot, 16)


func _vermin(ys: Node2D, anim: Dictionary, kind: String, foot: Vector2, dir_row: int, frame: int) -> void:
	var d: Dictionary = anim["vermin"][kind]
	var c: int = int(d["cell"][0])
	var h := Node2D.new()
	h.position = foot
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load(String(d["actions"]["walk"]["atlas"]))
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(frame * c, dir_row * c, c, c)
	s.offset = -Vector2(d["pivot"][0], d["pivot"][1])
	h.add_child(s)
	_shadow(foot, 15 if kind == "rat" else 12)



func _post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec2 uv = SCREEN_UV;
	// light depth blur: only the very top (wall cap) and the near bottom edge; the combat floor stays sharp
	float lod = max(smoothstep(0.10, 0.0, uv.y), smoothstep(0.90, 1.0, uv.y)) * 1.6;
	vec3 c = textureLod(screen_tex, uv, lod).rgb;
	vec3 glow = textureLod(screen_tex, uv, 4.0).rgb;
	c += max(glow - 0.42, 0.0) * 0.55;
	vec2 d = uv - vec2(0.5, 0.5);
	d.x *= 1.15;
	c *= mix(0.55, 1.0, smoothstep(0.80, 0.30, length(d)));
	COLOR = vec4(c, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	layer.add_child(r)



func _process(dt: float) -> void:
	t += dt
	frames += 1
	var fi := int(t * 10.0) % 6
	for f: Sprite2D in flames:
		f.texture = (f.get_meta("frames") as Array)[fi]
	for i in fire_lights.size():
		var l: PointLight2D = fire_lights[i]
		l.energy = l.energy * 0.9 + (1.0 + 0.10 * sin(t * 9.0 + i * 2.0)) * 0.1 * (1.0 if i == 0 else 0.5)
	if shot != "" and frames == 30:
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
