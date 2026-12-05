extends SceneTree
## Engine-rendered mouth-entry comparison (not software composited): for rat and roach, binding vine and
## root styles, corpse and live, feed frames 47-56 are rendered by Godot in the replay scene and cut from
## the viewport at gameplay size (x2 native) and enlarged (x8 native). Needs a display (xvfb).
##   godot --path . --resolution 1920x1080 --rendering-driver opengl3 -s res://tools/rt/feed_v2/render_mouth_entry_sheet.gd
var s: Node
var rows: Array = []
var queue: Array = []
var cur: Dictionary = {}
var wait := 0
var shots: Dictionary = {}

func _initialize() -> void:
	s = load("res://scenes/rt/feed_v2/FeedV2Replay.tscn").instantiate()
	root.add_child(s)
	for close in [false, true]:
		for style in ["vine", "root"]:
			for sp in ["rat", "roach"]:
				for live in [false, true]:
					for fr in range(47, 57):
						queue.append({"close": close, "style": style, "sp": sp, "live": live, "fr": fr})

func _set_state(q: Dictionary) -> void:
	s.closeup = q["close"]; s._apply_view()
	s.paused = true
	var rt := FeedV2Runtime.new(FeedV2View.kits())
	rt.style = q["style"]
	rt.start_meal(q["sp"], Vector2.ZERO, q["live"], -17)
	var fs := -17
	while true:
		fs += 1
		var pays: bool = fs >= 55
		rt.tick(mini(fs, 54), false)
		if pays and rt.meal: rt.paid()
		if (rt.meal and rt.fi() == q["fr"]) or (not rt.meal and rt.tail and int(rt.tail_f) == q["fr"]): break
	s.rt = rt
	s.view.show_view(rt.view())
	s.label.text = ""

func _process(_d: float) -> bool:
	if cur.is_empty():
		if queue.is_empty():
			_save(); return true
		cur = queue.pop_front(); _set_state(cur); wait = 2; return false
	wait -= 1
	if wait > 0: return false
	var img: Image = root.get_viewport().get_texture().get_image()
	var key: String = "%s_%s_%s_%s" % ["x8" if cur["close"] else "x2", cur["style"], cur["sp"], "live" if cur["live"] else "corpse"]
	# the feed cell in canvas pixels
	var r: Rect2i
	if cur["close"]:
		r = Rect2i(Vector2i(320, 112), Vector2i(80, 56) * 16)  # cell at x16 canvas px (x4 native in 960 space)
	else:
		r = Rect2i(Vector2i(358, 256) * 2, Vector2i(80, 56) * 4)  # gameplay size: x2 native in 960 space = x4 at 1080p
	if not shots.has(key): shots[key] = []
	shots[key].append(img.get_region(r))
	cur = {}
	return false

func _save() -> void:
	for scale in ["x2", "x8"]:
		var keys: Array = shots.keys().filter(func(k): return k.begins_with(scale))
		keys.sort()
		var w: int = shots[keys[0]][0].get_width(); var h: int = shots[keys[0]][0].get_height()
		var sheet := Image.create(w * 10, h * keys.size(), false, Image.FORMAT_RGBA8)
		for i in keys.size():
			for j in shots[keys[i]].size():
				sheet.blit_rect(shots[keys[i]][j], Rect2i(Vector2i.ZERO, Vector2i(w, h)), Vector2i(j * w, i * h))
		sheet.save_png("/tmp/fv2/rec/mouth_entry_%s.png" % scale)
		print(scale, " rows: ", keys)
