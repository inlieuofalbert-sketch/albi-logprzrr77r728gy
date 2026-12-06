class_name Plant8DView
extends RefCounted
## 77.60 Needle Cactus + Wide Maw presentation from the 8-direction packs (SpriteFrames + pack JSON).
## Presentation only; the sim owns targeting, timing and damage (RtSim7 committed strikes). Everything runs on the
## sim clock, so pause / speed / save-load behave like the rest of the floor.
##
## Per plant: one clip at a time, priority defeat > evolve > strike > hurt > idle.
##   evolve  - on the sim's "evolved" event into a strike species; facing from the event (target, else default);
##             plays once (Needle 28 / Wide Maw 32 frames at 20 fps) and hands off to the matching idle.
##   strike  - on "strike_start": shoot_<dir> / bite_<dir> once in the sim's locked facing. The sim resolves the
##             effect itself at the release frame; this only draws it (and a strike the sim drops ends the clip).
##   hurt    - on "hit_plant" while idle (a hit during a strike or evolution is absorbed: facing stays locked);
##             a hit during a running hurt doesn't restart it. Returns to the same facing's idle.
##   defeat  - on "plant_dead": defeat_<dir> once in the last facing, then its final pose holds until the floor's
##             existing death cleanup drops the record (redesign_game.plant_deaths, 8 s, 1 s fade).
## Offsets: each clip's own root anchor (per facing where the pack gives one), so the root never moves.

const DIRS: Array = ["east", "north_east", "north", "north_west", "west", "south_west", "south", "south_east"]
const SPECIES: Array = ["needle", "wide_maw"]

var res: Dictionary = {}  # species -> {idle_attack: SpriteFrames, react, evolve, anchors...}
var state: Dictionary = {}  # plant id -> {clip, t0, facing, no}
var last_facing: Dictionary = {}  # plant id -> facing (for defeat after the plant is gone)
var log: Array = []  # {t, id, what, facing}


func _init() -> void:
	var nm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/needle_cactus_8d_v1/needle_cactus_8d.json"))
	var na := Vector2(nm["root_anchor"][0], nm["root_anchor"][1])
	var muz: Array = []
	for m in nm["fire_muzzles"]:
		muz.append(Vector2(m[0], m[1]) - na)
	res["needle"] = {
		"main": load("res://art/needle_cactus_8d_v1/needle_cactus_8d_frames.tres"), "main_anchor": _same(na),
		"react": load("res://art/needle_cactus_reactions_v1/needle_cactus_reactions.tres"), "react_anchor": _same(Vector2(20, 30)),
		"evolve": load("res://art/needle_cactus_evolve_8d_v1/needle_cactus_evolve_8d.tres"), "evolve_anchor": _same(Vector2(32, 42)),
		"attack": "shoot", "evolve_name": "evolve_needle_cactus", "muzzle": muz, "contact": [],
	}
	var mm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/wide_maw_8d_v1/wide_maw_8d.json"))
	var mr: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/wide_maw_reactions_8d_v1/wide_maw_reactions_8d.json"))
	var me: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/wide_maw_evolve_8d_v1/wide_maw_evolve_8d.json"))
	var main_a: Array = _list(mm["root_anchors"])
	var contact: Array = []
	for k in 8:
		contact.append(Vector2(mm["bite_contacts"][k][0], mm["bite_contacts"][k][1]) - main_a[k])
	res["wide_maw"] = {
		"main": load("res://art/wide_maw_8d_v1/wide_maw_8d_frames.tres"), "main_anchor": main_a,
		"react": load("res://art/wide_maw_reactions_8d_v1/wide_maw_reactions_8d.tres"), "react_anchor": _list(mr["root_anchors"]),
		"evolve": load("res://art/wide_maw_evolve_8d_v1/wide_maw_evolve_8d.tres"), "evolve_anchor": _list(me["root_anchors"]),
		"attack": "bite", "evolve_name": "evolve_wide_maw", "muzzle": [], "contact": contact,
	}


static func _same(a: Vector2) -> Array:
	var out: Array = []
	for k in 8:
		out.append(a)
	return out


static func _list(a: Array) -> Array:
	var out: Array = []
	for p in a:
		out.append(Vector2(p[0], p[1]))
	return out


static func handles(species: String) -> bool:
	return species in SPECIES


## Native-pixel offset from the root to the Needle muzzle / Wide Maw bite contact for a facing.
func point(species: String, kind: String, facing: int) -> Vector2:
	var arr: Array = res[species][kind]
	return arr[clampi(facing, 0, 7)] if not arr.is_empty() else Vector2.ZERO


## Length of a clip in seconds, from its SpriteFrames (speed + per-frame durations).
static func clip_len(sf: SpriteFrames, anim: String) -> float:
	var tot: float = 0.0
	for i in sf.get_frame_count(anim):
		tot += sf.get_frame_duration(anim, i)
	return tot / sf.get_animation_speed(anim)


## Frame index at `age` seconds into a one-shot clip (clamped to the last frame).
static func frame_at(sf: SpriteFrames, anim: String, age: float) -> int:
	var spd: float = sf.get_animation_speed(anim)
	var acc: float = 0.0
	var n: int = sf.get_frame_count(anim)
	for i in n:
		acc += sf.get_frame_duration(anim, i) / spd
		if age < acc - 0.0001:
			return i
	return n - 1


func _clip(id: int, what: String, t: float, facing: int, no: int = 0) -> void:
	state[id] = {"clip": what, "t0": t, "facing": facing, "no": no}
	last_facing[id] = facing
	log.append({"t": t, "id": id, "what": what, "facing": facing})


func current(id: int, species: String, t: float) -> Dictionary:
	var st: Dictionary = state.get(id, {})
	if st.is_empty():
		return {}
	var r: Dictionary = res[species]
	var length: float = 0.0
	match String(st["clip"]):
		"evolve":
			length = clip_len(r["evolve"], "%s_%s" % [r["evolve_name"], DIRS[int(st["facing"])]])
		"strike":
			length = clip_len(r["main"], "%s_%s" % [r["attack"], DIRS[int(st["facing"])]])
		"hurt":
			length = clip_len(r["react"], "hurt_" + DIRS[int(st["facing"])])
	if t - float(st["t0"]) >= length - 0.0001:
		state.erase(id)
		return {}
	return st


## Feed the sim's fresh events (this floor only). plants: the floor's live plants by id.
func on_events(evs: Array, plants: Dictionary, t: float) -> void:
	for e: Dictionary in evs:
		var id: int = int(e.get("id", -1))
		match String(e["fx"]):
			"evolved":
				if handles(String(e.get("species", ""))):
					_clip(id, "evolve", t, int(e.get("facing", 0)))
			"strike_start":
				var sp: String = String(e.get("species", ""))
				if handles(sp):
					var cur: Dictionary = current(id, sp, t)
					if not cur.is_empty() and String(cur["clip"]) == "evolve":
						log.append({"t": t, "id": id, "what": "strike_during_evolve", "facing": int(e["facing"])})
					_clip(id, "strike", t, int(e["facing"]), int(e.get("no", 0)))
			"strike_drop":
				var st: Dictionary = state.get(id, {})
				if not st.is_empty() and String(st["clip"]) == "strike":
					state.erase(id)
					log.append({"t": t, "id": id, "what": "strike_dropped", "facing": int(st["facing"])})
			"hit_plant":
				var c: Dictionary = plants.get(id, {})
				if c.is_empty() or not handles(String(c["species"])) or float(c["grow"]) < 1.0:
					continue
				var cur2: Dictionary = current(id, String(c["species"]), t)
				if cur2.is_empty():
					_clip(id, "hurt", t, int(c.get("facing", 0)))
				else:
					log.append({"t": t, "id": id, "what": "hurt_absorbed_by_" + String(cur2["clip"]), "facing": int(cur2["facing"])})
			"plant_dead", "composted":
				state.erase(id)


## The sprite for a grown strike-species plant now: {tex, offset (native, root -> cell top-left), clip, frame, facing}.
func sprite(c: Dictionary, t: float) -> Dictionary:
	var id: int = int(c["id"])
	var sp: String = String(c["species"])
	var r: Dictionary = res[sp]
	var st: Dictionary = current(id, sp, t)
	var facing: int = int(st["facing"]) if not st.is_empty() else int(c.get("facing", 0))
	last_facing[id] = facing
	var d: String = DIRS[clampi(facing, 0, 7)]
	var sf: SpriteFrames = r["main"]
	var anim: String = "idle_" + d
	var anchor: Vector2 = r["main_anchor"][facing]
	var clip: String = "idle"
	if not st.is_empty():
		clip = String(st["clip"])
		match clip:
			"evolve":
				sf = r["evolve"]
				anim = "%s_%s" % [r["evolve_name"], d]
				anchor = r["evolve_anchor"][facing]
			"strike":
				anim = "%s_%s" % [r["attack"], d]
			"hurt":
				sf = r["react"]
				anim = "hurt_" + d
				anchor = r["react_anchor"][facing]
	var fr: int = 0 if clip == "idle" else frame_at(sf, anim, t - float(st["t0"]))
	return {"tex": sf.get_frame_texture(anim, fr), "offset": -anchor, "clip": clip, "anim": anim, "frame": fr, "facing": facing}


## Defeat for a dead plant record {id, species, t0}: plays once, then holds its last frame.
func defeat_sprite(d: Dictionary, t: float) -> Dictionary:
	var sp: String = String(d["species"])
	var r: Dictionary = res[sp]
	var facing: int = int(d.get("facing", last_facing.get(int(d["id"]), 0)))
	var anim: String = "defeat_" + DIRS[clampi(facing, 0, 7)]
	var sf: SpriteFrames = r["react"]
	var fr: int = frame_at(sf, anim, t - float(d["t0"]))
	return {"tex": sf.get_frame_texture(anim, fr), "offset": -(r["react_anchor"][facing] as Vector2), "anim": anim, "frame": fr, "facing": facing,
			"held": fr == sf.get_frame_count(anim) - 1}
