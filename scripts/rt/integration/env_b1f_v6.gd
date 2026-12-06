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
##   wall ivy (pinned top 8 rows)        draw_ivy()      (below actors, as in v6: ivy z 5 < actors z 10)
##   bottom border plate                 draw_foreground() (above actors)
##
## Sunlight: one overhead grate, with its pool at (85,108)-(162,132). Passing overhead
## shadows are decorative: they never change any gameplay value (there is none in this build).
## Reactions: one "major impact" at a time; ivy, puddles and rubble react after a distance delay
## (radius 150 native px, 260 px/s) and return exactly to rest. Water and dry rubble never overlap.

const ART: String = "res://art/env_b1f_v6/"
const IVY: Array = [Vector2(32, 25), Vector2(174, 12), Vector2(302, 17), Vector2(408, 23)]
const POOLS: Array = [Vector2(92, 198), Vector2(344, 112)]  # v6 oval puddles (pending: irregular puddles, 77.19)
const ROCKS: Array = [Vector2(159, 111), Vector2(171, 116), Vector2(183, 110), Vector2(364, 216), Vector2(378, 222), Vector2(391, 216)]
const GREEN: Array = [Vector2(198, 174), Vector2(230, 201), Vector2(282, 173), Vector2(321, 236), Vector2(62, 111)]
const SUN_POOL_BOUNDS := Rect2i(85, 108, 78, 25)
const SHADOW_PASS_SECONDS := 0.24
# World-space sun rays move east and inward as they descend. UVs are measured
# against a 0.96 x 0.60 m grate. The overhead silhouette is sampled 0.16 m above it.
const SUN_RUN_PER_METER_DOWN := Vector2(0.48, 0.15)
const GRATE_SIZE_METERS := Vector2(0.96, 0.60)
const OCCLUDER_HEIGHT_ABOVE_GRATE := 0.16
const OCCLUDER_SHIFT_UV := SUN_RUN_PER_METER_DOWN * OCCLUDER_HEIGHT_ABOVE_GRATE / GRATE_SIZE_METERS
const GRATE_PIXELS := Vector2i(36, 13)
const REACT_RADIUS: float = 150.0
const REACT_SPEED: float = 260.0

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
	var mod: Color = Color(0.65, 0.76, 0.67)
	for i in IVY.size():
		var a: float = age_at(IVY[i] + Vector2(12, 24))
		var fr: Texture2D = ivy_frames[mini(16, int(a / 0.05))] if a >= 0.0 and a < 0.85 else ivy_frames[0]
		# leaves (rows 8..47) react; the top 8 attachment rows always come from the resting frame
		ci.draw_texture_rect_region(fr, Rect2(IVY[i] + Vector2(0, 8), Vector2(24, 40)), Rect2((i % 2) * 24, 8, 24, 40), mod)
		ci.draw_texture_rect_region(ivy_frames[0], Rect2(IVY[i], Vector2(24, 8)), Rect2((i % 2) * 24, 0, 24, 8), mod)


func draw_ground(ci: CanvasItem, sunlit: bool) -> void:
	if sunlit:
		_draw_sun_grate(ci, Vector2(65, 3), PackedVector2Array([Vector2(85, 108), Vector2(149, 108), Vector2(162, 132), Vector2(92, 132)]))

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
	for pool: Vector2 in POOLS:
		for y in range(-7, 8):
			var width: int = int(22 * sqrt(maxf(0, 1 - pow(y / 8.0, 2))))
			ci.draw_rect(Rect2(pool + Vector2(-width, y), Vector2(width * 2 + 1, 1)), Color("153843"))
		ci.draw_line(pool + Vector2(-13, -5), pool + Vector2(8, -5), Color("3c6369"), 1)
		var a: float = age_at(pool)
		if a >= 0 and a < 0.9:
			for k in 2:
				var r: float = a * 26 - k * 7
				if r > 0 and r < 21:
					for j in 48:
						var q: Vector2 = Vector2(cos(j * TAU / 48) * r, sin(j * TAU / 48) * r * 0.32).round()
						if pow(q.x / 22, 2) + pow(q.y / 8, 2) <= 1:
							ci.draw_rect(Rect2(pool + q, Vector2.ONE), Color(0.43, 0.65, 0.67, (1 - a / 0.9) * 0.8))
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


func _grate_bar(uv: Vector2) -> bool:
	var slot := Vector2i(uv * Vector2(GRATE_PIXELS))
	return slot.x % 6 < 2 or slot.y == 6 or slot.y == 7


func _blocked_light(center: float) -> float:
	var open := 0
	var blocked := 0
	for row: int in GRATE_PIXELS.y:
		for column: int in GRATE_PIXELS.x:
			var uv := (Vector2(column, row) + Vector2(0.5, 0.5)) / Vector2(GRATE_PIXELS)
			if not _grate_bar(uv):
				open += 1
				if _overhead_shadow(uv, center):
					blocked += 1
	return float(blocked) / open

func _draw_sun_grate(ci: CanvasItem, source: Vector2, patch: PackedVector2Array) -> void:
	var local := fposmod(clock, 10.0) - 2.0
	var crossing := local >= 0.0 and local < SHADOW_PASS_SECONDS
	var center := lerpf(-0.75, 1.75, local / SHADOW_PASS_SECONDS)
	var cover := _blocked_light(center) if crossing else 0.0
	var beam: PackedVector2Array = PackedVector2Array([source + Vector2(3, 12), source + Vector2(33, 12), patch[2], patch[3]])
	ci.draw_colored_polygon(beam, Color(1.0, 0.88, 0.60, 0.15 * (1.0 - cover)))
	var ymin: int = int(patch[0].y)
	var ymax: int = int(patch[3].y)
	for y in range(ymin, ymax + 1):
		var v: float = float(y - ymin) / float(ymax - ymin)
		var left: Vector2 = patch[0].lerp(patch[3], v)
		var right: Vector2 = patch[1].lerp(patch[2], v)
		for x in range(ceili(left.x), ceili(right.x)):
			var u: float = (x - left.x) / (right.x - left.x)
			# Project the same opening samples onto the floor in the same order.
			var uv := Vector2(u, v)
			var barred := _grate_bar(uv)
			var shadow := crossing and _overhead_shadow(uv, center)
			var alpha := 0.045 if barred else 0.36
			if shadow:
				alpha = 0.0
			ci.draw_rect(Rect2(x, y, 1, 1), Color(1.0, 0.87, 0.57, alpha))
	ci.draw_rect(Rect2(source - Vector2(2, 2), Vector2(40, 18)), Color("263a3b"))
	ci.draw_rect(Rect2(source, Vector2(36, 13)), Color("bca671"))
	if crossing:
		for y in GRATE_PIXELS.y:
			for x in GRATE_PIXELS.x:
				if _overhead_shadow((Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(GRATE_PIXELS), center):
					ci.draw_rect(Rect2(source + Vector2(x, y), Vector2.ONE), Color("303e3a"))
	for i in 7:
		ci.draw_rect(Rect2(source + Vector2(i * 6, 0), Vector2(2, 13)), Color("4a5347"))
	ci.draw_rect(Rect2(source + Vector2(0, 6), Vector2(36, 2)), Color("606653"))
	ci.draw_line(source + Vector2(-2, -2), source + Vector2(38, -2), Color("94906a"), 1)
	for i in 5:
		var vv: float = fposmod(i * 0.19 + clock * 0.025, 1.0)
		var a: Vector2 = source + Vector2(9 + i * 4, 13)
		var b: Vector2 = patch[0].lerp(patch[1], 0.2 + i * 0.14)
		ci.draw_rect(Rect2(a.lerp(b, vv).floor(), Vector2.ONE), Color(1.0, 0.89, 0.64, 0.30 * (1 - cover)))
