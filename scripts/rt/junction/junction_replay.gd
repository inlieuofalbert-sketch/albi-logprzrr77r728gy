extends Node2D
## Standalone replay of the approved central sewer junction feed (v1). No gameplay.
## Background, four native tracks on one shared clock, foreground stone lips, replay controls and an
## optional editor anchor overlay. The 960 x 540 art viewport is drawn at exactly x2 into the
## project's 1920 x 1080 canvas (x4 native pixels at 1080p).
##
## Keys: Space play/replay, Left/Right step a frame, P pause, A anchors, G grip-fix on/off,
## C close-up, S slow (0.25x).

const J: String = "res://assets/rt/junction_v1/"
const ANCHOR: Vector2 = Vector2(480, 332)

var stage: Node2D
var clip: JunctionFeedClip
var overlay: Node2D
var playing: bool = false
var t_ms: float = 0.0
var slow: bool = false
var closeup: bool = false
var show_anchors: bool = false
var placement: Dictionary = {}
var ui: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	placement = JSON.parse_string(FileAccess.get_file_as_string(J + "placement.json"))
	stage = Node2D.new()
	stage.name = "Stage960"
	add_child(stage)
	_sprite(stage, J + "junction_background_480.png", "background")
	clip = JunctionFeedClip.new()
	clip.name = "FeedClip"
	clip.position = ANCHOR
	stage.add_child(clip)
	_sprite(stage, J + "socket_foreground_480.png", "socket_foreground")
	overlay = Node2D.new()
	overlay.name = "AnchorOverlay"
	overlay.draw.connect(_draw_anchors)
	stage.add_child(overlay)
	_build_ui()
	_apply_view()
	if "--replay-autoplay" in OS.get_cmdline_user_args() or OS.has_environment("JUNCTION_AUTOPLAY"):
		replay()


func _sprite(parent: Node, path: String, nm: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = nm
	s.texture = load(path)
	s.centered = false
	s.scale = Vector2(2, 2)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(s)
	return s


func _apply_view() -> void:
	# x2 for the full arena; x8 close-up (exact x4 native at 960) centred on Albi. Integer scales only.
	if closeup:
		stage.scale = Vector2(4, 4)
		stage.position = Vector2(960, 560) - ANCHOR * 4.0
	else:
		stage.scale = Vector2(2, 2)
		stage.position = Vector2.ZERO
	overlay.queue_redraw()


func replay() -> void:
	t_ms = 0.0
	playing = true
	clip.set_time_ms(0.0)


func _process(delta: float) -> void:
	if playing:
		t_ms += delta * 1000.0 * (0.25 if slow else 1.0)
		if t_ms >= 1600.0:
			playing = false
			clip.show_idle()  # exact idle after the last frame
		else:
			clip.set_time_ms(t_ms)
	_refresh_ui()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_SPACE:
			replay()
		KEY_P:
			playing = not playing
		KEY_RIGHT:
			playing = false
			clip.set_frame((clip.frame + 1) % 96 if clip.frame >= 0 else 0)
		KEY_LEFT:
			playing = false
			clip.set_frame((clip.frame - 1 + 96) % 96 if clip.frame >= 0 else 95)
		KEY_A:
			show_anchors = not show_anchors
			overlay.queue_redraw()
		KEY_G:
			clip.use_prey_variant("" if clip.prey_variant != "" else "gripfix_v1")
		KEY_C:
			closeup = not closeup
			_apply_view()
		KEY_S:
			slow = not slow


func _draw_anchors() -> void:
	if not show_anchors:
		return
	var mk := func(p: Vector2, col: Color, label: String) -> void:
		overlay.draw_line(p - Vector2(6, 0), p + Vector2(6, 0), col, 1.0)
		overlay.draw_line(p - Vector2(0, 6), p + Vector2(0, 6), col, 1.0)
		overlay.draw_string(ThemeDB.fallback_font, p + Vector2(5, -4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
	mk.call(Vector2(placement["albi_anchor"][0], placement["albi_anchor"][1]), Color(1, 0.9, 0.2), "albi")
	for i: int in placement["root_sockets"].size():
		var s: Array = placement["root_sockets"][i]
		mk.call(Vector2(s[0], s[1]), Color(0.4, 1, 0.5), "socket %d" % i)
	for sp: Array in placement["enemy_spawns"]:
		mk.call(Vector2(sp[0], sp[1]), Color(1, 0.4, 0.4), "entrance")
	mk.call(Vector2(placement["mouth_delivery"][0], placement["mouth_delivery"][1]), Color(0.6, 0.8, 1), "mouth (staging)")
	var r: Array = placement["feeding_clear_area"]
	overlay.draw_rect(Rect2(r[0], r[1], r[2], r[3]), Color(1, 1, 1, 0.5), false, 1.0)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := HBoxContainer.new()
	box.position = Vector2(16, 1020)
	box.add_theme_constant_override("separation", 8)
	layer.add_child(box)
	for spec: Array in [["replay", "Replay (Space)", replay], ["pause", "Pause (P)", func() -> void: playing = not playing],
			["prev", "< Frame", func() -> void: _unhandled_input(_key(KEY_LEFT))], ["next", "Frame >", func() -> void: _unhandled_input(_key(KEY_RIGHT))],
			["slow", "Slow 0.25x (S)", func() -> void: slow = not slow], ["grip", "Grip fix (G)", func() -> void: _unhandled_input(_key(KEY_G))],
			["close", "Close-up (C)", func() -> void: closeup = not closeup; _apply_view()],
			["anchors", "Anchors (A)", func() -> void: _unhandled_input(_key(KEY_A))]]:
		var b := Button.new()
		b.text = spec[1]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(spec[2])
		box.add_child(b)
		ui[spec[0]] = b
	var l := Label.new()
	l.position = Vector2(16, 16)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	layer.add_child(l)
	ui["label"] = l


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	return e


func _refresh_ui() -> void:
	var f: int = clip.frame
	ui["label"].text = "Junction feed v1 replay   frame %s   %s   prey: %s   %s%s" % [
			("idle" if f < 0 else "%02d / 95  (%.1f ms)" % [f, f * 1000.0 / 60.0]), ("SWALLOW FRAME" if f == 55 else ""),
			("grip fix v1" if clip.prey_variant != "" else "approved baseline"), ("0.25x" if slow else "1x"), ("  close-up" if closeup else "")]
