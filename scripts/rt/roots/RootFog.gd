extends Node2D
class_name RootFog
## Native canvas overlay using visibility states supplied by gameplay.
## State bytes 0 = undiscovered, 1 = explored, 2 = visible. Visibility only opens known cells.

var fog_texture: ImageTexture
var mask_size := Vector2i(120,68)
var sample_size := 4
var demo_states := PackedByteArray()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_mask(size: Vector2i, states: PackedByteArray, pixels_per_sample: int = 4) -> bool:
	if size.x < 1 or size.y < 1 or states.size() != size.x * size.y or pixels_per_sample < 1:
		return false
	mask_size = size
	sample_size = pixels_per_sample
	fog_texture = ImageTexture.create_from_image(build_image(size, states))
	queue_redraw()
	return true

func build_image(size: Vector2i, states: PackedByteArray) -> Image:
	var overlay := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in range(size.y):
		for x in range(size.x):
			var state := int(states[y * size.x + x])
			var grass := posmod(int(hash(Vector2i(x / 2, y / 2))), 23)
			if state == 0:
				# Fully opaque interior hides all unsurveyed art, units, and connections.
				var edge := _near_other(size, states, x, y, 1, 1)
				var shade := Color("#0c191a") if grass < 18 else Color("#0f1e1e")
				if edge:
					shade = Color("#162222")
				overlay.set_pixel(x, y, shade)
			elif state == 1:
				var near_new := _near_other(size, states, x, y, 2, 1)
				var near_unknown := _by_unknown(size, states, x, y)
				var alpha := 0.84 if near_unknown else 0.67
				if near_new:
					alpha = 0.52
				overlay.set_pixel(x, y, Color(0.075, 0.13, 0.12, alpha))
			else:
				var near_shade := _by_unknown(size, states, x, y)
				overlay.set_pixel(x, y, Color(0.10, 0.16, 0.13, 0.26 if near_shade else 0.0))
	return overlay

func _near_other(size: Vector2i, states: PackedByteArray, x: int, y: int, minimum: int, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var sample := Vector2i(x + dx, y + dy)
			if sample.x >= 0 and sample.y >= 0 and sample.x < size.x and sample.y < size.y:
				if states[sample.y * size.x + sample.x] >= minimum:
					return true
	return false

func _by_unknown(size: Vector2i, states: PackedByteArray, x: int, y: int) -> bool:
	for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var point: Vector2i = Vector2i(x, y) + offset
		if point.x >= 0 and point.y >= 0 and point.x < size.x and point.y < size.y:
			if states[point.y * size.x + point.x] == 0:
				return true
	return false

func set_demo_mask() -> void:
	var size := Vector2i(120,68)
	demo_states.resize(size.x * size.y)
	for y in range(size.y):
		for x in range(size.x):
			var p := Vector2(x, y)
			var wave := sin(x * 0.43 + y * 0.61) * 0.053 + sin(y * 1.08 - x * 0.4) * 0.035
			var new_area := ((p - Vector2(55,39)) / Vector2(38,21)).length() + wave
			var old_area := ((p - Vector2(60,39)) / Vector2(50,27)).length() + wave
			demo_states[y * size.x + x] = 2 if new_area < 1.0 else 1 if old_area < 1.0 else 0
	set_mask(size, demo_states, 4)

func _draw() -> void:
	if fog_texture:
		draw_texture_rect(fog_texture, Rect2(Vector2.ZERO, Vector2(mask_size * sample_size)), false)
