class_name HexRules
extends RefCounted
## Rules for the hex test (fight + feeding prototype, 12/2). No drawing, no input:
## the scene (hex_test.gd) and the headless test both drive this class.
## All numbers come from res://data/hex_test.json.

const DATA_PATH: String = "res://data/hex_test.json"
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]

var data: Dictionary = {}
var radius: int = 3
var walls: Dictionary = {}
var albie_pos: Vector2i = Vector2i.ZERO
var albie_hp: int = 10
var albie_max: int = 10
var ap: int = 3
var turn: int = 1
var phase: String = "hunt"  # hunt, wave, won, lost
var roots: Dictionary = {}  # Vector2i -> true (Albie's own hex is always a root)
var gnawed: Dictionary = {}  # Vector2i -> pack id that will cut this root on its next turn
var clones: Array[Dictionary] = []
var packs: Array[Dictionary] = []
var meals: Dictionary = {"rat": 0, "roach": 0}
var lines: Array[String] = []
var stats: Dictionary = {}
var events: Array[Dictionary] = []  # things that just happened, for the scene to show: {"fx": name, "at": hex}
var _next_id: int = 1


func _init(custom: Dictionary = {}) -> void:
	data = custom if not custom.is_empty() else DataFile.load_json(DATA_PATH)
	reset()


func reset() -> void:
	radius = int(data.get("radius", 3))
	walls.clear()
	for w: Variant in data.get("walls", []):
		walls[Vector2i(int(w[0]), int(w[1]))] = true
	var a: Dictionary = data.get("albie", {})
	albie_max = int(a.get("hp", 10))
	albie_hp = albie_max
	ap = int(a.get("ap", 3))
	turn = 1
	phase = "hunt"
	roots = {albie_pos: true}
	gnawed.clear()
	clones.clear()
	packs.clear()
	meals = {"rat": 0, "roach": 0}
	lines.clear()
	events.clear()
	stats = {"swallows": 0, "messy_kills": 0, "clone_kills": 0, "feeds": [], "grown": [],
			"roots_grown": 0, "roots_cut": 0, "clones_lost": 0, "turns": 0}
	_next_id = 1
	_spawn_for_turn(turn)
	_say("Turn 1. Albie wakes up hungry.")


# ---------- hex helpers ----------

static func dist(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return (absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2


func in_board(h: Vector2i) -> bool:
	return dist(h, Vector2i.ZERO) <= radius


func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for q: int in range(-radius, radius + 1):
		for r: int in range(-radius, radius + 1):
			var h := Vector2i(q, r)
			if in_board(h):
				out.append(h)
	return out


func pack_at(h: Vector2i) -> Dictionary:
	for p: Dictionary in packs:
		if p["pos"] == h:
			return p
	return {}


func clone_at(h: Vector2i) -> Dictionary:
	for c: Dictionary in clones:
		if c["pos"] == h:
			return c
	return {}


func is_free(h: Vector2i) -> bool:
	return in_board(h) and not walls.has(h) and h != albie_pos \
			and pack_at(h).is_empty() and clone_at(h).is_empty()


## Root hexes still joined to Albie.
func connected() -> Dictionary:
	var seen: Dictionary = {albie_pos: true}
	var todo: Array[Vector2i] = [albie_pos]
	while not todo.is_empty():
		var h: Vector2i = todo.pop_back()
		for d: Vector2i in DIRS:
			var n: Vector2i = h + d
			if roots.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen


func cost(action: String) -> int:
	return int(data.get("costs", {}).get(action, 1))


func _albie(key: String, default: int) -> int:
	return int(data.get("albie", {}).get(key, default))


func _vermin(kind: String, key: String, default: Variant) -> Variant:
	return data.get("vermin", {}).get(kind, {}).get(key, default)


func _clone_num(type: String, key: String, default: Variant) -> Variant:
	return data.get("clones", {}).get(type, {}).get(key, default)


func playing() -> bool:
	return phase == "hunt" or phase == "wave"


func turns_to_wave() -> int:
	return maxi(0, int(data.get("wave_turn", 10)) - turn)


# ---------- what the player may do ----------

## Hexes where `action` is allowed right now. Feed actions are "feed_rat" / "feed_roach".
func targets(action: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not playing():
		return out
	for h: Vector2i in cells():
		if why_not(action, h) == "":
			out.append(h)
	return out


## "" if the action is allowed on that hex, otherwise the reason it is not.
func why_not(action: String, h: Vector2i) -> String:
	if not playing():
		return "The fight is over."
	var base: String = "feed" if action.begins_with("feed") else action
	if ap < cost(base):
		return "Not enough action points."
	if not in_board(h):
		return "Off the board."
	var p: Dictionary = pack_at(h)
	var c: Dictionary = clone_at(h)
	match base:
		"grow":
			if roots.has(h):
				return "Already a root."
			if walls.has(h):
				return "Solid wall."
			if not p.is_empty():
				return "Vermin are standing there."
			var live: Dictionary = connected()
			for d: Vector2i in DIRS:
				if live.has(h + d):
					return ""
			return "Roots grow from roots that reach Albie."
		"bite":
			if p.is_empty():
				return "Nothing to bite."
			if dist(h, albie_pos) != 1:
				return "Albie bites what is next to him."
			return ""
		"tongue":
			if p.is_empty():
				return "Nothing to pull."
			var dd: int = dist(h, albie_pos)
			if dd < 2 or dd > _albie("tongue_range", 3):
				return "Tongue reaches 2 to %d hexes." % _albie("tongue_range", 3)
			var step: Vector2i = _line_step(h)
			if step == Vector2i.ZERO:
				return "Tongue pulls in a straight line."
			var probe: Vector2i = albie_pos + step
			while probe != h:
				if walls.has(probe):
					return "A wall is in the way."
				probe += step
			if not is_free(albie_pos + step):
				return "The hex next to Albie on that line is taken."
			return ""
		"swallow":
			if p.is_empty():
				return "Nothing to swallow."
			if dist(h, albie_pos) != 1:
				return "Albie swallows what is next to him."
			if int(p["count"]) > _albie("swallow_max", 3):
				return "Too many to swallow whole. Get them to %d or fewer." % _albie("swallow_max", 3)
			return ""
		"bud":
			if h == albie_pos or not connected().has(h):
				return "Blanks bud on roots that reach Albie."
			if not c.is_empty() or not p.is_empty():
				return "That hex is taken."
			if clones.size() >= int(data.get("max_clones", 4)):
				return "Albie cannot support more clones."
			return ""
		"feed":
			var kind: String = action.trim_prefix("feed_")
			if c.is_empty() or c["type"] != "blank":
				return "Feed a blank."
			if not connected().has(h):
				return "That blank is cut off from Albie."
			if int(meals.get(kind, 0)) < 1:
				return "No %s meals in stock." % kind
			return ""
	return "Unknown action."


func _line_step(h: Vector2i) -> Vector2i:
	var d: Vector2i = h - albie_pos
	if d.x == 0 or d.y == 0 or d.x + d.y == 0:
		var n: int = dist(h, albie_pos)
		return Vector2i(d.x / n, d.y / n)
	return Vector2i.ZERO


## Carry out an action. Returns "" on success, or the reason it failed.
func act(action: String, h: Vector2i) -> String:
	var why: String = why_not(action, h)
	if why != "":
		return why
	var base: String = "feed" if action.begins_with("feed") else action
	ap -= cost(base)
	match base:
		"grow":
			roots[h] = true
			_fx("grow", h)
			stats["roots_grown"] += 1
			_say("A root pushes into the muck.")
		"bite":
			var p: Dictionary = pack_at(h)
			var dmg: int = maxi(0, _albie("bite_damage", 3) - int(_vermin(p["kind"], "armor", 0)))
			_fx("bite", h)
			_hurt_pack(p, dmg, "albie")
		"tongue":
			var p2: Dictionary = pack_at(h)
			_leave_hex(p2)
			p2["pos"] = albie_pos + _line_step(h)
			_fx("tongue", p2["pos"])
			_say("Tongue! %s land at Albie's feet." % _name(p2))
		"swallow":
			var p3: Dictionary = pack_at(h)
			var gain: int = int(data.get("meals", {}).get("clean", 2))
			meals[p3["kind"]] = int(meals.get(p3["kind"], 0)) + gain
			albie_hp = mini(albie_max, albie_hp + _albie("swallow_heal", 1))
			stats["swallows"] += 1
			_fx("gulp", h)
			_fx("heal", albie_pos)
			_say("GULP. %s swallowed whole: +%d %s meals." % [_name(p3), gain, p3["kind"]])
			_remove_pack(p3)
		"bud":
			var hp: int = int(_clone_num("blank", "hp", 2))
			clones.append({"id": _next_id, "pos": h, "type": "blank", "hp": hp, "max": hp, "fed": []})
			_next_id += 1
			_say("Albie buds a blank. Feed it to decide what it becomes.")
		"feed":
			var kind: String = action.trim_prefix("feed_")
			var c: Dictionary = clone_at(h)
			meals[kind] = int(meals[kind]) - 1
			c["fed"].append(kind)
			stats["feeds"].append(kind)
			if c["fed"].size() >= int(data.get("feeds_to_grow", 2)):
				_grow_up(c)
			else:
				_say("The blank gulps a %s meal. One more decides it." % kind)
	_check_end()
	return ""


func _grow_up(c: Dictionary) -> void:
	var fed: Array = c["fed"].duplicate()
	fed.sort()
	var key: String = "+".join(PackedStringArray(fed))
	var type: String = String(data.get("recipes", {}).get(key, "brute"))
	c["type"] = type
	c["max"] = int(_clone_num(type, "hp", 3))
	c["hp"] = c["max"]
	stats["grown"].append(type)
	_fx("burst", c["pos"])
	_say("The blank fed on %s grows into a %s!" % [key.replace("+", " and "), type.to_upper()])


# ---------- end of turn ----------

func end_turn() -> void:
	if not playing():
		return
	stats["turns"] = turn
	_clones_act()
	_check_end()
	if not playing():
		return
	_packs_act()
	_check_end()
	if not playing():
		return
	turn += 1
	ap = _albie("ap", 3)
	_spawn_for_turn(turn)
	if turn == int(data.get("wave_turn", 10)):
		phase = "wave"
		_say("THE WAVE. Everything in the pipes comes at once.")
	_say("Turn %d." % turn)
	_check_end()


func _clones_act() -> void:
	var live: Dictionary = connected()
	for c: Dictionary in clones.duplicate():
		if not live.has(c["pos"]):
			continue
		var type: String = c["type"]
		var dmg: int = int(_clone_num(type, "damage", 1))
		var reach: int = int(_clone_num(type, "range", 1))
		var pierce: bool = bool(_clone_num(type, "ignores_armor", false))
		var near: Array[Dictionary] = []
		for p: Dictionary in packs:
			if dist(p["pos"], c["pos"]) <= reach:
				near.append(p)
		if near.is_empty():
			continue
		if bool(_clone_num(type, "splash", false)):
			for p: Dictionary in near:
				_hurt_pack(p, _after_armor(dmg, p, pierce), type)
		else:
			# Clones go for the biggest pack in reach, which leaves small ones for Albie to swallow.
			near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a["count"] > b["count"] or (a["count"] == b["count"] and a["id"] < b["id"]))
			_hurt_pack(near[0], _after_armor(dmg, near[0], pierce), type)


func _after_armor(dmg: int, p: Dictionary, pierce: bool) -> int:
	return dmg if pierce else maxi(0, dmg - int(_vermin(p["kind"], "armor", 0)))


## What a pack will do on its turn: {"do": "cut"|"attack_albie"|"attack_clone"|"move"|"wait", ...}.
## The scene draws this as the pack's visible intent.
func plan(p: Dictionary) -> Dictionary:
	var pos: Vector2i = p["pos"]
	if gnawed.get(pos, -1) == p["id"] and roots.has(pos) and pos != albie_pos:
		return {"do": "cut", "at": pos}
	var dmg: int = pack_damage(p)
	# A Brute next door forces the fight.
	var live: Dictionary = connected()
	for c: Dictionary in clones:
		if dist(c["pos"], pos) == 1 and live.has(c["pos"]) and bool(_clone_num(c["type"], "taunt", false)):
			return {"do": "attack_clone", "clone": c["id"], "at": c["pos"], "damage": dmg}
	var target: Vector2i = albie_pos
	var target_clone: Dictionary = {}
	if String(_vermin(p["kind"], "target", "albie")) == "clone" and not clones.is_empty():
		var best: int = 999
		for c: Dictionary in clones:
			var d: int = dist(c["pos"], pos)
			if d < best or (d == best and c["id"] < int(target_clone.get("id", 999))):
				best = d
				target_clone = c
		target = target_clone["pos"]
	if dist(pos, target) == 1:
		if target_clone.is_empty():
			return {"do": "attack_albie", "at": albie_pos, "damage": dmg}
		return {"do": "attack_clone", "clone": target_clone["id"], "at": target, "damage": dmg}
	var step: Vector2i = _step_toward(pos, target)
	if step == pos:
		return {"do": "wait", "at": pos}
	var blocker: Dictionary = clone_at(step)
	if not blocker.is_empty():
		return {"do": "attack_clone", "clone": blocker["id"], "at": step, "damage": dmg}
	if not pack_at(step).is_empty():
		return {"do": "wait", "at": pos}
	return {"do": "move", "at": step, "gnaw": roots.has(step) and step != albie_pos}


func pack_damage(p: Dictionary) -> int:
	var per: int = maxi(1, int(_vermin(p["kind"], "per_damage", 4)))
	return 1 + (int(p["count"]) - 1) / per


## First step of a shortest path to a hex next to `target`. Walls block; clones and packs do not
## (the caller decides what happens when the step is taken up).
func _step_toward(from: Vector2i, target: Vector2i) -> Vector2i:
	var prev: Dictionary = {from: from}
	var todo: Array[Vector2i] = [from]
	var i: int = 0
	while i < todo.size():
		var h: Vector2i = todo[i]
		i += 1
		if dist(h, target) == 1:
			while prev[h] != from:
				h = prev[h]
			return h
		for d: Vector2i in DIRS:
			var n: Vector2i = h + d
			if prev.has(n) or not in_board(n) or walls.has(n) or n == albie_pos:
				continue
			prev[n] = h
			todo.append(n)
	return from


func _packs_act() -> void:
	for p: Dictionary in packs.duplicate():
		if not packs.has(p) or not playing():
			continue
		var todo: Dictionary = plan(p)
		match String(todo["do"]):
			"cut":
				roots.erase(todo["at"])
				gnawed.erase(todo["at"])
				stats["roots_cut"] += 1
				_fx("chew", todo["at"])
				_say("%s chew through a root!" % _name(p))
			"attack_albie":
				albie_hp -= int(todo["damage"])
				_fx("hurt", albie_pos)
				_say("%s bite Albie for %d." % [_name(p), int(todo["damage"])])
				_check_end()
			"attack_clone":
				var c: Dictionary = _clone_by_id(int(todo["clone"]))
				if c.is_empty():
					continue
				c["hp"] = int(c["hp"]) - int(todo["damage"])
				_fx("bite", c["pos"])
				_say("%s bite the %s for %d." % [_name(p), c["type"], int(todo["damage"])])
				var back: int = int(_clone_num(c["type"], "retaliate", 0))
				if int(c["hp"]) <= 0:
					clones.erase(c)
					stats["clones_lost"] += 1
					_say("The %s is torn apart." % c["type"])
				if back > 0:
					_say("Acid sprays back.")
					_hurt_pack(p, back, c["type"])
			"move":
				_leave_hex(p)
				p["pos"] = todo["at"]
				if bool(todo.get("gnaw", false)):
					gnawed[p["pos"]] = p["id"]


func _clone_by_id(id: int) -> Dictionary:
	for c: Dictionary in clones:
		if c["id"] == id:
			return c
	return {}


func _hurt_pack(p: Dictionary, dmg: int, by: String) -> void:
	if dmg <= 0:
		if by == "albie":
			_say("Albie's teeth skid off the shells.")
		return
	p["count"] = int(p["count"]) - dmg
	if by != "albie":
		_fx("acid" if by == "vat" else "bite", p["pos"])
	if int(p["count"]) > 0:
		if by == "albie":
			_say("CHOMP. %s left." % _name(p))
		return
	var gain: int = int(data.get("meals", {}).get("messy", 1))
	meals[p["kind"]] = int(meals.get(p["kind"], 0)) + gain
	if by == "albie":
		stats["messy_kills"] += 1
		_say("Albie chews the last of the %s to bits: +%d %s meal." % [plural(p["kind"]).to_lower(), gain, p["kind"]])
	else:
		stats["clone_kills"] += 1
		_say("The %s finishes off the %s: +%d %s meal." % [by, plural(p["kind"]).to_lower(), gain, p["kind"]])
	_remove_pack(p)


func _leave_hex(p: Dictionary) -> void:
	if gnawed.get(p["pos"], -1) == p["id"]:
		gnawed.erase(p["pos"])


func _remove_pack(p: Dictionary) -> void:
	_leave_hex(p)
	packs.erase(p)


func _spawn_for_turn(t: int) -> void:
	for s: Variant in data.get("spawns", []):
		if int(s["turn"]) != t:
			continue
		var at := Vector2i(int(s["at"][0]), int(s["at"][1]))
		var spot: Vector2i = at
		if not is_free(spot):
			for d: Vector2i in DIRS:
				if is_free(at + d):
					spot = at + d
					break
		if not is_free(spot):
			continue
		var p: Dictionary = {"id": _next_id, "kind": String(s["kind"]), "count": int(s["count"]), "pos": spot}
		_next_id += 1
		packs.append(p)
		_say("%s crawl out of a pipe." % _name(p))


func spawns_left() -> int:
	var n: int = 0
	for s: Variant in data.get("spawns", []):
		if int(s["turn"]) > turn:
			n += 1
	return n


func _check_end() -> void:
	if not playing():
		return
	if albie_hp <= 0:
		albie_hp = 0
		phase = "lost"
		_say("Albie wilts. The floor is lost... for now.")
	elif phase == "wave" and packs.is_empty() and spawns_left() == 0:
		phase = "won"
		_say("The tide is held. This floor belongs to Albie.")


func _name(p: Dictionary) -> String:
	return "%s x%d" % [plural(String(p["kind"])), int(p["count"])]


static func plural(kind: String) -> String:
	return kind.capitalize() + ("es" if kind.ends_with("ch") else "s")


func _fx(name: String, at: Vector2i) -> void:
	events.append({"fx": name, "at": at})


func _say(line: String) -> void:
	lines.append(line)
	if lines.size() > 200:
		lines.pop_front()


## One line for the playtest log.
func summary() -> Dictionary:
	var out: Dictionary = stats.duplicate(true)
	out["result"] = phase
	out["turn"] = turn
	out["albie_hp"] = albie_hp
	return out
