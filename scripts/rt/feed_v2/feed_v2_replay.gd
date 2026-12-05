extends Node2D
## Feed runtime v2 replay (isolated, no gameplay rules). Plays scripted simulation timelines through
## FeedV2Runtime on the approved junction: background, the five feed tracks, the existing stone lip.
## Each timeline stands in for what RtSim reports (swallow progress, paused swallow, bites, payment);
## the runtime and view are the same code the gameplay test uses.
##
## Keys: 1-9 pick a scenario and play it, Space replay, P pause, Right step one tick while paused,
## L corpse / live (live struggle is an illustrative demo; current rules only swallow corpses),
## T rat / roach, V binding vine / root (mouth-entry v2), C close-up, S slow (0.25x), A anchors.

const J: String = "res://assets/rt/junction_v1/"
const CELL_ORIGIN_960: Vector2 = Vector2(358, 256)  # native (179,128) x2

const SCENARIOS: Array = [
	{"key": "1", "name": "Uninterrupted meal", "plan": []},
	{"key": "2", "name": "Hold at the grip, 48 ticks, one bite (continuous demo timing)", "plan": [["run", 43], ["held", 48]], "bites": [55]},
	{"key": "3", "name": "Hold during capture (frame 12), 60 ticks, two bites", "plan": [["run", 29], ["held", 60]], "bites": [33, 70]},
	{"key": "4", "name": "Hold mid-pull (frame 34): ease back to the grip, 60 ticks, bite", "plan": [["run", 51], ["held", 60]], "bites": [62]},
	{"key": "5", "name": "Hold with the mouth open (frame 46), 40 ticks: frozen, no bite shown (uncovered)", "plan": [["run", 63], ["held", 40]], "bites": [70]},
	{"key": "6", "name": "Cancelled during the pull (Albi dies / body removed at frame 30)", "plan": [], "cancel_at": 47},
	{"key": "7", "name": "Three meals back to back", "plan": [], "chain": 3},
	{"key": "8", "name": "Corpses at real positions: behind-right, front-right, left", "plan": [], "offsets": [Vector2(40, -6), Vector2(50, 18), Vector2(-26, 10)]},
	{"key": "9", "name": "Live approach from the left pipe, then feed (illustrative demo)", "plan": [], "approach": true},
]

var stage: Node2D
var view: FeedV2View
var overlay: Node2D
var rt: FeedV2Runtime
var label: Label
var sc: Dictionary = SCENARIOS[0]
var species: String = "rat"
var live: bool = false
var style: String = "vine"
var closeup: bool = false
var slow: bool = false
var paused: bool = false
var step_once: bool = false
var show_anchors: bool = false
var acc: float = 0.0
# scenario runner
var steps: Array = []
var tick_n: int = 0
var fs: int = -17
var meals_left: int = 0
var offsets: Array = []
var gap: int = -1
var approach: FeedV2Approach
var appr_d: float = -1.0
var settle_i: int = -1
var pay_flash: int = 0
var done: bool = false
var auto_queue: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage = Node2D.new()
	stage.name = "Stage960"
	add_child(stage)
	_sprite(J + "junction_background_480.png")
	view = FeedV2View.new()
	view.name = "FeedV2View"
	view.position = CELL_ORIGIN_960
	view.scale = Vector2(2, 2)
	stage.add_child(view)
	_sprite(J + "socket_foreground_480.png")
	overlay = Node2D.new()
	overlay.draw.connect(_draw_overlay)
	stage.add_child(overlay)
	var ui := CanvasLayer.new()
	add_child(ui)
	label = Label.new()
	label.position = Vector2(16, 10)
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.82))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	ui.add_child(label)
	_apply_view()
	if OS.has_environment("FEEDV2_CUSTOM"):  # one ad-hoc timeline, JSON {name, plan:[[kind,n]..], bites:[..], species, live, style}
		var c: Dictionary = JSON.parse_string(OS.get_environment("FEEDV2_CUSTOM"))
		species = c.get("species", "rat")
		live = c.get("live", false)
		style = c.get("style", "vine")
		c["key"] = "custom"
		play(c)
	elif OS.has_environment("FEEDV2_SEQ"):
		for item: String in OS.get_environment("FEEDV2_SEQ").split(","):
			auto_queue.append(item.split(":"))
		_next_auto()
	else:
		play(SCENARIOS[0])


func _sprite(path: String) -> void:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.scale = Vector2(2, 2)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.add_child(s)


func _apply_view() -> void:
	if closeup:
		stage.scale = Vector2(8, 8)  # x4 native at 960, centred on the feed cell
		stage.position = Vector2(960, 560) - (CELL_ORIGIN_960 + Vector2(80, 56)) * 8.0
	else:
		stage.scale = Vector2(2, 2)
		stage.position = Vector2.ZERO


func _next_auto() -> void:
	if auto_queue.is_empty():
		return
	var it: Array = auto_queue.pop_front()
	for s2: Dictionary in SCENARIOS:
		if s2["key"] == it[0]:
			species = it[1] if it.size() > 1 else "rat"
			live = it.size() > 2 and it[2] == "live"
			style = it[3] if it.size() > 3 else "vine"
			play(s2)


func play(s: Dictionary) -> void:
	sc = s
	rt = FeedV2Runtime.new(FeedV2View.kits())
	rt.style = style
	steps = []
	for st: Array in s.get("plan", []):
		for k in int(st[1]):
			steps.append(st[0])
	tick_n = 0
	done = false
	meals_left = int(s.get("chain", 1))
	offsets = (s.get("offsets", []) as Array).duplicate()
	gap = -1
	appr_d = -1.0
	settle_i = -1
	if s.get("approach", false):
		approach = FeedV2Approach.new(species)
		appr_d = 150.0
		live = true
	else:
		_start_meal()
	view.show_view(_view())


func _start_meal() -> void:
	var off: Vector2 = Vector2.ZERO
	if not offsets.is_empty():
		off = offsets.pop_front()
	fs = -FeedV2Runtime.LEAD
	rt.start_meal(species, off, live, fs)


func _view() -> Dictionary:
	if appr_d >= 0.0 or settle_i >= 0:
		var vw: Dictionary = {"body": ["feed_body", 0], "rear": null, "front": null, "mouth": null, "species": species}
		vw["prey"] = approach.prey_view(maxf(appr_d, 0.0), settle_i)
		return vw
	return rt.view()


func _physics_process(_d: float) -> void:
	if paused and not step_once:
		return
	step_once = false
	acc += 0.25 if slow else 1.0
	while acc >= 1.0:
		acc -= 1.0
		_tick()
	view.show_view(_view())
	overlay.queue_redraw()
	_label()


func _tick() -> void:
	if done:
		return
	tick_n += 1
	if pay_flash > 0:
		pay_flash -= 1
	# live approach (illustrative): walk by distance, settle, then the meal starts at feed frame 0
	if appr_d >= 0.0:
		appr_d -= FeedV2Approach.RAT_STRIDE / 24.0 if species == "rat" else FeedV2Approach.ROACH_STRIDE / 24.0
		if appr_d <= 0.0:
			appr_d = -1.0
			if species == "rat":
				settle_i = 0
			else:
				fs = 0
				rt.start_meal(species, Vector2.ZERO, true, 0)
		return
	if settle_i >= 0:
		settle_i += 1
		if settle_i >= FeedV2Approach.SETTLE_FRAMES:
			settle_i = -1
			fs = 0
			rt.start_meal(species, Vector2.ZERO, true, 0)
		return
	if gap >= 0:  # between chained meals: the next claim comes one tick after the payment
		gap -= 1
		rt.tick(fs, false)
		if gap < 0:
			_start_meal()
		return
	var held: bool = not steps.is_empty() and steps[0] == "held"
	if not steps.is_empty():
		steps.pop_front()
	var pays: bool = false
	if rt.meal and not held:
		fs += 1
		pays = fs >= FeedV2Runtime.SW
	rt.tick(mini(fs, 54), held)
	if pays and rt.meal:
		rt.paid()
		pay_flash = 30
		meals_left -= 1
		if meals_left > 0:
			gap = 0
		elif not offsets.is_empty():
			gap = 40
	if int(sc.get("cancel_at", -1)) == tick_n:
		rt.cancel("scenario")
	if (sc.get("bites", []) as Array).has(tick_n):
		rt.albi_bit()
	if not rt.meal and not rt.tail and gap < 0:
		done = true
		_finish()


func _finish() -> void:
	if not auto_queue.is_empty():
		get_tree().create_timer(0.5).timeout.connect(_next_auto)


func _label() -> void:
	var st: String = "approach" if appr_d >= 0.0 else ("settle" if settle_i >= 0 else ("meal" if rt.meal else ("recovery" if rt.tail else "idle")))
	label.text = "Feed runtime v2  |  %s  |  %s %s, %s\nfeed frame %s   sim frame %d   %s   prey phase %d   vine phase %d%s%s" % [
		sc["name"], species, "LIVE (illustrative)" if live else "corpse", "binding vine" if style == "vine" else "root (mouth-entry v2)",
		("%.1f" % rt.f) if rt.meal else (("tail %.1f" % rt.tail_f) if rt.tail else "-"), fs, ("hold: " + rt.hold) if rt.hold != "" else "",
		rt.p, rt.vine_phase_shown(), ("   BITE" if rt.bite >= 0 else ""), ("   SIM PAYS (food awarded by RtSim)" if pay_flash > 0 else "")]


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k: String = OS.get_keycode_string(e.keycode)
	for s: Dictionary in SCENARIOS:
		if s["key"] == k:
			play(s)
			return
	match e.keycode:
		KEY_SPACE:
			play(sc)
		KEY_P:
			paused = not paused
		KEY_RIGHT:
			step_once = true
		KEY_L:
			live = not live
			play(sc)
		KEY_T:
			species = "roach" if species == "rat" else "rat"
			play(sc)
		KEY_V:
			style = "root" if style == "vine" else "vine"
			play(sc)
		KEY_C:
			closeup = not closeup
			_apply_view()
		KEY_S:
			slow = not slow
		KEY_A:
			show_anchors = not show_anchors


func _draw_overlay() -> void:
	if not show_anchors:
		return
	var o: Vector2 = CELL_ORIGIN_960
	for p: Array in [[Vector2(61, 38), Color(1, 0.9, 0.2)], [Vector2(61, 30), Color(1, 0.4, 0.6)], [Vector2(21, 42), Color(0.4, 1, 0.5)]]:
		overlay.draw_circle(o + p[0] * 2.0, 2.5, p[1])
	overlay.draw_rect(Rect2(o + Vector2(51, 25) * 2.0, Vector2(18, 9) * 2.0), Color(1, 0.4, 0.6), false, 1.0)
	overlay.draw_rect(Rect2(o, Vector2(160, 112)), Color(1, 1, 1, 0.3), false, 1.0)
