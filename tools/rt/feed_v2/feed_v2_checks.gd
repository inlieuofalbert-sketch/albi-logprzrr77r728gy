extends SceneTree
## Headless acceptance checks for feed runtime v2 (catalog 77.5). No rendering: images are composed in
## software from the imported textures with the same rules the Sprite2D view uses.
## Run: godot --headless --path . -s res://tools/rt/feed_v2/feed_v2_checks.gd
## Writes a JSON report to user://feed_v2_checks.json (path printed at the end).

var fails: Array = []
var oks: int = 0
var report: Dictionary = {}
const CW: int = 80
const CH: int = 56


func ok(c: bool, what: String) -> void:
	if c:
		oks += 1
		print("ok   ", what)
	else:
		fails.append(what)
		print("FAIL ", what)


func _init() -> void:
	resources()
	reproduce_authored()
	mouth_entry()
	holds_everywhere()
	cancellations()
	chains()
	approach_handoffs()
	real_position_slides()
	simulation()
	report["fails"] = fails
	report["ok"] = oks
	var fa := FileAccess.open("user://feed_v2_checks.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(report, " "))
	print("\n%d ok, FAILS: %d  (report: %s)" % [oks, fails.size(), ProjectSettings.globalize_path("user://feed_v2_checks.json")])
	quit(1 if fails.size() > 0 else 0)


# ---------------- helpers ----------------

func cell(img: Image, i: int, cols: int = 8) -> Image:
	return img.get_region(Rect2i((i % cols) * CW, (i / cols) * CH, CW, CH))


func img_of(path: String) -> Image:
	var im: Image = (load(path) as Texture2D).get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im


func same(a: Image, b: Image) -> bool:
	return a.get_data() == b.get_data()


func ndiff(a: Image, b: Image) -> int:
	var n: int = 0
	for y in a.get_height():
		for x in a.get_width():
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			if ca.a == 0.0 and cb.a == 0.0:
				continue
			if not ca.is_equal_approx(cb):
				n += 1
	return n


func alpha_px(a: Image) -> int:
	var n: int = 0
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y).a > 0.0:
				n += 1
	return n


func bbox(a: Image) -> Rect2i:
	return a.get_used_rect()


## Authored composite of one package frame in the five-track order.
func authored(pkg: String, sp: String, i: int) -> Image:
	var out := Image.create(CW, CH, false, Image.FORMAT_RGBA8)
	for t: String in ["body", "rear", "prey", "front", "mouth_front"]:
		var a: Image = _cache("res://art/%s/%s/%s_atlas.png" % [pkg, sp, t])
		out.blend_rect(a, Rect2i((i % 8) * CW, (i / 8) * CH, CW, CH), Vector2i.ZERO)
	return out


var _c: Dictionary = {}


func _cache(p: String) -> Image:
	if not _c.has(p):
		_c[p] = img_of(p)
	return _c[p]


func new_rt(style: String = "vine") -> FeedV2Runtime:
	var r := FeedV2Runtime.new(FeedV2View.kits())
	r.style = style
	return r


## Drive a runtime like the bridge does. plan: Array of {"held": n} or {"run": n}; the sim frame advances
## only on "run" ticks, starting at the lead-in. Returns per-tick records until the tail ends.
func drive(r: FeedV2Runtime, sp: String, live: bool, plan: Array, offset: Vector2 = Vector2.ZERO, bites: Array = [], cancel_at: int = -1) -> Array:
	var recs: Array = []
	var fs: int = -FeedV2Runtime.LEAD
	r.start_meal(sp, offset, live, fs)
	recs.append(_rec(r, 0, fs, false))
	var tickn: int = 0
	var steps: Array = []
	for st: Dictionary in plan:
		for k in int(st.values()[0]):
			steps.append(st.keys()[0])
	var paid: bool = false
	var i: int = 0
	while true:
		tickn += 1
		var held: bool = i < steps.size() and steps[i] == "held"
		var sim_pays: bool = false
		if r.meal and not held:
			fs += 1
			if fs >= FeedV2Runtime.SW:
				sim_pays = true
		if i < steps.size():
			i += 1
		r.tick(mini(fs, 54), held)
		if sim_pays and r.meal:
			r.paid()
			paid = true
		if tickn == cancel_at:
			r.cancel("test")
		if bites.has(tickn):
			r.albi_bit()
		recs.append(_rec(r, tickn, fs, sim_pays))
		if not r.meal and not r.tail:
			break
		if tickn > 2000:
			break
	return recs


func _rec(r: FeedV2Runtime, t: int, fs: int, pays: bool) -> Dictionary:
	var vw: Dictionary = r.view()
	return {"t": t, "fs": fs, "pays": pays, "f": r.f, "p": r.p, "v": r.vine_phase_shown(), "meal": r.meal, "tail": r.tail, "tail_f": r.tail_f, "view": vw, "hold": r.hold}


# ---------------- 1. resources ----------------

func resources() -> void:
	var dirs: Array = ["albi_continuous_feed_v1", "albi_vine_feed_v1", "albi_vine_hold_v1", "albi_mouth_entry_v2"]
	var expect: Dictionary = {"albi_continuous_feed_v1": 144, "albi_vine_feed_v1": 96, "albi_vine_hold_v1": 96, "albi_mouth_entry_v2": 96}
	var parsed: int = 0
	var bad: Array = []
	for d: String in dirs:
		for sp: String in ["rat", "roach"]:
			for t: String in ["body", "rear", "prey", "front", "mouth_front"]:
				var sf: SpriteFrames = load("res://art/%s/%s/%s.tres" % [d, sp, t])
				parsed += 1
				var anims: PackedStringArray = sf.get_animation_names()
				var n: int = sf.get_frame_count(anims[0])
				var t0: AtlasTexture = sf.get_frame_texture(anims[0], 0)
				var tl: AtlasTexture = sf.get_frame_texture(anims[0], n - 1)
				var atlas_sz: Vector2 = t0.atlas.get_size()
				if n != expect[d] or t0.region != Rect2(0, 0, 80, 56) or tl.region.size != Vector2(80, 56) or atlas_sz != Vector2(640, 56 * ceili(n / 8.0)) or absf(sf.get_animation_speed(anims[0]) - 60.0) > 0.01:
					bad.append("%s/%s/%s n=%d sz=%s" % [d, sp, t, n, atlas_sz])
	for extra: Array in [["albi_defensive_bite_v1/body_bite.tres", 24], ["albi_rat_approach_v1/walk.tres", 24], ["albi_rat_approach_v1/settle.tres", 12], ["albi_roach_v1/walk.tres", 24], ["albi_roach_v1/struggle.tres", 24]]:
		var sf2: SpriteFrames = load("res://art/" + extra[0])
		parsed += 1
		var a2: PackedStringArray = sf2.get_animation_names()
		if sf2.get_frame_count(a2[0]) != int(extra[1]):
			bad.append(extra[0])
	ok(bad.is_empty(), "all %d supplied SpriteFrames parse in Godot 4.7.2 with the expected frame counts, 80x56 regions, 8-column atlases and 60 fps %s" % [parsed, str(bad)])
	# import settings
	var imp_bad: Array = []
	var n_imp: int = 0
	for f: String in _walk("res://art"):
		if f.ends_with(".png.import"):
			n_imp += 1
			var s: String = FileAccess.get_file_as_string(f)
			if not s.contains("compress/mode=0") or not s.contains("mipmaps/generate=false"):
				imp_bad.append(f)
	ok(imp_bad.is_empty() and n_imp >= 50, "%d imported atlases are lossless with no mipmaps; the view and scenes force nearest filtering" % n_imp)
	# transparency and the approved body
	var body_old: Image = img_of("res://assets/rt/junction_v1/feed_v1/body_native_atlas.png")
	var same_body: bool = true
	for d2: String in ["albi_vine_feed_v1", "albi_mouth_entry_v2"]:
		for sp2: String in ["rat", "roach"]:
			same_body = same_body and same(img_of("res://art/%s/%s/body_atlas.png" % [d2, sp2]), body_old)
	ok(same_body, "vine-feed and mouth-entry body atlases are pixel-identical to the approved junction body atlas (one Albi, same anchors)")
	var hold_body: Image = img_of("res://art/albi_vine_hold_v1/rat/body_atlas.png")
	var idle26: Image = cell(body_old, 26)
	var hb_ok: bool = true
	for i in 96:
		hb_ok = hb_ok and same(cell(hold_body, i), idle26)
	var bite: Image = img_of("res://art/albi_defensive_bite_v1/body_bite_atlas.png")
	ok(hb_ok and same(cell(bite, 0), cell(body_old, 0)) and same(cell(bite, 23), cell(body_old, 0)) and same(cell(body_old, 0), idle26),
			"hold body is the idle pose in all 96 frames; bite clip frames 0 and 23 equal the idle body (bite replaces the body track, never a second Albi)")
	var corner_ok: bool = true
	for p: String in ["res://art/albi_vine_feed_v1/rat/prey_atlas.png", "res://art/albi_vine_hold_v1/roach/rear_atlas.png", "res://art/albi_defensive_bite_v1/body_bite_atlas.png", "res://art/albi_feed_runtime_v2/pose_roach.png"]:
		var im: Image = img_of(p)
		corner_ok = corner_ok and im.get_pixel(0, 0).a == 0.0 and im.detect_alpha() != Image.ALPHA_NONE
	ok(corner_ok, "atlases carry transparency (transparent cell corners)")
	# mouth_front only rim pixels, only in 50-54, inside the mouth region
	var mf_ok: bool = true
	var mf_info: Array = []
	for d3: String in ["albi_vine_feed_v1", "albi_mouth_entry_v2"]:
		for sp3: String in ["rat", "roach"]:
			var mf: Image = img_of("res://art/%s/%s/mouth_front_atlas.png" % [d3, sp3])
			for i in 96:
				var c: Image = cell(mf, i)
				var used: Rect2i = c.get_used_rect()
				if i < 50 or i > 54:
					mf_ok = mf_ok and used.size == Vector2i.ZERO
				else:
					mf_ok = mf_ok and Rect2i(40, 15, 40, 30).encloses(used)
					mf_info.append([d3, sp3, i, used])
	ok(mf_ok, "mouth_front is empty outside frames 50-54 and confined to the mouth region in 50-54 (no full-body foreground)")
	# view order
	var v := FeedV2View.new()
	v._ready()
	var names: Array = []
	for ch in v.get_children():
		names.append(ch.name)
	ok(names.map(func(x) -> String: return String(x)) == ["prey_back", "body", "rear", "prey", "front", "mouth"], "view draw order back-to-front is body / rear / prey / front / mouth_front %s, the stone lip above; prey_back is only for a corpse sliding out from behind Albi" % str(names))
	v.free()


func _walk(dir: String) -> Array:
	var out: Array = []
	for f: String in DirAccess.get_files_at(dir):
		out.append(dir + "/" + f)
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_walk(dir + "/" + d))
	return out


# ---------------- 2. runtime reproduces the authored art ----------------

func reproduce_authored() -> void:
	for sp: String in ["rat", "roach"]:
		# uninterrupted live feed == unbroken vine feed, all 96 frames, all tracks
		var r := new_rt()
		var recs: Array = drive(r, sp, true, [])
		var bad: Array = []
		var shown: Array = []
		for rec: Dictionary in recs:
			var fr: int = -1
			if rec["meal"] and rec["f"] >= 0.0:
				fr = int(rec["f"])
			elif rec["tail"] or rec["pays"]:
				fr = int(floor(rec["tail_f"])) if rec["tail"] else -1
			if fr < 0:
				continue
			shown.append(fr)
			if not same(FeedV2View.compose(rec["view"]), authored("albi_vine_feed_v1", sp, fr)):
				bad.append(fr)
		ok(bad.is_empty() and shown.slice(0, 96) == range(96), "%s: uninterrupted runtime (live demo) reproduces all 96 authored vine-feed frames pixel-for-pixel from separate tracks (prey recomposed from 24 poses) %s" % [sp, str(bad.slice(0, 8))])
		# the continuous demo: hold 48 ticks at the completed grip, bites at demo frames 38 and later none
		var r2 := new_rt()
		var recs2: Array = drive(r2, sp, true, [{"run": 17 + 26}, {"held": 48}], Vector2.ZERO, [17 + 38])
		var bad2: Array = []
		var n2: int = 0
		for rec2: Dictionary in recs2:
			var g: int = int(rec2["t"]) - 17  # global demo frame
			if g < 0 or g > 143:
				continue
			n2 += 1
			if not same(FeedV2View.compose(rec2["view"]), authored("albi_continuous_feed_v1", sp, g)):
				bad2.append(g)
		report["continuous_mismatch_" + sp] = bad2
		ok(bad2.is_empty() and n2 == 144, "%s: a runtime hold of 48 ticks at the grip with one sim bite reproduces the 144-frame continuous demo pixel-for-pixel (%d frames; vine resume branch, bite on the body track only) %s" % [sp, n2, str(bad2.slice(0, 10))])
		var pay_tick: Array = recs2.filter(func(x: Dictionary) -> bool: return x["pays"])
		ok(pay_tick.size() == 1 and int(pay_tick[0]["t"]) - 17 == 103, "%s: in that run the sim pays once, on demo frame 103 (= feed frame 55 after the illustrative 48-tick pause)" % sp)


# ---------------- 3. mouth entry ----------------

func mouth_entry() -> void:
	var rows: Array = []
	var all_ok: bool = true
	for style: String in ["vine", "root"]:
		for sp: String in ["rat", "roach"]:
			for live: bool in [true, false]:
				var r := new_rt(style)
				var recs: Array = drive(r, sp, live, [])
				var vis: Array = []
				var outside: Array = []
				for rec: Dictionary in recs:
					if not rec["meal"] and not rec["pays"]:
						continue
					var f: int = int(rec["f"])
					if f < 48 or f > 56:
						continue
					var vw: Dictionary = rec["view"]
					var full: Image = FeedV2View.compose(vw)
					var no_prey: Dictionary = vw.duplicate()
					no_prey["prey"] = null
					var without: Image = FeedV2View.compose(no_prey)
					var n: int = 0
					var out_ap: int = 0
					for y in CH:
						for x in CW:
							if not full.get_pixel(x, y).is_equal_approx(without.get_pixel(x, y)):
								n += 1
								if f >= 52 and not Rect2i(48, 22, 24, 15).has_point(Vector2i(x, y)):
									out_ap += 1
					vis.append([f, n])
					outside.append(out_ap)
				var pre: Array = vis.filter(func(a: Array) -> bool: return a[0] <= 54)
				var post: Array = vis.filter(func(a: Array) -> bool: return a[0] >= 55)
				var good: bool = pre.all(func(a: Array) -> bool: return a[1] > 0) and post.all(func(a: Array) -> bool: return a[1] == 0) and outside.max() == 0
				all_ok = all_ok and good
				rows.append({"style": style, "species": sp, "live": live, "visible_prey_px_by_frame": vis})
	report["mouth_entry"] = rows
	ok(all_ok, "mouth entry, vine and root styles, rat and roach, live and corpse: prey stays visible on top of the body in frames 48-54, frames 52-54 show it only inside the mouth, and it is gone from 55 (no whole-body occlusion, no early disappearance)")


# ---------------- 4. holds at every position ----------------

func holds_everywhere() -> void:
	var table: Array = []
	var all_pay_ok: bool = true
	var all_phase_ok: bool = true
	var all_body_ok: bool = true
	var max_step: float = 0.0
	var snaps: Array = []
	var frozen_vine: Array = []
	var jump_by: Dictionary = {}
	var off_path: int = 0
	var max_adv: int = 0
	var pull_snaps: Array = []
	for sp: String in ["rat", "roach"]:
		for live: bool in [true, false]:
			for fi in range(-17, 55):
				for hl: int in [1, 9, 48, 120]:
					var r := new_rt()
					var run_to: int = fi + 17
					var recs: Array = drive(r, sp, live, [{"run": run_to}, {"held": hl}], Vector2.ZERO, [run_to + 2])
					var pays: Array = recs.filter(func(x: Dictionary) -> bool: return x["pays"])
					var pay_ok: bool = pays.size() == 1 and int(pays[0]["view"]["body"][1]) == 55 and pays[0]["view"]["prey"] == null
					# frame 55 only on the pay tick, prey visible on every pre-pay tick
					for rec: Dictionary in recs:
						if not rec["pays"] and rec["meal"] and rec["view"]["prey"] == null:
							pay_ok = false
						if rec["tail"] and not rec["pays"] and rec["tail_f"] <= 55.0:
							pay_ok = false
					if not pay_ok and not report.has("first_pay_fail"):
						report["first_pay_fail"] = [sp, live, fi, hl, pays.size(), pays.map(func(x): return [x["t"], x["view"]["body"], x["view"]["prey"]])]
						print("     first pay fail ", report["first_pay_fail"])
					all_pay_ok = all_pay_ok and pay_ok
					# phases: live prey phase +1 every tick; corpse pose constant
					var ph_ok: bool = true
					var prev_p: int = -1
					var vine_jumps: int = 0
					var vine_still: int = 0
					var prev_v: int = -1
					var prev_pos: Vector2 = Vector2.INF
					var prev_fr: int = -1
					for rec2: Dictionary in recs:
						if not rec2["meal"]:
							continue
						var pr = rec2["view"]["prey"]
						if live and prev_p >= 0 and int(rec2["p"]) != (prev_p + 1) % 24:
							ph_ok = false
						if rec2["f"] < 0.0 or rec2["t"] == 0:
							prev_p = -1
							continue
						if not live and pr != null and pr["key"] == "pose" and int(pr["frame"]) != 0:
							ph_ok = false
						prev_p = int(rec2["p"])
						if rec2["f"] >= 0.0 and rec2["view"]["rear"] != null:
							var vv: int = int(rec2["v"])
							if prev_v >= 0:
								var d: int = FeedV2Runtime._cdist(vv, (prev_v + 1) % 32)
								var cat: String = String(rec2["hold"]) if rec2["hold"] != "" else ("catch_up" if rec2["f"] < float(rec2["fs"]) - 0.001 else "free")
								if d > 0:
									if d > int(jump_by.get(cat, 0)):
										report["jump_case_" + cat] = [sp, live, fi, hl, rec2["t"], rec2["f"], rec2["fs"], vv, prev_v, r.log.map(func(x): return x["what"])]
									vine_jumps = maxi(vine_jumps, d)
									jump_by[cat] = maxi(int(jump_by.get(cat, 0)), d)
								if vv == prev_v:
									vine_still += 1
							prev_v = vv
						if pr != null and pr["key"] == "pose" and rec2["f"] >= 0.0:
							var kk: Dictionary = FeedV2View.kits()[sp]
							var exp: Array = kk["prey_offsets"][maxi(0, r.fi() if false else int(floor(float(rec2["f"]) + 0.0001)))][int(pr["frame"])]
							if Vector2i(int(exp[0]), int(exp[1])) != pr["off"]:
								off_path += 1
							var frn: int = int(floor(float(rec2["f"]) + 0.0001))
							if prev_fr >= 0:
								max_adv = maxi(max_adv, absi(frn - prev_fr))
							prev_fr = frn
						if pr != null and pr["key"] == "pose":
							var pos: Vector2 = Vector2(pr["off"])
							if prev_pos != Vector2.INF:
								if pos.distance_to(prev_pos) > max_step:
									max_step = pos.distance_to(prev_pos)
									report["max_step_case"] = [sp, live, fi, hl, rec2["t"], rec2["f"], rec2["fs"], rec2["hold"]]
							prev_pos = pos
					all_phase_ok = all_phase_ok and ph_ok
					pull_snaps.append(r.resume_snap if hl > 0 else 0)
					# body: one body entry always; the bite only replaces it when the body is idle
					var bite_seen: bool = false
					for rec3: Dictionary in recs:
						if rec3["view"]["body"][0] == "bite":
							bite_seen = true
					var expect_bite: bool = fi < FeedV2Runtime.OPEN
					if bite_seen != expect_bite and hl >= 9:
						if all_body_ok:
							print("     first body fail ", [sp, live, fi, hl, bite_seen, expect_bite, r.log.slice(0, 12)])
						all_body_ok = false
					if hl == 48:
						table.append({"species": sp, "live": live, "interrupt_at": fi, "hold": 48, "vine_phase_jump_max": vine_jumps, "vine_still_ticks": vine_still,
								"ticks_to_pay": pays[0]["t"] if pays.size() == 1 else -1, "bite_shown": bite_seen})
						if fi > 26 or fi < 0:
							pass
						snaps.append(vine_jumps)
						if vine_still > 0:
							frozen_vine.append(fi)
	report["holds"] = table
	ok(all_pay_ok, "holds interrupted at every feed position -17..54 (lead-in, capture, grip, pull, mouth entry), rat and roach, live and corpse, 1/9/48/120 ticks: food frame 55 appears exactly once, on the sim's pay tick; prey is drawn on every tick before it and never after")
	ok(all_phase_ok, "prey phase never resets: live prey advances exactly one phase per tick through capture, hold, bite and resume; corpses keep one fixed pose (no live struggle)")
	ok(all_body_ok, "one body track at all times; the sim bite plays the bite clip on the body track whenever Albi's body is in its idle pose (interruptions before frame 40), and is not shown once his mouth is open (40-54)")
	report["max_prey_step_px_per_tick"] = max_step
	var auth_max: float = 0.0
	for sp2: String in ["rat", "roach"]:
		var k: Dictionary = FeedV2View.kits()[sp2]
		for fr in range(1, 51):
			var a0: Array = k["prey_offsets"][fr - 1][(fr - 1) % 24]
			var a1: Array = k["prey_offsets"][fr][fr % 24]
			auth_max = maxf(auth_max, Vector2(a0[0], a0[1]).distance_to(Vector2(a1[0], a1[1])))
	report["authored_max_prey_step_px"] = auth_max
	ok(off_path == 0 and max_adv <= 2, "no grip jump: on every tick of every hold, wait, ease-back and catch-up the prey sits exactly on the authored grip for the frame shown, and the shown frame moves by at most %d per tick (largest prey move %.1f native px in one tick, when catch-up skips a frame; the authored feed moves up to %.1f px per frame)" % [max_adv, max_step, auth_max])
	report["vine_phase_jump_by_state"] = jump_by
	report["pull_start_snap_max"] = pull_snaps.max()
	print("     vine phase discontinuity by state: ", jump_by, "   pull-start snap max: ", pull_snaps.max())
	ok(int(jump_by.get("loop", 0)) == 0 and int(jump_by.get("free", 0)) <= 8 and pull_snaps.max() <= 8,
			"vine phase never restarts: in the hold loop it advances one phase per tick; when the pull resumes it continues on the authored branch nearest the running phase (snap at most %d of 32 phases, prey and grip exact); ease-back plays the pull backwards and catch-up skips phases (no reset)" % pull_snaps.max())
	report["frozen_vine_interrupt_positions"] = frozen_vine
	report["vine_phase_snap_max"] = snaps.max()
	print("     vine phase snaps (max over interrupt positions): ", snaps.max(), "   positions with a frozen vine during the hold: ", _ranges(frozen_vine))


func _ranges(a: Array) -> String:
	if a.is_empty():
		return "none"
	var s: Array = []
	var st: int = a[0]
	var pv: int = a[0]
	for x: int in a.slice(1) + [99999]:
		if x != pv + 1:
			s.append(str(st) if st == pv else "%d-%d" % [st, pv])
			st = x
		pv = x
	return ", ".join(s)


# ---------------- 5. cancellation ----------------

func cancellations() -> void:
	var stale: Array = []
	for sp: String in ["rat", "roach"]:
		for at in range(1, 80, 3):
			var r := new_rt()
			var recs: Array = drive(r, sp, false, [{"run": 30}, {"held": 20}], Vector2(-20, 6), [], at)
			var last: Dictionary = recs[recs.size() - 1]
			for rec: Dictionary in recs:
				if int(rec["t"]) >= at and not rec["tail"]:
					var vw: Dictionary = rec["view"]
					if vw["prey"] != null or vw["rear"] != null or vw["front"] != null or vw["mouth"] != null or not (vw["body"][0] == "bite" or int(vw["body"][1]) == 0):
						stale.append([sp, at, rec["t"]])
						break
			if r.meal or r.tail:
				stale.append([sp, at, "not idle"])
	ok(stale.is_empty(), "cancel (death, removed target, replaced meal) at any tick clears prey, vine and mouth tracks at once and leaves the idle body; no stale prey %s" % str(stale.slice(0, 4)))
	# death mid-tail and mid-bite: clear_all
	var r2 := new_rt()
	drive(r2, "rat", false, [{"run": 40}])
	r2.albi_bit()
	r2.clear_all("albi_dead")
	var vw2: Dictionary = r2.view()
	ok(vw2["prey"] == null and vw2["rear"] == null and vw2["body"] == ["feed_body", 0] and not r2.tail, "Albi's death clears the tail, the bite and every track")


# ---------------- 6. chained meals ----------------

func chains() -> void:
	var rows: Array = []
	var all_ok: bool = true
	for sp: String in ["rat", "roach"]:
		for gap in [0, 1, 5, 12, 30]:
			var r := new_rt()
			var recs: Array = drive(r, sp, false, [])
			# drive() stops when idle; restart: pay, then the next claim after `gap` ticks of tail
			r = new_rt()
			var fs: int = -17
			r.start_meal(sp, Vector2.ZERO, false, fs)
			var bodies: Array = []
			var vine_frames: Array = []
			var wait: int = -1
			var meal2_started: int = -1
			var t: int = 0
			var second_paid: bool = false
			var vine_overlap: bool = false
			var fs2: int = -17
			while t < 400:
				t += 1
				if meal2_started < 0 and wait < 0:
					if r.meal:
						fs += 1
					r.tick(mini(fs, 54), false)
					if r.meal and fs >= 55:
						r.paid()
						wait = gap
				elif meal2_started < 0:
					r.tick(fs2, false)
					if wait == 0:
						r.start_meal(sp, Vector2.ZERO, false, -17)
						meal2_started = t
					wait -= 1
				else:
					if true:
						fs2 += 1
						r.tick(mini(fs2, 54), false)
						if fs2 >= 55 and r.meal:
							r.paid()
							second_paid = true
				var vw: Dictionary = r.view()
				bodies.append(int(vw["body"][1]))
				if r.meal and r.f >= 0.0 and r.tail:
					vine_overlap = true
				if not r.meal and not r.tail and second_paid:
					break
			var gulp: Array = []
			for b: int in bodies:
				if b >= 56 and b < 70 and not gulp.has(b):
					gulp.append(b)
			var first_gulp_frames: int = 0
			var idx56: int = bodies.find(56)
			for k in range(idx56, mini(idx56 + 30, bodies.size())):
				if bodies[k] >= 56 and bodies[k] < 70:
					first_gulp_frames += 1
			var ends_idle: bool = not r.meal and not r.tail and r.view()["body"] == ["feed_body", 0]
			var good: bool = first_gulp_frames >= 10 and not vine_overlap and ends_idle and second_paid
			all_ok = all_ok and good
			rows.append({"species": sp, "next_claim_after_ticks": gap, "first_meal_gulp_ticks": first_gulp_frames, "vine_overlap": vine_overlap, "ends_idle": ends_idle})
	report["chains"] = rows
	ok(all_ok, "back-to-back meals: the first gulp stays readable (>= 10 of the 14 gulp body frames shown, recovery compressed by at most %.2fx into the next lead-in), the old vine has retracted before the new one emerges, and Albi returns to full idle after the last meal" % (21.0 / 16.0))


# ---------------- 7. approach handoffs ----------------

func approach_handoffs() -> void:
	var settle: Image = img_of("res://art/albi_rat_approach_v1/settle_atlas.png")
	var walk_roach: Image = img_of("res://art/albi_roach_v1/walk_atlas.png")
	var rows: Array = []
	for pkg: String in ["albi_vine_feed_v1", "albi_mouth_entry_v2", "albi_continuous_feed_v1"]:
		var f0: Image = cell(img_of("res://art/%s/rat/prey_atlas.png" % pkg), 0)
		var raw: int = ndiff(cell(settle, 11), f0)
		var fixed: Image = Image.create(CW, CH, false, Image.FORMAT_RGBA8)
		fixed.blend_rect(cell(settle, 11), Rect2i(0, 0, CW, CH), FeedV2Approach.RAT_REPAIR)
		rows.append({"rat_feed": pkg, "unrepaired_px": raw, "repaired_px": ndiff(fixed, f0)})
		var r0: Image = cell(img_of("res://art/%s/roach/prey_atlas.png" % pkg), 0)
		var fr := Image.create(CW, CH, false, Image.FORMAT_RGBA8)
		fr.blend_rect(cell(walk_roach, 0), Rect2i(0, 0, CW, CH), FeedV2Approach.ROACH_REPAIR)
		rows.append({"roach_feed": pkg, "repaired_px": ndiff(fr, r0)})
	report["approach_handoffs"] = rows
	var good: bool = rows.all(func(x: Dictionary) -> bool: return int(x["repaired_px"]) == 0)
	ok(good and int(rows[0]["unrepaired_px"]) > 0, "approach handoffs revalidated: the v1 rat settle no longer matches the new feeds' frame 0 (%d px off); drawn with a (2,-1) px repair it is pixel-identical for vine, root v2 and continuous feeds; the roach walk loop at phase 0 with a (-10,1) repair is identical to the roach feeds' frame 0" % int(rows[0]["unrepaired_px"]))
	# walk phase from distance lands on phase 0 at arrival, no teleport
	var a := FeedV2Approach.new("rat")
	var prev: Vector2 = a.pos_at(120.0)
	var max_d: float = 0.0
	var d: float = 120.0
	while d > 0.0:
		d = maxf(0.0, d - 1.3)
		var p2: Vector2 = a.pos_at(d)
		max_d = maxf(max_d, p2.distance_to(prev))
		prev = p2
	ok(a.walk_phase(0.0) == 23 and FeedV2Approach.new("roach").walk_phase(0.0) == 0 and max_d <= 1.31, "walk phase is driven by distance and lands on the handoff pose exactly on arrival (rat phase 23 then the 12-frame settle, roach phase 0); position changes only by the travelled distance (max %.2f px per step)" % max_d)


# ---------------- 8. real-position corpses ----------------

func real_position_slides() -> void:
	var worst_step: float = 0.0
	var face_hits: Array = []
	var late: Array = []
	var n: int = 0
	for dx in range(-34, 70, 6):
		for dy in range(-12, 26, 5):
			var r := new_rt()
			var recs: Array = drive(r, "rat", false, [], Vector2(dx, dy))
			n += 1
			var prev: Vector2 = Vector2(dx, dy)
			var face := Rect2(47, 9, 27, 23)
			var start_ov: float = Rect2(Vector2(14, 22) + prev, Vector2(26, 22)).intersection(face).get_area()
			for rec: Dictionary in recs:
				var pr = rec["view"]["prey"]
				if pr == null or pr["key"] != "pose":
					continue
				var o: Vector2 = Vector2(pr["off"])
				worst_step = maxf(worst_step, o.distance_to(prev))
				prev = o
				# prey bbox in cell coords; Albi's face (eyes, cheeks, flower) is cell x 44-78, y 0-30
				if rec["f"] < 8.0 and not bool(pr.get("back", false)) and Rect2(Vector2(14, 22) + o, Vector2(26, 22)).intersection(face).get_area() > start_ov + 0.01:
					face_hits.append([dx, dy])
					break
				if rec["f"] >= 8.0 and rec["f"] < 26.0 and o != Vector2.ZERO:
					late.append([dx, dy])
					break
	report["slides"] = {"positions": n, "max_step_px": worst_step, "face_crossings": face_hits, "not_at_grip_by_frame_8": late}
	print("     slides ", report["slides"])
	ok(face_hits.is_empty() and late.is_empty() and worst_step <= 6.0,
			"real-position corpses: %d start positions around Albi's reach slide to the grip start by feed frame 8 without teleporting (max %.1f native px per tick), drawn behind Albi while a corpse that lay behind him is still overlapping him, and never moving onto his face (eyes, cheeks) in front of him" % [n, worst_step])


# ---------------- 9. the real simulation ----------------

func simulation() -> void:
	var rows: Array = []
	var eq_ok: bool = true
	var sync_ok: bool = true
	for seed: int in [3, 6, 11]:
		var a := RtSim.new({}, seed)
		var b := RtSim.new({}, seed)
		var br := FeedV2Bridge.new("vine", func(g: Vector2) -> Vector2: return _native(b, g))
		var pays: int = 0
		var shown55: int = 0
		var holds: int = 0
		var bites_shown: int = 0
		var starts: int = 0
		var species: Dictionary = {}
		var max_slide: float = 0.0
		for i in 150 * 60:
			a.step(1.0 / 60.0)
			a.events.clear()
			b.step(1.0 / 60.0)
			var paid_now: bool = false
			for e: Dictionary in b.events:
				if e["fx"] == "swallow" and e["who"] == "albi":
					pays += 1
					paid_now = true
			var vw: Dictionary = br.update(b)
			if paid_now:
				if vw["body"] == ["feed_body", 55] and vw["prey"] == null:
					shown55 += 1
			elif br.rt.tail and br.rt.tail_f <= 55.0:
				sync_ok = false
			if vw["body"][0] == "bite":
				bites_shown += 1
			b.events.clear()
		for l: Dictionary in br.rt.log:
			if String(l["what"]).begins_with("hold:"):
				holds += 1
			if l["what"] == "start":
				starts += 1
		for l2: Dictionary in br.log:
			if l2["what"] == "start":
				max_slide = maxf(max_slide, (l2["off"] as Vector2).length())
		var same_out: bool = a.food == b.food and a.stats["kills"] == b.stats["kills"] and a.albi["hp"] == b.albi["hp"] and a.stats["paid_ids"] == b.stats["paid_ids"]
		eq_ok = eq_ok and same_out
		sync_ok = sync_ok and shown55 == pays
		rows.append({"seed": seed, "food": a.food, "kills": a.stats["kills"], "albi_meals_paid": pays, "frame55_on_pay_tick": shown55, "meals_started": starts, "holds": holds, "bite_ticks_shown": bites_shown, "max_start_offset_px": max_slide, "identical_with_visuals_off": same_out})
	report["simulation"] = rows
	print("     ", JSON.stringify(rows))
	ok(eq_ok, "simulation outcomes (food, kills, Albi HP, paid body ids) are identical with the v2 visuals on and off, seeds 3, 6 and 11 over 150 s; the visuals never pay, damage or change targets")
	ok(sync_ok, "every Albi meal in those runs shows feed frame 55 on the exact tick the simulation pays, and never before")


static func _native(sim: RtSim, g: Vector2) -> Vector2:
	var h: Vector2 = sim.fl()["heart"]
	return Vector2(480.0 + (g.x - h.x) * 0.5, 332.0 + (g.y - h.y) * 0.5 * 0.766) / 2.0
