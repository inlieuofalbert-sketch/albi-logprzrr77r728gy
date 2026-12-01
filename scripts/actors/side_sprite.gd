class_name SideSprite
extends RefCounted
## Side-view (beat 'em up) sprites from a horizontal strip PNG: N equal frames,
## art faces RIGHT, bottom of the frame = feet. Drawn 1 art pixel = 1 screen pixel
## at 1080p on plate screens (same scale as Will). Flip with `flip_h` to face left.

const METRES_PER_PIXEL: float = 17.5 / 1080.0


## The strip's texture: creatures and buds get look B's dark outline baked in
## (data/look.json); effects (sparks, bursts) stay as drawn.
static func strip_texture(strip_path: String, frame_count: int) -> Texture2D:
	var tex: Texture2D = Art.texture(strip_path)
	if tex == null or frame_count <= 0 or not Look.outline_on() or strip_path.contains("/sprites/fx/"):
		return tex
	var cell := Vector2i(tex.get_width() / frame_count, tex.get_height())
	var outlined: Texture2D = Art.outlined_texture(strip_path, cell)
	return outlined if outlined != null else tex


## Returns null if the strip is missing (callers keep their placeholder).
static func make(strip_path: String, frame_count: int, fps: float = 8.0, anim: StringName = &"default") -> AnimatedSprite3D:
	var tex: Texture2D = strip_texture(strip_path, frame_count)
	if tex == null or frame_count <= 0:
		return null
	var fw: float = float(tex.get_width()) / float(frame_count)
	var fh: float = float(tex.get_height())
	var frames := SpriteFrames.new()
	if anim != &"default":
		frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, true)
	for i: int in frame_count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * fw, 0.0, fw, fh)
		frames.add_frame(anim, atlas)
	var s := AnimatedSprite3D.new()
	s.sprite_frames = frames
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.pixel_size = METRES_PER_PIXEL
	s.centered = true
	s.offset = Vector2(0.0, fh * 0.5)   # feet at the node's origin
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.layers = 2
	s.frame = randi() % frame_count     # so a pack doesn't move in lockstep
	s.play(anim)
	return s


## Face the way `velocity_x` points (keeps the last facing when nearly still).
static func face(s: AnimatedSprite3D, velocity_x: float) -> void:
	if s == null:
		return
	if velocity_x > 0.05:
		s.flip_h = false
	elif velocity_x < -0.05:
		s.flip_h = true


## Strip with several clips: `clips` = {anim: {"frames": [indices], "fps": f, "loop": bool}}.
## Plays `first` (or the first clip). Returns null if the strip is missing.
static func make_clips(strip_path: String, frame_count: int, clips: Dictionary, first: StringName = &"") -> AnimatedSprite3D:
	var s: AnimatedSprite3D = make(strip_path, frame_count)
	if s == null:
		return null
	var tex: Texture2D = strip_texture(strip_path, frame_count)
	var fw: float = float(tex.get_width()) / float(frame_count)
	var fh: float = float(tex.get_height())
	var frames := SpriteFrames.new()
	for anim: String in clips:
		var c: Dictionary = clips[anim]
		var name := StringName(anim)
		if not frames.has_animation(name):
			frames.add_animation(name)
		frames.set_animation_speed(name, float(c.get("fps", 6.0)))
		frames.set_animation_loop(name, bool(c.get("loop", true)))
		for i: int in c["frames"]:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(int(i) * fw, 0.0, fw, fh)
			frames.add_frame(name, atlas)
	s.sprite_frames = frames
	s.play(first if first != &"" else StringName(clips.keys()[0]))
	return s
