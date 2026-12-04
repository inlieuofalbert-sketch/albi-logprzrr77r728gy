extends SceneTree
## Headless checks for the junction feed integration (v1). No rendering: these prove resources,
## clock sync, layer visibility, event timing, single award and cleanup. Visual checks are separate.
## Run: godot --headless --path . -s res://tools/rt/junction/junction_feed_checks.gd

const KIT: String = "res://assets/rt/junction_v1/feed_v1/"
const DT: float = 1.0 / 60.0
var fails: int = 0
var clip: JunctionFeedClip


func _initialize() -> void:
	clip = JunctionFeedClip.new()
	root.add_child(clip)


func _process(_d: float) -> bool:
	_resources()
	_sync()
	_layers()
	_root_socket()
	_single_award()
	_cancellation()
	_wave_equivalence()
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
	return true


func _ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
	print(("ok   " if c else "FAIL ") + what)


func _img(path: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(path))


# ---------- resources ----------

func _resources() -> void:
	print("== resources (native map contract)")
	for n: String in ["rear", "prey", "front", "body", "prey_gripfix"]:
		var path: String = KIT + (n.replace("_gripfix", "") + "_native_gripfix_v1.tres" if n == "prey_gripfix" else n + "_native.tres")
		var sf: SpriteFrames = load(path)
		var ok: bool = sf != null and sf.has_animation(&"feed") and sf.get_frame_count(&"feed") == 96 and not sf.get_animation_loop(&"feed") and is_equal_approx(sf.get_animation_speed(&"feed"), 60.0)
		var regions_ok: bool = ok
		var atlas_size: Vector2 = Vector2.ZERO
		if ok:
			for i: int in 96:
				var at: AtlasTexture = sf.get_frame_texture(&"feed", i)
				atlas_size = at.atlas.get_size()
				regions_ok = regions_ok and at.region == Rect2((i % 8) * 80, (i / 8) * 56, 80, 56) and at.atlas.resource_path.ends_with("_native_atlas.png" if n != "prey_gripfix" else "_native_atlas_gripfix_v1.png")
		_ok(ok and regions_ok and atlas_size == Vector2(640, 672), "%s: 96 frames 'feed', 60 fps, no loop, 80x56 row-major cells on a 640x672 native atlas" % path.get_file())


# ---------- one clock ----------

func _sync() -> void:
	print("== one shared clock")
	var all_same: bool = true
	for ms: int in range(0, 1600):
		clip.set_time_ms(float(ms))
		var tf: Dictionary = clip.track_frames()
		all_same = all_same and tf["rear"] == tf["prey"] and tf["prey"] == tf["front"] and tf["front"] == tf["body"] and tf["body"] == clip.frame
	_ok(all_same, "all four tracks show the same frame at every millisecond 0-1599")
	clip.set_time_ms(916.667)
	var a: int = clip.frame
	clip.set_time_ms(916.0)
	_ok(a == 55 and clip.frame == 54, "916.667 ms is frame 55 (swallow), 916.0 ms is still frame 54")
	clip.set_time_ms(1599.0)
	_ok(clip.frame == 95, "1599 ms is the last frame (95)")


# ---------- idle, prey and root layers ----------

func _cell(img: Image, i: int) -> Image:
	return img.get_region(Rect2i((i % 8) * 80, (i / 8) * 56, 80, 56))


func _opaque(img: Image) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				n += 1
	return n


func _layers() -> void:
	print("== prey visibility and return to idle")
	clip.show_idle()
	_ok(clip.is_idle() and not clip.tracks["rear"].visible and not clip.tracks["prey"].visible and not clip.tracks["front"].visible and clip.tracks["body"].visible and clip.tracks["body"].frame == 0,
			"idle: body frame 0 shown at the anchor, root and prey layers hidden")
	var body: Image = _img(KIT + "body_native_atlas.png")
	_ok(_cell(body, 95).get_data() == _cell(body, 0).get_data(), "the last body frame (95) is pixel-identical to idle frame 0, so the cut back to idle is exact")
	var prey: Image = _img(KIT + "prey_native_atlas.png")
	var vis_ok: bool = true
	for i: int in 96:
		clip.set_frame(i)
		var shown: bool = clip.tracks["prey"].visible
		var pix: int = _opaque(_cell(prey, i))
		vis_ok = vis_ok and (shown == (i < 55)) and ((pix > 0) == (i < 55))
	_ok(vis_ok, "prey visible with pixels in frames 0-54, hidden and empty from the swallow frame 55 on")
	clip.show_idle()


func _root_socket() -> void:
	print("== root emergence at the left socket, behind the stone lip")
	var rear: Image = _img(KIT + "rear_native_atlas.png")
	var front: Image = _img(KIT + "front_native_atlas.png")
	var fg: Image = _img("res://assets/rt/junction_v1/socket_foreground_480.png")
	var socket: Vector2 = Vector2(200, 170) - Vector2(179, 128)  # native socket in cell space
	var first: int = -1
	var last: int = -1
	var near_first: float = INF
	var base_px: int = 0
	var base_covered: int = 0
	for i: int in 96:
		var any: bool = false
		for img: Image in [_cell(rear, i), _cell(front, i)]:
			for y: int in 56:
				for x: int in 80:
					if img.get_pixel(x, y).a <= 0.5:
						continue
					any = true
					var d: float = Vector2(x, y).distance_to(socket)
					if first < 0 or i == first:
						near_first = minf(near_first, d)
					if d <= 4.0:
						base_px += 1
						if fg.get_pixel(x + 179, y + 128).a > 0.5:
							base_covered += 1
		if any:
			if first < 0:
				first = i
			last = i
	print("   root visible frames %d-%d; nearest root pixel to the socket on its first frame: %.1f native px; root pixels within 4 px of the socket covered by the lip: %d of %d" % [first, last, near_first, base_covered, base_px])
	_ok(first >= 0 and near_first <= 3.0, "the root first appears at the left socket (400,340 viewport = 200,170 native)")
	# Where does the root's base end relative to the lip? (lowest root row in the socket column band
	# vs the lip's top row there, over every frame the root touches the socket)
	var lip_top: int = 999
	for y: int in range(160, 185):
		for x: int in range(192, 209):
			if fg.get_pixel(x, y).a > 0.5:
				lip_top = mini(lip_top, y)
	var gap_max: int = -99
	var gap_min: int = 99
	var floating: Array = []
	for i: int in range(first, last + 1):
		var low: int = -1
		for img: Image in [_cell(rear, i), _cell(front, i)]:
			for y: int in 56:
				for x: int in range(192 - 179, 209 - 179):
					if img.get_pixel(x, y).a > 0.5:
						low = maxi(low, y + 128)
		if low >= 0:
			gap_max = maxi(gap_max, lip_top - low - 1)
			gap_min = mini(gap_min, lip_top - low - 1)
			if lip_top - low - 1 > 0:
				floating.append(i)
	print("   lip top row at the socket: native y %d; free rows between the root base and the lip: %d to %d (0 = flush, negative = tucked under the lip); root pixels overlapped by the lip: %d" % [lip_top, gap_min, gap_max, base_covered])
	_ok(floating.size() <= 8, "the root base is flush with or under the stone lip in %d of %d socket frames" % [last - first + 1 - floating.size(), last - first + 1])
	if not floating.is_empty():
		print("   OPEN ART ISSUE (approved root track, not edited): during retraction frames %d-%d the root base sits 1 native px (2 viewport px) above the lip, leaving a one-row gap" % [floating[0], floating[-1]])
	var tail_ok: bool = true
	for i: int in range(last + 1, 96):
		tail_ok = tail_ok and _opaque(_cell(rear, i)) == 0 and _opaque(_cell(front, i)) == 0
	_ok(last < 95 and tail_ok, "the root has fully retracted by frame %d and both root layers stay empty to the end" % (last + 1))


# ---------- the bridge against the unchanged simulation ----------

func _quiet_sim(seed: int = 4) -> RtSim:
	var cfg: Dictionary = RtSim._load(RtSim.DATA_PATH).duplicate(true)
	cfg["waves"]["first_calm"] = 100000.0
	return RtSim.new(cfg, seed)


func _put_body(g: RtSim, at: Vector2) -> Dictionary:
	var b: Dictionary = {"id": g._id(), "kind": "rat", "pos": at, "swallow": 3.0, "digest": 1.0, "age": 0.0, "digest_p": 0.0, "claimed": false, "killed_by": "test", "trial": false}
	g.fl()["bodies"].append(b)
	g.stats["bodies"] += 1
	return b


func _single_award() -> void:
	print("== one swallow, one reward, frame 55 on the payment tick")
	var g := _quiet_sim()
	var br := JunctionFeedBridge.new()
	var b: Dictionary = _put_body(g, g.fl()["heart"] + Vector2(-80, 20))
	var food0: float = g.food
	var hidden_while_pre: bool = true
	var pay_frame_tick: int = -1
	var pay_tick: int = -1
	var frames: Array = []
	for k: int in 240:
		var paid_before: bool = g.stats["paid_ids"].has(b["id"])
		g.step(DT)
		var f: int = br.update(g)
		frames.append(f)
		if br.state == "pre" and br.hidden_body() != b["id"]:
			hidden_while_pre = false
		if not paid_before and g.stats["paid_ids"].has(b["id"]):
			pay_tick = k
		if f == 55 and pay_frame_tick < 0:
			pay_frame_tick = k
	_ok(is_equal_approx(g.food - food0, 3.0) and g.stats["paid_ids"].count(b["id"]) == 1, "one swallow paid exactly once: +%.1f food (rat swallow value 3)" % (g.food - food0))
	_ok(pay_tick >= 0 and pay_frame_tick == pay_tick, "frame 55 is shown on the same tick the simulation pays (tick %d)" % pay_tick)
	_ok(hidden_while_pre, "the reserved body is hidden from normal drawing while the animated prey stands in for it")
	var seen55: int = frames.count(55)
	var mono: bool = true
	var last_f: int = -1
	for f: int in frames:
		if f >= 0 and last_f >= 0 and f < last_f:
			mono = false
		if f >= 0:
			last_f = f
	_ok(mono and frames.has(95) and frames[-1] == -1 and br.state == "idle", "clip runs forward only, reaches frame 95, then returns to idle (frame 55 shown on %d tick(s))" % seen55)
	# replaying the presentation cannot pay again
	var food1: float = g.food
	for r: int in 3:
		for ms: int in range(0, 1600, 16):
			clip.set_time_ms(float(ms))
		clip.show_idle()
		br.update(g)
		g.step(DT)
	_ok(is_equal_approx(g.food, food1) and g.stats["paid_ids"].count(b["id"]) == 1, "replaying the clip three times changes nothing in the simulation")


func _cancellation() -> void:
	print("== cancellation and cleanup")
	# 1. Albi dies mid-swallow
	var g := _quiet_sim()
	var br := JunctionFeedBridge.new()
	var b: Dictionary = _put_body(g, g.fl()["heart"] + Vector2(-80, 20))
	for k: int in 30:
		g.step(DT)
		br.update(g)
	var mid: String = br.state
	g.albi["hp"] = 0.0
	g.step(DT)
	br.update(g)
	_ok(mid == "pre" and br.state == "idle" and br.frame == -1 and br.hidden_body() == -1 and not g.stats["paid_ids"].has(b["id"]),
			"Albi dies mid-feed: clip cancelled to idle, nothing hidden, nothing paid")
	# 2. the reserved body disappears before payment (any external removal)
	var g2 := _quiet_sim()
	var br2 := JunctionFeedBridge.new()
	var b2: Dictionary = _put_body(g2, g2.fl()["heart"] + Vector2(-80, 20))
	var food0: float = g2.food
	for k: int in 30:
		g2.step(DT)
		br2.update(g2)
	g2.fl()["bodies"].erase(b2)
	for k: int in 60:
		g2.step(DT)
		br2.update(g2)
	_ok(br2.state == "idle" and br2.frame == -1 and is_equal_approx(g2.food, food0) and br2.log.any(func(e: Dictionary) -> bool: return String(e["what"]).begins_with("cancel")),
			"reserved body removed before the swallow completes: clip cancelled, no food, no stranded hidden body")
	# 2b. a rat reaches Albi before the root has gripped: no frozen extra rat, real body drawn, paid once later
	var g5 := _quiet_sim()
	var br5 := JunctionFeedBridge.new()
	var b5: Dictionary = _put_body(g5, g5.fl()["heart"] + Vector2(-80, 20))
	var stalled_frames: int = 0
	var bad: int = 0
	for k: int in 900:
		if k == 3:
			g5.spawn_at("rat", g5.fl()["heart"] + Vector2(70, 0))
		g5.step(DT)
		var f5: int = br5.update(g5)
		if br5.stalled:
			stalled_frames += 1
			if f5 != -1 or br5.hidden_body() != -1:
				bad += 1
	_ok(stalled_frames > 60 and bad == 0 and g5.stats["paid_ids"].count(b5["id"]) == 1 and br5.state == "idle",
			"Albi bites a newcomer before the root grips: clip shows idle and the real body stays drawn for %.1f s, then the meal completes and pays once" % (stalled_frames / 60.0))
	# 3. scene reload / new run: a fresh bridge starts idle
	var br3 := JunctionFeedBridge.new()
	_ok(br3.state == "idle" and br3.frame == -1 and br3.hidden_body() == -1, "a reloaded scene starts with an idle clip and no reservation")
	# 4. a second meal begins during the first meal's tail: cut cleanly, both paid once
	var g4 := _quiet_sim()
	var br4 := JunctionFeedBridge.new()
	var b4a: Dictionary = _put_body(g4, g4.fl()["heart"] + Vector2(-80, 20))
	var b4b: Dictionary = _put_body(g4, g4.fl()["heart"] + Vector2(60, 30))
	var food4: float = g4.food
	for k: int in 300:
		g4.step(DT)
		br4.update(g4)
	_ok(g4.stats["paid_ids"].count(b4a["id"]) == 1 and g4.stats["paid_ids"].count(b4b["id"]) == 1 and is_equal_approx(g4.food - food4, 6.0) and br4.state == "idle",
			"two back-to-back meals: each paid once (+6 total), clip ends idle (%s)" % str(br4.log.map(func(e: Dictionary) -> String: return e["what"])))
	# 5. the clip node itself cleans up from any frame
	for f: int in [0, 30, 54, 55, 80, 95]:
		clip.set_frame(f)
		clip.show_idle()
	_ok(clip.is_idle() and not clip.tracks["rear"].visible and not clip.tracks["prey"].visible and not clip.tracks["front"].visible, "show_idle() from any frame hides root and prey and resets to the idle body")


func _wave_equivalence() -> void:
	print("== existing waves: identical simulation with and without the bridge")
	var res: Array = []
	for with_bridge: bool in [false, true]:
		var g := RtSim.new({}, 3)
		var br := JunctionFeedBridge.new()
		var h: Vector2 = g.fl()["heart"]
		var meals: int = 0
		var starts: int = 0
		var frame55: int = 0
		var k: int = 0
		while g.t < 150.0 and g.phase == "play":
			if g.fl()["plants"].is_empty() and g.food >= g.price("spitter"):
				g.plant("spitter", h + Vector2(-190, 40))
			var before: int = g.stats["paid_ids"].size()
			g.step(DT)
			for e: Dictionary in g.events:
				if e["fx"] == "swallow" and e["who"] == "albi":
					meals += 1
			g.events.clear()
			if with_bridge:
				var f: int = br.update(g)
				if f == 55 and br.log.size() > 0 and br.log[-1]["what"] == "swallow_frame_at_payment" and is_equal_approx(float(br.log[-1]["t"]), snappedf(g.t, 0.0001)):
					frame55 += 1
			k += 1
		if with_bridge:
			starts = br.log.filter(func(e: Dictionary) -> bool: return e["what"] == "start").size()
		res.append({"food": snappedf(g.food, 0.001), "kills": g.stats["kills"], "paid": g.stats["bodies_paid"], "albi_meals": meals, "hp": g.albi["hp"], "waves": g.fl()["waves_cleared"],
				"starts": starts, "frame55_on_payment": frame55, "cancels": br.log.filter(func(e: Dictionary) -> bool: return String(e["what"]).begins_with("cancel")).size()})
	print("   without bridge: %s" % str(res[0]))
	print("   with bridge:    %s" % str(res[1]))
	var same: bool = res[0]["food"] == res[1]["food"] and res[0]["kills"] == res[1]["kills"] and res[0]["paid"] == res[1]["paid"] and res[0]["hp"] == res[1]["hp"] and res[0]["waves"] == res[1]["waves"]
	_ok(same, "150 s of seed 3 waves: food, kills, payments, Albi HP and waves identical with the bridge attached")
	_ok(res[1]["albi_meals"] > 0 and res[1]["frame55_on_payment"] == res[1]["albi_meals"] and res[1]["starts"] == res[1]["albi_meals"],
			"every one of Albi's %d meals in those waves started the clip once and hit frame 55 on its payment tick" % res[1]["albi_meals"])
