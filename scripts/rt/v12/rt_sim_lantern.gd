class_name RtSimLantern
extends RtSimAnts
## 77.95 Lantern Trees: Root Node -> Lesser Lantern Tree -> Greater Lantern Tree (data/rt_lantern_tree_v12.json).
##  - Every Root Node keeps its territory / road / moss role and gives basic light scaled by its AoE.
##  - Lantern tiers add a reveal radius (data) and stronger light; zero damage.
##  - Stealth vermin (e["stealth"]) are untargetable and unseen unless inside a live lantern's reveal area with a clear
##    line of sight (the floor boundary and test walls block it). Re-evaluated every tick; overlapping lanterns count.
##  - Fog: a node's vision is its light; when a lantern dies, ground it alone lit returns to explored.

const LT_DATA: String = "res://data/rt_lantern_tree_v12.json"
var LT: Dictionary = {}
var vis_walls: Array = []        # extra wall segments (native) that block reveal: [[a, b], ...]
var lantern_log: Array = []


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	LT = JSON.parse_string(FileAccess.get_file_as_string(LT_DATA))


func tier_of(c: Dictionary) -> int:
	return int(c.get("tier", 0)) if String(c.get("species", "")) == "root_node" else -1


func tier_row(c: Dictionary) -> Dictionary:
	return LT["tiers"][clampi(tier_of(c), 0, 2)]


func next_tier(c: Dictionary) -> Dictionary:
	var k: int = tier_of(c)
	return {} if k < 0 or k >= 2 else LT["tiers"][k + 1]


func why_not_upgrade(c: Dictionary) -> String:
	var nt: Dictionary = next_tier(c)
	if nt.is_empty():
		return "Already a Greater Lantern Tree." if tier_of(c) == 2 else "Only Root Nodes grow into Lantern Trees."
	if float(c["grow"]) < 1.0:
		return "Still growing."
	if spendable() < float(nt["cost"]):
		return "Needs %d Morsels." % int(nt["cost"])
	return ""


func upgrade_lantern(id: int) -> String:
	var c: Dictionary = plant_by_id(fl(), id)
	if c.is_empty():
		return "No such plant."
	var why: String = why_not_upgrade(c)
	if why != "":
		return why
	var nt: Dictionary = next_tier(c)
	_spend(int(nt["cost"]))
	c["tier"] = tier_of(c) + 1
	var hb: float = float(nt.get("hp_bonus", 0))
	c["max_hp"] = float(c["max_hp"]) + hb
	c["hp"] = float(c["hp"]) + hb
	lantern_log.append({"t": t, "what": "upgrade", "id": id, "tier": c["tier"]})
	events.append({"fx": "lantern_upgrade", "id": id, "tier": c["tier"], "pos": c["pos"]})
	return ""


func aoe(c: Dictionary) -> float:
	return float(RD["root_node"]["aoe_native"])


## {range, energy, reveal} for a Root Node / Lantern Tree (native px).
func light_of(c: Dictionary) -> Dictionary:
	var B: Dictionary = LT["basic_light"]
	var row: Dictionary = tier_row(c)
	var g: float = clampf(float(c["grow"]), 0.0, 1.0)
	return {"range": aoe(c) * float(B["range_per_aoe"]) * float(row["light_mult"]) * g,
			"energy": aoe(c) * float(B["energy_per_aoe"]) * float(row["light_mult"]) * g,
			"reveal": float(row["reveal_native"]) if g >= 1.0 else 0.0}


func line_clear(a: Vector2, b: Vector2) -> bool:
	var poly: PackedVector2Array = boundary(fl())
	var steps: int = maxi(1, int(a.distance_to(b) / 3.0))
	if poly.size() >= 3:
		for i in steps + 1:
			if not Geometry2D.is_point_in_polygon(a.lerp(b, float(i) / steps), poly):
				return false
	for w: Array in vis_walls:
		if Geometry2D.segment_intersects_segment(a, b, w[0], w[1]) != null:
			return false
	return true


func revealed_by(e: Dictionary) -> Array:
	var out: Array = []
	var n: Vector2 = native_of(e["pos"])
	for c: Dictionary in fl()["plants"]:
		if tier_of(c) < 1:
			continue
		var L: Dictionary = light_of(c)
		var p: Vector2 = anchor_n(c) + Vector2(0, -4)
		var d := Vector2(n.x - p.x, (n.y - p.y) / 0.766)
		if d.length() <= float(L["reveal"]) and line_clear(p, n):
			out.append(int(c["id"]))
	return out


func targetable(e: Dictionary) -> bool:
	return not bool(e.get("stealth", false)) or bool(e.get("revealed", false))


func _stealth_tick(f: Dictionary) -> void:
	for e: Dictionary in f["enemies"]:
		if not bool(e.get("stealth", false)):
			continue
		var by: Array = revealed_by(e)
		var was: bool = bool(e.get("revealed", false))
		e["revealed"] = not by.is_empty()
		if was != bool(e["revealed"]):
			lantern_log.append({"t": t, "what": "revealed" if e["revealed"] else "hidden", "id": int(e["id"]), "by": by, "pos": native_of(e["pos"])})
			events.append({"fx": "stealth_" + ("revealed" if e["revealed"] else "hidden"), "id": int(e["id"]), "pos": e["pos"]})


func _nearest_enemy(f: Dictionary, at: Vector2, reach: float, exclude: int = -1) -> Dictionary:
	var keep: Array = f["enemies"]
	f["enemies"] = keep.filter(func(e: Dictionary) -> bool: return targetable(e))
	var e: Dictionary = super._nearest_enemy(f, at, reach, exclude)
	f["enemies"] = keep
	return e


func _strike_targets(f: Dictionary, c: Dictionary, at: Vector2) -> Array:
	return super._strike_targets(f, c, at).filter(func(e: Dictionary) -> bool: return targetable(e))


func spawn_stealth(kind: String, at_native: Vector2) -> Dictionary:
	var e: Dictionary = spawn_at(kind, native_to_ground(at_native))
	e["stealth"] = true
	e["revealed"] = false
	e.erase("lantern")
	return e


## Fog: a node sees as far as its light (a lantern's reveal if larger).
func _vision_sources(f: Dictionary) -> Array:
	var out: Array = super._vision_sources(f)
	for c: Dictionary in f["plants"]:
		if String(c["species"]) == "root_node":
			var L: Dictionary = light_of(c)
			out.append([anchor_n(c), maxf(float(L["range"]), float(L["reveal"]))])
	return out


func step(dt: float) -> void:
	var f: Dictionary = fl()
	if phase == "play":
		_stealth_tick(f)
	super.step(dt)
	if phase == "play":
		_stealth_tick(f)
