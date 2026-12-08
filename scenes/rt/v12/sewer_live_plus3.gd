extends "res://scenes/rt/v12/sewer_live_plus2.gd"
## 77.124 (Will):
##   - Map culling: only what is within the widest view (zoom_min) plus a margin is drawn / lit / animated; the whole
##     map keeps simulating (mobs, lairs, nests, plants are script data, not tied to visibility).
##   - Nests: 3 rat + 3 roach nests (floor drains, stand-in art) in far rooms. Each grows a small brood that mills
##     around it and now and then sends part of it at Albi. Plants can destroy a nest; it regrows later.

var NS: Dictionary = {}
var nests: Array = []
var cull_t := 0.0
var cull_static: Array = []     # [CanvasItem, Rect2 world AABB]


func _ready() -> void:
	super._ready()
	NS = L["nests"]
	_make_nests()
	_cull_build.call_deferred()


func _process(dt: float) -> void:
	super._process(dt)
	if not over:
		_nests_tick(dt)
	cull_t -= dt
	if cull_t <= 0.0:
		cull_t = float(L["cull"]["every"])
		_cull()


# ---------------- culling ----------------
func _view_rect() -> Rect2:
	var vs := get_viewport_rect().size / float(L["camera"]["zoom_min"]) * float(L["cull"]["margin"])
	return Rect2(cam.get_screen_center_position() - vs * 0.5, vs)


func _aabb(n: CanvasItem) -> Rect2:
	var gp := (n as Node2D).global_position if n is Node2D else Vector2.ZERO
	if n is Sprite2D:
		var s := n as Sprite2D
		if s.texture != null:
			return s.get_global_transform() * s.get_rect()
	elif n is PointLight2D:
		var l := n as PointLight2D
		var r := 64.0
		if l.texture != null:
			r = maxf(l.texture.get_width(), l.texture.get_height()) * l.texture_scale * 0.5
		return Rect2(gp - Vector2(r, r), Vector2(r, r) * 2.0)
	return Rect2(gp - Vector2(64, 64), Vector2(128, 128))


func _cull_build() -> void:
	cull_static = []
	var big := float(L["cull"]["big_px"])
	var leafy := func(n: Node) -> bool: return n is Sprite2D or n is PointLight2D or n is LightOccluder2D or n is GPUParticles2D
	for c in get_children():
		if c == ys or c is CanvasLayer:
			continue
		var items: Array = []
		if leafy.call(c):
			items.append(c)
		else:
			for ch in c.get_children():
				if leafy.call(ch):
					items.append(ch)
		for it in items:
			var bb := _aabb(it)
			if bb.size.x > big or bb.size.y > big:
				continue
			cull_static.append([it, bb])
	print("CULL static items: ", cull_static.size())


func _cull() -> void:
	var vr := _view_rect()
	for e: Array in cull_static:
		var n: CanvasItem = e[0]
		if not is_instance_valid(n):
			continue
		var on: bool = vr.intersects(e[1])
		if n is PointLight2D:
			(n as PointLight2D).enabled = on
		elif n is GPUParticles2D:
			(n as GPUParticles2D).emitting = on
			n.visible = on
		else:
			n.visible = on
	# y-sorted layer: props and moving actors alike, by position (Albi, the roots and the overlay always drawn)
	for it in ys.get_children():
		if it == rn or it == plus_ov or it == albi_holder or not (it is Node2D):
			continue
		var p: Vector2 = (it as Node2D).global_position
		(it as Node2D).visible = vr.grow(80).has_point(p)


# ---------------- nests ----------------
func _make_nests() -> void:
	var rooms: Array = M["rooms"].filter(func(r): return not r.get("hub", false) and Vector2(r["center"][0], r["center"][1]).distance_to(heart) >= float(NS["min_dist"]))
	var taken: Array = []
	for lr: Dictionary in lairs:
		taken.append((lr["holder"] as Node2D).position)
	for fac: String in ["rat", "roach"]:
		for k in int(NS[fac]["count"]):
			# the room farthest from everything already placed (spread around the map)
			var best: Dictionary = {}
			var bs := -1.0
			for r: Dictionary in rooms:
				var c := Vector2(r["center"][0], r["center"][1])
				var md := INF
				for q: Vector2 in taken:
					md = minf(md, c.distance_to(q))
				if md > bs:
					bs = md
					best = r
			if best.is_empty():
				break
			var pos := Vector2(best["center"][0], best["center"][1])
			if not walkable_at(pos):
				for sp: Dictionary in best.get("spawns", []):
					pos = Vector2(sp["pos"][0], sp["pos"][1])
					break
			taken.append(pos)
			nests.append(_nest(fac, pos, best))


func _nest(fac: String, pos: Vector2, room: Dictionary) -> Dictionary:
	var h := Node2D.new()
	h.position = pos
	ys.add_child(h)
	var s := Sprite2D.new()
	s.texture = load("res://art/goddot2_kit_v1/native/%s.png" % String(NS[fac]["art"]))
	s.centered = true
	s.position = Vector2(0, -4)
	s.scale = Vector2.ONE * 0.6
	s.light_mask = LightEngine.RAISED_MASK
	h.add_child(s)
	var hpn := float(NS["hp"])
	var rr: Array = NS["first_raid"]
	var n := {"holder": h, "sprite": s, "is_nest": true, "faction": fac, "hp": hpn, "max_hp": hpn, "dead": false, "flash": 0.0,
		"base_mod": Color.WHITE, "kind": fac, "brood": [], "brood_t": 0.0, "raid_t": rnd.randf_range(float(rr[0]), float(rr[1])),
		"room": int(room["id"]), "bb": room["bbox"], "regrow_at": 0.0, "food": int(NS["food"]), "reach": 0.0, "cd": 0.0,
		"state": "nest", "think": 99.0, "tier": 1, "dmg": 0.0, "chase": 0.0, "aggro": 0.0, "cool": 1.0, "speed": 0.0, "target": pos,
		"wait": 0.0, "ft": 0.0, "cell": 64, "frames": 1, "home": int(room["id"])}
	mobs.append(n)   # targetable by plants like any mob (its own tick, below)
	return n


func _nests_tick(dt: float) -> void:
	for n: Dictionary in nests:
		n["flash"] = maxf(0.0, float(n["flash"]) - dt)
		(n["sprite"] as Sprite2D).modulate = Color(2.2, 2.2, 2.2) if n["flash"] > 0.0 else Color.WHITE
		if n["dead"]:
			if t >= float(n["regrow_at"]):
				n["dead"] = false
				n["hp"] = n["max_hp"]
				(n["holder"] as Node2D).show()
				if not mobs.has(n):
					mobs.append(n)
				_say("A %s nest has regrown" % n["faction"])
			continue
		n["brood"] = (n["brood"] as Array).filter(func(m: Dictionary) -> bool: return not m["dead"])
		n["brood_t"] = float(n["brood_t"]) + dt
		if n["brood_t"] >= float(NS["brood_every"]) and (n["brood"] as Array).size() < int(NS["brood_cap"]):
			n["brood_t"] = 0.0
			var kinds: Array = NS[n["faction"]]["kinds"]
			var p: Vector2 = (n["holder"] as Node2D).position
			var off := Vector2(rnd.randf_range(-18, 18), rnd.randf_range(6, 16))
			var m := _make_mob(String(kinds[rnd.randi() % kinds.size()]), p + off if walkable_at(p + off) else p, _brood_tier(), int(n["room"]), n["bb"])
			m["state"] = "guard"
			m["nest"] = n
			(n["brood"] as Array).append(m)
		n["raid_t"] = float(n["raid_t"]) - dt
		if n["raid_t"] <= 0.0:
			var rr: Array = NS["raid_every"]
			n["raid_t"] = rnd.randf_range(float(rr[0]), float(rr[1]))
			var b: Array = n["brood"]
			var go := int(ceil(b.size() * float(NS["raid_share"])))
			for i in go:
				var m2: Dictionary = b[i]
				m2["state"] = "march"
				m2["faction"] = ""
				m2["raid"] = true
			if go > 0:
				n["brood"] = b.slice(go)
				stats["nest_raids"] = int(stats.get("nest_raids", 0)) + 1


## Nests stay put (they are in `mobs` only so plants can shoot them).
func _tick_mobs(dt: float) -> void:
	var keep: Array = mobs.filter(func(m: Dictionary) -> bool: return m.get("is_nest", false))
	for n in keep:
		mobs.erase(n)
	super._tick_mobs(dt)
	for n2 in keep:
		if not n2["dead"]:
			mobs.append(n2)


func _kill_mob(m: Dictionary) -> void:
	if m.get("is_nest", false):
		if m["dead"]:
			return
		m["dead"] = true
		m["regrow_at"] = t + float(NS["regrow"])
		(m["holder"] as Node2D).hide()
		mobs.erase(m)
		food += int(m["food"])
		stats["nests_down"] = int(stats.get("nests_down", 0)) + 1
		_kill_fx((m["holder"] as Node2D).position)
		_say("A %s nest is destroyed! (+%d food, it regrows later)" % [m["faction"], int(m["food"])])
		return
	super._kill_mob(m)


func _separate() -> void:
	var keep: Array = mobs.filter(func(m: Dictionary) -> bool: return m.get("is_nest", false))
	for n in keep:
		mobs.erase(n)
	super._separate()
	for n2 in keep:
		mobs.append(n2)
