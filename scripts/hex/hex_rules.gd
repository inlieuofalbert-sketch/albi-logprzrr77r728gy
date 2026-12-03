class_name HexRules
extends RefCounted
## Rules for the hex test, hive version (12/2 evening). No drawing, no input:
## the scene (hex_test.gd) and the headless test both drive this class.
## All numbers come from res://data/hex_test.json.
##
## The Leyline Pot (the "heart" in this code) sits on the centre hex and makes energy every turn. Plants cost energy to wake;
## a plant that is not woken sleeps through the turn. The heart's grabbing root snatches a small
## pack, which is then absorbed (meals, heal) or handed alive to a plant (each type reacts).
## Meals are spent to place roots or to feed blanks.
##
## Pipes version (12/2 night): nothing comes out of a pipe until the player opens it. Every pipe
## shows an offer (which vermin, how many). Opening one pushes the tide meter up; the meter also
## creeps up each turn. When it is full, or when the player calls it, a major wave pours out of the
## pipes. The floor is won when roots cover it and two major waves have been beaten.
## The piece on the centre hex is the clone of Albie that the leyline grew ("heart" in this code).

const DATA_PATH: String = "res://data/hex_test.json"
const DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]
const HELD: Vector2i = Vector2i(50, 50)  # off-board place for the pack in the heart's grip

var data: Dictionary = {}
var radius: int = 3
var walls: Dictionary = {}
var heart_pos: Vector2i = Vector2i.ZERO
var heart_hp: int = 10
var heart_max: int = 10
var energy: int = 4
var turn: int = 1
var phase: String = "hunt"  # hunt, wave (a major wave is on the board), won, lost
var pipes: Array[Dictionary] = []  # {pos, offer (key into data.offers)}
var tide: int = 0
var wave_no: int = 0  # major waves launched
var waves_beaten: int = 0
var rng := RandomNumberGenerator.new()
var _told_cover: bool = false
var roots: Dictionary = {}  # Vector2i -> true (the heart's own hex is always a root)
var gnawed: Dictionary = {}  # Vector2i -> pack id that will cut this root on its next turn
var plants: Array[Dictionary] = []  # {id, pos, type, hp, max, fed, awake, buff}
var packs: Array[Dictionary] = []  # {id, kind, count, pos, held}
var held_since: int = 0  # turn the held pack was grabbed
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
	heart_max = _heart("hp", 10)
	heart_hp = heart_max
	energy = _heart("energy", 4)
	turn = 1
	phase = "hunt"
	roots = {heart_pos: true}
	gnawed.clear()
	plants.clear()
	packs.clear()
	held_since = 0
	meals = {"rat": _meal("start_rat", 4), "roach": _meal("start_roach", 0)}
	tide = 0
	wave_no = 0
	waves_beaten = 0
	_told_cover = false
	if data.has("seed"):
		rng.seed = int(data["seed"])
	else:
		rng.randomize()
	pipes.clear()
	var first: Array = data.get("start_offers", [])
	var i: int = 0
	for at: Variant in data.get("pipes", []):
		var offer: String = String(first[i]) if i < first.size() else _roll_offer()
		pipes.append({"pos": Vector2i(int(at[0]), int(at[1])), "offer": offer})
		i += 1
	lines.clear()
	events.clear()
	stats = {"absorbed": 0, "live_feeds": [], "plant_kills": 0, "feeds": [], "grown": [],
			"roots_placed": 0, "roots_cut": 0, "plants_lost": 0, "wakes": 0, "energy_unspent": 0, "turns": 0,
			"opened": [], "tide_at_waves": [], "waves_called": 0, "peak_vermin": 0}
	_next_id = 1
	_say("Turn 1. The leyline grows a little Albie in the old pot. He is hungry. Open a pipe.")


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


func plant_at(h: Vector2i) -> Dictionary:
	for c: Dictionary in plants:
		if c["pos"] == h:
			return c
	return {}


## The pack in the heart's grip, or {}.
func held() -> Dictionary:
	for p: Dictionary in packs:
		if bool(p.get("held", false)):
			return p
	return {}


## True once the held pack has been reeled in (the turn after the grab).
func held_ready() -> bool:
	return not held().is_empty() and held_since < turn


func is_free(h: Vector2i) -> bool:
	return in_board(h) and not walls.has(h) and h != heart_pos \
			and pack_at(h).is_empty() and plant_at(h).is_empty()


## Root hexes still joined to the heart.
func connected() -> Dictionary:
	var seen: Dictionary = {heart_pos: true}
	var todo: Array[Vector2i] = [heart_pos]
	while not todo.is_empty():
		var h: Vector2i = todo.pop_back()
		for d: Vector2i in DIRS:
			var n: Vector2i = h + d
			if roots.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen


## [hexes covered by roots that reach the heart, hexes that can be covered].
func coverage() -> Array[int]:
	var live: Dictionary = connected()
	var total: int = 0
	var have: int = 0
	for h: Vector2i in cells():
		if walls.has(h):
			continue
		total += 1
		if live.has(h):
			have += 1
	return [have, total]


## Energy the heart makes each turn: a base amount, plus 1 for every few hexes of living root.
func income() -> int:
	var per: int = _heart("roots_per_energy", 0)
	return _heart("energy", 4) + (0 if per < 1 else (coverage()[0] - 1) / per)


func meal_total() -> int:
	return int(meals.get("rat", 0)) + int(meals.get("roach", 0))


func cost(action: String) -> int:
	return int(data.get("costs", {}).get(action, 0))


func _heart(key: String, default: int) -> int:
	return int(data.get("heart", {}).get(key, default))


func _meal(key: String, default: int) -> int:
	return int(data.get("meals", {}).get(key, default))


func _vermin(kind: String, key: String, default: Variant) -> Variant:
	return data.get("vermin", {}).get(kind, {}).get(key, default)


func _plant_num(type: String, key: String, default: Variant) -> Variant:
	return data.get("plants", {}).get(type, {}).get(key, default)


func playing() -> bool:
	return phase == "hunt" or phase == "wave"


func _tide(key: String, default: Variant) -> Variant:
	return data.get("tide", {}).get(key, default)


func tide_max() -> int:
	return int(_tide("max", 12))


func pipe_at(h: Vector2i) -> Dictionary:
	for p: Dictionary in pipes:
		if p["pos"] == h:
			return p
	return {}


## The offer waiting behind a pipe: {name, risk, packs: [[kind, count]], tide}.
func offer_of(pipe: Dictionary) -> Dictionary:
	return data.get("offers", {}).get(String(pipe.get("offer", "")), {})


## Every vermin on the board, counted one by one.
func vermin_count() -> int:
	var n: int = 0
	for p: Dictionary in packs:
		n += int(p["count"])
	return n


func _roll_offer() -> String:
	var offers: Dictionary = data.get("offers", {})
	# Safe pipes sustain you: there is always at least one low-risk pipe to open.
	var has_low: bool = false
	for p: Dictionary in pipes:
		if String(offer_of(p).get("risk", "")) == "Low":
			has_low = true
	var total: float = 0.0
	for k: String in offers:
		total += float(offers[k].get("weight", 1))
	var roll: float = rng.randf() * total
	var pick: String = ""
	for k: String in offers:
		pick = k
		roll -= float(offers[k].get("weight", 1))
		if roll <= 0.0:
			break
	if not has_low:
		for k: String in offers:
			if String(offers[k].get("risk", "")) == "Low":
				return k
	return pick


## Meals a pack is worth: one per vermin that came out of the pipe, plus a bonus for a clean take.
## Major-wave packs are worth almost nothing.
func meal_value(p: Dictionary, clean: bool) -> int:
	if bool(p.get("wave", false)):
		return int(_tide("wave_meals", 1))  # wave vermin are frenzied skin and bone: the pipes are the food
	var born: int = int(p.get("born", p["count"]))
	return born + _meal("clean_bonus", 2) if clean else born


# ---------- what the player may do ----------

## Hexes where `action` is allowed right now.
## Actions: grow, bud, feed_rat, feed_roach, wake, grab, absorb, hand, open.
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
	if energy < cost(base):
		return "Not enough energy this turn."
	if not in_board(h):
		return "Off the board."
	var p: Dictionary = pack_at(h)
	var c: Dictionary = plant_at(h)
	var live: Dictionary = connected()
	match base:
		"grow":
			if meal_total() < 1:
				return "No meals to grow with. Roots grow when Albie is fed."
			if live.has(h):
				return "Already a root."
			if walls.has(h):
				return "Solid wall."
			if not p.is_empty():
				return "Vermin are standing there."
			if roots.has(h):
				return ""  # a cut-off root may be regrown into
			for d: Vector2i in DIRS:
				if live.has(h + d):
					return ""
			return "Roots grow from roots that reach the pot."
		"bud":
			if h == heart_pos or not live.has(h):
				return "Seedlings bud on roots that reach the pot."
			if not c.is_empty() or not p.is_empty():
				return "That hex is taken."
			if plants.size() >= int(data.get("max_plants", 5)):
				return "The pot cannot support more plants."
			return ""
		"feed":
			var kind: String = action.trim_prefix("feed_")
			if c.is_empty() or c["type"] != "blank":
				return "Feed a seedling."
			if not live.has(h):
				return "That seedling is cut off from the pot."
			if int(meals.get(kind, 0)) < 1:
				return "No %s meals in stock." % kind
			if c["fed"].size() + 1 >= int(data.get("feeds_to_grow", 2)):
				var would: Array = c["fed"].duplicate()
				would.append(kind)
				would.sort()
				var full: String = _full(String(data.get("recipes", {}).get("+".join(PackedStringArray(would)), "brute")))
				if full != "":
					return full
			return ""
		"wake":
			if c.is_empty():
				return "Wake a plant."
			if not live.has(h):
				return "That plant is cut off from the pot."
			if bool(c["awake"]):
				return "Already awake this turn."
			return ""
		"grab":
			if not held().is_empty():
				return "The root is already holding a pack."
			if p.is_empty():
				return "Nothing to grab."
			if dist(h, heart_pos) > _heart("grab_range", 2):
				return "The grabbing root reaches %d hexes from the pot." % _heart("grab_range", 2)
			if int(p["count"]) > _heart("grab_max", 3):
				return "Too many to hold. Get them to %d or fewer." % _heart("grab_max", 3)
			return ""
		"absorb":
			if held().is_empty():
				return "Grab a pack first."
			if not held_ready():
				return "The root is still reeling them in. Next turn."
			if h != heart_pos:
				return "Click the pot to absorb the held pack."
			return ""
		"open":
			var pipe: Dictionary = pipe_at(h)
			if pipe.is_empty():
				return "Open a pipe: the round holes at the edge of the floor."
			if not p.is_empty() or not c.is_empty():
				return "Something is standing on that pipe."
			if phase == "wave":
				return "The pipes are roaring. Beat the wave first."
			return ""
		"hand":
			if held().is_empty():
				return "Grab a pack first."
			if not held_ready():
				return "The root is still reeling them in. Next turn."
			if c.is_empty():
				return "Hand the held pack to a plant."
			if not live.has(h):
				return "That plant is cut off from the pot."
			if c["type"] == "blank":
				return _full(String(data.get("live_growth", {}).get(String(held()["kind"]), "brute")))
			return ""
	return "Unknown action."


## Carry out an action. Returns "" on success, or the reason it failed.
func act(action: String, h: Vector2i) -> String:
	var why: String = why_not(action, h)
	if why != "":
		return why
	var base: String = "feed" if action.begins_with("feed") else action
	energy -= cost(base)
	match base:
		"grow":
			var kind: String = "rat" if int(meals.get("rat", 0)) >= int(meals.get("roach", 0)) else "roach"
			meals[kind] = int(meals[kind]) - 1
			roots[h] = true
			_fx("grow", h)
			stats["roots_placed"] += 1
			_say("A root pushes into the muck.")
		"bud":
			var hp: int = int(_plant_num("blank", "hp", 2))
			plants.append({"id": _next_id, "pos": h, "type": "blank", "hp": hp, "max": hp, "fed": [], "awake": false, "buff": 0})
			_next_id += 1
			_say("A seedling buds. Feed it to decide what it becomes.")
		"feed":
			var kind2: String = action.trim_prefix("feed_")
			var c: Dictionary = plant_at(h)
			meals[kind2] = int(meals[kind2]) - 1
			c["fed"].append(kind2)
			stats["feeds"].append(kind2)
			if c["fed"].size() >= int(data.get("feeds_to_grow", 2)):
				var fed: Array = c["fed"].duplicate()
				fed.sort()
				var key: String = "+".join(PackedStringArray(fed))
				_grow_up(c, String(data.get("recipes", {}).get(key, "brute")), key.replace("+", " and "))
			else:
				_say("The seedling gulps a %s meal. One more decides it." % kind2)
		"wake":
			var c2: Dictionary = plant_at(h)
			c2["awake"] = true
			stats["wakes"] += 1
			_say("The %s stirs. It will act this turn." % _label(c2))
		"grab":
			var p: Dictionary = pack_at(h)
			_leave_hex(p)
			_fx("tongue", h)
			p["pos"] = HELD
			p["held"] = true
			held_since = turn
			_say("A root whips out and snatches %s. They will bite until they are eaten." % _name(p))
		"open":
			_open(pipe_at(h))
		"absorb":
			var p2: Dictionary = held()
			var gain: int = meal_value(p2, true)
			meals[p2["kind"]] = int(meals.get(p2["kind"], 0)) + gain
			heart_hp = mini(heart_max, heart_hp + _heart("absorb_heal", 1))
			stats["absorbed"] += 1
			_fx("gulp", heart_pos)
			_fx("heal", heart_pos)
			_say("Little Albie swallows %s whole: +%d %s meals. Upstairs, the other Albie's cheeks bulge." % [_name(p2), gain, p2["kind"]])
			packs.erase(p2)
		"hand":
			var p3: Dictionary = held()
			var c3: Dictionary = plant_at(h)
			_live_feed(c3, p3)
			packs.erase(p3)
	_check_end()
	return ""


func count_of(type: String) -> int:
	var n: int = 0
	for c: Dictionary in plants:
		if c["type"] == type:
			n += 1
	return n


## "" if another plant of this type may grow, otherwise why not. Variety has to come from varied prey.
func _full(type: String) -> String:
	var cap: int = int(data.get("max_per_type", 99))
	if count_of(type) >= cap:
		return "The hive already has %d %ss. Different prey grows different plants." % [cap, type.capitalize()]
	return ""


func _grow_up(c: Dictionary, type: String, ate: String) -> void:
	c["type"] = type
	c["max"] = int(_plant_num(type, "hp", 3))
	c["hp"] = c["max"]
	stats["grown"].append(type)
	_fx("burst", c["pos"])
	_say("The seedling fed on %s grows into a %s!" % [ate, type.to_upper()])


## A plant eats a pack alive. Seedlings grow on the spot; grown plants get their own boost.
func _live_feed(c: Dictionary, p: Dictionary) -> void:
	var kind: String = p["kind"]
	stats["live_feeds"].append(c["type"])
	_fx("gulp", c["pos"])
	if c["type"] == "blank":
		_grow_up(c, String(data.get("live_growth", {}).get(kind, "brute")), "live %s" % plural(kind).to_lower())
		return
	var gain: int = meal_value(p, false)
	meals[kind] = int(meals.get(kind, 0)) + gain
	c["buff"] = int(data.get("buff_turns", 2))
	c["hp"] = c["max"]
	var what: String = {"brute": "It FRENZIES: double damage", "spitter": "It OVERLOADS: longer shots that punch through shells",
			"vat": "It SWELLS: double acid"}.get(c["type"], "It surges")
	_say("The %s eats %s alive. %s for %d turns. +%d %s meals." % [c["type"], _name(p), what, int(c["buff"]), gain, kind])


# ---------- end of turn ----------

func end_turn() -> void:
	if not playing():
		return
	stats["turns"] = turn
	stats["energy_unspent"] += energy
	_plants_act()
	_check_end()
	if not playing():
		return
	_packs_act()
	_check_end()
	if not playing():
		return
	turn += 1
	energy = income()
	for c: Dictionary in plants:
		c["awake"] = false
		if int(c["buff"]) > 0:
			c["buff"] = int(c["buff"]) - 1
	_say("Turn %d." % turn)
	if phase == "hunt":
		tide = mini(tide_max(), tide + int(_tide("per_turn", 1)))
		if tide >= tide_max():
			_launch_wave(false)
	stats["peak_vermin"] = maxi(int(stats["peak_vermin"]), vermin_count())
	_check_end()


func _open(pipe: Dictionary) -> void:
	var offer: Dictionary = offer_of(pipe)
	var names: Array[String] = []
	for pk: Variant in offer.get("packs", []):
		_spawn(String(pk[0]), int(pk[1]), pipe["pos"], false)
		names.append("%s x%d" % [plural(String(pk[0])), int(pk[1])])
	stats["opened"].append(String(pipe["offer"]))
	tide = mini(tide_max(), tide + int(offer.get("tide", 1)))
	_say("Albie opens a pipe: %s pour out. The tide rises to %d/%d." % [" and ".join(PackedStringArray(names)), tide, tide_max()])
	pipe["offer"] = ""
	pipe["offer"] = _roll_offer()
	stats["peak_vermin"] = maxi(int(stats["peak_vermin"]), vermin_count())
	if tide >= tide_max():
		_say("The tide is full. The major wave comes at the end of this turn.")


## The player may call the major wave before the meter is full: it is smaller the emptier the meter.
func call_wave() -> String:
	if not playing():
		return "The fight is over."
	if phase == "wave":
		return "A major wave is already here."
	stats["waves_called"] += 1
	_launch_wave(true)
	_check_end()
	return ""


## How big the next major wave would be right now, as a list of [kind, count].
func wave_preview() -> Array:
	var fill: float = float(tide) / float(maxi(1, tide_max()))
	var low: float = float(_tide("early_floor", 0.5))
	var k: float = (low + (1.0 - low) * fill) * (1.0 + float(_tide("grow_per_wave", 0.25)) * wave_no)
	var out: Array = []
	for pk: Variant in _tide("wave", []):
		out.append([String(pk[0]), maxi(2, int(round(float(pk[1]) * k)))])
	return out


func _launch_wave(called: bool) -> void:
	var wave: Array = wave_preview()
	stats["tide_at_waves"].append(tide)
	wave_no += 1
	phase = "wave"
	_say("%s Everything in the pipes comes at once." % ("ALBIE CALLS THE WAVE." if called else "THE TIDE IS FULL."))
	var i: int = 0
	for pk: Variant in wave:
		if pipes.is_empty():
			break
		_spawn(String(pk[0]), int(pk[1]), pipes[i % pipes.size()]["pos"], true)
		i += 1
	tide = 0


func plant_damage(c: Dictionary) -> int:
	var dmg: int = int(_plant_num(c["type"], "damage", 1))
	if int(c["buff"]) > 0:
		dmg *= int(_plant_num(c["type"], "buff_damage", 1))
	return dmg


func plant_range(c: Dictionary) -> int:
	var reach: int = int(_plant_num(c["type"], "range", 1))
	if int(c["buff"]) > 0:
		reach += int(_plant_num(c["type"], "buff_range", 0))
	return reach


func _plants_act() -> void:
	var live: Dictionary = connected()
	for c: Dictionary in plants.duplicate():
		if not bool(c["awake"]) or not live.has(c["pos"]):
			continue
		var type: String = c["type"]
		var dmg: int = plant_damage(c)
		var reach: int = plant_range(c)
		var pierce: bool = bool(_plant_num(type, "ignores_armor", false)) \
				or (int(c["buff"]) > 0 and bool(_plant_num(type, "buff_pierce", false)))
		var near: Array[Dictionary] = []
		for p: Dictionary in packs:
			if not bool(p.get("held", false)) and dist(p["pos"], c["pos"]) <= reach:
				near.append(p)
		if near.is_empty():
			continue
		if bool(_plant_num(type, "splash", false)):
			for p: Dictionary in near:
				_hurt_pack(p, _after_armor(dmg, p, pierce), type)
		else:
			# Plants go for the biggest pack in reach, which leaves small ones for the grabbing root.
			near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a["count"] > b["count"] or (a["count"] == b["count"] and a["id"] < b["id"]))
			_hurt_pack(near[0], _after_armor(dmg, near[0], pierce), type)


func _after_armor(dmg: int, p: Dictionary, pierce: bool) -> int:
	return dmg if pierce else maxi(0, dmg - int(_vermin(p["kind"], "armor", 0)))


## What a pack will do on its turn:
## {"do": "held"|"cut"|"attack_heart"|"attack_plant"|"move"|"wait", ...}. The scene draws this.
func plan(p: Dictionary) -> Dictionary:
	var dmg: int = pack_damage(p)
	if bool(p.get("held", false)):
		return {"do": "held", "at": heart_pos, "damage": dmg}
	var pos: Vector2i = p["pos"]
	if gnawed.get(pos, -1) == p["id"] and roots.has(pos) and pos != heart_pos:
		return {"do": "cut", "at": pos}
	# An awake Brute next door forces the fight.
	var live: Dictionary = connected()
	for c: Dictionary in plants:
		if dist(c["pos"], pos) == 1 and live.has(c["pos"]) and bool(c["awake"]) \
				and bool(_plant_num(c["type"], "taunt", false)):
			return {"do": "attack_plant", "plant": c["id"], "at": c["pos"], "damage": dmg}
	var target: Vector2i = heart_pos
	var target_plant: Dictionary = {}
	if String(_vermin(p["kind"], "target", "heart")) == "plant" and not plants.is_empty():
		var best: int = 999
		for c: Dictionary in plants:
			var d: int = dist(c["pos"], pos)
			if d < best or (d == best and c["id"] < int(target_plant.get("id", 999))):
				best = d
				target_plant = c
		target = target_plant["pos"]
	if dist(pos, target) == 1:
		if target_plant.is_empty():
			return {"do": "attack_heart", "at": heart_pos, "damage": dmg}
		return {"do": "attack_plant", "plant": target_plant["id"], "at": target, "damage": dmg}
	var step: Vector2i = _step_toward(pos, target)
	if step == pos:
		return {"do": "wait", "at": pos}
	var blocker: Dictionary = plant_at(step)
	if not blocker.is_empty():
		return {"do": "attack_plant", "plant": blocker["id"], "at": step, "damage": dmg}
	if not pack_at(step).is_empty():
		return {"do": "wait", "at": pos}
	return {"do": "move", "at": step, "gnaw": roots.has(step) and step != heart_pos}


func pack_damage(p: Dictionary) -> int:
	var per: int = maxi(1, int(_vermin(p["kind"], "per_damage", 4)))
	return 1 + (int(p["count"]) - 1) / per


## First step of a shortest path to a hex next to `target`. Walls block; plants and packs do not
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
			if prev.has(n) or not in_board(n) or walls.has(n) or n == heart_pos:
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
			"held":
				heart_hp -= int(todo["damage"])
				_fx("hurt", heart_pos)
				_say("The held %s bite little Albie for %d." % [plural(p["kind"]).to_lower(), int(todo["damage"])])
				_check_end()
			"cut":
				roots.erase(todo["at"])
				gnawed.erase(todo["at"])
				stats["roots_cut"] += 1
				_fx("chew", todo["at"])
				_say("%s chew through a root!" % _name(p))
			"attack_heart":
				heart_hp -= int(todo["damage"])
				_fx("hurt", heart_pos)
				_say("%s bite little Albie for %d." % [_name(p), int(todo["damage"])])
				_check_end()
			"attack_plant":
				var c: Dictionary = _plant_by_id(int(todo["plant"]))
				if c.is_empty():
					continue
				c["hp"] = int(c["hp"]) - int(todo["damage"])
				_fx("bite", c["pos"])
				_say("%s bite the %s for %d." % [_name(p), _label(c), int(todo["damage"])])
				var back: int = int(_plant_num(c["type"], "retaliate", 0))
				if int(c["hp"]) <= 0:
					plants.erase(c)
					stats["plants_lost"] += 1
					_say("The %s is torn apart." % _label(c))
				if back > 0:
					_say("Acid sprays back.")
					_hurt_pack(p, back, c["type"])
			"move":
				_leave_hex(p)
				p["pos"] = todo["at"]
				if bool(todo.get("gnaw", false)):
					gnawed[p["pos"]] = p["id"]


func _plant_by_id(id: int) -> Dictionary:
	for c: Dictionary in plants:
		if c["id"] == id:
			return c
	return {}


func _hurt_pack(p: Dictionary, dmg: int, by: String) -> void:
	if dmg <= 0:
		return
	p["count"] = int(p["count"]) - dmg
	_fx("acid" if by == "vat" else "bite", p["pos"])
	if int(p["count"]) > 0:
		return
	var gain: int = meal_value(p, false)
	meals[p["kind"]] = int(meals.get(p["kind"], 0)) + gain
	stats["plant_kills"] += 1
	_say("The %s finishes off the %s: +%d %s meals." % [_type_label(by), plural(p["kind"]).to_lower(), gain, p["kind"]])
	_remove_pack(p)


func _leave_hex(p: Dictionary) -> void:
	if gnawed.get(p["pos"], -1) == p["id"]:
		gnawed.erase(p["pos"])


func _remove_pack(p: Dictionary) -> void:
	_leave_hex(p)
	packs.erase(p)


func _spawn(kind: String, count: int, at: Vector2i, wave: bool) -> void:
	var spot: Vector2i = at
	if not is_free(spot):
		for d: Vector2i in DIRS:
			if is_free(at + d):
				spot = at + d
				break
	if not is_free(spot):
		return
	var p: Dictionary = {"id": _next_id, "kind": kind, "count": count, "born": count, "pos": spot, "held": false, "wave": wave}
	_next_id += 1
	packs.append(p)


## Every hex a pack can come out of.
func pipe_hexes() -> Dictionary:
	var out: Dictionary = {}
	for p: Dictionary in pipes:
		out[p["pos"]] = true
	return out


func _check_end() -> void:
	if not playing():
		return
	if heart_hp <= 0:
		heart_hp = 0
		phase = "lost"
		_say("The little Albie is gone, and the hive with him. Upstairs, Albie wakes up hungry. The leyline will grow another.")
		return
	if phase == "wave":
		var left: bool = false
		for p: Dictionary in packs:
			if bool(p.get("wave", false)):
				left = true
		if not left:
			waves_beaten += 1
			phase = "hunt"
			_told_cover = false
			_say("The major wave is eaten. The pipes go quiet.")
	var cov: Array[int] = coverage()
	var need: int = int(_tide("waves_to_win", 1))
	if cov[0] >= cov[1]:
		if waves_beaten >= need:
			phase = "won"
			_say("Roots cover every stone and the tide has broken on them. This floor belongs to Albie.")
		elif not _told_cover:
			_told_cover = true
			_say("Roots cover the floor. %d more major wave%s to beat: wait for the tide, or call it." % [need - waves_beaten, "" if need - waves_beaten == 1 else "s"])


func _name(p: Dictionary) -> String:
	return "%s x%d" % [plural(String(p["kind"])), int(p["count"])]


func _label(c: Dictionary) -> String:
	return _type_label(String(c["type"]))


static func _type_label(type: String) -> String:
	return "seedling" if type == "blank" else type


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
	var cov: Array[int] = coverage()
	out["result"] = phase
	out["turn"] = turn
	out["heart_hp"] = heart_hp
	out["tide"] = tide
	out["waves"] = wave_no
	out["waves_beaten"] = waves_beaten
	out["covered"] = cov[0]
	out["floor"] = cov[1]
	return out
