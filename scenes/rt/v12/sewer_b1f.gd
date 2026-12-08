extends "res://scenes/rt/v12/b1f_proto.gd"
## 77.106 Live map rebuild, stage 1 (docs/rt/LIVE_MAP_REBUILD_PLAN.md): the B1F test game (RtSimLantern rules, the
## revised B1F UI) hosted on the big B1 sewer map. The sim keeps the arena's native frame (Albi at 240,166); the
## sewer backdrop sits under it at `-off` (off = sewer heart - (240,166)), 1 native px = 1 sewer world px.
## The 480x270 viewport becomes a camera window over the map: WASD / arrows / right- or middle-drag pan, Home = Albi.

const BACKDROP := "res://scenes/rt/v12/sewer_backdrop.gd"
const ALBI_N := Vector2(240, 166)

var bd: Node2D
var off := Vector2.ZERO          # sewer world px = native + off
var cam := Vector2.ZERO          # native position of the view's top-left
var drag_pan := false
var _pan_ms := 0


func _ready() -> void:
	super._ready()
	# the arena plates are replaced by the sewer map
	var clear := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for n in ["00_architecture", "01_floor", "02_foreground"]:
		tex[n] = clear
	bd = load(BACKDROP).new()
	vp.add_child(bd)
	vp.move_child(bd, 0)
	off = bd.heart - ALBI_N
	bd.position = -off
	# the sewer light rig owns the ambient: drop B1F's own CanvasModulate
	for ch in vp.get_children():
		if ch is CanvasModulate:
			ch.queue_free()
	(sim as RtSimSewer).walk_n = func(n: Vector2) -> bool: return bd.walkable_at(n + off)
	for ch2 in vp.get_children():
		if ch2 is CanvasLayer and ch2 != fog_layer:
			(ch2 as CanvasLayer).follow_viewport_enabled = true
	cam = ALBI_N - Vector2(NW, NH) * 0.5


func _restart() -> void:
	sim = RtSimSewer.new({}, 7, {})
	var f: Dictionary = sim.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	f["bulb_slots"] = int(f["bulb_slots"]) + 60   # the big map: room for a real colony (cap reviewed in stage 4)
	sim.feed_variant = "v5"
	sc = MealScenario.new()
	sc.fired = {"roach_e": true, "gnawer": true, "needle": true}   # no scripted test arrivals on the big map
	if walk_ok():
		(sim as RtSimSewer).walk_n = func(n: Vector2) -> bool: return bd.walkable_at(n + off)
	t = 0.0
	react = {}
	popups = []
	floaters = []
	log_lines = []
	sim.sun = 12.0
	sim.mage_mana = 8.0
	sim.food = 60.0
	waves_done = {}
	bsim().lairs_on = false        # stage 2 moves the lairs to the map ends
	rsim().fog_on = false          # stage 3 sizes the fog to the map
	if vp != null:
		_attach_roots()
	mode = "combat"
	sel_id = -1


func walk_ok() -> bool:
	return bd != null


func S(n: Vector2) -> Vector2:
	return view.position + (n - cam) * view.scale.x


func N(sp: Vector2) -> Vector2:
	return (sp - view.position) / view.scale.x + cam


func _process(d: float) -> void:
	super._process(d)
	_pan()
	vp.canvas_transform = Transform2D(0.0, (-cam).round())
	if bd != null:
		var cr: Array = []
		for disc: Array in sim.creep_discs(sim.fl()):
			var p: Vector2 = sim.native_of(disc[0]) + off
			cr.append(Vector4(p.x, p.y, float(disc[1]) / 4.0, 0.0))
		bd.creep_discs = cr
		bd.cam.position = cam + Vector2(NW, NH) * 0.5 + off


func _pan() -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _pan_ms) / 1000.0, 0.0, 0.1) if _pan_ms > 0 else 0.016
	_pan_ms = now
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	cam += v.limit_length(1.0) * 220.0 * dt
	if bd != null:
		var ws: Vector2 = bd.world_size()
		cam = cam.clamp(-off, ws - off - Vector2(NW, NH))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			drag_pan = mb.pressed
			if mb.button_index == MOUSE_BUTTON_MIDDLE:
				return
	if e is InputEventMouseMotion and drag_pan:
		cam -= (e as InputEventMouseMotion).relative / view.scale.x
		return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_HOME:
		cam = ALBI_N - Vector2(NW, NH) * 0.5
		return
	super._unhandled_input(e)
