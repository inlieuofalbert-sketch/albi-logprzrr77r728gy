extends Node2D
## 77.72 proposal: LOOK TEST, not gameplay. A top-down 3/4 subway junction at the game's native pixel size
## (1 art px = 4 screen px at 1080p), to judge camera angle, depth and lighting against Will's references:
##   - crisp pixel art (nearest filter, camera snapped to whole native px)
##   - depth: visible top + front faces on props, Y-sorted actors and props, tight contact shadows,
##     lights that cast soft shadows from columns / crates across the floor, a dark near railing in front
##   - smooth light on top of the pixels: cool grate shaft + pool, warm work lamps, Albi's gold creep glow
##   - post pass: depth blur at the far wall and the near foreground, vignette, gentle bloom
## Programmer art from tools/art/looktest_subway.py; Albi, sprouts, rats and roaches are the live sprites.
## Keys: Space pauses the pan, 1-4 jump to framings, L toggles lights / post (A/B), Esc quits.
## Captures: LOOK_SHOTS=<dir> saves the four framings (with and without the look) then quits.

const ART := "res://art/looktest_v1/"
const NATIVE := Vector2(480, 270)
const DIRS := 8

var L: Dictionary
var cam: Camera2D
var world: Node2D
var ysort: Node2D
var post: ColorRect
var ambient: CanvasModulate
var lights: Array = []
var lamps: Array = []
var actors: Array = []  # {spr, kind, path, i, pos, speed, stride, t, pivot, shadow}
var albi: Sprite2D
var albi_anim: Dictionary = {}
var sprouts: Array = []
var t := 0.0
var pan_on := true
var look_on := true
var shots_dir := ""
var shot_step := 0
var shot_wait := 0
const FRAMINGS := [Vector2(250, 170), Vector2(440, 200), Vector2(330, 250), Vector2(480, 150)]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	L = JSON.parse_string(FileAccess.get_file_as_string(ART + "layout.json"))
	shots_dir = OS.get_environment("LOOK_SHOTS")
	world = Node2D.new()
	add_child(world)
	ambient = CanvasModulate.new()
	ambient.color = Color(0.30, 0.35, 0.42)
	add_child(ambient)
	_ground()
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	world.add_child(ysort)
	_props()
	_albi_and_sprouts()
	_vermin()
	_lights()
	_foreground()
	cam = Camera2D.new()
	cam.zoom = Vector2(4, 4)
	cam.position = FRAMINGS[0]
	add_child(cam)
	cam.make_current()
	_post()


# ---------------------------------------------------------------- ground, wall, creep
func _tex(n: String) -> Texture2D:
	return load(ART + n)


func _sprite(tex: Texture2D, pos: Vector2, parent: Node, z: int = 0, centered: bool = false) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = centered
	s.position = pos
	s.z_index = z
	parent.add_child(s)
	return s


func _ground() -> void:
	_sprite(_tex("floor.png"), Vector2.ZERO, world, -20)
	_sprite(_tex("wall.png"), Vector2.ZERO, world, -19)
	var a: Array = L["albi"]
	_sprite(_tex("creep.png"), Vector2(a[0], a[1]), world, -18, true)


func _contact_shadow(pos: Vector2, width: float, parent: Node) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _tex("soft.png")
	s.modulate = Color(0, 0, 0, 0.62)
	s.scale = Vector2(width / 40.0, width * 0.42 / 40.0)
	s.position = pos
	s.z_index = -15
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(s)
	return s


## A prop stands on its footprint: its sprite's bottom edge sits at `foot`, and an occluder at the base casts
## shadows from the lights.
func _prop(name: String, foot: Vector2, occlude: bool = true) -> Sprite2D:
	var tex: Texture2D = _tex("props/%s.png" % name)
	var holder := Node2D.new()
	holder.position = foot
	ysort.add_child(holder)
	var s := _sprite(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height()), holder)
	_contact_shadow(foot + Vector2(0, -1), tex.get_width() * 1.5, world)
	if occlude:
		var occ := LightOccluder2D.new()
		var poly := OccluderPolygon2D.new()
		var hw: float = tex.get_width() / 2.0
		poly.polygon = PackedVector2Array([Vector2(-hw, -4), Vector2(hw, -4), Vector2(hw, 0), Vector2(-hw, 0)])
		occ.occluder = poly
		holder.add_child(occ)
	return s


func _props() -> void:
	for p: Array in L["columns"]:
		_prop("column", Vector2(p[0], p[1]))
	for p: Array in L["crates"]:
		_prop("crate", Vector2(p[0], p[1]))
	for p: Array in L["barrels"]:
		_prop("barrel", Vector2(p[0], p[1]))
	for p: Array in L["signs"]:
		_prop("sign", Vector2(p[0], p[1]), false)
	for p: Array in L["lamps"]:
		var s := _prop("lamp", Vector2(p[0], p[1]), false)
		lamps.append(s)


# ---------------------------------------------------------------- Albi, sprouts, vermin (live sprites)
func _albi_and_sprouts() -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/albi_idles_v2/manifest.json"))
	var a0: Dictionary = man["animations"][0]
	albi_anim = {"tex": load("res://art/albi_idles_v2/albi_cute_idles_v2_atlas.png"), "cell": Vector2(man["cell"][0], man["cell"][1]),
			"cols": int(man["columns"]), "first": int(a0["first_atlas_cell"]), "per": a0["per_frame_seconds"], "anchor": Vector2(man["anchor_local"][0], man["anchor_local"][1])}
	var a: Array = L["albi"]
	var holder := Node2D.new()
	holder.position = Vector2(a[0], a[1])
	ysort.add_child(holder)
	albi = Sprite2D.new()
	albi.texture = albi_anim["tex"]
	albi.centered = false
	albi.region_enabled = true
	albi.offset = -albi_anim["anchor"]
	holder.add_child(albi)
	_contact_shadow(holder.position + Vector2(0, -1), 30, world)
	var nd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprout_idle_loops_v1/needle_cactus_idle.json"))
	var ntex: Texture2D = load("res://art/sprout_idle_loops_v1/needle_cactus_idle.png")
	var cell := Vector2(nd["cell_size"][0], nd["cell_size"][1])
	var row: int = (nd["directions"] as Array).find("south")
	var anchor := Vector2(nd["root_anchors"][row][0], nd["root_anchors"][row][1])
	for p: Array in L["sprouts"]:
		var h2 := Node2D.new()
		h2.position = Vector2(p[0], p[1])
		ysort.add_child(h2)
		var s := Sprite2D.new()
		s.texture = ntex
		s.centered = false
		s.region_enabled = true
		s.offset = -anchor
		h2.add_child(s)
		_contact_shadow(h2.position + Vector2(0, -1), 16, world)
		sprouts.append({"spr": s, "cell": cell, "row": row, "frames": int(ntex.get_width() / cell.x), "t": randf() * 2.0})


func _vermin() -> void:
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	for kind: String in ["rat", "roach"]:
		var d: Dictionary = anim["vermin"][kind]
		var walk: Dictionary = d["actions"]["walk"]
		var tex: Texture2D = load(String(walk["atlas"]))
		var cell: int = int(d["cell"][0]) if d["cell"] is Array else int(d["cell"])
		var pivot := Vector2(d["pivot"][0], d["pivot"][1])
		for path: Array in L[kind + ("es" if kind == "roach" else "s")]:
			var pts: Array = path.map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]))
			var holder := Node2D.new()
			holder.position = pts[0]
			ysort.add_child(holder)
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.region_enabled = true
			s.offset = -pivot
			holder.add_child(s)
			var sh := _contact_shadow(holder.position, 14 if kind == "rat" else 11, world)
			actors.append({"holder": holder, "spr": s, "cell": cell, "frames": int(walk.get("frames", 8)), "path": pts, "i": 1,
					"speed": 17.0 if kind == "rat" else 13.0, "stride": float(walk.get("stride_px", 8.0)), "t": 0.0, "dir": 6, "shadow": sh})


# ---------------------------------------------------------------- light
func _point(pos: Vector2, color: Color, energy: float, scale: float, shadows: bool) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _tex("soft.png")
	l.texture_scale = scale
	l.color = color
	l.energy = energy
	l.position = pos
	l.shadow_enabled = shadows
	l.shadow_filter = Light2D.SHADOW_FILTER_PCF13
	l.shadow_filter_smooth = 6.0
	l.shadow_color = Color(0, 0, 0, 0.75)
	world.add_child(l)
	lights.append(l)
	return l


func _lights() -> void:
	var a: Array = L["albi"]
	var g: Array = L["grate"]
	# cool daylight from the grate: a pool on the floor around Albi (casts the long column shadows) + a visible shaft
	_point(Vector2(a[0], a[1] - 10), Color(0.70, 0.86, 1.0), 1.5, 4.2, true)
	var shaft := _sprite(_tex("shaft.png"), Vector2(g[0], g[1]), world, 5, false)
	shaft.offset = Vector2(-32, 0)
	shaft.scale = Vector2(1.6, 1.25)
	shaft.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	shaft.material = add
	shaft.modulate = Color(1, 1, 1, 0.22)
	lights.append(shaft)
	# dust in the shaft
	var dust := CPUParticles2D.new()
	dust.position = Vector2(g[0], g[1] + 90)
	dust.amount = 40
	dust.lifetime = 6.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(26, 80)
	dust.gravity = Vector2(0, 2)
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 3.0
	dust.direction = Vector2(0.3, 1)
	dust.color = Color(0.85, 0.95, 1.0, 0.55)
	dust.material = add
	dust.z_index = 6
	world.add_child(dust)
	lights.append(dust)
	# Albi's conquered ground glows gold; his flower gives a small pink rim
	_point(Vector2(a[0], a[1]), Color(1.0, 0.82, 0.35), 0.9, 2.6, false)
	_point(Vector2(a[0], a[1] - 22), Color(1.0, 0.45, 0.6), 0.55, 0.9, false)
	# warm work lamps (flicker), shadows on
	for p: Array in L["lamps"]:
		var l := _point(Vector2(p[0], p[1] - 26), Color(1.0, 0.70, 0.38), 1.3, 2.4, true)
		l.set_meta("base", 1.3)
		l.set_meta("seed", randf() * 10.0)
	# station sign and the far drain arches: faint cold accents (the unconquered side stays dark)
	_point(Vector2(345, 44), Color(0.45, 0.70, 1.0), 0.5, 1.2, false)
	for x: float in [82.0, 612.0]:
		_point(Vector2(x, 70), Color(0.35, 0.9, 0.6), 0.35, 1.0, false)


func _foreground() -> void:
	var m: Array = L["map"]
	var fg := _sprite(_tex("props/fg_rail.png"), Vector2(0, float(m[1]) - 30), world, 30)
	fg.modulate = Color(0.0, 0.0, 0.0, 0.92)


func _post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float focus_top = 0.30;   // sharp band (screen uv.y): far wall above it, near foreground below it blur
uniform float focus_bottom = 0.78;
uniform float max_blur = 2.2;     // mip level at the very top / bottom
uniform float vignette = 0.55;
uniform float bloom = 0.35;
void fragment() {
	vec2 uv = SCREEN_UV;
	float far = smoothstep(focus_top, 0.0, uv.y);
	float near = smoothstep(focus_bottom, 1.0, uv.y);
	float lod = max(far, near) * max_blur;
	vec3 c = textureLod(screen_tex, uv, lod).rgb;
	vec3 glow = textureLod(screen_tex, uv, 4.5).rgb;
	c += max(glow - 0.45, 0.0) * bloom * 2.0;
	vec2 d = uv - vec2(0.5, 0.52);
	d.x *= 1.25;
	float v = smoothstep(0.85, 0.28, length(d));
	c *= mix(1.0 - vignette, 1.0, v);
	COLOR = vec4(c, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	post.material = mat
	layer.add_child(post)


# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	t += dt
	_animate(dt)
	if shots_dir != "":
		_shots()
		return
	if pan_on:
		var k: float = (sin(t * 0.12) + 1.0) * 0.5
		var k2: float = (sin(t * 0.07 + 1.3) + 1.0) * 0.5
		var m: Array = L["map"]
		cam.position = Vector2(lerpf(NATIVE.x / 2.0, float(m[0]) - NATIVE.x / 2.0, k), lerpf(NATIVE.y / 2.0, float(m[1]) - NATIVE.y / 2.0, k2))
	cam.position = cam.position.round()  # whole native px: the art never swims


func _animate(dt: float) -> void:
	# Albi idle loop
	var per: Array = albi_anim["per"]
	var total: float = per.reduce(func(a: float, b: float) -> float: return a + float(b), 0.0)
	var tt: float = fmod(t, total)
	var f: int = 0
	while f < per.size() - 1 and tt > float(per[f]):
		tt -= float(per[f])
		f += 1
	var idx: int = int(albi_anim["first"]) + f
	var cell: Vector2 = albi_anim["cell"]
	albi.region_rect = Rect2(Vector2(idx % int(albi_anim["cols"]), idx / int(albi_anim["cols"])) * cell, cell)
	for sp: Dictionary in sprouts:
		sp["t"] = float(sp["t"]) + dt
		var fr: int = int(float(sp["t"]) / 0.14) % int(sp["frames"])
		(sp["spr"] as Sprite2D).region_rect = Rect2(Vector2(fr, int(sp["row"])) * (sp["cell"] as Vector2), sp["cell"])
	# vermin walk their loops; walk frames follow distance (77.69 walk sync), facing follows movement
	for a: Dictionary in actors:
		var h: Node2D = a["holder"]
		var pts: Array = a["path"]
		var target: Vector2 = pts[int(a["i"])]
		var to: Vector2 = target - h.position
		var step: float = float(a["speed"]) * dt
		if to.length() <= step:
			h.position = target
			a["i"] = (int(a["i"]) + 1) % pts.size()
		else:
			h.position += to.normalized() * step
			a["dir"] = Vermin8D.dir_row(Vector2(to.x, to.y * 1.3))
		a["t"] = float(a["t"]) + step / float(a["stride"])
		var fr2: int = int(float(a["t"]) * float(a["frames"])) % int(a["frames"])
		var c: int = int(a["cell"])
		(a["spr"] as Sprite2D).region_rect = Rect2(fr2 * c, int(a["dir"]) * c, c, c)
		(a["shadow"] as Sprite2D).position = h.position + Vector2(0, -1)
	for l: PointLight2D in lights.filter(func(x: Object) -> bool: return x is PointLight2D and x.has_meta("base")):
		l.energy = float(l.get_meta("base")) * (0.9 + 0.1 * sin(t * 9.0 + float(l.get_meta("seed"))) + 0.05 * sin(t * 23.0))


func _set_look(on: bool) -> void:
	look_on = on
	for l: Object in lights:
		(l as CanvasItem).visible = on
	post.visible = on
	ambient.color = Color(0.30, 0.35, 0.42) if on else Color(1, 1, 1)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE:
				pan_on = not pan_on
			KEY_L:
				_set_look(not look_on)
			KEY_1, KEY_2, KEY_3, KEY_4:
				pan_on = false
				cam.position = FRAMINGS[e.keycode - KEY_1]
			KEY_ESCAPE:
				get_tree().quit()


func _shots() -> void:
	if shot_wait > 0:
		shot_wait -= 1
		return
	if shot_step >= FRAMINGS.size() * 2:
		get_tree().quit()
		return
	var i: int = shot_step / 2
	var on: bool = shot_step % 2 == 0
	if not has_meta("armed"):
		cam.position = FRAMINGS[i]
		_set_look(on)
		set_meta("armed", true)
		shot_wait = 20
		return
	remove_meta("armed")
	DirAccess.make_dir_recursive_absolute(shots_dir)
	get_viewport().get_texture().get_image().save_png("%s/look_%d_%s.png" % [shots_dir, i + 1, "lit" if on else "flat"])
	shot_step += 1
