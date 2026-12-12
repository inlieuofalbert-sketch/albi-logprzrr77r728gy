class_name LightEngine
extends Node2D
## 77.72 proposal: the light + shadow engine for the cube-ish sewer floors. Everything is driven by a JSON rig
## (data/lighting/*.json) so tuning never touches code. No art is drawn here: every texture the engine makes is a
## light / shadow effect built at runtime (falloff gradients, grate cookies, blur), never a world asset.
##
## Layers (what each piece of the picture is):
##   1. ambient      CanvasModulate: the dark of the room (low, cool)
##   2. lights       PointLight2D per source, typed (fire / grate / glow / bounce / creep / water):
##                    - falloff curve per type (soft inverse-square-ish gradient, not a hard disc)
##                    - flicker from FastNoiseLite (energy, colour temperature, sub-pixel position jitter for fire)
##                    - height: used by the auto normal maps so stone relief catches light from the side
##                    - real cast shadows (PCF13, smoothed) from occluders
##   3. occluders    LightOccluder2D at every raised thing's FOOTPRINT (walls, posts, crates, braziers, gates):
##                    light stops at walls, props throw long shadows across the floor away from each light.
##                    Shadows only land on the floor layer (light mask bit 2), so a prop never shadows itself.
##   4. actor shadows each actor gets one projected silhouette per strong nearby light (its own sprite, flattened
##                    onto the floor, pointing away from that light, longer and fainter with distance, softly
##                    blurred), plus a tight contact shadow that is always there.
##   5. AO           soft occlusion where walls meet the floor, inside corners, under the near cut-away, under
##                    canal lips: the room's corners get darker the way real corners do.
##   6. volume       light shafts from ceiling grates (additive, skewed with the camera angle) with drifting dust
##                    motes, and a warm haze over fires.
##   7. auto normals every floor / wall texture gets a normal map derived from its own pixels (Sobel on luminance),
##                    so moving and flickering light rakes across the stone instead of flat-tinting it.
##   8. post         bloom from the bright parts only, filmic tone curve, slight depth haze at the top / bottom,
##                    vignette. Pixel layers stay nearest; light layers stay linear and soft.

const FLOOR_MASK := 1 | 2   # floor-layer items: lit and shadowed
const RAISED_MASK := 1      # raised sprites: lit, never shadowed (shadows are cast from their footprint)

var rig: Dictionary = {}
var lights: Array = []          # [{node, base_energy, base_color, type, flicker, seed, pos, shadow_actor}]
var casters: Array = []         # actor silhouettes: [{holder, sprite, shadows: [Sprite2D...]}]
var noise := FastNoiseLite.new()
var t := 0.0
var _falloff_cache: Dictionary = {}
var _normal_cache: Dictionary = {}
var _blur_shader: Shader
var _shadow_parent: Node2D
var post_mat: ShaderMaterial    # 77.130: kept so the fog, beams and dust can follow the camera
var post_rect: ColorRect


func setup(rig_path: String) -> void:
	rig = JSON.parse_string(FileAccess.get_file_as_string(rig_path))
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0
	var amb := CanvasModulate.new()
	var a: Array = rig["ambient"]
	amb.color = Color(a[0], a[1], a[2])
	add_child(amb)
	_shadow_parent = Node2D.new()
	_shadow_parent.z_index = -21
	add_child(_shadow_parent)
	_blur_shader = Shader.new()
	_blur_shader.code = """
shader_type canvas_item;
render_mode unshaded;
// projected actor shadow: the sprite's own alpha, blurred, as soft black
uniform float opacity = 0.5;
uniform float blur = 1.4;
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur;
	float a = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			a += texture(TEXTURE, UV + vec2(float(x), float(y)) * px).a;
		}
	}
	a /= 25.0;
	// fade toward the far end of the shadow (UV.y 0 = head end)
	float fade = mix(0.35, 1.0, UV.y);
	COLOR = vec4(0.0, 0.0, 0.0, a * opacity * fade);
}
"""


# ------------------------------------------------------------------ textures (effects only)
func falloff(kind: String) -> Texture2D:
	if _falloff_cache.has(kind):
		return _falloff_cache[kind]
	var g := Gradient.new()
	var stops: Array
	match kind:
		"fire":
			stops = [[0.0, 1.0], [0.08, 0.92], [0.25, 0.55], [0.5, 0.22], [0.75, 0.07], [1.0, 0.0]]
		"tight":
			stops = [[0.0, 1.0], [0.2, 0.6], [0.45, 0.18], [0.7, 0.04], [1.0, 0.0]]
		"wide":
			stops = [[0.0, 1.0], [0.3, 0.7], [0.6, 0.3], [0.85, 0.08], [1.0, 0.0]]
		_:
			stops = [[0.0, 1.0], [0.15, 0.75], [0.4, 0.35], [0.7, 0.1], [1.0, 0.0]]
	g.offsets = PackedFloat32Array(stops.map(func(s): return s[0]))
	g.colors = PackedColorArray(stops.map(func(s): return Color(1, 1, 1, s[1])))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	_falloff_cache[kind] = tex
	return tex


## A ceiling-grate cookie: soft pool crossed by bar shadows, squashed to the 50 deg floor (3/4 depth).
func grate_cookie(bars: int, squash: float) -> Texture2D:
	var key := "grate_%d_%.2f" % [bars, squash]
	if _falloff_cache.has(key):
		return _falloff_cache[key]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (x - n / 2.0) / (n / 2.0)
			var v := (y - n / 2.0) / (n / 2.0) / squash
			var r := sqrt(u * u + v * v)
			var base := clampf(1.0 - r, 0.0, 1.0)
			base = base * base * (3.0 - 2.0 * base)
			# barred opening: bright rectangle in the middle with bar gaps, soft edges
			var inside := smoothstep(0.62, 0.42, absf(u)) * smoothstep(0.62, 0.42, absf(v))
			var bar := 0.55 + 0.45 * smoothstep(0.15, 0.45, absf(sin((u + 1.0) * PI * bars * 0.5)))
			var a := base * 0.45 + inside * bar * 0.75
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_falloff_cache[key] = tex
	return tex


## Normal map from the texture's own pixels (Sobel of luminance), cached per texture.
func lit_texture(tex: Texture2D, strength: float) -> Texture2D:
	if not rig.get("auto_normals", true):
		return tex
	var key := tex.resource_path + str(strength)
	if _normal_cache.has(key):
		return _normal_cache[key]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			lum[y * w + x] = (c.r * 0.3 + c.g * 0.59 + c.b * 0.11) * c.a
	var nimg := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var l := func(xx: int, yy: int) -> float:
				return lum[clampi(yy, 0, h - 1) * w + clampi(xx, 0, w - 1)]
			var dx: float = (l.call(x + 1, y - 1) + 2.0 * l.call(x + 1, y) + l.call(x + 1, y + 1)) - (l.call(x - 1, y - 1) + 2.0 * l.call(x - 1, y) + l.call(x - 1, y + 1))
			var dy: float = (l.call(x - 1, y + 1) + 2.0 * l.call(x, y + 1) + l.call(x + 1, y + 1)) - (l.call(x - 1, y - 1) + 2.0 * l.call(x, y - 1) + l.call(x + 1, y - 1))
			var nv := Vector3(-dx * strength, -dy * strength, 1.0).normalized()
			nimg.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5, 1.0))
	var ct := CanvasTexture.new()
	ct.diffuse_texture = tex
	ct.normal_texture = ImageTexture.create_from_image(nimg)
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_normal_cache[key] = ct
	return ct


# ------------------------------------------------------------------ lights
func add_light(def: Dictionary) -> PointLight2D:
	var type: String = def.get("type", "glow")
	var l := PointLight2D.new()
	var p: Array = def["pos"]
	l.position = Vector2(p[0], p[1])
	if type == "grate":
		l.texture = grate_cookie(int(def.get("bars", 5)), float(def.get("squash", 0.75)))
	else:
		l.texture = falloff(String(def.get("falloff", type)))
	l.texture_scale = float(def.get("range", 160)) / 128.0
	var c: Array = def["color"]
	l.color = Color(c[0], c[1], c[2])
	l.energy = float(def.get("energy", 1.0))
	l.height = float(def.get("height", 40.0))
	l.range_item_cull_mask = 1
	l.blend_mode = Light2D.BLEND_MODE_ADD
	if def.get("shadows", false):
		l.shadow_enabled = true
		l.shadow_filter = Light2D.SHADOW_FILTER_PCF13
		l.shadow_filter_smooth = float(def.get("shadow_soft", 3.0))
		var sc: Array = def.get("shadow_color", [0, 0, 0, 0.78])
		l.shadow_color = Color(sc[0], sc[1], sc[2], sc[3])
		l.shadow_item_cull_mask = 2
	add_child(l)
	lights.append({
		"node": l, "type": type, "base_energy": l.energy, "base_color": l.color, "pos": l.position,
		"flicker": def.get("flicker", {}), "seed": lights.size() * 97.0,
		"casts_actor_shadow": def.get("actor_shadows", type == "fire" or type == "grate"),
		"range": float(def.get("range", 160)),
	})
	return l


func add_occluder(poly: PackedVector2Array) -> void:
	var o := LightOccluder2D.new()
	var op := OccluderPolygon2D.new()
	op.polygon = poly
	op.cull_mode = OccluderPolygon2D.CULL_DISABLED
	o.occluder = op
	add_child(o)


## Footprint occluder for a raised thing standing at foot (bottom-centre), w wide, d deep.
func add_footprint(foot: Vector2, w: float, d: float) -> void:
	var x0 := foot.x - w / 2.0
	var y1 := foot.y - 1.0
	add_occluder(PackedVector2Array([Vector2(x0, y1 - d), Vector2(x0 + w, y1 - d), Vector2(x0 + w, y1), Vector2(x0, y1)]))


# ------------------------------------------------------------------ AO + volume
## Soft occlusion strip. dir: which way it fades (down / up / left / right).
func add_ao(rect: Rect2, dir: String, strength: float) -> void:
	var key := "ao_%s_%.2f" % [dir, strength]
	var tex: GradientTexture2D = _falloff_cache.get(key)
	if tex == null:   # one small gradient per direction / strength, stretched to each strip (thousands share it)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, strength), Color(0, 0, 0, strength * 0.45), Color(0, 0, 0, 0)])
		tex = GradientTexture2D.new()
		tex.gradient = g
		tex.width = 32
		tex.height = 32
		match dir:
			"down":
				tex.fill_from = Vector2(0, 0); tex.fill_to = Vector2(0, 1)
			"up":
				tex.fill_from = Vector2(0, 1); tex.fill_to = Vector2(0, 0)
			"right":
				tex.fill_from = Vector2(0, 0); tex.fill_to = Vector2(1, 0)
			"left":
				tex.fill_from = Vector2(1, 0); tex.fill_to = Vector2(0, 0)
		_falloff_cache[key] = tex
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = rect.position
	s.scale = rect.size / 32.0
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.z_index = -24
	s.light_mask = 0
	add_child(s)


func add_contact(foot: Vector2, w: float, strength: float) -> void:
	var s := Sprite2D.new()
	s.texture = falloff("tight")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.modulate = Color(0, 0, 0, strength)
	s.scale = Vector2(w / 256.0 * 1.6, w * 0.42 / 256.0 * 1.6)
	s.position = foot + Vector2(0, -1)
	s.z_index = -22
	s.light_mask = 0
	add_child(s)


func add_shaft(def: Dictionary) -> void:
	var p: Array = def["pos"]
	var foot := Vector2(p[0], p[1])
	var w: float = def.get("width", 40.0)
	var h: float = def.get("length", 180.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 1.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 32
	tex.height = 128
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var edge := Gradient.new()   # soft sides
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-16, -128)
	s.scale = Vector2(w / 32.0, h / 128.0)
	s.position = foot
	s.skew = float(def.get("skew", -0.30))
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	s.material = m
	var c: Array = def.get("color", [0.6, 0.8, 1.0, 0.12])
	s.modulate = Color(c[0], c[1], c[2], c[3])
	s.z_index = 30
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# soft side edges: a horizontal mask via a tiny shader
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """
shader_type canvas_item;
render_mode blend_add, unshaded;
void fragment() {
	float side = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float shimmer = 0.85 + 0.15 * sin(TIME * 0.7 + UV.y * 9.0 + UV.x * 3.0);
	COLOR = texture(TEXTURE, UV) * COLOR * side * shimmer;
}
"""
	s.material = sm
	add_child(s)
	if def.get("dust", true):
		var d := GPUParticles2D.new()
		d.amount = int(def.get("dust_amount", 26))
		d.lifetime = 6.0
		d.preprocess = 6.0
		d.position = foot + Vector2(0, -h * 0.45)
		d.z_index = 31
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(w * 0.4, h * 0.45, 0)
		pm.gravity = Vector3(0, 1.5, 0)
		pm.direction = Vector3(1, 0, 0)
		pm.spread = 180.0
		pm.initial_velocity_min = 0.5
		pm.initial_velocity_max = 2.0
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.6
		pm.turbulence_noise_scale = 3.0
		var cr := Gradient.new()
		cr.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
		cr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(0.85, 0.92, 1.0, 0.55), Color(0.85, 0.92, 1.0, 0.45), Color(1, 1, 1, 0)])
		var crt := GradientTexture1D.new()
		crt.gradient = cr
		pm.color_ramp = crt
		d.process_material = pm
		var dm := CanvasItemMaterial.new()
		dm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		dm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		d.material = dm
		d.skew = s.skew
		add_child(d)


# ------------------------------------------------------------------ actor shadows
## Register an actor sprite (region-based or whole texture) whose holder Node2D sits at its foot.
func add_caster(holder: Node2D, spr: Sprite2D, width: float) -> void:
	add_contact(holder.position, width, float(rig.get("contact_strength", 0.9)))
	var shadows: Array = []
	for i in int(rig.get("actor_shadows_per_light", 2)):
		var s := Sprite2D.new()
		s.texture = spr.texture
		s.region_enabled = spr.region_enabled
		s.region_rect = spr.region_rect
		s.centered = false
		s.offset = spr.offset
		var m := ShaderMaterial.new()
		m.shader = _blur_shader
		s.material = m
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		s.visible = false
		_shadow_parent.add_child(s)
		shadows.append(s)
	casters.append({"holder": holder, "sprite": spr, "shadows": shadows})


func remove_caster(holder: Node2D) -> void:
	for c: Dictionary in casters.duplicate():
		if c["holder"] == holder:
			for sh: Sprite2D in c["shadows"]:
				sh.queue_free()
			casters.erase(c)


func _update_casters() -> void:
	# 77.99: only actors near the screen get shadow work (the live map has hundreds of vermin)
	var view := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()).grow(160.0)
	for c: Dictionary in casters:
		var foot: Vector2 = (c["holder"] as Node2D).global_position
		if not view.has_point(foot):
			if c.get("shown", true):
				for s0: Sprite2D in c["shadows"]:
					s0.visible = false
				c["shown"] = false
			continue
		c["shown"] = true
		var spr: Sprite2D = c["sprite"]
		var cand: Array = []
		for L: Dictionary in lights:
			if not L["casts_actor_shadow"]:
				continue
			var ln: PointLight2D = L["node"]
			var d := foot - ln.global_position
			var dist := d.length()
			var rng: float = L["range"]
			var reach := rng * float(rig.get("actor_shadow_reach", 1.7))
			if dist > reach or dist < 2.0:
				continue
			var k := pow(clampf(1.0 - dist / reach, 0.0, 1.0), 0.8) * ln.energy
			cand.append([k, d, dist, ln.height])
		cand.sort_custom(func(a, b): return a[0] > b[0])
		var shadows: Array = c["shadows"]
		for i in shadows.size():
			var s: Sprite2D = shadows[i]
			if i >= cand.size() or cand[i][0] < 0.04:
				s.visible = false
				continue
			var k: float = cand[i][0]
			var d: Vector2 = cand[i][1]
			var dist: float = cand[i][2]
			var hgt: float = maxf(8.0, cand[i][3])
			var dn := d.normalized()
			# flattened silhouette: sprite "up" (-y) maps onto the floor along the away-from-light direction;
			# longer when the light is low or far, fore-shortened 3/4 in depth for the 50 deg camera
			var length := clampf(0.35 + dist / hgt * 0.35, 0.35, 1.6)
			var away := Vector2(dn.x, dn.y * 0.75) * length
			# 77.129 follow the actor's own scale and pivot (Will is drawn at 1/3, the colony at 1/2)
			var sc: float = spr.global_scale.x
			s.transform = Transform2D(Vector2(sc, 0), -away * sc, foot)
			s.offset = spr.offset
			s.region_rect = spr.region_rect
			s.texture = spr.texture
			(s.material as ShaderMaterial).set_shader_parameter("opacity", clampf(k * float(rig.get("actor_shadow_strength", 0.7)), 0.0, 0.75))
			s.visible = true


# ------------------------------------------------------------------ post
func add_post(parent: Node) -> void:
	var post: Dictionary = rig.get("post", {})
	var layer := CanvasLayer.new()
	layer.layer = 10
	parent.add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float bloom_threshold = 0.45;
uniform float bloom_strength = 0.7;
uniform float haze = 0.35;
uniform float vignette = 0.45;
uniform float exposure = 1.08;
uniform float band_far = 0.14;    // tilt-shift depth of field: how far the soft top / bottom bands reach
uniform float band_near = 0.12;
uniform float dof_lod = 1.8;
// 77.130 look pass. All default to off, so other rigs look as before.
uniform vec2 world_origin = vec2(0.0);   // world point at the screen's top-left (set every frame)
uniform float world_scale = 1.0;         // world units per screen pixel (set every frame)
uniform vec2 screen_px = vec2(1920.0, 1080.0);
uniform vec3 shadow_tint = vec3(1.0);    // colour grade: cool darks, warm lights
uniform vec3 highlight_tint = vec3(1.0);
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float fog = 0.0;                 // drifting haze anchored to the world
uniform vec3 fog_color = vec3(0.45, 0.5, 0.5);
uniform float fog_scale = 260.0;
uniform vec2 fog_drift = vec2(6.0, 2.0);
uniform float fog_clear = 0.3;           // thinner fog around the screen centre (the hero)
uniform float fog_light = 0.9;           // how much nearby light brightens the fog
uniform float beams = 0.0;               // soft diagonal light shafts
uniform vec3 beam_color = vec3(1.0, 0.85, 0.6);
uniform float beam_angle = 0.55;
uniform float beam_width = 70.0;
uniform float beam_gap = 380.0;
uniform float dust = 0.0;                // motes that sparkle inside beams and near lights
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.03 + 7.1) * 0.3 + vn(p * 4.1 + 3.7) * 0.15; }
vec3 filmic(vec3 x) {
	x = max(vec3(0.0), x * exposure);
	return (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen_tex, uv).rgb;
	// bloom: two radii of only the bright parts
	vec3 b1 = textureLod(screen_tex, uv, 2.5).rgb;
	vec3 b2 = textureLod(screen_tex, uv, 4.5).rgb;
	vec3 bloom = max(b1 - bloom_threshold, 0.0) * 0.6 + max(b2 - bloom_threshold * 0.8, 0.0) * 0.8;
	c += bloom * bloom_strength;
	vec2 wp = world_origin + uv * screen_px * world_scale;
	float glow_lum = dot(b2, vec3(0.299, 0.587, 0.114));
	if (fog > 0.0) {
		vec2 fp = (wp + TIME * fog_drift) / fog_scale;
		float n = fbm(fp) * 0.7 + fbm(fp * 0.37 - TIME * 0.015) * 0.3;
		vec2 dc = (uv - 0.5) * vec2(screen_px.x / screen_px.y, 1.0);
		float open = mix(0.45, 1.0, smoothstep(fog_clear * 0.4, fog_clear * 1.5, length(dc)));
		float f = fog * smoothstep(0.2, 0.8, n) * open;
		vec3 fc = fog_color * (0.45 + glow_lum * fog_light * 2.0);
		float l0 = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(mix(c, vec3(l0), f * 0.5), fc, f);
	}
	float shaft = 0.0;
	if (beams > 0.0 || dust > 0.0) {
		float ca = cos(beam_angle); float sa = sin(beam_angle);
		vec2 rp = vec2(ca * wp.x - sa * wp.y, sa * wp.x + ca * wp.y);
		float lane = floor(rp.x / beam_gap);
		float x = rp.x - (lane + 0.5) * beam_gap + sin(TIME * 0.25 + lane) * 12.0;
		float on = smoothstep(0.45, 0.75, vn(vec2(lane * 3.1, rp.y / 700.0 + TIME * 0.02)));
		shaft = exp(-(x * x) / (beam_width * beam_width)) * on * smoothstep(0.01, 0.07, glow_lum);   // 77.131: no beams over the black void
		c += beam_color * shaft * beams * (0.6 + 0.4 * vn(vec2(rp.y / 90.0, TIME * 0.3)));
	}
	if (dust > 0.0) {
		vec2 dw = wp + vec2(TIME * 4.0, -TIME * 7.0);
		vec2 cell = floor(dw / 14.0);
		float hh = h21(cell);
		if (hh > 0.9) {
			vec2 at = (cell + vec2(h21(cell + 1.3), h21(cell + 2.7))) * 14.0;
			float r = max(0.9, world_scale * 1.2);
			float dot_ = smoothstep(r, 0.0, length(dw - at));
			float tw = 0.5 + 0.5 * sin(TIME * (1.5 + hh * 3.0) + hh * 40.0);
			c += beam_color * dot_ * tw * dust * (shaft * 1.6 + glow_lum * 1.4);
		}
	}
	// depth haze: the far wall top and the near cut-away sink into a soft dark blur
	float far = smoothstep(band_far, 0.0, uv.y);
	float near = smoothstep(1.0 - band_near, 1.0, uv.y);
	vec3 soft = textureLod(screen_tex, uv, dof_lod).rgb;
	c = mix(c, soft * 0.8, (far + near) * haze);
	c = filmic(c);
	float gl = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(shadow_tint, highlight_tint, smoothstep(0.12, 0.75, gl));
	c = mix(vec3(gl), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	vec2 d = uv - 0.5;
	d.x *= 1.2;
	c *= mix(1.0 - vignette, 1.0, smoothstep(0.78, 0.25, length(d)));
	COLOR = vec4(c, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	for k: String in post.keys():
		if k.begins_with("_"):
			continue
		var v = post[k]
		if v is Array:
			v = Vector3(v[0], v[1], v[2]) if v.size() == 3 else Vector2(v[0], v[1])
		m.set_shader_parameter(k, v)
	r.material = m
	layer.add_child(r)
	post_mat = m
	post_rect = r


# ------------------------------------------------------------------ tick
func _process(dt: float) -> void:
	t += dt
	for L: Dictionary in lights:
		var f: Dictionary = L["flicker"]
		if f.is_empty():
			continue
		var ln: PointLight2D = L["node"]
		var sp: float = f.get("speed", 6.0)
		var amp: float = f.get("amount", 0.12)
		var n1 := noise.get_noise_2d(t * sp, L["seed"])
		var n2 := noise.get_noise_2d(t * sp * 2.7, L["seed"] + 31.0) * 0.4
		var k := 1.0 + (n1 + n2) * amp
		ln.energy = L["base_energy"] * k
		if f.get("warm_shift", 0.0) > 0.0:
			# dimmer flame = redder, brighter = yellower
			var bc: Color = L["base_color"]
			ln.color = bc.lerp(Color(1.0, 0.42, 0.18), clampf((1.0 - k) * f["warm_shift"] * 4.0, 0.0, 0.6))
		if f.get("jitter", 0.0) > 0.0:
			var j: float = f["jitter"]
			ln.position = (L["pos"] as Vector2) + Vector2(noise.get_noise_2d(t * 9.0, L["seed"] + 5.0), noise.get_noise_2d(t * 9.0, L["seed"] + 9.0)) * j
	_update_casters()
	_update_post()


## 77.130: the fog, beams and dust are pinned to the world, so they need the camera each frame.
func _update_post() -> void:
	if post_mat == null or post_rect == null or not post_rect.is_inside_tree():
		return
	var vp := post_rect.get_viewport()
	var inv := vp.get_canvas_transform().affine_inverse()
	post_mat.set_shader_parameter("world_origin", inv.origin)
	post_mat.set_shader_parameter("world_scale", inv.x.x)
	post_mat.set_shader_parameter("screen_px", vp.get_visible_rect().size)
