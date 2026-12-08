extends "res://scenes/rt/v12/sewer_live_field.gd"
## 77.121+ (Will, 2026-12-08): the game is back on 77.105. This layer carries over the picks from the /v119/ rebuild:
## Albi's own six-petal pinwheel (Threat, Sight, Pierce, Rootvines, Quick Pull, Digestion), and the rest listed in
## docs/rt/LIVE_MAP_REBUILD_PLAN.md ("reverted to 77.105").

var AP: Dictionary = {}
var aranks: Dictionary = {}     # Albi's own tracks: albi_threat, vine_pierce
var pierce_cd := 0.0
var stabs: Array = []           # {t0, to}
var plus_ov: Node2D


func _ready() -> void:
	super._ready()
	AP = L["albi_plus"]
	plus_ov = Node2D.new()
	plus_ov.z_index = 5
	plus_ov.draw.connect(_draw_plus)
	ys.add_child(plus_ov)


func _process(dt: float) -> void:
	super._process(dt)
	if not over:
		_pierce(dt)
	plus_ov.queue_redraw()


# ---------------- Albi's own tracks ----------------
func own_val(id: String, r: int = -1) -> float:
	var D: Dictionary = AP[id]
	return float(D["base"]) + float(D["per_rank"]) * (aranks.get(id, 0) if r < 0 else r)


func own_cost(id: String) -> int:
	var D: Dictionary = AP[id]
	return int(ceil(float(D["cost_base"]) * pow(float(D["cost_growth"]), int(aranks.get(id, 0)))))


func albi_petal_state(id: String) -> Dictionary:
	if AP.has(id):
		var D: Dictionary = AP[id]
		var r: int = int(aranks.get(id, 0))
		var mx: int = int(D["max"])
		var st := {"rank": r, "max": mx, "label": String(D["label"]), "desc": String(D["description"]),
			"now": String(D["fmt"]) % own_val(id), "next": String(D["fmt"]) % own_val(id, mini(r + 1, mx)), "cost": own_cost(id)}
		if r >= mx:
			st["kind"] = "max"
			st["why"] = "Maxed"
		elif food < own_cost(id):
			st["kind"] = "poor"
			st["why"] = "Needs %d food" % own_cost(id)
		else:
			st["kind"] = "ok"
			st["why"] = ""
		return st
	var lg := book()
	var bs := book_state(id)
	var rk: int = lg.rank(id)
	var mx2: int = int(lg.upg[id]["max"])
	var k: String = {"ok": "ok", "owned": "max", "locked": "locked", "pending": "locked"}.get(String(bs["kind"]), "poor")
	return {"rank": rk, "max": mx2, "label": String(lg.tile(id).get("label", id)), "desc": String(lg.tile(id).get("description", "")),
		"now": lg.effect_text(id), "next": lg.effect_text(id, mini(rk + 1, mx2)), "cost": lg.upgrade_cost(id), "kind": k, "why": String(bs["why"])}


func albi_petal_buy(id: String) -> String:
	if AP.has(id):
		var st := albi_petal_state(id)
		if st["kind"] != "ok":
			return String(st["why"])
		food -= own_cost(id)
		aranks[id] = int(aranks.get(id, 0)) + 1
		return ""
	return book_buy(id)


func threat_r() -> float:
	return own_val("albi_threat")


## Threat: any mob inside the ring always goes for Albi.
func _plant_targets_near(p: Vector2, r: float) -> Dictionary:
	if hp > 0.0 and not AP.is_empty() and heart.distance_to(p) <= threat_r():
		return {"type": "albi", "ref": {}}
	return super._plant_targets_near(p, r)


## Pierce: rootvines that are not feeding stab the nearest mob inside Albi's root reach.
func _pierce(dt: float) -> void:
	pierce_cd = maxf(0.0, pierce_cd - dt)
	if pierce_cd > 0.0 or hp <= 0.0 or feeders.is_empty():
		return
	var active := int(J.get("vines", 1))
	var free := 0
	for si in mini(active, SOCKETS.size()):
		if String(feeders[SOCKETS[si]]["state"]) == "idle":
			free += 1
	if free <= 0:
		return
	var reach := float(J.get("vine_reach", L["feeders"]["vine_reach"]))
	var taken: Array = []
	for k in free:
		var best: Dictionary = {}
		var bd := reach
		for m: Dictionary in mobs:
			if m["dead"] or taken.has(m):
				continue
			var d := (m["holder"] as Node2D).position.distance_to(heart)
			if d < bd:
				bd = d
				best = m
		if best.is_empty():
			break
		taken.append(best)
		var to: Vector2 = (best["holder"] as Node2D).position + Vector2(0, -6)
		stabs.append({"t0": t, "to": to, "from": _nat(RVM["socket_native"][SOCKETS[k % SOCKETS.size()]])})
		_damage({"type": "mob", "ref": best}, own_val("vine_pierce"))
	if not taken.is_empty():
		pierce_cd = float(AP["vine_pierce"]["cooldown"])


func _draw_plus() -> void:
	for st: Dictionary in stabs.duplicate():
		var age: float = t - float(st["t0"])
		if age > 0.22:
			stabs.erase(st)
			continue
		var from: Vector2 = st["from"]
		var to: Vector2 = st["to"]
		var tip: Vector2 = from.lerp(to, minf(1.0, age / 0.08))
		var a: float = 1.0 - maxf(0.0, age - 0.08) / 0.14
		plus_ov.draw_line(from, tip, Color(0.13, 0.12, 0.09, a), 4.0)
		plus_ov.draw_line(from, tip, Color(0.37, 0.49, 0.17, a), 2.0)


# ---------------- Albi's pinwheel: six upgrade petals ----------------
func _ui_actions(W: Vector2) -> void:
	if sel != albi_unit:
		super._ui_actions(W)
		return
	ui.draw_rect(Rect2(Vector2.ZERO, W), Color(0.02, 0.04, 0.03, 0.25))
	var c := _ring_at(sel)
	var rr := _reg("ring")
	ui.draw_texture_rect_region(tx["pw"], Rect2((toui(heart) - rr.size * 0.5).round(), rr.size), rr)
	var pets: Array = AP["petals"]
	hover_act = -1
	for i in pets.size():
		var ang: float = -PI / 2.0 + TAU * i / pets.size()
		var pc: Vector2 = c + Vector2(cos(ang), sin(ang)) * PETAL_R
		var hr := Rect2(pc - Vector2(24, 24), Vector2(48, 48))
		hit.append([hr, "apetal:%d" % i])
		if hr.has_point(mouse):
			hover_act = i
	for i2 in pets.size():
		var id: String = pets[i2][0]
		var st := albi_petal_state(id)
		var ang2: float = -PI / 2.0 + TAU * i2 / pets.size()
		var vis := "normal"
		match String(st["kind"]):
			"locked":
				vis = "locked"
			"max":
				vis = "maxed"
		if i2 == hover_act and vis == "normal":
			vis = "hover"
		_leaf(c, ang2, vis, String(pets[i2][2]) if vis != "locked" else "padlock", float(st["rank"]) / maxf(1.0, float(st["max"])), st["kind"] == "max", i2 == hover_act, false)
	var br := _reg("badge")
	ui.draw_texture_rect_region(tx["pw"], Rect2((c - br.size).round(), br.size * 2.0), br)
	var lv := 1
	for pr: Array in pets:
		lv += int(albi_petal_state(String(pr[0]))["rank"])
	txt(c + Vector2(0, 6), str(lv), 15, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	txt(c + Vector2(0, -PETAL_R - 60), "Albie  ·  %d/%d HP  ·  %d food" % [ceili(hp), int(P["albi"]["hp"]), food], 17, C_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_round_btn(c + Vector2(cos(deg_to_rad(320)), sin(deg_to_rad(320))) * (PETAL_R + 58.0), "close", "close")
	_round_btn(c + Vector2(cos(deg_to_rad(220)), sin(deg_to_rad(220))) * (PETAL_R + 58.0), "up", "book:Hunt")
	_albi_extra_buttons(c, W)
	if hover_act >= 0:
		var hs := albi_petal_state(String(pets[hover_act][0]))
		var ang3: float = -PI / 2.0 + TAU * hover_act / pets.size()
		var lines: Array = [[String(pets[hover_act][1]), 17, C_TEXT, true], ["Rank %d / %d" % [hs["rank"], hs["max"]], 14, C_GOLD, true]]
		if hs["kind"] == "max":
			lines.append(["Maxed  ·  " + String(hs["now"]), 14, C_GOLD, false])
		else:
			lines.append([String(hs["now"]) + "  →  " + String(hs["next"]), 14, C_TEXT, false])
			lines.append(["Cost %d food%s" % [int(hs["cost"]), "" if hs["kind"] == "ok" else "  ·  " + String(hs["why"])], 14, C_GOLD if hs["kind"] == "ok" else C_BAD, true])
		_tip(c + Vector2(cos(ang3), sin(ang3)) * (PETAL_R + 110.0), lines)


## Hook for the Split Maw button (filled in by the transform step).
func _albi_extra_buttons(_c: Vector2, _W: Vector2) -> void:
	pass


func _do(a: String) -> void:
	if a.begins_with("apetal:"):
		var pets: Array = AP["petals"]
		var i := int(a.substr(7))
		if i < pets.size():
			var why := albi_petal_buy(String(pets[i][0]))
			_say(why if why != "" else "%s rank %d" % [String(pets[i][1]), int(albi_petal_state(String(pets[i][0]))["rank"])])
		return
	super._do(a)
