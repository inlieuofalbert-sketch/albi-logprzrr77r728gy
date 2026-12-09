extends "res://scenes/rt/v12/sewer_live_plus3.gd"
## 77.125 (Will): Albi's bonded first-year mage is the playable character.
##   - The mage spawns beside Albi on a walkable tile and owns movement, facing, casting, hurt and faint.
##   - WASD / arrows (the keys that used to pan the camera) move him 8 ways at one speed, sliding along walls
##     (the map's walkable grid is the collision). The camera follows him; drag, wheel and H (find Albi) still work,
##     and moving again re-centres on him.
##   - Q casts the starter bolt toward the mouse. It fires once, at the cast's release marker (frame 5 counted from 1).
##     Cast frames already draw the wand flash, so nothing extra is drawn on release.
##   - Mobs can target him. Hurt plays once on a nonlethal hit; at 0 HP he faints: cancels an unreleased cast,
##     can't move or cast, holds the last fainted frame. (No recovery flow exists yet: he stays down until a
##     new run. Flagged for Will.)
##   - Albi stays rooted at the colony's centre with his feeding, roots and plants; colony controls are unchanged.
##   - Art: mage_bonded_v1 (PixelLab), 256x256 cells, pivot (128,224), rows s sw w nw n ne e se. No walk cycle in the
##     pack: while moving he shows frame 0 of the idle in his facing (temporary).

const MG := "res://art/mage_bonded_v1/"
var MD: Dictionary = {}
var MAN: Dictionary = {}
var mage: Dictionary = {}
var mage_tex: Dictionary = {}
var bolts: Array = []        # {pos, dir, left}
var hits: Array = []         # {pos, t0}
var follow_mage := true
var mage_log: Array = []     # test record: {t, what}
var steady: Array = []       # idle: per row/frame x correction (art px)
var auto_t := 0.0
var walk_t := 0.0


func _ready() -> void:
	super._ready()
	MD = L["mage"]
	MAN = JSON.parse_string(FileAccess.get_file_as_string(MG + "manifest.json"))
	for a: String in MAN["actions"]:
		mage_tex[a] = load(MG + String(MAN["actions"][a]["atlas"]))
	steady = JSON.parse_string(FileAccess.get_file_as_string(MG + "idle_steady.json"))["idle_x"]
	_spawn_mage()
	cam_target = (mage["holder"] as Node2D).position
	cam.position = cam_target
	_say("You are %s, Albi's bonded mage sniper. WASD move. Stand still and he channels Seed Shots on his own; Q fires at the mouse" % MD["name"])
	if OS.get_environment("LIVE_MAGE_TEST") == "1":
		_mage_test.call_deferred()


# ---------------- spawn ----------------
func _spawn_mage() -> void:
	var off := Vector2(MD["spawn_offset"][0], MD["spawn_offset"][1])
	var at := heart + off
	if not _mage_fits(at):
		var found := false
		for r in range(8, 200, 6):
			for k in 16:
				var q := heart + Vector2(cos(k * TAU / 16.0), sin(k * TAU / 16.0)) * r
				if _mage_fits(q) and q.distance_to(heart) > 24.0:
					at = q
					found = true
					break
			if found:
				break
	var h := Node2D.new()
	h.position = at
	ys.add_child(h)
	var s := Sprite2D.new()
	s.centered = false
	s.region_enabled = true
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2.ONE * float(MD["scale"])
	s.offset = -Vector2(MAN["pivot"][0], MAN["pivot"][1])   # ground pivot on the holder = the collision ground point
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	eng.add_caster(h, s, 12)
	# 77.129 a contact shadow that walks with him, green channel light + sparks
	var FX: Dictionary = MD["fx"]
	var sh := Sprite2D.new()
	sh.texture = eng.falloff("tight")
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sh.modulate = Color(0, 0, 0, float(FX["shadow"][1]))
	sh.scale = Vector2(float(FX["shadow"][0]) / 256.0 * 1.6, float(FX["shadow"][0]) * 0.42 / 256.0 * 1.6)
	sh.position = Vector2(0, -1)
	sh.show_behind_parent = true
	sh.light_mask = 0
	h.add_child(sh)
	h.move_child(sh, 0)
	var gc := Color(FX["color"][0], FX["color"][1], FX["color"][2])
	var gl: PointLight2D = eng.add_light({"id": "will_magic", "type": "glow", "falloff": "soft", "pos": [at.x, at.y - 20], "range": float(FX["light_range"][0]),
		"energy": 0.0, "color": FX["color"], "height": 18, "actor_shadows": true})
	var ps := GPUParticles2D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 9.0
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 35.0
	pm.initial_velocity_min = 8.0
	pm.initial_velocity_max = 22.0
	pm.gravity = Vector3(0, -10, 0)
	pm.scale_min = 0.02
	pm.scale_max = 0.05
	pm.color = gc
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 1))
	cr.set_color(1, Color(1, 1, 1, 0))
	var ct := GradientTexture1D.new()
	ct.gradient = cr
	pm.color_ramp = ct
	ps.process_material = pm
	ps.texture = eng.falloff("tight")
	ps.amount = int(FX["sparks"])
	ps.lifetime = 0.9
	ps.emitting = false
	ps.position = Vector2(0, -24)
	var addm := CanvasItemMaterial.new()
	addm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	addm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	ps.material = addm
	h.add_child(ps)
	mage = {"glow": gl, "sparks": ps, "flash_t": 0.0, "holder": h, "sprite": s, "hp": float(MD["hp"]), "max_hp": float(MD["hp"]), "dead": false, "flash": 0.0,
		"dir": 0, "act": "idle", "at": 0.0, "released": false, "aim": Vector2.DOWN, "moving": false}
	_mage_frame()
	mage_log.append({"t": t, "what": "spawn", "pos": at, "albi_d": at.distance_to(heart)})


func _mage_fits(p: Vector2) -> bool:
	var r := float(MD["radius"])
	for o: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r * 0.6), Vector2(0, -r * 0.6)]:
		if not walkable_at(p + o):
			return false
	return true


func _dir_of(v: Vector2) -> int:
	return posmod(int(round((rad_to_deg(v.angle()) - 90.0) / 45.0)), 8)   # rows: s sw w nw n ne e se


# ---------------- camera + movement (WASD now moves the mage) ----------------
func _camera(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _cam_ms) / 1000.0, 0.0, 0.1) if _cam_ms > 0 else 0.016
	_cam_ms = now
	var h: Node2D = mage["holder"]
	if follow_mage:
		cam_target = h.position + Vector2(0, -16)
	cam_target = cam_target.clamp(Vector2.ZERO, world_size())
	cam.position = cam.position.lerp(cam_target, minf(1.0, dt * 10.0))


func _mage_move(dt: float) -> void:
	var v := Vector2.ZERO
	if mode != "journal":
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1
	if mage.has("force_v"):
		v = mage["force_v"]
	mage["moving"] = false
	if v != Vector2.ZERO and String(mage["act"]) == "cast" and not mage["released"]:
		_mage_set("idle")   # moving breaks the channel
		mage_log.append({"t": t, "what": "channel_cancel"})
	if v == Vector2.ZERO or mage["dead"] or String(mage["act"]) == "cast" or String(mage["act"]) == "fainted":
		return
	v = v.normalized()   # same speed diagonally
	mage["dir"] = _dir_of(v)
	mage["moving"] = true
	follow_mage = true
	var h: Node2D = mage["holder"]
	var step := v * float(MD["speed"]) * dt
	var p := h.position
	if _mage_fits(p + step):
		p += step
	elif _mage_fits(p + Vector2(step.x, 0)):
		p += Vector2(step.x, 0)
	elif _mage_fits(p + Vector2(0, step.y)):
		p += Vector2(0, step.y)
	h.position = p


# ---------------- animation ----------------
func _mage_frame() -> void:
	var act := String(mage["act"])
	var show := act
	var el0 := float(mage["at"])
	if act == "idle" and mage["moving"]:
		show = "walk"
		el0 = walk_t
	var A: Dictionary = MAN["actions"][show]
	var times: Array = A["per_frame_seconds"]
	var fr := 0
	if true:
		var el := el0
		var total := 0.0
		for x in times:
			total += float(x)
		if bool(A["loop"]):
			el = fmod(el, total)
		var acc := 0.0
		fr = times.size() - 1
		for i in times.size():
			acc += float(times[i])
			if el < acc:
				fr = i
				break
	mage["frame"] = fr
	var cell := Vector2(MAN["cell"][0], MAN["cell"][1])
	var s: Sprite2D = mage["sprite"]
	s.texture = mage_tex[show]
	s.region_rect = Rect2(Vector2(fr, int(mage["dir"])) * cell, cell)
	var dx := 0.0
	if show == "idle" and not steady.is_empty():
		dx = float(steady[int(mage["dir"])][fr])
	s.offset = -Vector2(MAN["pivot"][0], MAN["pivot"][1]) + Vector2(dx, 0)
	s.modulate = Color(2.0, 2.0, 2.0) if float(mage["flash"]) > 0.0 else Color.WHITE


func _magic_fx(dt: float) -> void:
	var FX: Dictionary = MD["fx"]
	var h: Node2D = mage["holder"]
	var gl: PointLight2D = mage["glow"]
	var ps: GPUParticles2D = mage["sparks"]
	var chanl: bool = String(mage["act"]) == "cast" and not bool(mage["released"])
	var need: float = maxf(0.01, float(MD["spells"][String(mage.get("spell", "seed"))].get("channel", 0.0)))
	var k: float = clampf(float(mage.get("chan", 0.0)) / need, 0.0, 1.0) if chanl else 0.0
	mage["flash_t"] = maxf(0.0, float(mage["flash_t"]) - dt)
	var fl: float = float(mage["flash_t"]) / maxf(0.01, float(FX["release_flash"]))
	var e: float = lerpf(float(FX["light_energy"][0]), float(FX["light_energy"][1]), k) if chanl else 0.0
	e = maxf(e, float(FX["light_energy"][1]) * 1.3 * fl)
	var r: float = lerpf(float(FX["light_range"][0]), float(FX["light_range"][1]), maxf(k, fl))
	gl.enabled = e > 0.01
	gl.energy = e
	gl.texture_scale = r / 128.0
	gl.position = h.position + Vector2(0, -20)
	for Ld: Dictionary in eng.lights:
		if Ld["node"] == gl:
			Ld["range"] = r
			Ld["base_energy"] = e
	ps.emitting = chanl
	ps.amount_ratio = 0.3 + 0.7 * k


func _mage_anim(dt: float) -> void:
	_magic_fx(dt)
	walk_t = walk_t + dt if mage["moving"] else 0.0
	if String(mage["act"]) == "cast" and not mage["released"]:
		var lk: Dictionary = mage.get("lock", {})
		if not lk.is_empty() and not lk["dead"]:
			mage["dir"] = _dir_of((lk["holder"] as Node2D).position - (mage["holder"] as Node2D).position)
	mage["flash"] = maxf(0.0, float(mage["flash"]) - dt)
	mage["at"] = float(mage["at"]) + dt
	var act := String(mage["act"])
	if act != "idle":
		var A: Dictionary = MAN["actions"][act]
		var total := 0.0
		for x in A["per_frame_seconds"]:
			total += float(x)
		if act == "cast" and not mage["released"]:
			var rel_t := 0.0
			for i in int(A["peak_frame"]):
				rel_t += float(A["per_frame_seconds"][i])
			# 77.128 channel: hold the wind-up frame (the one before release) until the channel completes
			var hold_t: float = rel_t - float(A["per_frame_seconds"][int(A["peak_frame"]) - 1]) * 0.5
			var need: float = float(MD["spells"][String(mage.get("spell", "seed"))].get("channel", 0.0))
			if float(mage["at"]) >= hold_t and float(mage.get("chan", 0.0)) < need:
				mage["chan"] = float(mage.get("chan", 0.0)) + dt
				mage["at"] = hold_t
			if float(mage["at"]) >= rel_t:
				mage["released"] = true
				_release_bolt()
		if float(mage["at"]) >= total and not bool(A["hold_last"]):
			_mage_set("idle")
	_mage_frame()


func _mage_set(act: String) -> void:
	mage["act"] = act
	mage["at"] = 0.0
	if act == "cast":
		mage["released"] = false


# ---------------- casting: the starter bolt ----------------
func mage_cast(at_world: Vector2, spell: String = "seed", target: Dictionary = {}) -> String:
	if mage["dead"] or String(mage["act"]) == "fainted":
		return "fainted"
	if String(mage["act"]) == "cast":
		return "busy"   # one cast per input; no buffering
	var h: Node2D = mage["holder"]
	var SP: Dictionary = MD["spells"][spell]
	var aim := at_world - (h.position + Vector2(SP["from"][0], SP["from"][1]))
	if aim.length() < 1.0:
		aim = Vector2.DOWN
	mage["aim"] = aim.normalized()
	mage["dir"] = _dir_of(aim)
	mage["spell"] = spell
	mage["lock"] = target
	mage["chan"] = 0.0
	_mage_set("cast")
	mage_log.append({"t": t, "what": "cast", "spell": spell})
	return ""


func _release_bolt() -> void:
	var sp := String(mage.get("spell", "seed"))
	var B: Dictionary = MD["spells"][sp]
	var h: Node2D = mage["holder"]
	var lk: Dictionary = mage.get("lock", {})
	if not lk.is_empty() and not lk["dead"]:
		var a2: Vector2 = (lk["holder"] as Node2D).position + Vector2(0, -6) - (h.position + Vector2(B["from"][0], B["from"][1]))
		if a2.length() > 1.0:
			mage["aim"] = a2.normalized()
	var from := h.position + Vector2(B["from"][0], B["from"][1]) + (mage["aim"] as Vector2) * 10.0
	bolts.append({"pos": from, "dir": mage["aim"], "left": float(B["range"]), "spell": sp,
		"light": eng.add_light({"id": "seed_bolt", "type": "glow", "falloff": "soft", "pos": [from.x, from.y], "range": float(MD["fx"]["bolt_light"]),
			"energy": 0.7, "color": MD["fx"]["color"], "height": 12, "actor_shadows": false})})
	mage["flash_t"] = float(MD["fx"]["release_flash"])
	mage_log.append({"t": t, "what": "release", "frame": int(MAN["actions"]["cast"]["peak_frame"])})


func _drop_bolt_light(b: Dictionary) -> void:
	var l: Variant = b.get("light")
	if l != null:
		eng.lights = eng.lights.filter(func(e: Dictionary) -> bool: return e["node"] != l)
		if is_instance_valid(l):
			(l as Node).queue_free()
		b.erase("light")


func _bolts_tick(dt: float) -> void:
	for b: Dictionary in bolts.duplicate():
		var B: Dictionary = MD["spells"][String(b["spell"])]
		var stepv: Vector2 = (b["dir"] as Vector2) * float(B["speed"]) * dt
		b["pos"] = (b["pos"] as Vector2) + stepv
		b["left"] = float(b["left"]) - stepv.length()
		if b.has("light") and is_instance_valid(b["light"]):
			(b["light"] as PointLight2D).position = b["pos"]
		var hitm: Dictionary = {}
		for m: Dictionary in mobs:
			if m["dead"]:
				continue
			if (m["holder"] as Node2D).position.distance_to(b["pos"]) <= float(B["hit_radius"]) + (14.0 if m.get("is_nest", false) or m.get("is_lair", false) else 0.0):
				hitm = m
				break
		if not hitm.is_empty():
			_damage({"type": "mob", "ref": hitm}, float(B["damage"]))
			hits.append({"pos": b["pos"], "t0": t, "art": B["art"]})
			_drop_bolt_light(b)
			bolts.erase(b)
			mage_log.append({"t": t, "what": "bolt_hit", "spell": b["spell"]})
		elif float(b["left"]) <= 0.0 or not walkable_at(b["pos"]):
			hits.append({"pos": b["pos"], "t0": t, "art": B["art"]})
			_drop_bolt_light(b)
			bolts.erase(b)


func _draw_plus() -> void:
	super._draw_plus()
	var dirs := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	for b: Dictionary in bolts:
		var T: Dictionary = pfx["travel"][String(MD["spells"][String(b["spell"])]["art"])]
		var dv: Vector2 = b["dir"]
		var dn: String = dirs[posmod(int(round(dv.angle() / (PI / 4.0))), 8)]
		var fr: Array = T["frames"][dn][int(t * 12.0) % 4]
		var pv := Vector2(T["pivot"][0], T["pivot"][1]) * 0.5
		plus_ov.draw_texture_rect_region(_tex(PFX + String(T["atlas"])), Rect2((b["pos"] as Vector2) - pv, Vector2(fr[2], fr[3]) * 0.5), Rect2(fr[0], fr[1], fr[2], fr[3]))
	var I: Dictionary = pfx["impacts"]
	for hh: Dictionary in hits.duplicate():
		var k := int((t - float(hh["t0"])) * float(I["fps_suggestion"]))
		if k >= 8:
			hits.erase(hh)
			continue
		var r: Array = I["frames"][String(hh["art"])][k]
		plus_ov.draw_texture_rect_region(_tex(PFX + String(I["atlas"])), Rect2((hh["pos"] as Vector2) - Vector2(8, 8), Vector2(16, 16)), Rect2(r[0], r[1], r[2], r[3]))


# ---------------- damage, hurt, faint ----------------
func _plant_targets_near(p: Vector2, r: float) -> Dictionary:
	var best := super._plant_targets_near(p, r)
	if mage.is_empty() or mage["dead"]:
		return best
	if not best.is_empty() and String(best["type"]) == "albi" and heart.distance_to(p) <= threat_r():
		return best   # Albi's Threat ring still wins
	var md := (mage["holder"] as Node2D).position.distance_to(p)
	if md <= r and (best.is_empty() or md < _tpos(best).distance_to(p)):
		return {"type": "mage", "ref": mage}
	return best


func _damage(tg: Dictionary, dmg: float) -> void:
	if String(tg["type"]) != "mage":
		super._damage(tg, dmg)
		return
	if mage["dead"]:
		return
	mage["hp"] = float(mage["hp"]) - dmg
	mage["flash"] = 0.1
	_blood_hit((mage["holder"] as Node2D).position + Vector2(0, -20))
	if float(mage["hp"]) <= 0.0:
		mage["hp"] = 0.0
		mage["dead"] = true   # mobs stop targeting him (_alive reads ref.dead)
		mage["released"] = true   # cancels an unreleased spell
		mage["dir"] = int(mage["dir"])
		_mage_set("fainted")
		mage_log.append({"t": t, "what": "faint"})
		_say("%s fainted! Albi's colony fights on." % MD["name"])
	elif String(mage["act"]) != "fainted":
		_mage_set("hurt")   # interrupts a cast; an unreleased bolt is dropped
		mage["released"] = true
		mage_log.append({"t": t, "what": "hurt"})


# ---------------- loop + input ----------------
func _process(dt: float) -> void:
	super._process(dt)
	if mage.is_empty():
		return
	if not over:
		_mage_move(dt)   # dt already carries the pause / x2 / x4 time scale
	_mage_anim(dt)
	_bolts_tick(dt)
	_auto_attack(dt)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and not over and mode != "journal":
		var k := (e as InputEventKey).keycode
		for sp: String in MD["spells"]:
			if k == OS.find_keycode_from_string(String(MD["spells"][sp]["key"])):
				var why := mage_cast(_world_at(get_viewport().get_mouse_position()), sp)
				if why == "fainted":
					_say("%s has fainted" % MD["name"])
				return
		if k == KEY_H:
			follow_mage = false   # find Albi: the camera stays on him until the mage moves
	if e is InputEventMouseMotion and press_down and (dragging or (e as InputEventMouseMotion).position.distance_to(press_at) > 8.0):
		follow_mage = false
	super._unhandled_input(e)


# ---------------- LIVE_MAGE_TEST=1: scripted check, prints MAGE lines ----------------
func _mage_test() -> void:
	var tw := get_tree()
	var auto_was: bool = bool(MD["auto"]["on"])
	MD["auto"]["on"] = false
	var h: Node2D = mage["holder"]
	print("MAGE spawn at %s, %.0f px from Albi, walkable=%s" % [h.position.round(), h.position.distance_to(heart), _mage_fits(h.position)])
	for _i in 20:
		await tw.process_frame
	# eight directions
	var names := ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
	var vecs := [Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]
	for i in 8:
		var p0 := h.position
		mage["force_v"] = vecs[i]
		for _j in 20:
			await tw.process_frame
		mage.erase("force_v")
		var moved := h.position - p0
		print("MAGE dir %s: facing row %d (%s), moved %.1f px, speed %.0f px/s" % [names[i], int(mage["dir"]), names[int(mage["dir"])], moved.length(), moved.length() / (20.0 / 60.0)])
		await tw.process_frame
	# wall slide: walk west for 3 s
	mage["force_v"] = Vector2(-1, 0)
	for _j in 180:
		await tw.process_frame
	mage.erase("force_v")
	print("MAGE after 3 s west: %s, fits=%s" % [h.position.round(), _mage_fits(h.position)])
	# casting: two presses in a row, then one after it ends
	var n0 := mage_log.filter(func(e): return e["what"] == "release").size()
	print("MAGE cast 1: '%s'" % mage_cast(h.position + Vector2(100, 0)))
	await tw.process_frame
	print("MAGE cast 2 during cast: '%s'" % mage_cast(h.position + Vector2(100, 0)))
	for _j in 140:
		await tw.process_frame
	print("MAGE releases from 2 presses: %d, act now %s" % [mage_log.filter(func(e): return e["what"] == "release").size() - n0, mage["act"]])
	var rel: Array = mage_log.filter(func(e): return e["what"] == "release")
	print("MAGE release frame index (0-based): %d" % int(rel[-1]["frame"]))
	# a mob in the line of fire
	var target := _make_mob("rat", h.position + Vector2(60, 0), 1, -1, [0, 0, 1, 1])
	target["state"] = "nest"   # keep it still for the test
	var hp0 := float(target["hp"])
	mage_cast(h.position + Vector2(60, -8))
	for _j in 140:
		await tw.process_frame
	print("MAGE bolt: rat hp %.1f -> %.1f (dead=%s)" % [hp0, float(target["hp"]), target["dead"]])
	# hurt
	_damage({"type": "mage", "ref": mage}, 5.0)
	print("MAGE hit 5: hp %.0f, act %s" % [mage["hp"], mage["act"]])
	for _j in 30:
		await tw.process_frame
	print("MAGE after hurt: act %s" % mage["act"])
	# faint during an unreleased cast
	mage_cast(h.position + Vector2(100, 0))
	await tw.process_frame
	var r0 := mage_log.filter(func(e): return e["what"] == "release").size()
	_damage({"type": "mage", "ref": mage}, 999.0)
	for _j in 90:
		await tw.process_frame
	var p1 := h.position
	mage["force_v"] = Vector2(1, 0)
	for _j in 30:
		await tw.process_frame
	mage.erase("force_v")
	print("MAGE fainted: act %s frame %d/7, releases after faint %d, moved %.1f, cast -> '%s'" % [mage["act"], int(mage["frame"]), mage_log.filter(func(e): return e["what"] == "release").size() - r0, h.position.distance_to(p1), mage_cast(h.position + Vector2(50, 0))])
	mage["dead"] = false
	mage["hp"] = mage["max_hp"]
	_mage_set("idle")
	for sp: String in ["seed"]:
		var nb := bolts.size()
		mage_cast(h.position + Vector2(400, 0), sp)
		var maxd := 0.0
		var start := h.position
		for _j in 160:
			await tw.process_frame
			for b in bolts:
				if String(b["spell"]) == sp:
					maxd = maxf(maxd, (b["pos"] as Vector2).distance_to(start))
		print("MAGE %s: flew about %.0f px (range %d)" % [sp, maxd, int(MD["spells"][sp]["range"])])
	MD["auto"]["on"] = auto_was
	target["dead"] = true
	(target["holder"] as Node2D).hide()
	for k3 in [60.0, 170.0, 280.0]:
		var tr := _make_mob("rat", h.position + Vector2(k3, 0), 1, -1, [0, 0, 1, 1])
		tr["state"] = "nest"
		var n1 := mage_log.size()
		for _j in 160:
			await tw.process_frame
		var casts: Array = mage_log.slice(n1).filter(func(e): return e["what"] == "cast")
		print("MAGE auto at %d px: casts %s" % [int(k3), str(casts.map(func(e): return e["spell"]))])
		tr["dead"] = true
		(tr["holder"] as Node2D).hide()
	# moving cancels a channel
	var tr2 := _make_mob("rat", h.position + Vector2(120, 0), 1, -1, [0, 0, 1, 1])
	tr2["state"] = "nest"
	mage_cast(h.position + Vector2(120, 0), "seed", tr2)
	for _j in 30:
		await tw.process_frame
	var rr0 := mage_log.filter(func(e): return e["what"] == "release").size()
	mage["force_v"] = Vector2(0, 1)
	for _j in 5:
		await tw.process_frame
	mage.erase("force_v")
	print("MAGE move during channel: act %s, cancelled %s, released %d" % [mage["act"], mage_log.any(func(e): return e["what"] == "channel_cancel"), mage_log.filter(func(e): return e["what"] == "release").size() - rr0])
	print("MAGE colony: vine_meals %d, food %d, sprouts %d, defenders %d, albi hp %.0f" % [int(stats.get("vine_meals", 0)), food, sprouts.size(), defenders.size(), hp])



## 77.127 (Will): Will auto-attacks while standing still: the nearest mob in Seed range, spell picked by distance.
func _auto_attack(dt: float) -> void:
	var A: Dictionary = MD.get("auto", {})
	if over or not bool(A.get("on", false)) or mage["dead"] or mage["moving"] or String(mage["act"]) != "idle":
		auto_t = 0.0
		return
	auto_t += dt
	if auto_t < float(A["gap"]):
		return
	var h: Node2D = mage["holder"]
	var SP: Dictionary = MD["spells"]
	var far := 0.0
	for k: String in SP:
		far = maxf(far, float(SP[k]["range"]))
	var best: Dictionary = {}
	var bd := far
	for m: Dictionary in mobs:
		if m["dead"] or not (m["holder"] as Node2D).visible and not m.get("is_nest", false):
			continue
		var d := (m["holder"] as Node2D).position.distance_to(h.position)
		if d < bd:
			bd = d
			best = m
	if best.is_empty():
		return
	var pick := ""
	var pr := INF
	for k2: String in SP:
		var r := float(SP[k2]["range"])
		if bd <= r * 0.95 and r < pr:
			pr = r
			pick = k2
	if pick == "":
		return
	auto_t = 0.0
	mage_cast((best["holder"] as Node2D).position + Vector2(0, -6), pick, best)
