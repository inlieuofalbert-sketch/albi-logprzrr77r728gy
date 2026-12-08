extends Node2D
## 77.72 proposal frame: B1F as a cube-ish room (SNES Zelda / GBA Pokemon block language) with soft light on top.
## Not gameplay: a still staging of the live B1F, camera on Albi's dead-center start of the wider map.
##   - locked 50 deg camera, 480x270 native at exact 2x (960x540 window), camera snapped to whole native px
##   - crisp: blocks, grates, props, Albi, vermin, sprout (nearest)
##   - soft (linear, canvas resolution): ambient occlusion under the ledge / plinths / drains, puddle sheen,
##     light pools and falloff, contact shadows, vignette
##   - light: the B1F ceiling grate is the key light (a barred pool + a faint shaft), Albi's golden creep adds a
##     small warm glow on the stones next to it; everything else falls off into the dark room
## Art: tools/art/b1f_cubes.py -> art/b1f_cubes_v1.  Capture: B1F_SHOT=<file.png>.

const ART := "res://art/b1f_cubes_v1/"
const ROOM := "res://data/rooms/b1f_cubes.json"
var L: Dictionary
var cam: Camera2D
var albi: Sprite2D
var albi_anim: Dictionary
var t := 0.0
var shot := ""
var frames := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	L = CubeRoom.load_room(ROOM)
	shot = OS.get_environment("B1F_SHOT")
	var amb := CanvasModulate.new()
	amb.color = Color(0.42, 0.48, 0.55)
	add_child(amb)
	var ys := Node2D.new()
	ys.y_sort_enabled = true
	var room := CubeRoom.new()
	add_child(room)
	add_child(ys)
	room.build(L, ys)  # every wall, ledge, pillar, crate and drain follows the same block rules
	var a: Array = L["albi"]
	var cr := _spr("creep.png", Vector2(a[0], a[1] + 2), -25)
	cr.centered = true
	_albi(ys, Vector2(a[0], a[1]))
	_needle(ys, Vector2(float(a[0]) - 52, 196))
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	_vermin(ys, anim, "rat", Vector2(float(a[0]) - 178, 104), 6, 3)    # passing behind the crate row: blocks overlap it
	_vermin(ys, anim, "roach", Vector2(float(a[0]) + 150, 200), 2, 5)
	_lights()
	_post()
	cam = Camera2D.new()
	cam.zoom = Vector2(4, 4)
	cam.position = Vector2(float(a[0]), 135).round()
	add_child(cam)
	cam.make_current()


func _spr(n: String, pos: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART + n)
	s.centered = false
	s.position = pos
	s.z_index = z
	add_child(s)
	return s


func _add_mat(unshaded: bool) -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if unshaded:
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m


func _shadow(parent: Node, pos: Vector2, w: float, strength: float = 0.7) -> void:
	var s := Sprite2D.new()
	s.texture = load(ART + "soft.png")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.modulate = Color(0, 0, 0, strength)
	s.scale = Vector2(w / 36.0, w * 0.40 / 36.0)
	s.position = pos
	s.z_index = -22
	parent.add_child(s)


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
	_shadow(self, foot + Vector2(0, -1), 34, 0.85)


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
	_shadow(self, foot + Vector2(0, -1), 16)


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
	_shadow(self, foot + Vector2(0, -1), 15 if kind == "rat" else 12)


func _light(tex: String, pos: Vector2, col: Color, energy: float, scale: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = load(ART + tex)
	l.texture_scale = scale
	l.color = col
	l.energy = energy
	l.position = pos
	add_child(l)
	return l


func _lights() -> void:
	var pools: Array = L["pools"]
	var p0: Array = pools[0]
	var p1: Array = pools[1]
	var c0 := Vector2((float(p0[0]) + float(p0[2])) / 2.0, (float(p0[1]) + float(p0[3])) / 2.0)
	var c1 := Vector2((float(p1[0]) + float(p1[2])) / 2.0, (float(p1[1]) + float(p1[3])) / 2.0)
	# key light: the barred grate pool, plus a wide soft falloff around it so the lit stone fades into the room
	_light("grate_pool.png", c0, Color(0.95, 0.97, 1.0), 1.55, 1.0)
	_light("soft.png", c0 + Vector2(0, 6), Color(0.62, 0.80, 1.0), 0.9, 4.2)
	_light("grate_pool.png", c1, Color(0.95, 0.97, 1.0), 1.1, 1.0)
	_light("soft.png", c1 + Vector2(0, 4), Color(0.62, 0.80, 1.0), 0.6, 3.6)
	# shafts from the ceiling openings (above frame) down onto each pool
	for c: Vector2 in [c0, c1]:
		var s := Sprite2D.new()
		s.texture = load(ART + "shaft.png")
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		s.material = _add_mat(true)
		s.modulate = Color(1, 1, 1, 0.16)
		s.position = c + Vector2(-18, -120)
		s.skew = -0.35
		s.scale = Vector2(1.3, 1.05)
		s.offset = Vector2(-32, 0)
		s.z_index = 10
		add_child(s)
	# grate spill: a faint wash on the back wall and ledge so their faces read (same cool key light)
	_light("soft.png", Vector2(c0.x + 40, 60), Color(0.55, 0.72, 0.95), 0.55, 5.5)
	_light("soft.png", Vector2(c1.x - 20, 70), Color(0.55, 0.72, 0.95), 0.45, 5.0)
	# Albi's golden creep: a small warm glow on the neighbouring stones (not a lamp)
	var a: Array = L["albi"]
	_light("soft.png", Vector2(float(a[0]), float(a[1]) + 2), Color(1.0, 0.80, 0.36), 0.75, 1.9)
	_light("soft.png", Vector2(float(a[0]), float(a[1]) - 20), Color(1.0, 0.5, 0.62), 0.35, 0.7)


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
	if shot != "" and frames == 30:
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
