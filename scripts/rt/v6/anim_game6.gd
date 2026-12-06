extends "res://scripts/rt/v5/redesign_game5ab.gd"
## Anim v6a (branch anim-8d-idles-v1): a presentation update on Feed A/B v2. The simulation, its timings, hit
## detection and feeding are untouched (same RtSim5, same data values; only the test paths differ).
##   - Albi: six ambient idle variations (Cute Idles v1 + v2) during neutral idle, chosen at random with no
##     immediate repeat; bites, grabs/meals, hits and death cut them (AlbiIdles).
##   - Rat / roach: eight-direction walk, attack, hurt (and roach death) driven by the simulation's state and
##     events (Vermin8D). The roach collapse hands over to the existing feeding corpse art with a short crossfade.
##   - Randomised variations wherever one trigger has several clips: Albi's idles, and the common Sprout's two
##     attack clips (F6 cycles random / v1 / v2).

const ANIM_DATA := "res://data/anim_v6a.json"
const DATA_V6 := "res://data/rt_balance_v6a.json"

var anim: Dictionary = {}
var idles: AlbiIdles
var vermin: Vermin8D
var vis_rng := RandomNumberGenerator.new()
var attack_mode: String = "random"  # random | attack_v1 | attack_v2
var last_hit_albi: float = -99.0
var attack_picks: Dictionary = {}  # clip -> count (randomised Sprout attacks)


func anim_path() -> String:
	return ANIM_DATA


func _ready() -> void:
	anim = JSON.parse_string(FileAccess.get_file_as_string(anim_path()))
	super._ready()


func _cfg_v2() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_V6))


func new_run(inherited: Dictionary) -> void:
	super.new_run(inherited)
	if anim.is_empty():
		anim = JSON.parse_string(FileAccess.get_file_as_string(anim_path()))
	var sd: int = int(OS.get_environment("RT_SEED")) if OS.has_environment("RT_SEED") else int(Time.get_ticks_usec() % 100000)
	idles = AlbiIdles.new(anim, sd * 7 + 3)
	vermin = Vermin8D.new(anim)
	vis_rng.seed = sd * 13 + 5
	last_hit_albi = -99.0


func _after_load() -> void:
	super._after_load()
	vermin = Vermin8D.new(anim)  # presentation state restarts with the loaded floor
	if idles != null:
		idles.cur = -1


## Nothing else owns Albi's body: no grab or meal, no bite target, no feed / settle / bite clip, not just hit.
func albi_neutral() -> bool:
	if sim == null or sim.phase != "play" or viewing_garden or legacy_view:
		return false
	var s: RtSim5 = s5()
	if not s.meal.is_empty() or int(s.albi["target"]) >= 0 or settle_t >= 0:
		return false
	if (bridge as FeedV5Bridge).biting() or vw.get("body", ["feed_body", 0]) != ["feed_body", 0]:
		return false
	if rv_state()["mode"] != "":
		return false
	return sim.t - last_hit_albi > 0.35


func sim_tick() -> void:
	var before: Dictionary = vermin.snapshot(sim.fl()) if vermin != null else {}
	var n0: int = sim.events.size()
	super.sim_tick()
	var fresh: Array = sim.events.slice(n0)
	for e: Dictionary in fresh:
		if e["fx"] in ["hit_albi", "albi_dead"]:
			last_hit_albi = sim.t
	if vermin != null:
		vermin.update(sim.fl(), before, fresh, P, 1.0 / 60.0, sim.t)
		var m: Dictionary = s5().meal
		if not m.is_empty() and String(m["phase"]) in ["grip", "drag", "local", "chew", "gulp"]:
			vermin.end_death(int(m["id"]))
	if idles != null:
		idles.busy = idle_busy()
		idles.step(idle_free(), 1.0 / 60.0, sim.t)


# ---------------- Albi idles ----------------

## Whether an idle may own Albi's body now (v6a: only when fully neutral; eco 77.59 widens it).
func idle_free() -> bool:
	return albi_neutral()


func idle_busy() -> bool:
	return false


func idle_frame() -> Array:
	if idles == null or not idle_free():
		return []
	return idles.frame()


func _heart_sprite(f: Dictionary) -> Dictionary:
	var fr: Array = idle_frame()
	if fr.is_empty() or f["garden"]:
		return super._heart_sprite(f)
	return {"tex": _atlas(fr[0], fr[1]), "rect": Rect2(P(f["heart"]) + (CELL_ORIGIN - Vector2(240, 166)) * S, BODY_CELL * S),
			"mod": Color(1, 1, 1), "xf": Transform2D.IDENTITY}


func _draw_heart(f: Dictionary) -> void:
	var fr: Array = idle_frame()
	if fr.is_empty() or f["garden"]:
		super._draw_heart(f)
		return
	draw_set_transform(P(f["heart"]) - Vector2(240, 166) * S, 0.0, Vector2(S, S))
	_cell(rv_tex(fr[0]), int(fr[1]), CELL_ORIGIN, BODY_CELL)  # same 80x56 cell and origin as the feed body
	draw_set_transform(Vector2.ZERO)


# ---------------- vermin ----------------

func _enemy_sprite(e: Dictionary) -> Dictionary:
	var sp: Dictionary = vermin.sprite(e) if vermin != null and not legacy_view else {}
	if sp.is_empty():
		return super._enemy_sprite(e)
	return {"tex": sp["tex"], "src": sp["region"], "rect": Rect2(-(sp["pivot"] as Vector2) * S, (sp["cell"] as Vector2) * S), "xf": Transform2D(0.0, P(e["pos"]))}


## Which layers a body draws now: {corpse: bool, death: {} or the collapse frame}. The corpse is hidden while the
## roach collapse plays; during the short crossfade the corpse is under the fading collapse; then only the corpse.
func body_plan(b: Dictionary) -> Dictionary:
	var ds: Dictionary = vermin.death_sprite(int(b["id"])) if vermin != null and not legacy_view and not viewing_garden else {}
	return {"corpse": ds.is_empty() or bool(ds["fading"]), "death": ds}


func _draw_body(f: Dictionary, b: Dictionary) -> void:
	var plan: Dictionary = body_plan(b)
	var ds: Dictionary = plan["death"]
	if plan["corpse"]:
		super._draw_body(f, b)
	if ds.is_empty():
		return
	var p: Vector2 = P(b["pos"])
	# 77.65: the collapse keeps the enemy's look (tint + stretch around the floor pivot, in its last facing)
	var fx: Array = look_fx(b, VerminLooks.row_vec(int(vermin.deaths[int(b["id"])]["dir"])))
	var col: Color = fx[0]
	col.a *= float(ds["alpha"])
	draw_set_transform(p, 0.0, fx[1])
	draw_texture_rect_region(ds["tex"], Rect2(-(ds["pivot"] as Vector2) * S, (ds["cell"] as Vector2) * S), ds["region"], col)
	draw_set_transform(Vector2.ZERO)


# ---------------- randomised Sprout attack clips ----------------

func _sprout_play(id: int, clip: String) -> void:
	if clip.begins_with("attack") and attack_mode == "random":
		clip = "attack_v1" if vis_rng.randf() < 0.5 else "attack_v2"
		attack_picks[clip] = int(attack_picks.get(clip, 0)) + 1
	elif clip.begins_with("attack"):
		clip = attack_mode
	super._sprout_play(id, clip)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		var order: Array = ["random", "attack_v1", "attack_v2"]
		attack_mode = order[(order.find(attack_mode) + 1) % order.size()]
		hud.flash_note("SPROUT ATTACK  /  %s" % attack_mode.replace("attack_", "").to_upper())
		return
	super._unhandled_input(event)
