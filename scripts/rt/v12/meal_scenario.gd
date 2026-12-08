class_name MealScenario
extends RefCounted
## 77.86 B1F feeding sequence: one scripted setup + timed arrivals on RtSimMeals, shared by the playable scene
## (scenes/rt/v12/FeedingSequence.tscn) and the headless checks (tools/rt/v12/meals_checks.gd).
## Everything after the setup and the arrivals is the simulation's own behaviour.
##   0 s   rat A and roach B lie on the west creep (beyond vine reach) -> ants carry them to free sockets
##         frozen rat C lies further west -> an ant carries it, it thaws on the staging grip, then Albi eats it
##         old roach D lies by the Wide Maw -> spoils (side-eye) -> sorted Spoiled -> the Maw digests it
##   6 s   a live roach walks to the Wide Maw and is killed there while Albi eats -> Alternate Digestion
##   20 s  a rat walks onto the root link and gnaws it through -> sever, pulses stop at the cut;
##   24 s  the player plants a Needle by the link; it kills the gnawer -> its body is a local meal for the backup mouth (50%)
##         the root regrows -> reconnect -> the next pulse crosses

const DT := 1.0 / 60.0

var fired: Dictionary = {}
var ids: Dictionary = {}


static func make(seed: int = 7, garden: bool = false) -> RtSimMeals:
	var s: RtSimMeals = RtSimLantern.new({}, seed, {}) if garden else RtSimMeals.new({}, seed, {})
	var f: Dictionary = s.fl()
	f["first_done"] = true
	f["next_arrival"] = 1e9
	f["hold_first"] = false
	s.upkeep_left = 1e9
	s.food = 200
	s.feed_variant = "v5"   # the 96-frame rootvine close-up (frames 0-28 = the floor pose the ant sets down)
	f["bulb_slots"] = int(f["bulb_slots"]) + 6
	return s


static func put(s: RtSimMeals, species: String, nat: Vector2) -> Dictionary:
	var f: Dictionary = s.fl()
	var why: String = s.plant("sprout", s.native_to_ground(nat))
	if why != "":
		push_warning("%s: %s" % [species, why])
		return {}
	var c: Dictionary = f["plants"][-1]
	c["grow"] = 1.0
	if species != "sprout":
		s._become(f, c, species)
	c["evolve_left"] = 0.0
	return c


func setup(s: RtSimMeals) -> void:
	put(s, "sprout", Vector2(188, 176))
	var nest: Dictionary = put(s, "ant_nursery", Vector2(150, 180))
	put(s, "wide_maw", Vector2(292, 132))
	put(s, "sprout", Vector2(294, 184))
	for i in 2:
		s.ants.append({"id": s._id(), "home": int(nest["id"]), "pos": s.native_to_ground(Vector2(150 + i * 6, 184)), "state": "idle",
				"body": -1, "think": 0.2 + 0.3 * i, "face": 0, "t": 0.0, "sock": ""})
	ids["rat_a"] = int(s.add_body("rat", Vector2(108, 188))["id"])
	ids["roach_b"] = int(s.add_body("roach", Vector2(122, 150))["id"])
	ids["rat_c"] = int(s.add_body("rat", Vector2(112, 170), {"frozen": 12.0})["id"])
	ids["roach_d"] = int(s.add_body("roach", Vector2(318, 120), {"age": 13.0})["id"])


func tick(s: RtSimMeals, t: float) -> void:
	if t >= 6.0 and not fired.has("roach_e"):
		fired["roach_e"] = true
		var e: Dictionary = s.spawn_at("roach", s.native_to_ground(Vector2(330, 98)))
		e["path_to"] = s.native_to_ground(Vector2(304, 122))
		ids["roach_e_enemy"] = int(e["id"])
	if t >= 20.0 and not fired.has("gnawer"):
		fired["gnawer"] = true
		var g: Dictionary = s.spawn_at("rat", s.native_to_ground(Vector2(330, 238)))
		g["path_to"] = s.native_to_ground(s.nv(s.M["link"]["break_native"]))
		ids["gnawer_enemy"] = int(g["id"])
	if t >= 24.0 and not fired.has("needle"):
		fired["needle"] = true   # the player plants a Needle by the link to stop the gnawer
		put(s, "needle", Vector2(300, 214))
