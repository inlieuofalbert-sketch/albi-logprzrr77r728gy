class_name JunctionFeedClip
extends Node2D
## Central sewer junction feed, v1 (approved baseline art, Dec 4 2026). Four native tracks
## (rear root, prey, front root, Albi body) from the kit's *_native.tres SpriteFrames, all driven
## by ONE shared clock: set_time_ms() / set_frame() pick a single frame index that every track uses,
## so the tracks can never drift. Nothing here touches the game simulation or awards anything.
##
## Placement contract (handoff): centered AnimatedSprite2D nodes at Albi's viewport anchor (480,332),
## offset (-21,-10) native px, scale 2. This node is positioned at the anchor by its parent, in
## 960 x 540 viewport space. Draw order inside: rear, prey, front, body.

const KIT: String = "res://assets/rt/junction_v1/feed_v1/"
const FPS: float = 60.0
const FRAMES: int = 96
const SWALLOW_FRAME: int = 55  # proposed visual swallow (916.667 ms)
const IDLE_FRAME: int = 0  # body track frame 0 is Albi's idle; root and prey are hidden at idle
const TRACKS: Array[String] = ["rear", "prey", "front", "body"]

var tracks: Dictionary = {}  # name -> AnimatedSprite2D
var frame: int = -1  # -1 = idle (body idle frame, root/prey hidden)
var prey_variant: String = ""
var manifest: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	manifest = JSON.parse_string(FileAccess.get_file_as_string(KIT + "manifest.json"))
	for n: String in TRACKS:
		var s := AnimatedSprite2D.new()
		s.name = n
		s.centered = true
		s.offset = Vector2(-21, -10)
		s.scale = Vector2(2, 2)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.sprite_frames = load(KIT + n + "_native.tres")
		s.animation = &"feed"
		s.speed_scale = 0.0  # never self-advance: the shared clock sets every frame
		add_child(s)
		tracks[n] = s
	use_prey_variant("gripfix_v1")
	show_idle()


## "" = approved baseline prey track, "gripfix_v1" = isolated grip-drift correction copy.
func use_prey_variant(v: String) -> void:
	prey_variant = v
	var path: String = KIT + ("prey_native.tres" if v == "" else "prey_native_%s.tres" % v)
	tracks["prey"].sprite_frames = load(path)
	tracks["prey"].animation = &"feed"
	if frame >= 0:
		set_frame(frame)


## The one clock. Every track shows exactly this frame.
func set_frame(i: int) -> void:
	frame = clampi(i, 0, FRAMES - 1)
	var data: Dictionary = manifest["frame_data"][frame]
	for n: String in TRACKS:
		var s: AnimatedSprite2D = tracks[n]
		s.frame = frame
		s.visible = true
	tracks["prey"].visible = bool(data["prey_visible"])


func set_time_ms(ms: float) -> void:
	set_frame(int(floor(ms * FPS / 1000.0 + 0.0001)))


## Exact idle: Albi's idle body frame at his anchor, root and prey layers hidden and reset.
func show_idle() -> void:
	frame = -1
	for n: String in TRACKS:
		tracks[n].frame = IDLE_FRAME
	tracks["rear"].visible = false
	tracks["prey"].visible = false
	tracks["front"].visible = false
	tracks["body"].visible = true


func is_idle() -> bool:
	return frame < 0


## Frame index each track is showing (for sync checks).
func track_frames() -> Dictionary:
	var out: Dictionary = {}
	for n: String in TRACKS:
		out[n] = tracks[n].frame
	return out
