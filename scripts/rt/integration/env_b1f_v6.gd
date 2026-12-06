class_name EnvB1FV6
extends RefCounted
## B1F environment candidate v6 (catalog 77.12, 77.13, 77.19, 77.20), ported from ChatGPT's isolated review
## project (art/env_b1f_v6/reference/review_v6.gd.txt) into the game. Presentation only: nothing here
## reads or changes the simulation's rules.
##
## Everything is drawn on the 480 x 270 native grid; the caller sets a x4 transform (1920 x 1080 canvas =
## exact x2 of the 960 x 540 viewport). Layers, back to front:
##   floor plates + crack patch          draw_floor()    (below everything)
##   sunlight pools (B1F only), crack greens, optional surface roots, puddles, rubble, impact dust
##                                       draw_ground()   (below actors and bodies)
##   wall foliage (pinned roots)        draw_ivy()      (below actors, as in v6: ivy z 5 < actors z 10)
##   bottom border plate                 draw_foreground() (above actors)
##
## Sunlight: one ceiling beam filtered by a grate above the visible ceiling, with its pool at (85,108)-(162,132). Passing overhead
## shadows are decorative: they never change any gameplay value (there is none in this build).
## Reactions: one "major impact" at a time; ivy, puddles and rubble react after a distance delay
## (radius 150 native px, 260 px/s) and settle back into their idle motion. Water and dry rubble never overlap.

const ART: String = "res://art/env_b1f_v6/"
const IVY: Array = [Vector2(32, 25), Vector2(174, 12), Vector2(230, 19), Vector2(302, 17), Vector2(408, 23), Vector2(453, 16)]
const WALL_SPROUTS: Array = [Vector2(95, 61), Vector2(201, 68), Vector2(268, 66), Vector2(366, 59), Vector2(445, 70)]
const PUDDLE := Vector2(344, 112)
const ROCKS: Array = [Vector2(159, 111), Vector2(171, 116), Vector2(183, 110), Vector2(364, 216), Vector2(378, 222), Vector2(391, 216)]
const GREEN: Array = [Vector2(198, 174), Vector2(230, 201), Vector2(282, 173), Vector2(321, 236), Vector2(62, 111)]
const SUN_POOL_BOUNDS := Rect2i(85, 108, 78, 25)
const SHADOW_PASS_SECONDS := 0.24
# World-space sun rays move east and inward as they descend. UVs are measured
# against a 0.96 x 0.60 m opening. The overhead silhouette is sampled 0.16 m above it.
const SUN_RUN_PER_METER_DOWN := Vector2(0.48, 0.15)
const OPENING_SIZE_METERS := Vector2(0.96, 0.60)
const OCCLUDER_HEIGHT_ABOVE_OPENING := 0.16
const OCCLUDER_SHIFT_UV := SUN_RUN_PER_METER_DOWN * OCCLUDER_HEIGHT_ABOVE_OPENING / OPENING_SIZE_METERS
const REACT_RADIUS: float = 150.0
const REACT_SPEED: float = 260.0

var _water_edge := PackedVector2Array([
	Vector2(-29, 1), Vector2(-23, -3), Vector2(-13, -5), Vector2(-8, -8),
	Vector2(8, -8), Vector2(16, -6), Vector2(25, -5), Vector2(27, -2),
	Vector2(33, 1), Vector2(28, 5), Vector2(15, 6), Vector2(7, 9),
	Vector2(-8, 8), Vector2(-16, 6), Vector2(-26, 6),
])
var _overhead_silhouette := PackedVector2Array([
	Vector2(-0.57, 0.15), Vector2(-0.23, 0.04), Vector2(0.32, 0.04),
	Vector2(0.51, 0.19), Vector2(0.60, 0.54), Vector2(0.39, 0.82),
	Vector2(-0.26, 0.92), Vector2(-0.54, 0.76), Vector2(-0.62, 0.42),
])

var clock: float = 0.0
var hit_time: float = -10.0
var impact: Vector2 = Vector2(130, 170)
var surface_roots: bool = false
var tex: Dictionary = {}
var ivy_frames: Array = []


func _init() -> void:
	for n: String in ["00_architecture", "01_floor", "02_foreground"]:
		tex[n] = load(ART + "floors/b1/%s.png" % n)
	tex["patch"] = load(ART + "floor_patch.png")
	for i in 17:
		ivy_frames.append(load(ART + "ivy/%02d.png" % i))


func step(dt: float) -> void:
	clock += dt


func major_impact(at_native: Vector2) -> void:
	impact = at_native.round()
	hit_time = clock


func age_at(at: Vector2) -> float:
	if at.distance_to(impact) > REACT_RADIUS:
		return -1.0
	return clock - hit_time - at.distance_to(impact) / REACT_SPEED


## true while any reaction (ivy, puddle, rubble or dust) is still moving; false = everything at rest
func reacting() -> bool:
	return clock - hit_time < 0.85 + REACT_RADIUS / REACT_SPEED


func draw_floor(ci: CanvasItem) -> void:
	ci.draw_texture(tex["00_architecture"], Vector2.ZERO)
	ci.draw_texture(tex["01_floor"], Vector2.ZERO)
	ci.draw_texture(tex["patch"], Vector2(176, 136))


func draw_foreground(ci: CanvasItem) -> void:
	ci.draw_texture(tex["02_foreground"], Vector2.ZERO)


func draw_ivy(ci: CanvasItem) -> void:
	for i in IVY.size():
		var anchor: Vector2 = IVY[i]
		var age := age_at(anchor + Vector2(12, 24))
		var active := age >= 0.0 and age < 0.85
		var frame: Texture2D = ivy_frames[mini(16, int(age / 0.05))] if active else ivy_frames[0]
		var source_x := (i % 2) * 24
		var tint := Color(0.75, 0.83, 0.68) if i % 2 == 0 else Color(0.60, 0.73, 0.62)
		ci.draw_texture_rect_region(ivy_frames[0], Rect2(anchor, Vector2(24, 8)), Rect2(source_x, 0, 24, 8), tint)
		# Upper roots stay pinned. Movement grows toward the loose ends.
		for row in range(8, 48, 8):
			var flex := float(row - 4) / 44.0
			var sway := roundf(sin(clock * 1.30 + i * 0.94 - flex * 0.65) * flex * 1.7)
			var dest := anchor + Vector2(sway, row)
			ci.draw_texture_rect_region(frame, Rect2(dest, Vector2(24, 8)), Rect2(source_x, row, 24, 8), tint)
	for i in WALL_SPROUTS.size():
		var root_point: Vector2 = WALL_SPROUTS[i]
		var lean := roundf(sin(clock * 1.18 + i * 1.61))
		var tip := root_point + Vector2(lean, -9 - i % 3)
		ci.draw_line(root_point, tip, Color("405a3e"), 1.0)
		ci.draw_rect(Rect2(tip + Vector2(-2, -1), Vector2(3, 2)), Color("627b50"))
		ci.draw_rect(Rect2(tip + Vector2(1, 2), Vector2(4, 2)), Color("4c7047"))
		ci.draw_rect(Rect2(tip + Vector2(-4, 4), Vector2(4, 2)), Color("385d41"))

func draw_ground(ci: CanvasItem, sunlit: bool) -> void:
	if sunlit:
		_draw_ceiling_beam(ci, Vector2(70, -8), PackedVector2Array([Vector2(85, 108), Vector2(149, 108), Vector2(162, 132), Vector2(92, 132)]))

	for p: Vector2 in GREEN:
		ci.draw_line(p, p + Vector2(0, -3), Color("344f38"), 1)
		ci.draw_rect(Rect2(p + Vector2(-3, -3), Vector2(3, 2)), Color("537745"))
		ci.draw_rect(Rect2(p + Vector2(1, -4), Vector2(3, 2)), Color("729351"))
	if surface_roots:
		var paths: Array = [PackedVector2Array([Vector2(233, 169), Vector2(222, 173), Vector2(207, 173), Vector2(198, 174), Vector2(184, 182), Vector2(168, 184)]),
				PackedVector2Array([Vector2(247, 169), Vector2(260, 172), Vector2(273, 169), Vector2(282, 173), Vector2(304, 178)])]
		for path: PackedVector2Array in paths:
			ci.draw_polyline(path, Color("273b30"), 4, false)
			ci.draw_polyline(path, Color("827343"), 2, false)
			ci.draw_polyline(path, Color("ad9753"), 1, false)
		for p2: Vector2 in [Vector2(207, 173), Vector2(273, 169)]:
			ci.draw_rect(Rect2(p2 + Vector2(-2, -4), Vector2(4, 2)), Color("57794b"))
	_draw_puddle(ci)
	for i in ROCKS.size():
		var a2: float = age_at(ROCKS[i])
		var lift: float = 0.0
		if a2 >= 0 and a2 < 0.44:
			lift = sin(a2 / 0.44 * PI) * (3 + i % 3)
		var p3: Vector2 = ROCKS[i] - Vector2(0, round(lift))
		ci.draw_rect(Rect2(ROCKS[i] + Vector2(-2, 1), Vector2(5, 1)), Color("1b3033"))
		ci.draw_colored_polygon(PackedVector2Array([p3 + Vector2(-2, 0), p3 + Vector2(-1, -2), p3 + Vector2(2, -1), p3 + Vector2(3, 1), p3 + Vector2(0, 2)]), Color("526263"))
		ci.draw_line(p3 + Vector2(-1, -1), p3 + Vector2(1, -1), Color("819082"), 1)
	var age: float = clock - hit_time
	if age >= 0 and age < 0.65:
		for i in 12:
			var v: Vector2 = Vector2.from_angle(i * 2.399) * (12 + i % 7 * 3)
			v.y *= 0.45
			ci.draw_rect(Rect2((impact + v * age + Vector2(0, -age * 7)).floor(), Vector2.ONE), Color(0.65, 0.61, 0.45, (1 - age / 0.65) * 0.7))


## Albi's tight contact shadow and seam from v3/v6 (drawn under Albi).
func draw_albi_contact(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2(240, 166) * 4.0, 0, Vector2(4, 4 * 0.22))
	ci.draw_circle(Vector2.ZERO, 8, Color(0.035, 0.10, 0.11, 0.48))
	ci.draw_set_transform(Vector2.ZERO, 0, Vector2(4, 4))
	ci.draw_polyline(PackedVector2Array([Vector2(231, 168), Vector2(235, 167), Vector2(240, 167), Vector2(245, 168), Vector2(249, 167)]), Color(0.10, 0.21, 0.23, 0.7), 1)


func is_in_sun_pool(native: Vector2) -> bool:
	return Rect2(SUN_POOL_BOUNDS).has_point(native)


func _overhead_shadow(at: Vector2, center: float) -> bool:
	var p := at - OCCLUDER_SHIFT_UV - Vector2(center, 0.0)
	return Geometry2D.is_point_in_polygon(p, _overhead_silhouette)


func _draw_puddle(ci: CanvasItem) -> void:
	var rim := PackedVector2Array()
	var surface := PackedVector2Array()
	for point: Vector2 in _water_edge:
		rim.append(PUDDLE + point)
		surface.append(PUDDLE + point * 0.90)
	ci.draw_colored_polygon(rim, Color("132e36"))
	ci.draw_colored_polygon(surface, Color("234c56"))
	ci.draw_line(PUDDLE + Vector2(-16, -3), PUDDLE + Vector2(6, -3), Color("426b73"), 1.0)
	ci.draw_line(PUDDLE + Vector2(11, 3), PUDDLE + Vector2(21, 3), Color("2d5862"), 1.0)
	var age := age_at(PUDDLE)
	if age < 0.0 or age >= 0.9:
		return
	for ring in 2:
		var radius := age * 32.0 - ring * 8.0
		if radius <= 0.0:
			continue
		for sample in 52:
			var unit := Vector2.from_angle(sample * TAU / 52.0)
			var point := (unit * Vector2(radius, radius * 0.30)).round()
			if Geometry2D.is_point_in_polygon(point / 0.90, _water_edge):
				ci.draw_rect(Rect2(PUDDLE + point, Vector2.ONE), Color(0.50, 0.75, 0.77, (1.0 - age / 0.9) * 0.72))


func _draw_ceiling_beam(ci: CanvasItem, source: Vector2, patch: PackedVector2Array) -> void:
	var local := fposmod(clock, 10.0) - 2.0
	var crossing := local >= 0.0 and local < SHADOW_PASS_SECONDS
	var center := lerpf(-0.75, 1.75, local / SHADOW_PASS_SECONDS)
	var cover := 0.0
	if crossing:
		for sample in 15:
			if _overhead_shadow(Vector2((sample + 0.5) / 15.0, 0.45), center):
				cover += 1.0 / 15.0
	var strength := 1.0 - cover * 0.62
	# Render a feathered shaft from above the frame, with no visible fixture.
	var near_left := source + Vector2(-14, 0)
	var near_right := source + Vector2(18, 0)
	for band in 5:
		var inset := float(band) * 0.062
		var shaft := PackedVector2Array([
			near_left.lerp(near_right, inset), near_right.lerp(near_left, inset),
			patch[2].lerp(patch[3], inset), patch[3].lerp(patch[2], inset),
		])
		ci.draw_colored_polygon(shaft, Color(1.0, 0.86, 0.55, 0.028 * strength))
	var top := int(patch[0].y)
	var bottom := int(patch[3].y)
	for y in range(top, bottom + 1):
		var v := (y - top + 0.5) / (bottom - top + 1.0)
		var left := patch[0].lerp(patch[3], v).x
		var right := patch[1].lerp(patch[2], v).x
		for x in range(ceili(left), ceili(right)):
			var u := (x - left) / (right - left)
			if crossing and _overhead_shadow(Vector2(u, v), center):
				continue
			var edge := minf(minf(u, 1.0 - u) * 7.0, minf(v, 1.0 - v) * 5.0)
			# The unseen grate blocks direct light in the slats and crossbar.
			var slat := absf(fposmod(u * 6.0 + 0.5, 1.0) - 0.5)
			var bar_clear := smoothstep(0.075, 0.155, slat)
			var cross_clear := smoothstep(0.025, 0.065, absf(v - 0.52))
			var transmission := lerpf(0.10, 1.0, minf(bar_clear, cross_clear))
			var alpha := 0.32 * smoothstep(0.0, 1.0, edge) * transmission
			ci.draw_rect(Rect2(x, y, 1, 1), Color(1.0, 0.88, 0.57, alpha))
	for i in 7:
		var t := fposmod(i * 0.161 + clock * (0.035 + 0.004 * i), 1.0)
		var u := fposmod((i + 1) * 0.37, 0.76) + 0.12
		var p := near_left.lerp(near_right, u).lerp(patch[3].lerp(patch[2], u), t)
		ci.draw_rect(Rect2(p.floor(), Vector2.ONE), Color(1.0, 0.90, 0.66, 0.36 * strength))
