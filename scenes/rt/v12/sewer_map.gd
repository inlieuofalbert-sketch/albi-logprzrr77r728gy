extends Node2D
## 77.73 proposal: the full B1 sewer map (Will's locked layout), walkable. Built from data/map/sewer_b1_map.json
## (tools/map/build_sewer_b1.py). Art: Will's Goddot2 sheets only; water + ground + light are engine effects.
##   - Albi starts dead centre in the hub. WASD / arrows walk. E plants a baby sprout (stage-1 seedling: does
##     nothing but grow creep). T toggles the difficulty-tier view. G opens / closes the main-line gates (visual).
##   - Mobs: every room holds vermin from its tier (data/map/sewer_tiers.json): further from the hub = more of them,
##     roaches mixed in, bigger and redder. hp / dmg multipliers are in the data for the combat hookup (not wired).
##   - Street grates overhead throw daylight by day, moonlight at night (N toggles; data/lighting/sewer_b1.json "sky").
##   - 77.74 playable loop (data/map/sewer_play.json): Albi bites vermin in reach automatically, kills are food;
##     vermin chase and bite back (tier multipliers); clearing every mob in a room conquers it (creep spreads there);
##     standing on creep heals; wilting sends Albi back to the heart.
## Captures: MAP_SHOT=<file.png> MAP_CAM=x,y (camera spot, default Albi) MAP_ZOOM=z MAP_TIERS=1 MAP_TIME=night

const K1 := "res://art/goddot2_kit_v1/native/"
const K3 := "res://art/goddot2_kit_v1/native3/"
const MAP := "res://data/map/sewer_b1_map.json"
var ART := "res://art/map_b1/"   # 77.131: per-map grid / flow / zone textures (the B1F blockout uses art/map_b1f/)
const TIERS := "res://data/map/sewer_tiers.json"
const RIG := "res://data/lighting/sewer_b1.json"
const PLAY := "res://data/map/sewer_play.json"
const SPEED := 72.0

var M: Dictionary
var T: Dictionary
var eng: LightEngine
var ys: Node2D
var cols := 0
var rows := 0
var CW := 32.0
var CD := 26.5
var grid: Array = []
var ground_mat: ShaderMaterial
var water_mat: ShaderMaterial
var cam: Camera2D
var albi_holder: Node2D
var albi: Sprite2D
var albi_anim: Dictionary
var mobs: Array = []
var sprouts: Array = []          # {holder, sprite, t, max_r}
var heart := Vector2.ZERO
var flames: Array = []
var gate_sprites: Array = []
var gates_open := false
var tiers_on := 0.0
var skylights: Array = []       # [PointLight2D, shaft Sprite2D]
var is_night := false
var ambient_node: CanvasModulate
var t := 0.0
var frames := 0
var shot := ""
var rnd := RandomNumberGenerator.new()
# 77.74 playable loop
var P: Dictionary
var hp := 100.0
var food := 0
var bite_cd := 0.0
var conquered: Dictionary = {}    # room id -> creep disc Vector4
var room_alive: Dictionary = {}   # room id -> living mobs
var hud: Label
var banner: Label
var banner_t := 0.0
var hurt_flash := 0.0
var fxs: Array = []            # 77.84 effects: {node, frames, fps, t, life, loop}
var blood_plumes: Array = []    # {pos, t, size}
var ripples_w: Array = []       # {pos, t, size}
var flow_img: Image
var drips: Array = []           # {pos, t, period, into_water}
var critters: Array = []        # fauna: {node, kind, origin, t, speed, anchor}
var meals: Array = []           # {holder, food, claimed}
var nurseries: Array = []       # {pos, ants, t}
var ants: Array = []            # {holder, sprite, state, path, meal, ft, dir, look}
var glows: Array = []           # {emit, halo, light, phase}: Will's 6 s cosine pulse (Goddot2_Sewer_Glow)
var pieces_meta: Dictionary = {}
const GLOW_PERIOD := 6.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color(0.008, 0.01, 0.012))
	rnd.seed = 11
	shot = OS.get_environment("MAP_SHOT")
	M = JSON.parse_string(FileAccess.get_file_as_string(MAP))
	T = JSON.parse_string(FileAccess.get_file_as_string(TIERS))["tiers"]
	P = JSON.parse_string(FileAccess.get_file_as_string(PLAY))
	hp = float(P["albi"]["hp"])
	food = int(P["start_food"])
	grid = M["grid"]
	cols = int(M["cols"])
	rows = int(M["rows"])
	CW = float(M["cell"][0])
	CD = float(M["cell"][1])
	eng = LightEngine.new()
	add_child(eng)
	eng.setup(RIG)
	ys = Node2D.new()
	ys.y_sort_enabled = true
	add_child(ys)
	_ground()
	_water()
	_walls_and_banks()
	_gates_and_bridges()
	_lights()
	_dressing()
	_dressing2()
	_fx_setup()
	_mobs()
	heart = Vector2(M["start"][0], M["start"][1])
	_albi(heart)
	for i in int(P["ants"]["start_nurseries"]):
		_nursery(heart + Vector2(-70, -8))
	if OS.get_environment("MAP_FXTEST") == "1":   # blood by the canal + a dragged body leaving smears
		for m0: Dictionary in mobs:
			var hp0: Vector2 = (m0["holder"] as Node2D).position
			if hp0.distance_to(Vector2(1824, 1640)) < 260.0:
				_kill(m0)
		_water_blood(Vector2(1760, 1632), 1.0)
		_water_blood(Vector2(1890, 1640), 1.2)
		_blood_hit(Vector2(1790, 1700))
		for k in 3:
			_kill_fx(Vector2(1740 + k * 50, 1700))
	if OS.get_environment("MAP_ANTTEST") == "1":   # a body on the heart's creep for the ants to fetch
		var anim0: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
		var d0: Dictionary = anim0["vermin"]["rat"]
		var mh := Node2D.new()
		mh.position = heart + Vector2(60, 40)
		ys.add_child(mh)
		var ms := Sprite2D.new()
		ms.texture = load(String(d0["actions"]["walk"]["atlas"]))
		ms.centered = false
		ms.region_enabled = true
		ms.region_rect = Rect2(0, 0, 64, 64)
		ms.offset = -Vector2(32, 39)
		ms.rotation = PI * 0.5
		ms.modulate = Color(0.62, 0.55, 0.52)
		mh.add_child(ms)
		meals.append({"holder": mh, "food": 5, "claimed": false})
	if OS.get_environment("MAP_CONCEPTS") == "1":
		_concept_row()
	else:
		for off: Vector2 in [Vector2(-46, 18), Vector2(44, 24), Vector2(4, -30)]:
			_plant(heart + off, 2.0 + off.x * 0.02)
	eng.add_post(self)
	_hud()
	cam = Camera2D.new()
	cam.zoom = Vector2(4, 4)
	add_child(cam)
	cam.make_current()
	if OS.get_environment("MAP_ZOOM") != "":
		cam.zoom = Vector2.ONE * float(OS.get_environment("MAP_ZOOM"))
	if OS.get_environment("MAP_TIERS") == "1":
		tiers_on = 1.0
	_place_camera(true)


# ------------------------------------------------------------------ grid helpers
func cls(c: int, r: int) -> String:
	if c < 0 or r < 0 or c >= cols or r >= rows:
		return "."
	return String(grid[r])[c]


func open(c: int, r: int) -> bool:
	return cls(c, r) != "."


func waterc(c: int, r: int) -> bool:
	var k := cls(c, r)
	return k == "w" or k == "g" or k == "b"


func walkable_at(p: Vector2) -> bool:
	var k := cls(int(floor(p.x / CW)), int(floor(p.y / CD)))
	return k == "f" or k == "g" or k == "b"


func world_size() -> Vector2:
	return Vector2(cols * CW, rows * CD)


func _sprite(path: String, pos: Vector2, z: int, region := Rect2(), parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.position = pos
	s.z_index = z
	s.light_mask = LightEngine.FLOOR_MASK
	if region.has_area():
		s.region_enabled = true
		s.region_rect = region
	(parent if parent else self).add_child(s)
	return s


## Raised sprite (Y-sorted at foot_y), top-left at pos.
func _raised(path: String, pos: Vector2, foot_y: float, region := Rect2()) -> Sprite2D:
	var h := Node2D.new()
	h.position = Vector2(pos.x, foot_y)
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.offset = Vector2(0, pos.y - foot_y)
	s.light_mask = LightEngine.RAISED_MASK
	if region.has_area():
		s.region_enabled = true
		s.region_rect = region
	h.add_child(s)
	return s


# ------------------------------------------------------------------ ground + water (engine layers)
func _ground() -> void:
	var g := Sprite2D.new()
	var ph := PlaceholderTexture2D.new()
	ph.size = world_size()
	g.texture = ph
	g.centered = false
	g.z_index = -30
	g.light_mask = LightEngine.FLOOR_MASK
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://scenes/rt/v12/ground.gdshader")
	ground_mat.set_shader_parameter("tex_base", load(K3 + "ground_paving.png"))
	ground_mat.set_shader_parameter("tex_silt", load(K3 + "ground_silt.png"))
	ground_mat.set_shader_parameter("tex_grime", load(K3 + "ground_grime.png"))
	ground_mat.set_shader_parameter("tex_moss", load(K3 + "ground_moss.png"))
	ground_mat.set_shader_parameter("zone_tex", load(ART + "zone.png"))
	ground_mat.set_shader_parameter("grid_tex", load(ART + "grid.png"))
	ground_mat.set_shader_parameter("use_grid", true)
	ground_mat.set_shader_parameter("cell", Vector2(CW, CD))
	ground_mat.set_shader_parameter("grid_size", Vector2(cols, rows))
	ground_mat.set_shader_parameter("fringe", 0.0)   # 77.77: crisp zone edges, no speckle at the wall feet
	g.material = ground_mat
	add_child(g)


func _water() -> void:
	var w := Sprite2D.new()
	var ph := PlaceholderTexture2D.new()
	ph.size = world_size()
	w.texture = ph
	w.centered = false
	w.z_index = -29
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://scenes/rt/v12/water_grid.gdshader")
	water_mat.set_shader_parameter("grid_tex", load(ART + "grid.png"))
	water_mat.set_shader_parameter("flow_tex", load(ART + "flow.png"))
	water_mat.set_shader_parameter("cell", Vector2(CW, CD))
	water_mat.set_shader_parameter("grid_size", Vector2(cols, rows))
	var wd: Dictionary = eng.rig.get("water", {})
	for k in wd.keys():
		var val = wd[k]
		if val is Array:
			val = Vector3(val[0], val[1], val[2])
		water_mat.set_shader_parameter(k, val)
	w.material = water_mat
	add_child(w)


# ------------------------------------------------------------------ masonry by rule
## North faces, south cut-away caps, side caps, canal banks: every edge of the map follows the same rules with
## Will's wall / cut-away / canal pieces (cropped to the 32 px cell).
func _walls_and_banks() -> void:
	var nwall := ["nwall_mid", "nwall_mid", "nwall_mid", "nwall_mid", "nwall_ivy", "nwall_mid", "nwall_vent", "nwall_mid", "nwall_pipe"]
	for r in rows:
		for c in cols:
			if not open(c, r):
				continue
			var x := c * CW
			var y := r * CD
			# north face (77.77 corner rules): one height per run so the cap line stays level; 1-cell steps are the
			# exposed end of a north-south run -> just its cap plus a short south-facing brick face (no tall chunk)
			if not open(c, r - 1):
				var run: Vector3 = _nface_run(c, r)      # x = run start col, y = run length, z = run face height
				var hf: float = run.z
				var pick: String = nwall[posmod(c * 7 + r * 3, nwall.size())]
				# not every brick is perfect: each 32 px column loses 0-3 px off its cap (uneven top edge), some faces
				# get a chipped / cracked / patched / grimy brick from Will's wall decals
				var jit := float([0, 2, 0, 4, 1, 0, 5, 2, 0, 3][posmod(c * 37 + r * 11, 10)]) if hf >= 40.0 else 0.0
				_raised(K3 + pick + ".png", Vector2(x, y - hf + jit), y + 0.5, Rect2((c % 2) * 32, 56 - hf + jit, 32, hf - jit))
				var h2 := posmod(c * 53 + r * 29, 17)
				if h2 < 7 and hf >= 40.0:
					var wdn: String = ["wd_05", "wd_06", "wd_08", "wd_11", "wd_06", "wd_05", "wd_10"][h2]
					var wds := _sprite(K3 + wdn + ".png", Vector2(x + float(posmod(c * 7, 9)), y - hf + 14.0 + float(posmod(r * 5, 13))), -18)
					wds.light_mask = LightEngine.RAISED_MASK
				# outer corner: the side cap turns into the face's cap as one L strip, flush with the face top
				if not open(c - 1, r):
					_raised(K3 + "swall_mid.png", Vector2(x - 16, y - hf + 1.0), y + 0.5, Rect2(0, 1, 16, hf - 1.0))
				if not open(c + 1, r):
					_raised(K3 + "swall_mid.png", Vector2(x + CW, y - hf + 2.0), y + 0.5, Rect2(0, 2, 16, hf - 2.0))
			# south cut-away cap
			if not open(c, r + 1):
				var piece := "cut_mid"
				if not open(c - 1, r):
					piece = "cut_end_left"
				elif not open(c + 1, r):
					piece = "cut_end_right"
				var rx := 0 if piece == "cut_end_left" else (32 if piece == "cut_end_right" else (c % 2) * 32)
				var jy := float([0, 1, 0, -1, 1, 0, 2, 0, -1, 0][posmod(c * 13 + r, 10)])
				_raised(K3 + piece + ".png", Vector2(x, y + CD + jy), y + CD + 16, Rect2(rx, 0, 32, 16))
			# side caps
			# side caps: each brick course sits 0-2 px off true, so the strip's edges form a crooked line
			if not open(c - 1, r):
				var jx := float([0, 1, -1, 2, 0, -1, 1, 0, -2, 1][posmod(r * 7 + c * 3, 10)])
				_raised(K3 + "swall_mid.png", Vector2(x - 16 + jx, y), y + CD, Rect2(0, (r % 2) * 26, 16, 27))
			if not open(c + 1, r):
				var jx2 := float([1, 0, -1, 0, 2, -1, 0, 1, -2, 0][posmod(r * 5 + c * 11, 10)])
				_raised(K3 + "swall_mid.png", Vector2(x + CW + jx2, y), y + CD, Rect2(0, (r % 2) * 26, 16, 27))
			# canal banks (floor level, crisp)
			if waterc(c, r):
				if not waterc(c, r - 1):
					_sprite(K3 + "canal_ew.png", Vector2(x, y), -28, Rect2((c % 2) * 32, 0, 32, 7))
				if not waterc(c, r + 1):
					_sprite(K3 + "canal_ew.png", Vector2(x, y + CD - 7), -28, Rect2((c % 2) * 32, 34, 32, 7))
				if not waterc(c - 1, r):
					_sprite(K3 + "canal_ns.png", Vector2(x, y), -28, Rect2(0, (r % 2) * 26, 8, 27))
				if not waterc(c + 1, r):
					_sprite(K3 + "canal_ns.png", Vector2(x + CW - 8, y), -28, Rect2(40, (r % 2) * 26, 8, 27))
				for d: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
					if waterc(c + d.x, r) and waterc(c, r + d.y) and not waterc(c + d.x, r + d.y):
						var bx := x if d.x < 0 else x + CW - 8
						var by := y if d.y < 0 else y + CD - 7
						_sprite(K3 + "canal_ns.png", Vector2(bx, by), -27, Rect2(0 if d.x < 0 else 40, 0, 8, 7))
			# bank-side contact shade on the towpath (the curb drops onto the floor)
			if not waterc(c, r) and open(c, r):
				if waterc(c, r - 1):
					eng.add_ao(Rect2(x, y, CW, 6), "down", 0.45)
				if waterc(c - 1, r):
					eng.add_ao(Rect2(x, y, 6, CD), "right", 0.4)
				if waterc(c + 1, r):
					eng.add_ao(Rect2(x + CW - 6, y, 6, CD), "left", 0.4)
				if not open(c, r - 1):
					eng.add_ao(Rect2(x, y, CW, 10), "down", 0.5)
				if not open(c - 1, r):
					eng.add_ao(Rect2(x, y, 7, CD), "right", 0.4)
				if not open(c + 1, r):
					eng.add_ao(Rect2(x + CW - 7, y, 7, CD), "left", 0.4)


## The north-face run through (c, r): every open cell in row r with void above, contiguous. Its face height is the
## smallest the run allows (gap to the next open area above), so the whole run shares one level cap line.
var _run_cache: Dictionary = {}


func _nface_run(c: int, r: int) -> Vector3:
	var key := Vector2i(c, r)
	if _run_cache.has(key):
		return _run_cache[key]
	var c0 := c
	while open(c0 - 1, r) and not open(c0 - 1, r - 1):
		c0 -= 1
	var c1 := c
	while open(c1 + 1, r) and not open(c1 + 1, r - 1):
		c1 += 1
	var hf := 56.0
	for cc in range(c0, c1 + 1):
		var gap := 0
		while gap < 4 and r - 1 - gap >= 0 and not open(cc, r - 1 - gap):
			gap += 1
		if not (gap >= 3 or r - gap <= 0):
			hf = minf(hf, clampf(gap * CD - 16.0, 12.0, 56.0))
	var v := Vector3(c0, c1 - c0 + 1, hf)
	for cc in range(c0, c1 + 1):
		_run_cache[Vector2i(cc, r)] = v
	return v


func _gates_and_bridges() -> void:
	for g: Dictionary in M["gates"]:
		var p := Vector2(g["pos"][0], g["pos"][1])
		var piece := "gate_ns_closed" if g["orient"] == "ns" else "gate_ew_closed"
		var tex: Texture2D = load(K3 + piece + ".png")
		var s := _raised(K3 + piece + ".png", p - Vector2(tex.get_width() / 2.0, tex.get_height()), p.y)
		gate_sprites.append([s, g["orient"]])
		eng.add_contact(p, tex.get_width() * 0.8, 0.6)
	for b: Dictionary in M["bridges"]:
		var c: int = int(b["cell"][0])
		var r: int = int(b["cell"][1])
		if b["orient"] == "ns":
			var r0 := r
			var r1 := r
			while cls(c, r0 - 1) == "b":
				r0 -= 1
			while cls(c, r1 + 1) == "b":
				r1 += 1
			var cy := (r0 + r1 + 1) * CD / 2.0
			var s2 := _sprite(K3 + "bridge_ns.png", Vector2(c * CW, cy - 23.5), -26)
			s2.light_mask = LightEngine.FLOOR_MASK
			eng.add_contact(Vector2(c * CW + 16, cy + 24), 34, 0.6)
		else:
			var c0 := c
			var c1 := c
			while cls(c0 - 1, r) == "b":
				c0 -= 1
			while cls(c1 + 1, r) == "b":
				c1 += 1
			var cx := (c0 + c1 + 1) * CW / 2.0
			_sprite(K3 + "bridge_ew.png", Vector2(cx - 27, r * CD - 1), -26)
			eng.add_contact(Vector2(cx, r * CD + 28), 52, 0.6)


# ------------------------------------------------------------------ lights
func _lights() -> void:
	var fr: Array = []
	for i in range(1, 7):
		fr.append(load(K1 + "flame_0%d.png" % i))
	var ld: Dictionary = eng.rig.get("defs", {})
	# 77.84 Will's magic lanterns (Goddot2_Magic_Lanterns): an amber bead behind glass, no flame; steady light with
	# a slow drift. Pedestal lanterns replace the braziers, wall lanterns stay on the walls, and a hanging lantern
	# hangs from the ceiling in every other room.
	var FX := "res://art/goddot2_kit_v1/fx/"
	var fxm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FX + "fx.json"))
	var k := 0
	for L: Dictionary in M["lights"]:
		var p := Vector2(L["pos"][0], L["pos"][1])
		k += 1
		if L["kind"] == "brazier":
			var foot := p + Vector2(0, 24)
			_lantern(FX, fxm, "pedestal_lantern_lit", foot, true)
			var d: Dictionary = (ld.get("pedestal", ld.get("brazier", {})) as Dictionary).duplicate(true)
			d["pos"] = [foot.x, foot.y - 26]
			eng.add_light(d)
			if k % 2 == 0:   # a hanging lantern deeper in the room
				var hp := foot + Vector2(70 if k % 4 == 0 else -70, 40)
				if walkable_at(hp):
					_lantern(FX, fxm, "hanging_lantern_lit", hp, false, -30.0)
					var d3: Dictionary = (ld.get("hanging", ld.get("lantern", {})) as Dictionary).duplicate(true)
					d3["pos"] = [hp.x, hp.y - 30]
					eng.add_light(d3)
		else:
			_lantern(FX, fxm, "wall_lantern_lit", p + Vector2(0, -4), false)
			var d2: Dictionary = (ld.get("lantern", {}) as Dictionary).duplicate(true)
			d2["pos"] = [p.x, p.y - 18]
			eng.add_light(d2)
	for L2: Dictionary in eng.rig.get("lights", []):
		eng.add_light(L2)
	# street grates overhead: a barred pool on the floor + a shaft with dust, coloured by the time of day
	for sk: Dictionary in M.get("skylights", []):
		var sp := Vector2(sk["pos"][0], sk["pos"][1])
		var gl := eng.add_light({"type": "grate", "pos": [sp.x, sp.y], "range": 110, "energy": 1.0, "color": [1, 1, 1],
			"height": 160, "bars": 5, "squash": 0.75, "actor_shadows": true})
		var before := eng.get_child_count()
		eng.add_shaft({"pos": [sp.x, sp.y], "width": 26, "length": 170, "skew": -0.30, "color": [1, 1, 1, 0.14], "dust": true, "dust_amount": 12})
		var shaft: Sprite2D = null
		for i in range(before, eng.get_child_count()):
			if eng.get_child(i) is Sprite2D:
				shaft = eng.get_child(i)
		skylights.append([gl, shaft])
	for ch in eng.get_children():
		if ch is CanvasModulate:
			ambient_node = ch
	set_time(OS.get_environment("MAP_TIME") == "night")


## A lantern sprite placed by its cell pivot (bottom centre), its glass emission drawn unshaded on top + a warm glow.
func _lantern(FX: String, fxm: Dictionary, n: String, foot: Vector2, floor_standing: bool, lift: float = 0.0) -> void:
	var m: Dictionary = fxm[n]
	var tl := foot - Vector2(m["cell_pivot"][0], m["cell_pivot"][1]) + Vector2(0, lift)
	if floor_standing:
		_raised(FX + n + ".png", tl, foot.y)
		eng.add_contact(foot, float(m["size"][0]) * 0.9, 0.7)
	else:
		var s := _sprite(FX + n + ".png", tl, -19 if lift == 0.0 else 22)
		s.light_mask = LightEngine.RAISED_MASK
		if lift != 0.0:
			eng.add_contact(foot, 12.0, 0.35)   # a faint shadow on the floor below the hanging lantern
	if m.get("emit", false):
		var e := Sprite2D.new()
		e.texture = load(FX + n + "__emit.png")
		e.centered = false
		e.position = tl
		e.z_index = 26
		var em := CanvasItemMaterial.new()
		em.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		em.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		e.material = em
		add_child(e)
	_glow(tl + Vector2(float(m["size"][0]) / 2.0, float(m["size"][1]) * 0.45), 0.22)


func _flame(pos: Vector2, fr: Array, s: float) -> void:
	var f := Sprite2D.new()
	f.texture = fr[0]
	f.set_meta("frames", fr)
	f.centered = false
	f.offset = Vector2(-fr[0].get_width() / 2, -fr[0].get_height())
	f.position = pos
	f.scale = Vector2(s, s)
	f.z_index = 25
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	f.material = m
	add_child(f)
	flames.append(f)
	_glow(pos + Vector2(0, -6), 0.45)


func _glow(pos: Vector2, sc: float) -> void:
	var g := Sprite2D.new()
	g.texture = load(K1 + "ember_core_glow.png")
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	g.material = gm
	g.position = pos
	g.scale = Vector2(sc, sc * 1.15)
	g.modulate = Color(1, 0.66, 0.32, 0.9)
	g.z_index = 24
	add_child(g)


# ------------------------------------------------------------------ dressing (small groups at room edges)
func _dressing() -> void:
	var floor_dec := ["fd2_02", "fd2_05", "fd2_06", "fd2_07", "fd2_10", "fd2_11", "decal_05", "decal_06", "decal_13"]
	var wall_dec := ["wd_00", "wd_01", "wd_02", "wd_04", "wd_07", "wd_09", "wd_11"]
	var wall_props := ["wp_pipe_straight", "wp_pipe_elbow", "wp_drip", "wp_chains", "wp_cobweb", "wp_hatch", "wp_ladder"]
	for room: Dictionary in M["rooms"]:
		var bb: Array = room["bbox"]
		var x0 := int(bb[0])
		var y0 := int(bb[1])
		var x1 := int(bb[2])
		var y1 := int(bb[3])
		# a wall group on the north wall: prop + streak/stain under it + damp overlay on the floor
		for i in 1 + (x1 - x0) / 10:
			var c := x0 + 2 + rnd.randi_range(0, maxi(0, x1 - x0 - 4))
			var r := y0
			while r <= y1 and (not open(c, r) or open(c, r - 1)):
				r += 1
			if r > y1 or waterc(c, r):
				continue
			var wy := r * CD
			var wp: String = wall_props[rnd.randi_range(0, wall_props.size() - 1)]
			var wpt: Texture2D = load(K3 + wp + ".png")
			var s := _sprite(K3 + wp + ".png", Vector2(c * CW, wy - 50), -19)
			s.light_mask = LightEngine.RAISED_MASK
			var wd := _sprite(K3 + String(wall_dec[rnd.randi_range(0, wall_dec.size() - 1)]) + ".png", Vector2(c * CW + 8, wy - 26), -19)
			wd.light_mask = LightEngine.RAISED_MASK
			var ov := _sprite(K3 + ("ov_bank_damp" if rnd.randf() < 0.5 else "ov_wall_silt") + ".png", Vector2(c * CW - 10, wy + 1), -27)
			ov.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		# a few floor decals near the room edges, centre left open
		for i in 2 + (x1 - x0) * (y1 - y0) / 120:
			var c2 := rnd.randi_range(x0, x1)
			var r2 := rnd.randi_range(y0, y1)
			var cx := (x0 + x1) / 2.0
			var cy := (y0 + y1) / 2.0
			if absf(c2 - cx) < (x1 - x0) * 0.3 and absf(r2 - cy) < (y1 - y0) * 0.3:
				continue
			if cls(c2, r2) != "f":
				continue
			_sprite(K3 + String(floor_dec[rnd.randi_range(0, floor_dec.size() - 1)]) + ".png", Vector2(c2 * CW + rnd.randf_range(0, 8), r2 * CD + rnd.randf_range(0, 6)), -26)
		if rnd.randf() < 0.6:
			var mc := _sprite(K3 + "ov_corner_moss.png", Vector2(x0 * CW - 6, y1 * CD - 10), -27)
			mc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


# ------------------------------------------------------------------ 77.75 sewer dressing + sewer life (Will's sheets)
## Pipes break up long north walls; storage clusters in the back corners of rooms; trash in corners and along the
## canal banks; glowing mushrooms + luminous moss in damp corners; ivy on wall faces; snails, slugs, beetles crawl,
## moths circle the fires. The middle of every room stays open for fighting.
func _dressing2() -> void:
	var dr := RandomNumberGenerator.new()
	dr.seed = 23
	# pipes along long north wall runs
	for r in rows:
		var run := 0
		for c in cols + 1:
			var north := c < cols and open(c, r) and not open(c, r - 1) and not waterc(c, r)
			if north:
				run += 1
				continue
			if run >= 6:
				var x0 := (c - run) * CW
				var x1 := c * CW
				var wy := r * CD
				var x := x0 + dr.randf_range(8, 30)
				while x < x1 - 50:
					var pc: String = ["pipe_run", "pipe_run", "pipe_valve", "pipe_t", "pipe_run", "pipe_elbow", "pipe_cap", "pipe_broken"][dr.randi_range(0, 7)]
					var tx: Texture2D = load(K3 + pc + ".png")
					var ps := _sprite(K3 + pc + ".png", Vector2(x, wy - 30 - tx.get_height() * 0.4), -18)
					ps.light_mask = LightEngine.RAISED_MASK
					if pc == "pipe_broken" or pc == "pipe_valve" or dr.randf() < 0.3:   # drips + damp stain under leaks
						var st := _sprite(K3 + "wd_00.png", Vector2(x + 10, wy - 22), -19)
						st.light_mask = LightEngine.RAISED_MASK
						var dm := _sprite(K3 + "ov_bank_damp.png", Vector2(x - 6, wy + 1), -27)
						dm.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
					x += tx.get_width() - 2 + (dr.randf_range(30, 120) if dr.randf() < 0.45 else 0.0)
			run = 0
	for room: Dictionary in M["rooms"]:
		var bb: Array = room["bbox"]
		var x0 := int(bb[0])
		var y0 := int(bb[1])
		var x1 := int(bb[2])
		var y1 := int(bb[3])
		var corners: Array = []
		for cc: Vector2i in [Vector2i(x0, y0), Vector2i(x1, y0), Vector2i(x0, y1), Vector2i(x1, y1)]:
			var hit := _nearest_floor(cc, Vector2i(x0 + x1, y0 + y1) / 2)
			if hit.x >= 0:
				corners.append(hit)
		if corners.is_empty() or room["hub"]:
			continue
		# storage against a back corner
		var back: Vector2i = corners[dr.randi_range(0, mini(1, corners.size() - 1))]
		var store: Array = [["crates_stacked", "barrel", "crate"], ["locker", "tool_bin", "crate"], ["crate", "crate_busted", "barrel"]][dr.randi_range(0, 2)]
		var bx := (back.x + 0.5) * CW
		var by := (back.y + 0.9) * CD
		var dir := 1.0 if back.x == x0 or back.x < (x0 + x1) / 2 else -1.0
		for i in store.size():
			_prop(String(store[i]), Vector2(bx + dir * i * 26.0, by + (i % 2) * 6.0), true)
		# trash in the other corners
		for k in range(1, corners.size()):
			if dr.randf() < 0.7:
				var tc: Vector2i = corners[k]
				var tr: String = ["sacks", "bin_damaged", "bottles", "planks", "scrap", "rope"][dr.randi_range(0, 5)]
				_prop(tr, Vector2((tc.x + 0.5) * CW, (tc.y + 0.9) * CD), tr == "sacks" or tr == "bin_damaged")
		# glowing life in a damp corner (+ luminous moss at the wall foot)
		var dc: Vector2i = corners[corners.size() - 1]
		var mush: String = ["mush_teal", "mush_amber", "mush_violet", "mush_jade"][dr.randi_range(0, 3)]
		_glow_plant(mush, Vector2((dc.x + 0.5) * CW, (dc.y + 0.95) * CD), true)
		var mc: Vector2i = corners[0]
		_glow_plant(["moss_teal", "moss_green", "moss_amber", "moss_teal_wall"][dr.randi_range(0, 3)], Vector2((mc.x + 0.5) * CW + 20, (mc.y + 0.95) * CD), dr.randf() < 0.4)
		# ivy on the north wall face
		for i in 1 + (x1 - x0) / 12:
			var c := dr.randi_range(x0, x1)
			var r := y0
			while r <= y1 and (not open(c, r) or open(c, r - 1)):
				r += 1
			if r <= y1:
				var iv: String = ["ivy_hang", "ivy_trail", "ivy_climb", "ivy_branch"][dr.randi_range(0, 3)]
				var isp := _sprite(K3 + iv + ".png", Vector2(c * CW, r * CD - 52), -18)
				isp.light_mask = LightEngine.RAISED_MASK
		# fauna
		var cells := []
		for r2 in range(y0, y1 + 1):
			for c2 in range(x0, x1 + 1):
				if cls(c2, r2) == "f" and (not open(c2 - 1, r2) or not open(c2 + 1, r2) or not open(c2, r2 - 1)):
					cells.append(Vector2i(c2, r2))
		for i in dr.randi_range(1, 2):
			if cells.is_empty():
				break
			var fc: Vector2i = cells[dr.randi_range(0, cells.size() - 1)]
			_critter(["snail", "slugs", "beetle"][dr.randi_range(0, 2)], Vector2((fc.x + 0.5) * CW, (fc.y + 0.8) * CD))
	# glowing mushrooms along the canal banks, now and then
	var bank_cells: Array = []
	for r in rows:
		for c in cols:
			if cls(c, r) == "f" and (waterc(c, r - 1) or waterc(c, r + 1)) and posmod(c * 13 + r * 7, 29) == 0:
				bank_cells.append(Vector2i(c, r))
	for bc: Vector2i in bank_cells:
		_glow_plant(["mush_teal", "mush_jade", "moss_teal", "mush_violet"][posmod(bc.x, 4)], Vector2((bc.x + 0.5) * CW, (bc.y + 0.9) * CD), posmod(bc.x, 3) == 0)
	# moths circle the fires
	for L: Dictionary in M["lights"]:
		if dr.randf() < 0.5:
			var lp := Vector2(L["pos"][0], L["pos"][1]) + (Vector2(0, -50) if L["kind"] == "brazier" else Vector2(0, -12))
			_critter("moth", lp)


func _nearest_floor(c: Vector2i, toward: Vector2i) -> Vector2i:
	var p := c
	for i in 8:
		if cls(p.x, p.y) == "f":
			return p
		p += Vector2i(signi(toward.x - p.x), signi(toward.y - p.y))
	return Vector2i(-1, -1)


func _prop(n: String, foot: Vector2, raised: bool) -> void:
	if not walkable_at(foot + Vector2(0, -4)):
		return
	var tx: Texture2D = load(K3 + n + ".png")
	if raised:
		_raised(K3 + n + ".png", foot - Vector2(tx.get_width() / 2.0, tx.get_height()), foot.y)
		eng.add_contact(foot, tx.get_width() * 0.95, 0.75)
		eng.add_footprint(foot, tx.get_width() * 0.8, 10)
	else:
		_sprite(K3 + n + ".png", foot - Vector2(tx.get_width() / 2.0, tx.get_height() * 0.8), -25)
		eng.add_contact(foot, tx.get_width() * 0.8, 0.4)


## Glowing plant: crisp sprite + its emission pixels drawn unshaded/additive (they glow in the dark) + a soft halo;
## some also light the floor around them with a small coloured light that breathes slowly.
func _glow_plant(n: String, foot: Vector2, with_light: bool) -> void:
	if not walkable_at(foot + Vector2(0, -4)):
		return
	var tx: Texture2D = load(K3 + n + ".png")
	var tl := foot - Vector2(tx.get_width() / 2.0, tx.get_height())
	var raised := n.begins_with("mush")
	if raised:
		_raised(K3 + n + ".png", tl, foot.y)
		eng.add_contact(foot, tx.get_width() * 0.8, 0.55)
	else:
		_sprite(K3 + n + ".png", tl, -25)
	var col: Color = {"teal": Color(0.35, 1.0, 0.85), "amber": Color(1.0, 0.72, 0.3), "violet": Color(0.85, 0.5, 1.0),
		"jade": Color(0.7, 1.0, 0.45), "green": Color(0.6, 1.0, 0.5)}.get(n.get_slice("_", 1), Color(0.5, 1, 0.8))
	if pieces_meta.is_empty():
		pieces_meta = JSON.parse_string(FileAccess.get_file_as_string(K3 + "pieces.json"))
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var g := {"emit": null, "halo": null, "light": null, "phase": glows.size() * 0.63}
	# Will's soft halo layer (same cell as the plant), behind the emission
	if ResourceLoader.exists(K3 + n + "__halo.png"):
		var off: Array = pieces_meta.get(n, {}).get("halo_off", [0, 0])
		var hs := Sprite2D.new()
		hs.texture = load(K3 + n + "__halo.png")
		hs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hs.centered = false
		hs.position = tl + Vector2(off[0], off[1])
		hs.material = add
		hs.z_index = 23
		add_child(hs)
		g["halo"] = hs
	if ResourceLoader.exists(K3 + n + "__emit.png"):
		var e := Sprite2D.new()
		e.texture = load(K3 + n + "__emit.png")
		e.centered = false
		e.position = tl
		e.z_index = 26
		e.material = add
		add_child(e)
		g["emit"] = e
	if with_light:
		g["light"] = eng.add_light({"type": "glow", "falloff": "wide", "pos": [foot.x, foot.y - 8], "range": 70, "energy": 0.55,
			"color": [col.r, col.g, col.b], "height": 10, "actor_shadows": false})
	glows.append(g)


func _critter(kind: String, p: Vector2) -> void:
	var h := Node2D.new()
	h.position = p
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load(K3 + kind + ".png")
	s.offset = Vector2(0, -s.texture.get_height() / 2.0)
	s.light_mask = LightEngine.RAISED_MASK
	if kind == "moth":
		s.scale = Vector2(0.5, 0.5)     # moths are small; drawn at the light, wings beat by scale
		h.z_index = 20
	elif kind == "beetle":
		s.scale = Vector2(0.6, 0.6)
	else:
		s.scale = Vector2(0.45, 0.45)   # snails and slugs: smaller than a rat
	h.add_child(s)
	critters.append({"node": h, "sprite": s, "kind": kind, "origin": p, "t": randf() * 10.0,
		"speed": {"snail": 3.0, "slugs": 2.5, "beetle": 14.0, "moth": 1.0}[kind], "dir": Vector2.from_angle(randf() * TAU)})


func _tick_life(dt: float) -> void:
	for c: Dictionary in critters:
		c["t"] += dt
		var h: Node2D = c["node"]
		var s: Sprite2D = c["sprite"]
		if c["kind"] == "moth":
			var tt: float = c["t"]
			h.position = (c["origin"] as Vector2) + Vector2(cos(tt * 1.7) * 18.0, sin(tt * 2.3) * 9.0 - 6.0)
			s.scale.x = 0.5 * (0.35 + 0.65 * absf(sin(tt * 22.0)))
		else:
			var d: Vector2 = c["dir"]
			var nxt := h.position + d * float(c["speed"]) * dt
			if not walkable_at(nxt) or nxt.distance_to(c["origin"]) > 60.0 or randf() < dt * 0.15:
				c["dir"] = Vector2.from_angle(randf() * TAU)
			else:
				h.position = nxt
			s.flip_h = d.x < 0
	# Will's glow pulse: 6 s cosine, staggered by 0.63 rad per plant; only brightness changes, never shape
	for g: Dictionary in glows:
		var pulse := (1.0 - cos(TAU * fposmod(t, GLOW_PERIOD) / GLOW_PERIOD + float(g["phase"]))) * 0.5
		if g["emit"]:
			(g["emit"] as Sprite2D).self_modulate.a = lerpf(0.35, 1.0, pulse)   # README 0.14-0.48 normal blend; x2 for additive in the dark
		if g["halo"]:
			(g["halo"] as Sprite2D).self_modulate.a = lerpf(0.19, 0.48, pulse)
		if g["light"]:
			(g["light"] as PointLight2D).energy = lerpf(0.3, 0.7, pulse)


# ------------------------------------------------------------------ 77.84 effects (Will's Goddot2 Effects Kit)
const FXP := "res://art/goddot2_kit_v1/fx/"


func _fx_setup() -> void:
	flow_img = (load(ART + "flow.png") as Texture2D).get_image()
	water_mat.set_shader_parameter("blood_tex", load(FXP + "blood_diffusion_tint.png"))
	water_mat.set_shader_parameter("ripple_tex", load(FXP + "water_ripple_mask.png"))
	# drips: under pipes and wall stains next to canals (falling drip frames; into the water = a ripple)
	var dr := RandomNumberGenerator.new()
	dr.seed = 5
	for r in rows:
		for c in cols:
			if waterc(c, r) and not open(c, r - 1) and posmod(c * 7 + r * 3, 9) == 0:
				drips.append({"pos": Vector2((c + 0.5) * CW, r * CD + 2), "t": dr.randf() * 3.0, "period": dr.randf_range(1.6, 3.5), "water": true})
			elif cls(c, r) == "f" and not open(c, r - 1) and posmod(c * 11 + r * 5, 23) == 0:
				drips.append({"pos": Vector2((c + 0.5) * CW, r * CD + 4), "t": dr.randf() * 3.0, "period": dr.randf_range(2.0, 4.0), "water": false})
	# steam curls off the canal now and then; grit trickles at some wall feet
	for r2 in rows:
		for c2 in cols:
			if waterc(c2, r2) and posmod(c2 * 13 + r2 * 17, 41) == 0:
				_anim_fx(["steam_1", "steam_2", "steam_3", "steam_4"], Vector2((c2 + 0.5) * CW, (r2 + 0.4) * CD), 4.0, true, 24, 0.55)


func _sprite_fx(n: String, p: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(FXP + n + ".png")
	s.position = p
	s.z_index = z
	add_child(s)
	return s


func _anim_fx(frames: Array, p: Vector2, fps: float, loop: bool, z: int, alpha: float = 1.0) -> void:
	var s := _sprite_fx(String(frames[0]), p, z)
	s.modulate.a = alpha
	var tx: Array = frames.map(func(n): return load(FXP + String(n) + ".png"))
	fxs.append({"node": s, "frames": tx, "fps": fps, "t": randf() * (frames.size() / fps if loop else 0.0), "loop": loop})


func _decal(n: String, p: Vector2) -> Sprite2D:
	var s := _sprite_fx(n, p, -26)
	s.light_mask = LightEngine.FLOOR_MASK
	return s


func _blood_hit(p: Vector2) -> void:
	_anim_fx(["hit_1", "hit_2", "hit_3", "hit_4"], p, 20.0, false, 21)


## Blood that lands near a canal spreads into the water and drifts downstream.
func _water_blood(p: Vector2, strength: float) -> void:
	for d: Vector2 in [Vector2.ZERO, Vector2(0, -26), Vector2(0, 26), Vector2(-30, 0), Vector2(30, 0)]:
		var q := p + d
		if waterc(int(q.x / CW), int(q.y / CD)):
			blood_plumes.append({"pos": q, "t": 0.0, "size": 46.0 * strength})
			ripples_w.append({"pos": q, "t": 0.0, "size": 40.0})
			if blood_plumes.size() > 8:
				blood_plumes.pop_front()
			return


func _flow_at(p: Vector2) -> Vector2:
	var c := Vector2i(clampi(int(p.x / CW), 0, cols - 1), clampi(int(p.y / CD), 0, rows - 1))
	var px := flow_img.get_pixelv(c)
	return Vector2(px.r * 2.0 - 1.0, px.g * 2.0 - 1.0)


func _tick_fx(dt: float) -> void:
	for f: Dictionary in fxs.duplicate():
		f["t"] = float(f["t"]) + dt
		var n: int = (f["frames"] as Array).size()
		var i := int(float(f["t"]) * float(f["fps"]))
		if i >= n and not bool(f["loop"]):
			(f["node"] as Sprite2D).queue_free()
			fxs.erase(f)
			continue
		(f["node"] as Sprite2D).texture = f["frames"][i % n]
	for d: Dictionary in drips:
		d["t"] = float(d["t"]) + dt
		if float(d["t"]) >= float(d["period"]):
			d["t"] = 0.0
			_anim_fx(["drip_1", "drip_2", "drip_3", "drip_4"], d["pos"], 8.0, false, -18)
			if bool(d["water"]):
				ripples_w.append({"pos": (d["pos"] as Vector2) + Vector2(0, 10), "t": -0.45, "size": 22.0})
	var cam_p := cam.position
	var bl: Array = []
	for b: Dictionary in blood_plumes.duplicate():
		b["t"] = float(b["t"]) + dt / 9.0
		b["pos"] = (b["pos"] as Vector2) + _flow_at(b["pos"]) * 16.0 * dt
		if float(b["t"]) >= 1.0:
			blood_plumes.erase(b)
			continue
		bl.append(Vector4(b["pos"].x, b["pos"].y, b["t"], b["size"]))
	var rp: Array = []
	for r: Dictionary in ripples_w.duplicate():
		r["t"] = float(r["t"]) + dt / 1.4
		if float(r["t"]) >= 1.0:
			ripples_w.erase(r)
			continue
		if float(r["t"]) >= 0.0 and r["pos"].distance_to(cam_p) < 400.0 and rp.size() < 8:
			rp.append(Vector4(r["pos"].x, r["pos"].y, r["t"], r["size"]))
	while bl.size() < 8:
		bl.append(Vector4.ZERO)
	while rp.size() < 8:
		rp.append(Vector4.ZERO)
	water_mat.set_shader_parameter("blood_count", mini(8, blood_plumes.size()))
	water_mat.set_shader_parameter("blood", bl.slice(0, 8))
	water_mat.set_shader_parameter("ripple_count", rp.filter(func(v): return v != Vector4.ZERO).size())
	water_mat.set_shader_parameter("ripples", rp.slice(0, 8))


# ------------------------------------------------------------------ actors
func _albi(p: Vector2) -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/albi_idles_v2/manifest.json"))
	var a0: Dictionary = man["animations"][0]
	albi_anim = {"cell": Vector2(man["cell"][0], man["cell"][1]), "cols": int(man["columns"]), "first": int(a0["first_atlas_cell"]),
		"frames": int(a0["frames"]), "dur": float(a0["duration_seconds"])}
	albi_holder = Node2D.new()
	albi_holder.position = p
	ys.add_child(albi_holder)
	albi = Sprite2D.new()
	albi.texture = load("res://art/albi_idles_v2/albi_cute_idles_v2_atlas.png")
	albi.centered = false
	albi.region_enabled = true
	albi.region_rect = Rect2(Vector2.ZERO, albi_anim["cell"])
	albi.offset = -Vector2(man["anchor_local"][0], man["anchor_local"][1])
	albi.light_mask = LightEngine.RAISED_MASK
	albi_holder.add_child(albi)
	eng.add_caster(albi_holder, albi, 30)
	var cl := {"id": "albi_creep", "type": "glow", "falloff": "tight", "pos": [p.x, p.y], "range": 50, "energy": 0.5, "color": [1.0, 0.84, 0.42], "height": 6, "actor_shadows": false}
	var l := eng.add_light(cl)
	l.reparent(albi_holder)
	l.position = Vector2.ZERO


## Baby sprout (stage-1 sleeping seedling): planted, it just sleeps and grows Albi's creep around it.
func _plant(p: Vector2, phase: float) -> void:
	if not walkable_at(p) or sprouts.size() >= 15:
		return
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/cactus_sprout_v1/stage1_sleep/manifest.json"))
	var h := Node2D.new()
	h.position = p
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load("res://art/cactus_sprout_v1/stage1_sleep/atlas.png")
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, 80, 56)
	s.offset = -Vector2(man["anchor"][0], man["anchor"][1])
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	eng.add_contact(p, 18, 0.6)
	var cr: Dictionary = eng.rig.get("creep", {})
	sprouts.append({"holder": h, "sprite": s, "t": phase, "max_r": float(cr.get("sprout_radius", 58.0)), "grow": float(cr.get("grow_seconds", 8.0))})


func _mobs() -> void:
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim_v7.json"))
	for room: Dictionary in M["rooms"]:
		for sp: Dictionary in room.get("spawns", []):
			var d: Dictionary = anim["vermin"][sp["kind"]]
			var tc: Dictionary = T[str(int(room["tier"]))]
			var c: int = int(d["cell"][0])
			var h := Node2D.new()
			h.position = Vector2(sp["pos"][0], sp["pos"][1])
			ys.add_child(h)
			var s := Sprite2D.new()
			s.texture = load(String(d["actions"]["walk"]["atlas"]))
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2(0, 0, c, c)
			s.offset = -Vector2(d["pivot"][0], d["pivot"][1])
			s.scale = Vector2.ONE * float(tc["scale"])
			s.offset /= 1.0
			var tint: Array = tc["elite_tint"]
			s.modulate = Color(tint[0], tint[1], tint[2])
			s.light_mask = LightEngine.RAISED_MASK
			h.add_child(s)
			eng.add_caster(h, s, 14 * float(tc["scale"]))
			var vs: Dictionary = P["vermin"][sp["kind"]]
			room_alive[int(room["id"])] = int(room_alive.get(int(room["id"]), 0)) + 1
			mobs.append({"holder": h, "sprite": s, "cell": c, "frames": int(d["actions"]["walk"]["frames"]), "bb": room["bbox"],
				"room": int(room["id"]), "tier": int(room["tier"]), "kind": sp["kind"],
				"hp": float(vs["hp"]) * float(tc["hp_mult"]), "max_hp": float(vs["hp"]) * float(tc["hp_mult"]),
				"dmg": float(vs["damage"]) * float(tc["dmg_mult"]), "chase": float(vs["speed"]) * (1.0 + 0.08 * float(room["tier"])),
				"aggro": float(vs["aggro"]), "reach": float(vs["reach"]), "cool": float(vs["cooldown"]), "cd": 0.0,
				"food": int(vs["food"]) + int(room["tier"]) - 1, "flash": 0.0, "dead": false, "base_mod": s.modulate,
				"target": h.position, "speed": rnd.randf_range(12, 26) * (1.0 + 0.1 * float(room["tier"])), "ft": rnd.randf() * 2.0,
				"wait": rnd.randf_range(0, 2)})


## Day: warm-white daylight through the grates. Night: cool moonlight, darker room.
func set_time(night: bool) -> void:
	is_night = night
	var d: Dictionary = eng.rig["sky"]["night" if night else "day"]
	for pair: Array in skylights:
		var l: PointLight2D = pair[0]
		l.color = Color(d["color"][0], d["color"][1], d["color"][2])
		l.energy = float(d["energy"])
		l.texture_scale = float(d["range"]) / 128.0
		for L: Dictionary in eng.lights:
			if L["node"] == l:
				L["base_energy"] = l.energy
				L["base_color"] = l.color
		if pair[1]:
			var sc: Array = d["shaft"]
			(pair[1] as Sprite2D).modulate = Color(sc[0], sc[1], sc[2], sc[3])
	if ambient_node:
		var a: Array = d["ambient"]
		ambient_node.color = Color(a[0], a[1], a[2])


# ------------------------------------------------------------------ 77.80 ants
## Ant Nursery (concept stand-in sprite until its animation set exists): breeds ant workers. Ants travel ONLY on
## creep: they find a meal reachable over creep, drag it back to the heart room, and the food counts on delivery.
func _nursery(p: Vector2) -> void:
	var path := "res://art/plant_concepts_v1/ant_nursery_gameplay_test.png"
	var tx: Texture2D = load(path)
	_raised(path, p - Vector2(tx.get_width() / 2.0, tx.get_height() - 3), p.y)
	eng.add_contact(p, tx.get_width() * 0.9, 0.7)
	nurseries.append({"pos": p, "ants": 0, "t": 0.0})


func _spawn_ant(n: Dictionary) -> void:
	var h := Node2D.new()
	h.position = (n["pos"] as Vector2) + Vector2(randf_range(-6, 6), 4)
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load("res://art/ant_worker_v1/Albi_Ant_Walk_8D.png")
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, 16, 16)
	s.offset = -Vector2(8, 10)
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	var sh := Sprite2D.new()
	sh.texture = eng.falloff("tight")
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sh.modulate = Color(0, 0, 0, 0.6)
	sh.scale = Vector2(10, 4) / 256.0 * 1.6
	sh.z_index = -1
	h.add_child(sh)
	ants.append({"holder": h, "sprite": s, "state": "idle", "path": [], "meal": {}, "ft": randf(), "think": 0.0, "home": n})
	n["ants"] = int(n["ants"]) + 1


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / CW)), int(floor(p.y / CD)))


func _creep_cell(c: Vector2i) -> bool:
	var k := cls(c.x, c.y)
	return (k == "f" or k == "g" or k == "b") and _on_creep(Vector2((c.x + 0.5) * CW, (c.y + 0.5) * CD))


## BFS over creep cells from `from` to the nearest cell in `goals` (Dictionary of Vector2i). Returns the cell path.
func _creep_path(from: Vector2i, goals: Dictionary, limit: int = 4000) -> Array:
	var prev := {from: from}
	var q: Array = [from]
	var n := 0
	while not q.is_empty() and n < limit:
		var c: Vector2i = q.pop_front()
		n += 1
		if goals.has(c):
			var out: Array = []
			while c != from:
				out.push_front(c)
				c = prev[c]
			return out
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb := c + d
			if not prev.has(nb) and (_creep_cell(nb) or goals.has(nb)):
				prev[nb] = c
				q.append(nb)
	return []


func _tick_ants(dt: float) -> void:
	var A: Dictionary = P["ants"]
	for n: Dictionary in nurseries:
		n["t"] += dt
		if int(n["ants"]) < int(A["ants_per_nursery"]) and n["t"] >= float(A["spawn_every"]):
			n["t"] = 0.0
			_spawn_ant(n)
	for a: Dictionary in ants:
		var h: Node2D = a["holder"]
		a["think"] -= dt
		if a["state"] == "idle" and a["think"] <= 0.0:
			a["think"] = 0.6
			var goals := {}
			for m: Dictionary in meals:
				if not m["claimed"]:
					goals[_cell_of((m["holder"] as Node2D).position)] = m
			if not goals.is_empty():
				var path := _creep_path(_cell_of(h.position), goals)
				if not path.is_empty():
					var meal: Dictionary = goals[path[-1]]
					meal["claimed"] = true
					a["meal"] = meal
					a["path"] = path
					a["state"] = "to_meal"
		var spd := float(A["speed"])
		if a["state"] == "drag":
			spd = float(A["drag_speed"])
		var v := Vector2.ZERO
		if a["state"] == "to_meal" or a["state"] == "drag":
			var path2: Array = a["path"]
			var tgt: Vector2
			if path2.is_empty():
				tgt = (a["meal"]["holder"] as Node2D).position if a["state"] == "to_meal" else heart
			else:
				var c: Vector2i = path2[0]
				tgt = Vector2((c.x + 0.5) * CW, (c.y + 0.6) * CD)
				if h.position.distance_to(tgt) < 4.0:
					path2.pop_front()
			v = (tgt - h.position)
			if v.length() > 1.0:
				h.position += v.normalized() * spd * dt
			if a["state"] == "to_meal" and path2.is_empty() and h.position.distance_to((a["meal"]["holder"] as Node2D).position) < 6.0:
				a["state"] = "drag"
				var goal := {_cell_of(heart): true}
				a["path"] = _creep_path(_cell_of(h.position), goal)
			if a["state"] == "drag":
				var mh: Node2D = a["meal"]["holder"]
				var back := -v.normalized() * 7.0 if v.length() > 0.5 else Vector2(0, 2)
				var before_p := mh.position
				mh.position = mh.position.lerp(h.position + back, 0.35)
				a["smear"] = float(a.get("smear", 0.0)) + before_p.distance_to(mh.position)
				if float(a["smear"]) > 14.0:   # a drag smear left behind the body every few px
					a["smear"] = 0.0
					var sm := _decal("drag_smear", mh.position + Vector2(0, 3))
					sm.rotation = (h.position - before_p).angle() if h.position != before_p else 0.0
					sm.modulate.a = 0.55
				if h.position.distance_to(heart) < float(A["deliver_radius"]):
					food += int(a["meal"]["food"])
					mh.hide()
					meals.erase(a["meal"])
					a["meal"] = {}
					a["state"] = "idle"
					a["path"] = []
		elif a["state"] == "idle":
			var home: Vector2 = a["home"]["pos"]
			var wobble := Vector2(sin(t * 0.7 + h.get_instance_id() % 7) * 14.0, cos(t * 0.9 + h.get_instance_id() % 5) * 8.0 + 10.0)
			v = home + wobble - h.position
			if v.length() > 2.0:
				h.position += v.normalized() * spd * 0.4 * dt
		# 8-dir walk (rows S, SW, W, NW, N, NE, E, SE), 10 fps
		var s: Sprite2D = a["sprite"]
		if v.length() > 0.5:
			var ang := fposmod(atan2(v.y, v.x) * 180.0 / PI, 360.0)
			var row := posmod(int(round((ang - 90.0) / 45.0)), 8)
			a["ft"] += dt
			s.region_rect = Rect2((int(a["ft"] * 10.0) % 8) * 16, row * 16, 16, 16)


## 77.79 concept check (MAP_CONCEPTS=1): Will's new plant forms at gameplay size beside Albi, lit by the scene.
## Test sprites only (art/plant_concepts_v1/*_gameplay_test.png = the concept sheet downscaled), not game art.
func _concept_row() -> void:
	var names := ["ant_nursery", "ant_nursery_evolved", "ice_branch", "ice_branch_evolved", "wide_maw", "compost"]
	var x := heart.x - 150.0
	for i in names.size():
		var path := "res://art/plant_concepts_v1/%s_gameplay_test.png" % names[i]
		var tx: Texture2D = load(path)
		var foot := Vector2(x + tx.get_width() / 2.0, heart.y + (36.0 if i % 2 == 0 else 62.0))
		var spr := _raised(path, foot - Vector2(tx.get_width() / 2.0, tx.get_height() - 3), foot.y)
		eng.add_caster(spr.get_parent(), spr, tx.get_width() * 0.8)
		x += tx.get_width() + 14.0


# ------------------------------------------------------------------ tick
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if won:
			if e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER:
				get_tree().reload_current_scene()
			return
		match e.keycode:
			KEY_E:
				var cost: int = int(P["sprout"]["cost"])
				if food >= cost and walkable_at(albi_holder.position + Vector2(0, 6)) and sprouts.size() < 15:
					food -= cost
					_plant(albi_holder.position + Vector2(0, 6), 0.0)
				else:
					_say("Need %d food to plant a sprout" % cost if food < cost else "Can't plant here")
			KEY_R:
				var nc: int = int(P["ants"]["nursery_cost"])
				var np := albi_holder.position + Vector2(0, 6)
				if food >= nc and walkable_at(np) and _on_creep(np):
					food -= nc
					_nursery(np)
				else:
					_say("Ant Nursery: %d food, on creep" % nc)
			KEY_T:
				tiers_on = 1.0 - tiers_on
			KEY_N:
				set_time(not is_night)
			KEY_G:
				gates_open = not gates_open
				for gs: Array in gate_sprites:
					var orient: String = gs[1]
					(gs[0] as Sprite2D).texture = load(K3 + ("gate_%s_%s.png" % [orient, "half" if gates_open else "closed"]))


func _process(dt: float) -> void:
	t += dt
	frames += 1
	# Albi
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): v.x -= 1
	if Input.is_key_pressed(KEY_D): v.x += 1
	if Input.is_key_pressed(KEY_W): v.y -= 1
	if Input.is_key_pressed(KEY_S): v.y += 1
	if OS.get_environment("MAP_AUTOPLAY") == "1":   # test bot: path (grid BFS) to the nearest living vermin
		v = _bot_dir()
	v = v.limit_length(1.0)
	var p := albi_holder.position
	var spd := float(P["albi"]["speed"]) if hp > 0.0 else 0.0
	var nx := p + Vector2(v.x, 0) * spd * dt
	if walkable_at(nx + Vector2(signf(v.x) * 8, 0)):
		p = nx
	var ny := p + Vector2(0, v.y) * spd * 0.8 * dt
	if walkable_at(ny + Vector2(0, signf(v.y) * 4)):
		p = ny
	albi_holder.position = p
	if v.x != 0:
		albi.flip_h = v.x < 0
	var af: int = int(t / albi_anim["dur"] * albi_anim["frames"]) % int(albi_anim["frames"])
	var ac: int = int(albi_anim["first"]) + af
	albi.region_rect = Rect2(Vector2(ac % int(albi_anim["cols"]), ac / int(albi_anim["cols"])) * albi_anim["cell"], albi_anim["cell"])
	# sprouts + creep
	var creep: Array = [Vector4(heart.x, heart.y, float(eng.rig.get("creep", {}).get("heart_radius", 92.0)), 0.0)]
	for s: Dictionary in sprouts:
		s["t"] += dt
		var k: float = clampf(s["t"] / s["grow"], 0.0, 1.0)
		var fi: int = int(s["t"] * 10.0) % 16
		(s["sprite"] as Sprite2D).region_rect = Rect2((fi % 8) * 80, (fi / 8) * 56, 80, 56)
		var hp: Vector2 = (s["holder"] as Node2D).position
		creep.append(Vector4(hp.x, hp.y, s["max_r"] * (1.0 - pow(1.0 - k, 2.0)), 0.0))
	for cv: Vector4 in conquered.values():
		creep.append(cv)
	creep = creep.slice(0, 64)
	ground_mat.set_shader_parameter("creep_count", creep.size())
	ground_mat.set_shader_parameter("creep", creep)
	ground_mat.set_shader_parameter("show_tiers", tiers_on)
	# mobs: wander inside their room; chase and bite Albi when he comes close (harder further out: tier stats)
	var ap := albi_holder.position
	for m: Dictionary in mobs:
		if m["dead"]:
			continue
		var h: Node2D = m["holder"]
		var spr: Sprite2D = m["sprite"]
		m["cd"] = maxf(0.0, m["cd"] - dt)
		m["flash"] = maxf(0.0, m["flash"] - dt)
		spr.modulate = (m["base_mod"] as Color).lerp(Color(2.5, 2.5, 2.5), m["flash"] / 0.12) if m["flash"] > 0.0 else m["base_mod"]
		var to_albi := ap - h.position
		var dist := to_albi.length()
		var moving := Vector2.ZERO
		if hp > 0.0 and dist < float(m["aggro"]):
			if dist > float(m["reach"]):
				moving = to_albi.normalized() * float(m["chase"])
			elif m["cd"] <= 0.0:
				m["cd"] = m["cool"]
				_hurt_albi(float(m["dmg"]))
		elif m["wait"] > 0.0:
			m["wait"] -= dt
		else:
			var to: Vector2 = (m["target"] as Vector2) - h.position
			if to.length() < 3.0:
				var bb: Array = m["bb"]
				var tgt := Vector2(rnd.randf_range(bb[0] * CW, (bb[2] + 1) * CW), rnd.randf_range(bb[1] * CD, (bb[3] + 1) * CD))
				m["target"] = tgt if walkable_at(tgt) else h.position
				m["wait"] = rnd.randf_range(0.5, 2.5)
			else:
				moving = to.normalized() * float(m["speed"])
		if moving != Vector2.ZERO:
			var step := moving * dt
			if walkable_at(h.position + step):
				h.position += step
			else:
				m["target"] = h.position
			var ang := fposmod(atan2(moving.y, moving.x) * 180.0 / PI, 360.0)
			# atlas rows: s, sw, w, nw, n, ne, e, se  (screen angle 90 = s)
			var row := posmod(int(round((ang - 90.0) / 45.0)), 8)
			m["ft"] += dt
			var fr := int(m["ft"] / 0.065) % int(m["frames"])
			var cc: int = m["cell"]
			spr.region_rect = Rect2(fr * cc, row * cc, cc, cc)
	_tick_life(dt)
	_tick_fx(dt)
	_tick_ants(dt)
	_albi_bite(dt)
	_albi_life(dt)
	_update_hud()
	# flames
	var fi2 := int(t * 10.0) % 6
	for f: Sprite2D in flames:
		f.texture = (f.get_meta("frames") as Array)[fi2]
	_water_lights()
	_place_camera(false)
	_capture()


var _bot_path: Array = []
var _bot_t := 0.0


func _bot_dir() -> Vector2:
	_bot_t -= get_process_delta_time()
	var ap := albi_holder.position
	if _bot_t <= 0.0 or _bot_path.is_empty():
		_bot_t = 0.5
		var start := Vector2i(int(ap.x / CW), int(ap.y / CD))
		var goals := {}
		for m: Dictionary in mobs:
			if not m["dead"]:
				var hp2: Vector2 = (m["holder"] as Node2D).position
				goals[Vector2i(int(hp2.x / CW), int(hp2.y / CD))] = true
		var prev := {start: start}
		var q: Array = [start]
		var found := Vector2i(-1, -1)
		while not q.is_empty():
			var c: Vector2i = q.pop_front()
			if goals.has(c):
				found = c
				break
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := c + d
				if not prev.has(n):
					var k := cls(n.x, n.y)
					if k == "f" or k == "g" or k == "b":
						prev[n] = c
						q.append(n)
		_bot_path = []
		if found.x >= 0:
			var c2 := found
			while c2 != start:
				_bot_path.push_front(c2)
				c2 = prev[c2]
	if _bot_path.is_empty():
		return Vector2.ZERO
	var nxt: Vector2i = _bot_path[0]
	var tgt := Vector2((nxt.x + 0.5) * CW, (nxt.y + 0.6) * CD)
	if ap.distance_to(tgt) < 6.0:
		_bot_path.pop_front()
	return (tgt - ap).normalized()


# ------------------------------------------------------------------ 77.74 playable loop
## Albi Must Eat: he bites the nearest vermin in reach on his own (cooldown); a kill is food.
func _albi_bite(dt: float) -> void:
	bite_cd = maxf(0.0, bite_cd - dt)
	if bite_cd > 0.0 or hp <= 0.0:
		return
	var ap := albi_holder.position
	var best: Dictionary = {}
	var bd := float(P["albi"]["bite_reach"])
	for m: Dictionary in mobs:
		if m["dead"]:
			continue
		var d := ((m["holder"] as Node2D).position - ap).length()
		if d < bd:
			bd = d
			best = m
	if best.is_empty():
		return
	bite_cd = float(P["albi"]["bite_cooldown"])
	best["hp"] -= float(P["albi"]["bite_damage"])
	_blood_hit((best["holder"] as Node2D).position + Vector2(0, -8))
	best["flash"] = 0.12
	albi.flip_h = (best["holder"] as Node2D).position.x < ap.x
	var lunge := ((best["holder"] as Node2D).position - ap).normalized() * 3.0
	albi.position = lunge
	get_tree().create_timer(0.08).timeout.connect(func(): albi.position = Vector2.ZERO)
	if best["hp"] <= 0.0:
		_kill(best)


func _kill_fx(p: Vector2) -> void:
	_anim_fx(["droplets_1", "droplets_2", "droplets_3", "droplets_4"], p + Vector2(0, -10), 12.0, false, 21)
	var spl: String = ["splat_small", "splat_wide", "splat_scatter"][randi() % 3]
	if walkable_at(p + Vector2(0, 2)):
		_decal(spl, p + Vector2(0, 2))
	_water_blood(p, 1.0)


func _kill(m: Dictionary) -> void:
	m["dead"] = true
	_kill_fx((m["holder"] as Node2D).position)
	var share := int(round(float(m["food"]) * float(P["albi"].get("kill_food_share", 1.0))))
	food += share
	var h: Node2D = m["holder"]
	eng.remove_caster(h)
	# the body stays as a meal for the ants (on its side, darker); delivered to the heart it is worth the rest
	var sp: Sprite2D = m["sprite"]
	sp.modulate = Color(0.62, 0.55, 0.52)
	h.rotation = 0.0
	sp.rotation = PI * 0.5 * (1.0 if randf() < 0.5 else -1.0)
	sp.scale *= 0.85
	meals.append({"holder": h, "food": int(m["food"]) - share, "claimed": false})
	var rid: int = m["room"]
	room_alive[rid] = int(room_alive.get(rid, 1)) - 1
	if room_alive[rid] <= 0 and not conquered.has(rid):
		for room: Dictionary in M["rooms"]:
			if int(room["id"]) == rid:
				var c: Dictionary = P["conquest"]
				var rr := minf(float(c["creep_radius_max"]), sqrt(float(room["cells"])) * float(c["creep_radius_per_cell"]) * 6.0)
				conquered[rid] = Vector4(room["center"][0], room["center"][1], rr, 0.0)
				_say("Room conquered! (tier %d)  %d / %d" % [int(room["tier"]), conquered.size(), M["rooms"].size() - 1])
	if not won and conquered.size() >= M["rooms"].size() - 1:
		_win()


func _hurt_albi(dmg: float) -> void:
	hp -= dmg
	hurt_flash = 0.15
	if hp <= 0.0:
		hp = 0.0
		_say("Albi wilted... back to the heart")
		get_tree().create_timer(1.2).timeout.connect(_respawn)


func _respawn() -> void:
	albi_holder.position = heart
	hp = float(P["albi"]["hp"])
	food = int(food * float(P["albi"]["respawn_food_keep"]))
	_place_camera(true)


func _on_creep(p: Vector2) -> bool:
	if p.distance_to(heart) < 92.0:
		return true
	for cv: Vector4 in conquered.values():
		if p.distance_to(Vector2(cv.x, cv.y)) < cv.z * 0.9:
			return true
	for s: Dictionary in sprouts:
		if p.distance_to((s["holder"] as Node2D).position) < float(s["max_r"]) * 0.9:
			return true
	return false


func _albi_life(dt: float) -> void:
	if hp > 0.0 and _on_creep(albi_holder.position):
		hp = minf(float(P["albi"]["hp"]), hp + float(P["albi"]["creep_regen"]) * dt)
	hurt_flash = maxf(0.0, hurt_flash - dt)
	albi.modulate = Color(2.2, 0.8, 0.8) if hurt_flash > 0.0 else (Color(0.5, 0.5, 0.5, 0.6) if hp <= 0.0 else Color.WHITE)
	banner_t = maxf(0.0, banner_t - dt)
	banner.modulate.a = clampf(banner_t, 0.0, 1.0)


func _hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(14, 10)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	banner = Label.new()
	banner.position = Vector2(0, 120)
	banner.size = Vector2(1920, 60)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 34)
	banner.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	banner.add_theme_constant_override("outline_size", 8)
	banner.modulate.a = 0.0
	layer.add_child(banner)
	_say("Albi Must Eat: conquer the sewer outward from the heart")
	if OS.get_environment("MAP_WIN") != "":
		_win.call_deferred()


## 77.96 win state: every room conquered -> B1 cleared panel; Enter plays again.
var won := false
func _win() -> void:
	won = true
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 10)
	l.text = "B1 CLEARED!\nAlbi ate the whole sewer floor.\n\nRooms %d   Ants %d   Time %d:%02d\n\nEnter: play again" % [conquered.size(), ants.size(), int(t) / 60, int(t) % 60]
	layer.add_child(l)


func _say(msg: String) -> void:
	banner.text = msg
	banner_t = 2.5


func _update_hud() -> void:
	var tier_here := -1
	var gc := Vector2i(int(albi_holder.position.x / CW), int(albi_holder.position.y / CD))
	for room: Dictionary in M["rooms"]:
		var bb: Array = room["bbox"]
		if gc.x >= int(bb[0]) and gc.x <= int(bb[2]) and gc.y >= int(bb[1]) and gc.y <= int(bb[3]):
			tier_here = int(room["tier"])
	hud.text = "HP %d   Food %d   Meals out %d   Ants %d   Rooms %d/%d   %s   Zone %s\nWASD move  -  bite is automatic  -  E sprout (%d food)  -  R ant nursery (%d food, on creep)  -  N day/night  -  T tiers  -  G gates" % [
		int(hp), food, meals.size(), ants.size(), conquered.size(), M["rooms"].size() - 1, "Night" if is_night else "Day",
		"Tunnels" if tier_here < 0 else ("Heart" if tier_here == 0 else "Tier %d" % tier_here), int(P["sprout"]["cost"]), int(P["ants"]["nursery_cost"])]


func _water_lights() -> void:
	var cp := cam.position
	var best: Array = []
	for L: Dictionary in eng.lights:
		var ln: PointLight2D = L["node"]
		if L["type"] != "fire":
			continue
		best.append([ln.global_position.distance_squared_to(cp), ln])
	best.sort_custom(func(a, b): return a[0] < b[0])
	var pos: Array = []
	var col: Array = []
	for i in mini(4, best.size()):
		var ln2: PointLight2D = best[i][1]
		pos.append(Vector4(ln2.global_position.x, ln2.global_position.y + 18.0, 30.0, ln2.texture_scale * 128.0 * 1.1))
		col.append(Vector4(ln2.color.r, ln2.color.g, ln2.color.b, ln2.energy * 1.1))
	while pos.size() < 4:
		pos.append(Vector4.ZERO)
		col.append(Vector4.ZERO)
	water_mat.set_shader_parameter("light_count", mini(4, best.size()))
	water_mat.set_shader_parameter("light_pos", pos)
	water_mat.set_shader_parameter("light_col", col)


func _place_camera(snap: bool) -> void:
	var target := albi_holder.position + Vector2(0, -12)
	var ce := OS.get_environment("MAP_CAM")
	if ce != "":
		var parts := ce.split(",")
		target = Vector2(float(parts[0]), float(parts[1]))
	cam.position = target if snap else cam.position.lerp(target, 0.15)
	cam.position = cam.position.round()


func _capture() -> void:
	var at := int(OS.get_environment("MAP_SHOT_FRAME")) if OS.get_environment("MAP_SHOT_FRAME") != "" else 45
	if frames % 300 == 0 and OS.get_environment("MAP_ANTTEST") == "1":
		print("t=%.1f food=%d meals=%d ants=%s" % [t, food, meals.size(), str(ants.map(func(a): return a["state"]))])
	if frames % 300 == 0 and OS.get_environment("MAP_AUTOPLAY") == "1":
		print("t=%.1f hp=%d food=%d conquered=%d pos=%s" % [t, hp, food, conquered.size(), albi_holder.position])
	if shot != "" and frames == at:
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
