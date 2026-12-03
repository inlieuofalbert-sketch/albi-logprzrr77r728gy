extends Node2D
## The 960x540 internal world for perspective_test.gd: a pointy-top hex board seen from 35 degrees.
## A flat pointy-top hexagon is 1.1547 times as tall as it is wide; squashing it vertically by
## sin(35 deg) = 0.574 gives a top face about 0.66 times as tall as it is wide (decision 78).
## Everything is placed on whole internal pixels.

const NONE := Vector2i(99, 99)
const TILE: float = 74.0  # top-face width in internal pixels
const SQUASH: float = 0.5736  # sin(35 degrees)
const SLAB: float = 9.0  # visible side thickness of a floor tile
const RADIUS: int = 3
const CENTER := Vector2(480, 268)
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
const PIPE := Vector2i(3, -1)
const PACK_PATH: Array[Vector2i] = [Vector2i(3, -1), Vector2i(2, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(-1, 2), Vector2i(-2, 2), Vector2i(-2, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -2), Vector2i(2, -2), Vector2i(3, -2)]
# [file, anchor x, anchor y]: the pixel in the sprite that sits on the hex centre
const SPRITES: Dictionary = {
	"albie": ["albie_pot_pre", 29, 46],
	"brute": ["unit_brute_pre", 20, 36],
	"rats": ["unit_rat_m_pre", 19, 26],
}

var tex: Dictionary = {}
# v3.2 sheets: name -> [frames, cell, anchor x, anchor y, fps]
const SHEETS: Dictionary = {
	"clone_sprout_idle_proto_v1_int": [4, 73, 36, 62, 6.0], "clone_sprout_hungry_proto_v1_int": [4, 73, 36, 62, 6.0],
	"clone_sprout_alarmed_proto_v1_int": [4, 73, 36, 62, 6.0], "clone_sprout_fed_proto_v1_int": [4, 73, 36, 62, 6.0],
	"pack_rat_s_proto_v1_int": [2, 68, 34, 59, 4.0], "pack_rat_m_proto_v1_int": [2, 68, 34, 59, 4.0], "pack_rat_l_proto_v1_int": [2, 65, 33, 56, 4.0],
	"pack_roach_s_proto_v1_int": [2, 68, 34, 58, 4.0], "pack_roach_m_proto_v1_int": [2, 68, 34, 58, 4.0], "pack_roach_l_proto_v1_int": [2, 65, 33, 56, 4.0],
	"plant_blank_proto_v1_int": [2, 44, 22, 38, 4.0], "plant_brute_proto_v1_int": [2, 67, 33, 57, 4.0],
	"plant_spitter_proto_v1_int": [2, 73, 36, 62, 4.0], "plant_vat_proto_v1_int": [2, 59, 30, 51, 4.0],
	"valve_wheel_proto_v1_int": [6, 40, 20, 21, 10.0],
}
# everything that stands on the board in this test: [sheet, hex]
const CAST: Array = [["clone_sprout_idle_proto_v1_int", Vector2i(0, 0)], ["plant_blank_proto_v1_int", Vector2i(1, 0)],
	["plant_brute_proto_v1_int", Vector2i(-1, 1)], ["plant_spitter_proto_v1_int", Vector2i(0, 1)], ["plant_vat_proto_v1_int", Vector2i(-1, 0)],
	["pack_rat_s_proto_v1_int", Vector2i(-3, 2)], ["pack_rat_l_proto_v1_int", Vector2i(-2, 3)], ["pack_roach_s_proto_v1_int", Vector2i(2, 1)],
	["pack_roach_m_proto_v1_int", Vector2i(1, 2)], ["pack_roach_l_proto_v1_int", Vector2i(-3, 0)]]
const MOODS: Array[String] = ["idle", "hungry", "alarmed", "fed"]
var sheets: Dictionary = {}
var mood_i: int = 0
var valve_opened: float = -9.0
var clone_strip: Texture2D  # queue 001 prototype: 4 frames of 73x73, anchor (37, 62), 6 fps
var tiles: Array[Texture2D] = []  # queue 004 test tiles: 74x58, top-face centre at (37, 24)
var use_tiles: bool = true
var grid: bool = true  # F7: logical hex outline over the tile art
var backdrop: Texture2D
var roots: Dictionary = {Vector2i(0, 0): true, Vector2i(-1, 1): true, Vector2i(1, 0): true}
var mouse := Vector2(-1, -1)
var hover: Vector2i = NONE
var sel: Vector2i = NONE
var debug: bool = false
var paused: bool = false
var clock: float = 0.0
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	for k: String in SPRITES:
		var path: String = "res://assets/render_test/%s.png" % SPRITES[k][0]
		if ResourceLoader.exists(path):
			tex[k] = load(path)
	for sn: String in SHEETS:
		var sp: String = "res://assets/hex/v3_2/%s.png" % sn
		if ResourceLoader.exists(sp):
			sheets[sn] = load(sp)
	if ResourceLoader.exists("res://assets/hex/v3/clone_sprout_idle_proto_v1_int.png"):
		clone_strip = load("res://assets/hex/v3/clone_sprout_idle_proto_v1_int.png")
	for t: String in ["a", "b"]:
		var tp: String = "res://assets/hex/v3_2/hex_floor_%s_test_v2_int.png" % t
		if ResourceLoader.exists(tp):
			tiles.append(load(tp))
	if ResourceLoader.exists("res://assets/render_test/backdrop_960.png"):
		backdrop = load("res://assets/render_test/backdrop_960.png")


func _process(delta: float) -> void:
	if not paused:
		clock += delta
	queue_redraw()


# ---------- geometry ----------

func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for q: int in range(-RADIUS, RADIUS + 1):
		for r: int in range(-RADIUS, RADIUS + 1):
			if absi(q + r) <= RADIUS:
				out.append(Vector2i(q, r))
	return out


func on_board(h: Vector2i) -> bool:
	return absi(h.x) <= RADIUS and absi(h.y) <= RADIUS and absi(h.x + h.y) <= RADIUS


func centre(h: Vector2i) -> Vector2:
	var r: float = TILE / sqrt(3.0)
	return (CENTER + Vector2(TILE * (h.x + h.y / 2.0), 1.5 * r * h.y * SQUASH)).round()


func corners(c: Vector2, inset: float = 0.0) -> PackedVector2Array:
	var r: float = TILE / sqrt(3.0) - inset
	var out := PackedVector2Array()
	for i: int in range(6):
		var a: float = deg_to_rad(-90.0 + 60.0 * i)
		out.append((c + Vector2(cos(a) * r, sin(a) * r * SQUASH)).round())
	return out


## Exact inverse of centre(): undo the squash, then the usual pointy-top axial rounding.
func pick(p: Vector2) -> Vector2i:
	var r: float = TILE / sqrt(3.0)
	var d: Vector2 = p - CENTER
	d.y /= SQUASH
	var q: float = (sqrt(3.0) / 3.0 * d.x - d.y / 3.0) / r
	var rr: float = (2.0 / 3.0 * d.y) / r
	var x: float = q
	var z: float = rr
	var y: float = -x - z
	var rx: float = roundf(x)
	var ry: float = roundf(y)
	var rz: float = roundf(z)
	var dx: float = absf(rx - x)
	var dy: float = absf(ry - y)
	var dz: float = absf(rz - z)
	if dx > dy and dx > dz:
		rx = -ry - rz
	elif dy <= dz:
		rz = -rx - ry
	var h := Vector2i(int(rx), int(rz))
	return h if on_board(h) else NONE


func face_ratio() -> float:
	var pts: PackedVector2Array = corners(Vector2.ZERO)
	return (pts[3].y - pts[0].y) / (pts[1].x - pts[5].x)


# ---------- input ----------

func set_mouse(p: Vector2) -> void:
	mouse = p
	hover = pick(p)


func click() -> void:
	if hover == NONE:
		sel = NONE
		return
	sel = hover
	if hover == Vector2i.ZERO:
		mood_i = (mood_i + 1) % MOODS.size()  # click Albie to cycle his four faces
		return
	if hover == PIPE:
		valve_opened = clock  # one full turn, then still
		return
	if roots.has(hover):
		roots.erase(hover)
	else:
		for d: Vector2i in DIRS:
			if roots.has(hover + d):
				roots[hover] = true
				break


func selected_name() -> String:
	if sel == NONE:
		return "nothing"
	if sel == Vector2i.ZERO:
		return "Albie in the Leyline Pot %s" % str(sel)
	if sel == Vector2i(-1, 1):
		return "offspring (brute) %s" % str(sel)
	if sel == PIPE:
		return "pipe %s" % str(sel)
	if sel == _pack_hex():
		return "rat pack %s" % str(sel)
	return ("root " if roots.has(sel) else "floor ") + str(sel)


# ---------- the moving pack ----------

func _pack_t() -> float:
	return fmod(clock / 0.9, float(PACK_PATH.size()))


func _pack_hex() -> Vector2i:
	return PACK_PATH[int(_pack_t())]


func _pack_pos() -> Vector2:
	var t: float = _pack_t()
	var i: int = int(t)
	var a: Vector2 = centre(PACK_PATH[i])
	var b: Vector2 = centre(PACK_PATH[(i + 1) % PACK_PATH.size()])
	var f: float = clampf((t - i - 0.55) / 0.45, 0.0, 1.0)  # wait, then hop
	return a.lerp(b, f).round() - Vector2(0, roundf(sin(f * PI) * 4.0))


# ---------- drawing ----------

func _draw() -> void:
	if backdrop != null:
		draw_texture(backdrop, Vector2.ZERO, Color(0.8, 0.85, 0.85))
	else:
		draw_rect(Rect2(0, 0, 960, 540), Color(0.07, 0.09, 0.09))
	var order: Array[Vector2i] = cells()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x))
	# floor: sides first (back to front), then the top face
	for h: Vector2i in order:
		var c: Vector2 = centre(h)
		if use_tiles and not tiles.is_empty():
			draw_texture(tiles[posmod(h.x * 7 + h.y * 13, tiles.size())], c - Vector2(37, 24))
			if h == PIPE:
				_pipe(c)
			continue
		var top: PackedVector2Array = corners(c)
		var drop := Vector2(0, SLAB)
		draw_colored_polygon(PackedVector2Array([top[1], top[2], top[2] + drop, top[1] + drop]), Color(0.16, 0.19, 0.2))
		draw_colored_polygon(PackedVector2Array([top[2], top[3], top[3] + drop, top[2] + drop]), Color(0.1, 0.12, 0.13))
		draw_colored_polygon(PackedVector2Array([top[3], top[4], top[4] + drop, top[3] + drop]), Color(0.13, 0.15, 0.16))
		var shade: float = 0.03 * float(posmod(h.x * 7 + h.y * 13, 3))
		draw_colored_polygon(top, Color(0.27 + shade, 0.31 + shade, 0.3 + shade))
		var rim: PackedVector2Array = top.duplicate()
		rim.append(top[0])
		draw_polyline(rim, Color(0.08, 0.1, 0.1), 1.0)
		if h == PIPE:
			_pipe(c)
	# with the tile art on, the logical grid is drawn over it (decision 66's hex overlay):
	# the test tiles tile seamlessly, so without this the hexes cannot be told apart
	if use_tiles and grid and not tiles.is_empty():
		for h4: Vector2i in order:
			var g: PackedVector2Array = corners(centre(h4))
			g.append(g[0])
			draw_polyline(g, Color(0.03, 0.05, 0.04, 0.55), 1.0)
	# roots
	for h2: Vector2i in roots:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]:
			if roots.has(h2 + d):
				draw_line(centre(h2), centre(h2 + d), Color(0.35, 0.62, 0.22), 3.0)
	for h3: Vector2i in roots:
		draw_colored_polygon(corners(centre(h3), 5.0), Color(0.3, 0.75, 0.25, 0.25))
		draw_circle(centre(h3), 3.0, Color(0.45, 0.8, 0.3))
	# hover and selection
	if hover != NONE:
		_outline(centre(hover), Color(1, 1, 1, 0.9))
	if sel != NONE:
		_outline(centre(sel), Color(1.0, 0.85, 0.3))
	# standing things, sorted by their foot
	var stand: Array = []
	if sheets.is_empty():
		stand = [["albie", centre(Vector2i.ZERO)], ["brute", centre(Vector2i(-1, 1))], ["rats", _pack_pos()]]
	else:
		for c2: Array in CAST:
			var nm: String = c2[0]
			if nm.begins_with("clone_"):
				nm = "clone_sprout_%s_proto_v1_int" % MOODS[mood_i]
			stand.append([nm, centre(c2[1])])
		stand.append(["pack_rat_m_proto_v1_int", _pack_pos()])
	stand.sort_custom(func(a: Array, b: Array) -> bool:
		return (a[1] as Vector2).y < (b[1] as Vector2).y)
	for s: Array in stand:
		_stand(String(s[0]), s[1])
	draw_string(font, Vector2(8, 532), "35 deg pointy-top, top face %.2f h/w, internal 960x540" % face_ratio(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.9, 0.85))


func _outline(c: Vector2, col: Color) -> void:
	var pts: PackedVector2Array = corners(c, 1.0)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.0)


func _pipe(c: Vector2) -> void:
	# an open pipe mouth in the floor and a brass valve wheel beside it
	draw_set_transform(c, 0.0, Vector2(1.0, SQUASH))
	draw_circle(Vector2.ZERO, 15.0, Color(0.05, 0.05, 0.05))
	draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 24, Color(0.45, 0.35, 0.22), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var age: float = clock - valve_opened
	var fr: int = int(age / 0.1) if age >= 0.0 and age < 0.6 else 0
	if not _sheet("valve_wheel_proto_v1_int", c + Vector2(22, -4), fr):
		draw_arc(c + Vector2(18, -6), 6.0, 0.0, TAU, 16, Color(0.8, 0.62, 0.3), 2.0)


func _sheet(nm: String, foot: Vector2, frame: int = -1) -> bool:
	if not sheets.has(nm):
		return false
	var sp: Array = SHEETS[nm]
	var cell: float = float(sp[1])
	var f: int = frame if frame >= 0 else int(clock * float(sp[4])) % int(sp[0])
	var at: Vector2 = (foot - Vector2(float(sp[2]), float(sp[3]))).round()
	draw_texture_rect_region(sheets[nm], Rect2(at, Vector2(cell, cell)), Rect2(f * cell, 0, cell, cell))
	if debug:
		draw_rect(Rect2(at, Vector2(cell, cell)), Color(1, 0, 1, 0.8), false, 1.0)
		draw_line(foot - Vector2(3, 0), foot + Vector2(3, 0), Color(1, 1, 0), 1.0)
		draw_line(foot - Vector2(0, 3), foot + Vector2(0, 3), Color(1, 1, 0), 1.0)
	return true


func _stand(kind: String, foot: Vector2) -> void:
	draw_set_transform(foot, 0.0, Vector2(1.0, SQUASH))
	draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _sheet(kind, foot):
		return
	if kind == "albie" and clone_strip != null:
		var frame: int = int(clock * 6.0) % 4
		var at2: Vector2 = (foot - Vector2(37, 62)).round()
		draw_texture_rect_region(clone_strip, Rect2(at2, Vector2(73, 73)), Rect2(frame * 73, 0, 73, 73))
		if debug:
			draw_rect(Rect2(at2, Vector2(73, 73)), Color(1, 0, 1, 0.8), false, 1.0)
			draw_line(foot - Vector2(3, 0), foot + Vector2(3, 0), Color(1, 1, 0), 1.0)
		return
	if not tex.has(kind):
		draw_rect(Rect2(foot - Vector2(8, 24), Vector2(16, 24)), Color(0.5, 0.8, 0.4))
		return
	var t: Texture2D = tex[kind]
	var anchor := Vector2(SPRITES[kind][1], SPRITES[kind][2])
	var at: Vector2 = (foot - anchor).round()
	draw_texture(t, at)
	if debug:
		draw_rect(Rect2(at, t.get_size()), Color(1, 0, 1, 0.8), false, 1.0)
		draw_line(foot - Vector2(3, 0), foot + Vector2(3, 0), Color(1, 1, 0), 1.0)
		draw_line(foot - Vector2(0, 3), foot + Vector2(0, 3), Color(1, 1, 0), 1.0)
