class_name ThreatAlerts
extends CanvasLayer
## "Bud under attack" warnings (playtest problem 33). When a bud or Creep Bloom
## that's off-screen gets hit, a red arrow flashes at that edge of the screen and
## the feed says what and where (once every few seconds per thing).
## Created by Albie in Albie mode; other code calls ThreatAlerts.report().

const COOLDOWN_MS: int = 8000    ## one warning per bud / bloom per 8 s
const ARROW_SECONDS: float = 1.6

static var _instance: ThreatAlerts = null

var _last: Dictionary = {}       # key -> ticks (ms) of the last warning
var _left: Label
var _right: Label
var _left_t: float = 0.0
var _right_t: float = 0.0


## Something of Albie's at `pos` was hit. `key` identifies it (for throttling),
## `what` is its name ("Acid Vat", "Creep Bloom").
static func report(pos: Vector3, key: String, what: String) -> void:
	if _instance == null or not is_instance_valid(_instance):
		return
	_instance._report(pos, key, what)


func _enter_tree() -> void:
	_instance = self


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _ready() -> void:
	layer = 6
	var root: Control = HudKit.root(self)
	_left = _make_arrow(root, "◀ !", true)
	_right = _make_arrow(root, "! ▶", false)


func _process(delta: float) -> void:
	_left_t = maxf(0.0, _left_t - delta)
	_right_t = maxf(0.0, _right_t - delta)
	# Pulse while showing.
	var pulse: float = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 120.0))
	_left.modulate.a = pulse * clampf(_left_t / 0.4, 0.0, 1.0)
	_right.modulate.a = pulse * clampf(_right_t / 0.4, 0.0, 1.0)


func _report(pos: Vector3, key: String, what: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(pos):
		return
	var rect: Rect2 = get_viewport().get_visible_rect()
	var sp: Vector2 = cam.unproject_position(pos)
	if rect.grow(-40.0).has_point(sp):
		return   # on screen: the player can see it
	var west: bool = sp.x < rect.size.x * 0.5
	if west:
		_left_t = ARROW_SECONDS
	else:
		_right_t = ARROW_SECONDS
	var now: int = Time.get_ticks_msec()
	if now - int(_last.get(key, -COOLDOWN_MS)) < COOLDOWN_MS:
		return
	_last[key] = now
	GardenNetwork.log_event("Your %s is under attack (%s)!" % [what, "west" if west else "east"], Color(1.0, 0.45, 0.4))


func _make_arrow(root: Control, text: String, left_side: bool) -> Label:
	var l: Label = HudKit.label(text, 46, Color(1.0, 0.35, 0.3))
	root.add_child(l)
	l.anchor_top = 0.5
	l.anchor_bottom = 0.5
	l.offset_top = -40
	l.offset_bottom = 40
	if left_side:
		l.anchor_left = 0.0
		l.anchor_right = 0.0
		l.offset_left = 14
		l.offset_right = 140
	else:
		l.anchor_left = 1.0
		l.anchor_right = 1.0
		l.offset_left = -140
		l.offset_right = -14
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	return l
