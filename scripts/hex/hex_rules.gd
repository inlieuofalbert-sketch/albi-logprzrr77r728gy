class_name HexRules
extends RefCounted
## Rules for the hex test, hive version (12/2 evening). No drawing, no input:
## the scene (hex_test.gd) and the headless test both drive this class.
## All numbers come from res://data/hex_test.json.
##
## The clone of Albie in the Leyline Pot (the "heart" in this code) sits on the centre hex.
##
## Resources (decision 82):
## - NUTRITION is the building material for anything that physically grows: roots and seedlings.
## - SPECIALIZED NUTRIENTS (rat, roach) decide what a seedling becomes (species development).
## - HIVE MANA powers maintenance and abilities. The pot makes some every turn. Every active plant costs
##   upkeep out of it; what is left pays for the grabbing root and for eating. A dormant plant costs
##   nothing and does nothing. Plants stay as you set them from turn to turn.
## Both nutrition and nutrients come from prey: nutrition scales with the size of the pack, nutrients
## with how many packs of each kind were eaten.
##
## Nothing comes out of a pipe until the player opens it. Opening pipes and passing turns fill the
## tide; a full tide brings the major wave. The player may call the wave early: it is the same size,
## and if the floor's first major wave is called early it pays a bonus when beaten (decision 105).
## The floor is mastered when enough of it is rooted, a major wave has been beaten, and a root
## reaches the way down (decision 83). Mastery does not end the floor: the player may stay to keep
## feeding, and descends when they choose (descend()). Any death of Albie ends the run (decision 84).
## The mage upstairs has their own mana and one spell, Heal, which reaches the whole hive.

const DATA_PATH: String = "res://data/hex_floor.json"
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
var turn_income: int = 4  # mana the pot made at the start of this turn
var spent: int = 0  # mana spent on abilities this turn
## Mana free to spend right now: this turn's income, less upkeep for active plants, less what was spent.
var energy: int:
	get:
		return turn_income - upkeep_total() - spent
	set(v):
		spent = turn_income - upkeep_total() - v
var mage_mana: int = 0
var early_bonus: int = 0  # nutrition owed when the current early-called wave is beaten
var bonus_paid: bool = false  # the early bonus is paid once per floor
var exit_pos: Vector2i = Vector2i(1, 2)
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
var plants: Array[Dictionary] = []  # {id, pos, type, hp, max, fed, active, buff}
var packs: Array[Dictionary] = []  # {id, kind, count, pos, held}
var held_since: int = 0  # turn the held pack was grabbed
var nutrition: int = 0
var nutrients: Dictionary = {"rat": 0, "roach": 0}  # specialized nutrients
var mastered: bool = false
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
	plants.clear()
	roots = {heart_pos: true}
	turn_income = income()
	spent = 0
	mage_mana = int(_mage("start", 2))
	early_bonus = 0
	bonus_paid = false
	var ex: Array = data.get("exit", [1, 2])
	exit_pos = Vector2i(int(ex[0]), int(ex[1]))
	turn = 1
	phase = "hunt"
	roots = {heart_pos: true}
	gnawed.clear()
	plants.clear()
	packs.clear()
	held_since = 0
	nutrition = _nut("start", 4)
	nutrients = {"rat": _nu("start_rat", 0), "roach": _nu("start_roach", 0)}
	mastered = false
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
			"roots_placed": 0, "roots_cut": 0, "plants_lost": 0, "toggles": 0, "mana_unspent": 0, "heals": 0, "forced_dormant": 0, "early_bonus": 0, "turns": 0,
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


func upkeep_of(c: Dictionary) -> int:
	return int(_plant_num(c["type"], "upkeep", 1))


## Mana that active plants joined to the pot are costing this turn.
func upkeep_total() -> int:
	if plants.is_empty():
		return 0
	var live: Dictionary = connected()
	var n: int = 0
	for c: Dictionary in plants:
		if bool(c["active"]) and live.has(c["pos"]):
			n += upkeep_of(c)
	return n


func _mage(key: String, default: Variant) -> Variant:
	return data.get("mage", {}).get(key, default)


## What mastering this floor takes, and how far along it is.
func mastery() -> Dictionary:
	var cov: Array[int] = coverage()
	var need: int = int(ceil(float(data.get("mastery", {}).get("coverage", 0.75)) * cov[1]))
	var waves: int = int(data.get("mastery", {}).get("waves", 1))
	return {"roots": cov[0], "roots_needed": need, "waves": waves_beaten, "waves_needed": waves,
			"exit": connected().has(exit_pos),
			"done": cov[0] >= need and waves_beaten >= waves and connected().has(exit_pos)}


## Nutrition in stock (kept under its old name for the bots and tests).
func meal_total() -> int:
	return nutrition


func cost(action: String) -> int:
	return int(data.get("costs", {}).get(action, 0))


func _heart(key: String, default: int) -> int:
	return int(data.get("heart", {}).get(key, default))


func _nut(key: String, default: int) -> int:
	return int(data.get("nutrition", {}).get(key, default))


func _nu(key: String, default: int) -> int:
	return int(data.get("nutrients", {}).get(key, default))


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


## Nutrition a pack is worth: one per vermin that came out of the pipe, plus a bonus for a clean take.
## Major-wave packs are worth almost nothing: the pipes are the food.
func meal_value(p: Dictionary, clean: bool) -> int:
	if bool(p.get("wave", false)):
		return _nut("wave_pack", 1)
	var born: int = int(p.get("born", p["count"]))
	return born + _nut("clean_bonus", 2) if clean else born


## Specialized nutrients (of the pack's own kind) a pack is worth.
func nutrient_value(p: Dictionary, clean: bool) -> int:
	if bool(p.get("wave", false)):
		return _nu("wave_pack", 0)
	return _nu("per_pack", 1) + (_nu("clean_bonus", 1) if clean else 0)


## Adds what a pack is worth and records it for the screen. Returns [nutrition, nutrients].
func _eat(p: Dictionary, clean: bool, at: Vector2i) -> Array[int]:
	var n: int = meal_value(p, clean)
	var k: int = nutrient_value(p, clean)
	nutrition += n
	nutrients[p["kind"]] = int(nutrients.get(p["kind"], 0)) + k
	events.append({"fx": "meal", "at": at, "nutrition": n, "nutrients": k, "kind": p["kind"]})
	return [n, k]


## What opening this pipe would bring: {nutrition_clean, nutrition_messy, nutrients: {kind: n}, tide_after, starts_wave}.
func offer_yield(pipe: Dictionary) -> Dictionary:
	var o: Dictionary = offer_of(pipe)
	var clean: int = 0
	var messy: int = 0
	var nut: Dictionary = {}
	for pk: Variant in o.get("packs", []):
		var fake: Dictionary = {"kind": String(pk[0]), "count": int(pk[1]), "born": int(pk[1])}
		clean += meal_value(fake, true)
		messy += meal_value(fake, false)
		nut[fake["kind"]] = int(nut.get(fake["kind"], 0)) + nutrient_value(fake, false)
	var after: int = mini(tide_max(), tide + int(o.get("tide", 1)))
	return {"nutrition_clean": clean, "nutrition_messy": messy, "nutrients": nut, "tide_after": after,
			"starts_wave": after >= tide_max()}


## What growing a root on h would do: {cost, gain (hexes newly joined), reconnects (plants), exit, toward_mastery}.
func grow_preview(h: Vector2i) -> Dictionary:
	var before: Dictionary = connected()
	var had: bool = roots.has(h)
	roots[h] = true
	var after: Dictionary = connected()
	if not had:
		roots.erase(h)
	var gain: int = 0
	for c: Vector2i in after:
		if not before.has(c):
			gain += 1
	var back: int = 0
	for c2: Dictionary in plants:
		if after.has(c2["pos"]) and not before.has(c2["pos"]):
			back += 1
	var m: Dictionary = mastery()
	return {"cost": cost("root_nutrition"), "gain": gain, "reconnects": back,
			"exit": h == exit_pos or (after.has(exit_pos) and not before.has(exit_pos)),
			"roots_after": int(m["roots"]) + gain, "roots_needed": int(m["roots_needed"])}


## What handing the held pack to whoever stands on h would do, as a short line for the screen.
func feed_preview(h: Vector2i) -> String:
	var p: Dictionary = held()
	if p.is_empty():
		return ""
	if h == heart_pos:
		return "+%d nutrition, +%d %s nutrients, +%d HP" % [meal_value(p, true), nutrient_value(p, true), p["kind"], _heart("absorb_heal", 1)]
	var c: Dictionary = plant_at(h)
	if c.is_empty():
		return ""
	if c["type"] == "blank":
		var into: String = String(data.get("live_growth", {}).get(String(p["kind"]), "brute"))
		return "grows into a %s now" % into.to_upper()
	var what: String = {"brute": "FRENZY: double damage", "spitter": "OVERLOAD: +1 range, pierces shells",
			"vat": "SWELL: double acid"}.get(c["type"], "boost")
	return "%s for %d turns, full heal, +%d nutrition, +%d %s nutrients" % [what, int(data.get("buff_turns", 2)),
			meal_value(p, false), nutrient_value(p, false), p["kind"]]


## After mastery, the player chooses when to leave. Ends the run as a victory.
func descend() -> String:
	if not mastered:
		return "The floor is not mastered yet."
	if not playing():
		return "The fight is over."
	phase = "won"
	_say("Albie sends a taproot down the passage. B1F is mastered.")
	return ""


# ---------- what the player may do ----------

## Hexes where `action` is allowed right now.
## Actions: grow, bud, feed_rat, feed_roach, toggle, grab, absorb, hand, open.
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
		return "Not enough mana this turn."
	if not in_board(h):
		return "Off the board."
	var p: Dictionary = pack_at(h)
	var c: Dictionary = plant_at(h)
	var live: Dictionary = connected()
	match base:
		"grow":
			if nutrition < cost("root_nutrition"):
				return "No nutrition to grow with. Roots are built from what Albie eats."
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
			if nutrition < cost("bud_nutrition"):
				return "A seedling takes %d nutrition to grow." % cost("bud_nutrition")
			return ""
		"feed":
			var kind: String = action.trim_prefix("feed_")
			if c.is_empty() or c["type"] != "blank":
				return "Feed a seedling."
			if not live.has(h):
				return "That seedling is cut off from the pot."
			if int(nutrients.get(kind, 0)) < 1:
				return "No %s nutrients in stock. Eat %s to get them." % [kind, plural(kind).to_lower()]
			if c["fed"].size() + 1 >= int(data.get("feeds_to_grow", 2)):
				var would: Array = c["fed"].duplicate()
				would.append(kind)
				would.sort()
				var full: String = _full(String(data.get("recipes", {}).get("+".join(PackedStringArray(would)), "brute")))
				if full != "":
					return full
			return ""
		"toggle":
			if c.is_empty():
				return "Click a plant to wake it or let it go dormant."
			if not live.has(h):
				return "That plant is cut off from the pot."
			if not bool(c["active"]) and energy < upkeep_of(c):
				return "Not enough mana to keep it active this turn."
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
			_pay_nutrition(cost("root_nutrition"))
			roots[h] = true
			_fx("grow", h)
			stats["roots_placed"] += 1
			_say("A root pushes into the muck.")
		"bud":
			var hp: int = int(_plant_num("blank", "hp", 2))
			_pay_nutrition(cost("bud_nutrition"))
			var up: bool = energy >= int(_plant_num("blank", "upkeep", 1))
			plants.append({"id": _next_id, "pos": h, "type": "blank", "hp": hp, "max": hp, "fed": [], "active": up, "buff": 0})
			_next_id += 1
			_fx("bud", h)
			_say("A seedling buds%s. Feed it to decide what it becomes." % ("" if up else ", dormant: there is no mana to spare for it"))
		"feed":
			var kind2: String = action.trim_prefix("feed_")
			var c: Dictionary = plant_at(h)
			nutrients[kind2] = int(nutrients[kind2]) - 1
			c["fed"].append(kind2)
			stats["feeds"].append(kind2)
			if c["fed"].size() >= int(data.get("feeds_to_grow", 2)):
				var fed: Array = c["fed"].duplicate()
				fed.sort()
				var key: String = "+".join(PackedStringArray(fed))
				_grow_up(c, String(data.get("recipes", {}).get(key, "brute")), key.replace("+", " and "))
			else:
				_fx("fed", h)
				_say("The seedling takes in %s nutrition. One more decides it." % kind2)
		"toggle":
			var c2: Dictionary = plant_at(h)
			c2["active"] = not bool(c2["active"])
			stats["toggles"] += 1
			if bool(c2["active"]):
				_say("The %s wakes. It costs %d mana a turn while active." % [_label(c2), upkeep_of(c2)])
			else:
				_say("The %s goes dormant. It costs nothing and does nothing until woken." % _label(c2))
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
			var got: Array[int] = _eat(p2, true, heart_pos)
			heart_hp = mini(heart_max, heart_hp + _heart("absorb_heal", 1))
			stats["absorbed"] += 1
			_fx("gulp", heart_pos)
			_fx("heal", heart_pos)
			_say("Little Albie swallows %s whole: +%d nutrition, +%d %s nutrients. Upstairs, the other Albie's cheeks bulge." % [_name(p2), got[0], got[1], p2["kind"]])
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


## Nutrition is spent from whichever kind there is more of.
func _pay_nutrition(n: int) -> void:
	nutrition -= n


## The mage upstairs casts Heal on their cactus. Both pots share one familiar signature, so it lands
## on little Albie and on every plant joined to the pot. "" on success, otherwise why not.
func cast_heal() -> String:
	if not playing():
		return "The fight is over."
	var price: int = int(_mage("heal_cost", 4))
	if mage_mana < price:
		return "The mage has %d of the %d mana Heal needs." % [mage_mana, price]
	mage_mana -= price
	stats["heals"] += 1
	heart_hp = mini(heart_max, heart_hp + int(_mage("heal_albie", 3)))
	_fx("heal", heart_pos)
	var live: Dictionary = connected()
	for c: Dictionary in plants:
		if live.has(c["pos"]):
			c["hp"] = mini(int(c["max"]), int(c["hp"]) + int(_mage("heal_plants", 2)))
			_fx("heal", c["pos"])
	_say("Upstairs, the mage thinks their cactus looks peaky and casts Heal. Down here, the whole hive knits back together.")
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
	var got: Array[int] = _eat(p, false, c["pos"])
	c["buff"] = int(data.get("buff_turns", 2))
	c["hp"] = c["max"]
	var what: String = {"brute": "It FRENZIES: double damage", "spitter": "It OVERLOADS: longer shots that punch through shells",
			"vat": "It SWELLS: double acid"}.get(c["type"], "It surges")
	_say("The %s eats %s alive. %s for %d turns. +%d nutrition, +%d %s nutrients." % [c["type"], _name(p), what, int(c["buff"]), got[0], got[1], kind])


# ---------- end of turn ----------

func end_turn() -> void:
	if not playing():
		return
	stats["turns"] = turn
	stats["mana_unspent"] += energy
	_plants_act()
	_check_end()
	if not playing():
		return
	_packs_act()
	_check_end()
	if not playing():
		return
	turn += 1
	turn_income = income()
	spent = 0
	mage_mana = mini(int(_mage("max", 4)), mage_mana + int(_mage("regen", 1)))
	for c: Dictionary in plants:
		if int(c["buff"]) > 0:
			c["buff"] = int(c["buff"]) - 1
	_say("Turn %d." % turn)
	_shed_load()
	if phase == "hunt":
		tide = mini(tide_max(), tide + int(_tide("per_turn", 1)))
		if tide >= tide_max():
			_launch_wave(false)
	stats["peak_vermin"] = maxi(int(stats["peak_vermin"]), vermin_count())
	_check_end()


## If upkeep is more than the pot makes, plants go dormant until it fits: seedlings first, then the newest.
func _shed_load() -> void:
	while energy < 0:
		var live: Dictionary = connected()
		var pick: Dictionary = {}
		for c: Dictionary in plants:
			if not bool(c["active"]) or not live.has(c["pos"]):
				continue
			if pick.is_empty() or (c["type"] == "blank" and pick["type"] != "blank") \
					or ((c["type"] == "blank") == (pick["type"] == "blank") and int(c["id"]) > int(pick["id"])):
				pick = c
		if pick.is_empty():
			return
		pick["active"] = false
		stats["forced_dormant"] += 1
		_say("Not enough mana: the %s goes dormant." % _label(pick))


func _open(pipe: Dictionary) -> void:
	_fx("open", pipe["pos"])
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
	early_bonus = early_bonus_now()
	_launch_wave(true)
	_check_end()
	return ""


## Nutrition the player would be owed for calling the wave right now and then beating it.
## It pays for the preparation time given up: one step of bonus per empty step of the meter.
## Decision 105 (prototype): only the first major wave of the floor qualifies, and only if it is
## called early and beaten. Later waves pay nothing extra, so the bonus cannot be farmed.
func early_bonus_now() -> int:
	if bonus_paid or wave_no > 0 or phase != "hunt":
		return 0
	return (tide_max() - tide) * int(_tide("early_bonus_per_step", 1))


## How big the next major wave is, as a list of [kind, count]. The same whether it is called or comes
## by itself; each wave after the first is bigger.
func wave_preview() -> Array:
	var k: float = 1.0 + float(_tide("grow_per_wave", 0.25)) * wave_no
	var out: Array = []
	for pk: Variant in _tide("wave", []):
		out.append([String(pk[0]), maxi(2, int(round(float(pk[1]) * k)))])
	return out


func _launch_wave(called: bool) -> void:
	_fx("wave", heart_pos)
	var wave: Array = wave_preview()
	stats["tide_at_waves"].append(tide)
	wave_no += 1
	phase = "wave"
	_say("%s Everything in the pipes comes at once.%s" % ["ALBIE CALLS THE WAVE." if called else "THE TIDE IS FULL.",
			"" if early_bonus < 1 else " Beat it for %d bonus nutrition." % early_bonus])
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
		if not bool(c["active"]) or not live.has(c["pos"]):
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
				_hurt_pack(p, _after_armor(dmg, p, pierce), type, c["pos"])
		else:
			# Plants go for the biggest pack in reach, which leaves small ones for the grabbing root.
			near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a["count"] > b["count"] or (a["count"] == b["count"] and a["id"] < b["id"]))
			_hurt_pack(near[0], _after_armor(dmg, near[0], pierce), type, c["pos"])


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
	# An active Brute next door forces the fight.
	var live: Dictionary = connected()
	for c: Dictionary in plants:
		if dist(c["pos"], pos) == 1 and live.has(c["pos"]) and bool(c["active"]) \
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
					_hurt_pack(p, back, c["type"], c["pos"])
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


## `from` is the attacking plant's hex; it only travels with the event (for the screen), never into the outcome.
func _hurt_pack(p: Dictionary, dmg: int, by: String, from: Vector2i = HELD) -> void:
	if dmg <= 0:
		# armour took the whole hit: nothing changes, but the screen can say so
		events.append({"fx": "block", "at": p["pos"], "by": by, "from": from})
		return
	p["count"] = int(p["count"]) - dmg
	events.append({"fx": "acid" if by == "vat" else "bite", "at": p["pos"], "by": by, "from": from, "lost": dmg, "left": maxi(0, int(p["count"]))})
	if int(p["count"]) > 0:
		return
	_fx("defeat", p["pos"])
	var got: Array[int] = _eat(p, false, p["pos"])
	stats["plant_kills"] += 1
	_say("The %s finishes off the %s: +%d nutrition, +%d %s nutrients." % [_type_label(by), plural(p["kind"]).to_lower(), got[0], got[1], p["kind"]])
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
			_say("The major wave is eaten. The pipes go quiet.")
			if early_bonus > 0:
				nutrition += early_bonus
				stats["early_bonus"] = early_bonus
				bonus_paid = true
				_say("Called early and beaten: +%d bonus nutrition." % early_bonus)
				early_bonus = 0
	if not mastered and mastery()["done"]:
		mastered = true
		_fx("mastered", heart_pos)
		_say("Roots hold the floor, the tide has broken on them, and one root has found the way down. B1F is mastered. Descend when you are ready, or stay and keep eating.")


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
	out["exit_rooted"] = connected().has(exit_pos)
	out["mastered"] = mastered
	out["nutrition"] = nutrition
	out["nutrients"] = nutrients.duplicate()
	out["covered"] = cov[0]
	out["floor"] = cov[1]
	return out
