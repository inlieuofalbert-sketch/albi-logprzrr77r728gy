extends Node2D
## Static tile art with independent continuous emission and halo pulses.

const ART = preload("res://Plants.png")
const EMISSION = preload("res://Emission.png")
const HALO = preload("res://Halo.png")
const PERIOD = 6.0
const CELL = Vector2(256, 192)

var plants: Array[Sprite2D] = []
var glows: Array[Sprite2D] = []
var halos: Array[Sprite2D] = []
var elapsed := 0.0

func _ready() -> void:
    for row in range(2):
        for col in range(4):
            var cell := Rect2(Vector2(64 + 320 * col, 64 + 256 * row), CELL)
            var at := Vector2(23 + 154 * col, 66 + 180 * row)
            halos.append(_add_sprite(HALO, cell, at, CanvasItem.TEXTURE_FILTER_LINEAR, 0))
            plants.append(_add_sprite(ART, cell, at, CanvasItem.TEXTURE_FILTER_NEAREST, 1))
            glows.append(_add_sprite(EMISSION, cell, at, CanvasItem.TEXTURE_FILTER_NEAREST, 2))
    set_glow_time(0.0)

func _process(delta: float) -> void:
    set_glow_time(elapsed + delta)

func set_glow_time(seconds: float) -> void:
    elapsed = fposmod(seconds, PERIOD)
    for i in range(glows.size()):
        var pulse := (1.0 - cos(TAU * elapsed / PERIOD + i * 0.63)) * 0.5
        glows[i].self_modulate.a = lerpf(0.14, 0.48, pulse)
        halos[i].self_modulate.a = lerpf(0.19, 0.48, pulse)

func _add_sprite(texture: Texture2D, cell: Rect2, at: Vector2, filter_mode: TextureFilter, layer: int) -> Sprite2D:
    var sprite := Sprite2D.new()
    sprite.texture = texture
    sprite.texture_filter = filter_mode
    sprite.region_enabled = true
    sprite.region_filter_clip_enabled = true
    sprite.region_rect = cell
    sprite.centered = false
    sprite.position = at
    sprite.scale = Vector2(0.5, 0.5)
    sprite.z_index = layer
    add_child(sprite)
    return sprite
