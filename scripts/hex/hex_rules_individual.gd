class_name HexRulesIndividual
extends HexRules
## V3.5 Individual Vermin experiment. Extends the V2 pack rules (HexRules), which stay untouched.
## Numbers: res://data/hex_floor_individual.json. Every number is an experimental test value.
##
## What changes from V2:
## - One creature per hex. Each entry in `packs` is now a single creature: {id, kind, count = 1, hp, max,
##   pos, held, wave}. `count` stays 1 so the shared code (grabbing, counting) still works.
## - Creatures have their own HP, armour and bite. Plants take HP off one creature at a time.
## - Opening a pipe (or a major wave) puts creatures in that pipe's QUEUE. A queue releases onto the
##   pipe hex first, then the free hexes beside it in a fixed order (HexRules.DIRS). It never places a
##   creature anywhere else, so nothing appears behind your defences. A blocked queue simply waits.
## - Seedlings cannot bud on a pipe hex, so plants can never stand on a pipe.
## - Each plant has an instinct with fixed tie-breaks (see _pick). plants_preview() simulates the
##   whole plant phase in order, and the real plant phase plays back exactly that simulation.
##
## Turn order: player actions -> plants act (oldest first) -> end check -> vermin act (oldest first)
## -> end check -> new turn (tide, wave launch) -> queues release -> end check.

const IND_PATH: String = "res://data/hex_floor_individual.json"


func _init(custom: Dictionary = {}) -> void:
	data = custom if not custom.is_empty() else DataFile.load_json(IND_PATH)
	reset()


func reset() -> void:
	super.reset()
	for pipe: Dictionary in pipes:
		pipe["queue"] = []
	stats["queued"] = 0
	stats["queue_peak"] = 0
	stats["queue_wait_max"] = 0
	stats["swallowed"] = 0
	stats["killed"] = 0


# ---------- creatures ----------

func _vnum(kind: String, key: String, default: int) -> int:
	return int(_vermin(kind, key, default))


## Puts `count` creatures of `kind` in the queue of the pipe at `at`. They come out when there is room.
func _spawn(kind: String, count: int, at: Vector2i, wave: bool) -> void:
	var pipe: Dictionary = pipe_at(at)
	if pipe.is_empty():
		return
	for i: int in count:
		pipe["queue"].append({"kind": kind, "wave": wave, "since": turn})
		stats["queued"] += 1
	stats["queue_peak"] = maxi(int(stats["queue_peak"]), queued_count())


## Hexes a pipe releases onto, in order: the pipe itself, then its neighbours in DIRS order.
func emergence_hexes(pipe: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at: Vector2i = pipe["pos"]
	out.append(at)
	for d: Vector2i in DIRS:
		var n: Vector2i = at + d
		if in_board(n) and not walls.has(n) and n != heart_pos:
			out.append(n)
	return out


## Where the next creatures in this pipe's queue would come out right now (as many as fit).
func release_preview(pipe: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var q: Array = pipe.get("queue", [])
	for h: Vector2i in emergence_hexes(pipe):
		if out.size() >= q.size():
			break
		if is_free(h):
			out.append(h)
	return out


func _release(pipe: Dictionary) -> int:
	var spots: Array[Vector2i] = release_preview(pipe)
	for h: Vector2i in spots:
		var e: Dictionary = pipe["queue"].pop_front()
		var hp: int = _vnum(String(e["kind"]), "hp", 2)
		packs.append({"id": _next_id, "kind": e["kind"], "count": 1, "born": 1, "hp": hp, "max": hp,
				"pos": h, "held": false, "wave": bool(e["wave"])})
		_next_id += 1
		stats["queue_wait_max"] = maxi(int(stats["queue_wait_max"]), turn - int(e["since"]))
		events.append({"fx": "emerge", "at": h, "kind": e["kind"], "from": pipe["pos"]})
	return spots.size()


func _release_all() -> void:
	for pipe: Dictionary in pipes:
		_release(pipe)
	stats["peak_vermin"] = maxi(int(stats["peak_vermin"]), vermin_count())


func queued_count(wave_only: bool = false) -> int:
	var n: int = 0
	for pipe: Dictionary in pipes:
		for e: Dictionary in pipe.get("queue", []):
			if not wave_only or bool(e["wave"]):
				n += 1
	return n


## Nutrition one creature is worth. Swallowed whole is worth more than killed by a plant.
## Major-wave creatures are worth very little: the pipes are the food.
func meal_value(p: Dictionary, clean: bool) -> int:
	if bool(p.get("wave", false)):
		return int(data.get("wave_vermin", {}).get("nutrition", 1))
	return _vnum(String(p["kind"]), "nutrition_swallowed" if clean else "nutrition_killed", 2)


func nutrient_value(p: Dictionary, _clean: bool) -> int:
	if bool(p.get("wave", false)):
		return int(data.get("wave_vermin", {}).get("nutrients", 0))
	return _vnum(String(p["kind"]), "nutrients", 1)


func offer_yield(pipe: Dictionary) -> Dictionary:
	var o: Dictionary = offer_of(pipe)
	var clean: int = 0
	var messy: int = 0
	var nut: Dictionary = {}
	for pk: Variant in o.get("packs", []):
		var one: Dictionary = {"kind": String(pk[0]), "count": 1}
		var n: int = int(pk[1])
		clean += meal_value(one, true) * n
		messy += meal_value(one, false) * n
		nut[one["kind"]] = int(nut.get(one["kind"], 0)) + nutrient_value(one, false) * n
	var after: int = mini(tide_max(), tide + int(o.get("tide", 1)))
	return {"nutrition_clean": clean, "nutrition_messy": messy, "nutrients": nut, "tide_after": after,
			"starts_wave": after >= tide_max()}


func pack_damage(p: Dictionary) -> int:
	return _vnum(String(p["kind"]), "bite", 1)


func _hurt_pack(p: Dictionary, dmg: int, by: String, from: Vector2i = HELD) -> void:
	if dmg <= 0:
		events.append({"fx": "block", "at": p["pos"], "by": by, "from": from})
		return
	p["hp"] = int(p["hp"]) - dmg
	events.append({"fx": "acid" if by == "vat" else "bite", "at": p["pos"], "by": by, "from": from, "lost": dmg, "left": maxi(0, int(p["hp"]))})
	if int(p["hp"]) > 0:
		return
	_fx("defeat", p["pos"])
	var got: Array[int] = _eat(p, false, p["pos"])
	stats["plant_kills"] += 1
	stats["killed"] += 1
	_say("The %s finishes off a %s: +%d nutrition, +%d %s nutrient." % [_type_label(by), String(p["kind"]), got[0], got[1], p["kind"]])
	_remove_pack(p)


func _name(p: Dictionary) -> String:
	return "a %s" % String(p["kind"])


# ---------- player actions ----------

func why_not(action: String, h: Vector2i) -> String:
	if action == "bud" and not pipe_at(h).is_empty() and playing() and in_board(h):
		var base_why: String = super.why_not(action, h)
		return base_why if base_why != "" else "Seedlings cannot grow on a pipe."
	return super.why_not(action, h)


func act(action: String, h: Vector2i) -> String:
	var swallowing: bool = action == "absorb" and why_not(action, h) == ""
	var why: String = super.act(action, h)
	if why == "":
		if swallowing:
			stats["swallowed"] += 1
		if action == "open":
			_release_all()
			_check_end()
	return why


func call_wave() -> String:
	var why: String = super.call_wave()
	if why == "":
		_release_all()
		_check_end()
	return why


func end_turn() -> void:
	super.end_turn()
	if playing():
		_release_all()
		_check_end()


# ---------- plant instincts ----------

## Picks the target for a single-target plant from `near` (creatures in reach, with simulated HP in `hp`).
## Seedling: nearest to itself, then nearest the pot, then oldest.
## Brute: nearest the pot, then fewest HP, then oldest.
## Spitter: fewest HP, then nearest the pot, then oldest.
func _pick(c: Dictionary, near: Array, hp: Dictionary) -> Dictionary:
	var type: String = c["type"]
	var best: Dictionary = {}
	var best_key: Array = []
	for p: Dictionary in near:
		var to_me: int = dist(p["pos"], c["pos"])
		var to_pot: int = dist(p["pos"], heart_pos)
		var life: int = int(hp[p["id"]])
		var key: Array
		match type:
			"brute":
				key = [to_pot, life, int(p["id"])]
			"spitter":
				key = [life, to_pot, int(p["id"])]
			_:
				key = [to_me, to_pot, int(p["id"])]
		if best.is_empty() or _less(key, best_key):
			best = p
			best_key = key
	return best


static func _less(a: Array, b: Array) -> bool:
	for i: int in a.size():
		if int(a[i]) != int(b[i]):
			return int(a[i]) < int(b[i])
	return false


## The whole coming plant phase, simulated in order: [{plant, at, type, hits: [{target, at, damage}]}].
## Later plants already see what earlier plants did (a creature killed by one plant is not shot again).
## The real plant phase plays back exactly this list.
func plants_preview() -> Array:
	var out: Array = []
	var live: Dictionary = connected()
	var hp: Dictionary = {}
	for p: Dictionary in packs:
		hp[p["id"]] = int(p.get("hp", 1))
	for c: Dictionary in plants:
		if not bool(c["active"]) or not live.has(c["pos"]):
			continue
		var type: String = c["type"]
		var dmg: int = plant_damage(c)
		var reach: int = plant_range(c)
		var pierce: bool = bool(_plant_num(type, "ignores_armor", false)) \
				or (int(c["buff"]) > 0 and bool(_plant_num(type, "buff_pierce", false)))
		var near: Array = []
		for p: Dictionary in packs:
			if not bool(p.get("held", false)) and int(hp[p["id"]]) > 0 and dist(p["pos"], c["pos"]) <= reach:
				near.append(p)
		if near.is_empty():
			continue
		var hits: Array = []
		var chosen: Array = near if bool(_plant_num(type, "splash", false)) else [_pick(c, near, hp)]
		for p: Dictionary in chosen:
			var d: int = _after_armor(dmg, p, pierce)
			hits.append({"target": p["id"], "at": p["pos"], "damage": d})
			hp[p["id"]] = int(hp[p["id"]]) - maxi(0, d)
		out.append({"plant": c["id"], "at": c["pos"], "type": type, "hits": hits})
	return out


func _plants_act() -> void:
	for step: Dictionary in plants_preview():
		for hit: Dictionary in step["hits"]:
			var p: Dictionary = _pack_by_id(int(hit["target"]))
			if p.is_empty():
				continue
			_hurt_pack(p, int(hit["damage"]), String(step["type"]), step["at"])


func _pack_by_id(id: int) -> Dictionary:
	for p: Dictionary in packs:
		if int(p["id"]) == id:
			return p
	return {}


# ---------- end of the fight ----------

func _check_end() -> void:
	if not playing():
		return
	if heart_hp <= 0:
		heart_hp = 0
		phase = "lost"
		_say("The little Albie is gone, and the hive with him. Upstairs, Albie wakes up hungry. The leyline will grow another.")
		return
	if phase == "wave":
		var left: bool = queued_count(true) > 0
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


func summary() -> Dictionary:
	var out: Dictionary = super.summary()
	out["queued_now"] = queued_count()
	out["rules"] = "individual_v3_5"
	return out
