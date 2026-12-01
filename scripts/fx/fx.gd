class_name Fx
extends RefCounted
## Combat effects in the concept-art style:
##   - floating damage numbers ("-14", red, outlined, like the concept)
##   - one-shot sprite effects from assets/sprites/fx/<name>.png (6-frame strips:
##     hit_spark, spell_burst, seed, leaf_heal), drawn 1:1 like every sprite.
## Effects are fire-and-forget: they free themselves.

const FX_DIR: String = "res://assets/sprites/fx/"
const FX_FRAMES: int = 6

const DAMAGE_COLOR := Color(1.0, 0.32, 0.28)
const PLANT_DAMAGE_COLOR := Color(1.0, 0.62, 0.25)
const HEAL_COLOR := Color(0.45, 1.0, 0.5)


static func _root(tree: SceneTree) -> Node:
	return tree.current_scene if tree.current_scene != null else tree.root


## Floating number that rises and fades. `text` overrides the "-N" default.
static func damage_number(tree: SceneTree, pos: Vector3, amount: float, color: Color = DAMAGE_COLOR, text: String = "") -> void:
	if tree == null:
		return
	var l := Label3D.new()
	l.text = text if text != "" else "-%d" % maxi(1, roundi(amount))
	l.font = HudKit.font()
	l.font_size = 30
	l.outline_size = 9
	l.modulate = color
	l.outline_modulate = Color(0.12, 0.04, 0.03)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.pixel_size = SideSprite.METRES_PER_PIXEL
	_root(tree).add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.25, 0.25), 0.0, 0.0)
	var t: Tween = l.create_tween().set_parallel(true)
	t.tween_property(l, "global_position:y", l.global_position.y + 0.9, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	t.chain().tween_callback(l.queue_free)


## Plays a one-shot effect strip at `pos` (feet of the effect at pos). Returns the
## sprite, or null if the art is missing (callers may keep a placeholder).
static func play(tree: SceneTree, fx_name: String, pos: Vector3, fps: float = 16.0, flip: bool = false) -> AnimatedSprite3D:
	if tree == null:
		return null
	var s: AnimatedSprite3D = SideSprite.make(FX_DIR + fx_name + ".png", FX_FRAMES, fps)
	if s == null:
		return null
	s.sprite_frames.set_animation_loop(&"default", false)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED   # soft glow edges
	s.frame = 0
	s.flip_h = flip
	s.centered = true
	s.offset = Vector2.ZERO          # effects are centred on `pos`
	s.render_priority = 5
	s.no_depth_test = true
	_root(tree).add_child(s)
	s.global_position = pos
	s.play(&"default")
	s.animation_finished.connect(s.queue_free)
	return s


## A looping effect that flies from `from` to `to`, then calls `on_hit`.
## Falls back to calling `on_hit` after the same delay if the art is missing.
static func projectile(tree: SceneTree, fx_name: String, from: Vector3, to: Vector3, speed: float, on_hit: Callable) -> void:
	var s: AnimatedSprite3D = SideSprite.make(FX_DIR + fx_name + ".png", FX_FRAMES, 14.0)
	var time: float = from.distance_to(to) / maxf(speed, 0.1)
	if s == null:
		tree.create_timer(time).timeout.connect(on_hit)
		return
	s.centered = true
	s.offset = Vector2.ZERO
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.no_depth_test = true
	s.render_priority = 5
	s.scale = Vector3.ONE * 1.6
	s.flip_h = to.x < from.x
	_root(tree).add_child(s)
	s.global_position = from
	var t: Tween = s.create_tween()
	t.tween_property(s, "global_position", to, time)
	t.tween_callback(func() -> void:
		on_hit.call()
		s.queue_free())
