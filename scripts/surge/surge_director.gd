class_name SurgeDirector
extends Node
## Minor-surge loop (Stage 4 hand-off; numbers in EconomyConfig, [DEFAULT] where marked):
##   COUNTDOWN  next surge in 10–15 min. Holds while a menu, dialogue, cutscene
##              or encounter is open (UIState) — never warns or starts during them.
##   WARNING    last 90 s: "vermin are stirring below". Also holds.
##   ACTIVE     waves climb out of the SurgeEntrance grates. The garden defends
##              itself wherever Will is (semi-idle). Units that finish growing
##              go to storage ("Ready in Storage").
##   → REPORT   guaranteed rewards (biomass, nature, Will XP); dead Hearts revive
##              at 25 %; Hearts and Will regenerate until the next surge.
## Story-triggered major surges will use start_surge() with their own wave plan later.

signal phase_changed(phase: int)
signal surge_ended(report: Dictionary)

enum Phase { COUNTDOWN, WARNING, ACTIVE }

const SPAWN_STAGGER: float = 0.6   ## Seconds between vermin climbing out.
## Albie mode: the layer's surge plan (timings and waves) lives here.
const PACING_PATH := "res://data/surges.json"

static var phase: int = Phase.COUNTDOWN
static var instance: SurgeDirector = null

var countdown: float = 0.0
var surge_number: int = 0
var wave_index: int = 0           # waves started so far
var wave_count: int = 0

var _waves: Array = []            # Array of Array[String] (vermin type ids)
var _spawn_queue: Array = []      # types still to spawn in the current wave
var _spawn_timer: float = 0.0
var _wave_timer: float = 0.0
var _timeout: float = 0.0
var _alive: int = 0
var _container: Node3D
var _stats: Dictionary = {}
var _regen_tick: float = 0.0


func _enter_tree() -> void:
	instance = self
	phase = Phase.COUNTDOWN


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _ready() -> void:
	_container = Node3D.new()
	_container.name = "SurgeVermin"
	var parent: Node = GardenWorld.find(get_tree())
	if parent == null:
		parent = get_parent()
	parent.add_child.call_deferred(_container)
	# `phase` is static: a regrow in the middle of a surge must not carry that
	# surge into the fresh run.
	phase = Phase.COUNTDOWN
	PlantLab.surge_active = false
	_reset_countdown()
	PlayerProgress.knocked_out.connect(_on_will_knocked_out)


func _on_will_knocked_out() -> void:
	if phase == Phase.ACTIVE:
		_stats["will_knockdowns"] = int(_stats.get("will_knockdowns", 0)) + 1


func is_held() -> bool:
	# Also held while Will is down on another floor, away from the Grove Heart.
	var away: bool = PlateRoom.instance != null and not PlateRoom.instance.is_home_floor()
	return not UIState.is_free_play() or UIState.encounter_active or away


func alive_count() -> int:
	return _alive


func _process(delta: float) -> void:
	match phase:
		Phase.COUNTDOWN, Phase.WARNING:
			_regen(delta)
			if is_held():
				return
			if Scope.on("albie") and nests_left() == 0:
				return   # no nests, no surges: the clock stops (the HUD says why)
			countdown -= delta
			if phase == Phase.COUNTDOWN and countdown <= _warning_sec():
				_set_phase(Phase.WARNING)
				GardenNetwork.log_event("Scratching in the pipes... a vermin surge is coming!", Color(1.0, 0.8, 0.35))
			if countdown <= 0.0:
				start_surge()
		Phase.ACTIVE:
			_update_active(delta)


# ---------------------------------------------------------------------------
# Debug / story hooks
# ---------------------------------------------------------------------------

## Starts a minor surge right now (debug Ctrl+F10; story major surges later).
func start_surge() -> void:
	if phase == Phase.ACTIVE:
		return
	if get_tree().get_nodes_in_group(SurgeEntrance.GROUP).is_empty():
		# Albie mode: surges climb out of nests, so no nests left = no more surges.
		if not Scope.on("albie"):
			push_warning("SurgeDirector: no SurgeEntrance in the scene; surge skipped.")
		_reset_countdown()
		return
	surge_number += 1
	_nests_total = maxi(_nests_total, nests_left())
	_waves = _plan_waves(surge_number)
	wave_count = _waves.size()
	wave_index = 0
	_spawn_queue.clear()
	_wave_timer = 0.0
	_timeout = 0.0
	_stats = {
		"surge": surge_number,
		"kills": {},
		"biomass_start": GardenNetwork.biomass,
		"lost_start": PlantLab.saved_lines.size(),
		"severed_start": _count_severed(),
		"will_knockdowns": 0,
		"plants_start": PlantLab.count_placed(),
		"materials": {},
	}
	PlantLab.surge_active = true
	PlantLab.surge_ready_count = 0
	_set_phase(Phase.ACTIVE)
	if Scope.on("albie"):
		GardenNetwork.log_event("Surge %d! Vermin pour out of the nests." % surge_number, Color(1.0, 0.45, 0.35))
	else:
		GardenNetwork.log_event("Minor surge %d! Vermin are climbing out of the grates." % surge_number, Color(1.0, 0.45, 0.35))


## Skips the countdown to the start of the warning (debug Ctrl+F11).
func skip_to_warning() -> void:
	if phase == Phase.COUNTDOWN:
		countdown = _warning_sec() + 0.1


# ---------------------------------------------------------------------------
# Active surge
# ---------------------------------------------------------------------------

func _update_active(delta: float) -> void:
	# Every Heart down: the surge ends at once, vermin swarm back down with their prize.
	# Albie mode: Albie is dead, RunState regrows him into a fresh run instead.
	if GardenNetwork.get_living_heart_count() == 0:
		if not Scope.on("albie"):
			_end_surge("overrun")
		return
	# Spawning the current wave.
	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = DataFile.num(PACING_PATH, "spawn_stagger_sec", SPAWN_STAGGER) if Scope.on("albie") else SPAWN_STAGGER
			_spawn_vermin(String(_spawn_queue.pop_front()))
		return
	# Next wave: when this one is cleared, or after the gap.
	if wave_index < wave_count:
		_wave_timer -= delta
		if _alive == 0 or _wave_timer <= 0.0:
			_spawn_queue = _budgeted(_waves[wave_index] as Array) if Scope.on("albie") else (_waves[wave_index] as Array).duplicate()
			wave_index += 1
			_wave_timer = _wave_gap_sec()
			_spawn_timer = 0.0
			if wave_index > 1:
				GardenNetwork.log_event("Wave %d/%d!" % [wave_index, wave_count], Color(1.0, 0.6, 0.4))
		return
	# All waves out.
	if _alive == 0:
		_end_surge("cleared")
		return
	_timeout += delta
	if _timeout >= _timeout_sec():
		_end_surge("retreated")


func _spawn_vermin(type_id: String) -> void:
	var entrances: Array = get_tree().get_nodes_in_group(SurgeEntrance.GROUP)
	if entrances.is_empty():
		_spawn_queue.clear()   # the last nest died mid-surge: nothing left to climb out
		return
	var entrance: SurgeEntrance = entrances.pick_random()
	var v := Vermin.new()
	v.setup(type_id)
	v.died.connect(_on_vermin_died)
	_container.add_child(v)
	v.global_position = entrance.spawn_point()
	_alive += 1


func _on_vermin_died(v: Vermin, killer: String) -> void:
	_alive = maxi(0, _alive - 1)
	var kills: Dictionary = _stats.get("kills", {})
	kills[v.type_id] = int(kills.get(v.type_id, 0)) + 1
	# Deterministic material drops (no randomness): every Nth kill of a type.
	var drop: Array = PlantLab.catalog.vermin_drops.get(v.type_id, [])
	if not drop.is_empty() and int(kills[v.type_id]) % int(drop[1]) == 0:
		var mat: String = String(drop[0])
		PlantLab.add_material(mat, 1)
		var mats: Dictionary = _stats["materials"]
		mats[mat] = int(mats.get(mat, 0)) + 1
	if Scope.on("albie"):
		# Bud kills count as Albie's kills (Mutation_System_v1 universal rule).
		PlayerProgress.add_xp(int(DataFile.num(Mutations.DATA_PATH, "xp_per_kill", 5.0)))
	elif killer == "will":
		PlayerProgress.add_xp(5)   ## [DEFAULT] per vermin Will finishes himself


func _end_surge(result: String) -> void:
	var econ: EconomyConfig = GardenNetwork.economy
	# Leftovers scurry back down.
	for child: Node in _container.get_children():
		child.queue_free()
	_alive = 0
	_spawn_queue.clear()

	var reward_biomass: int = econ.surge_reward_biomass_base + econ.surge_reward_biomass_per_surge * surge_number
	var reward_xp: int = econ.surge_reward_xp_base + econ.surge_reward_xp_per_surge * surge_number
	var absorbed: int = maxi(0, GardenNetwork.biomass - int(_stats["biomass_start"]))
	GardenNetwork.add_biomass(reward_biomass)
	GardenNetwork.add_energy(float(econ.surge_reward_energy))
	PlayerProgress.add_xp(reward_xp)

	# One graft part per surge, in a fixed rotation [DEFAULT].
	var part_ids: PackedStringArray = PlantLab.catalog.part_order
	var part_id: String = part_ids[(surge_number - 1) % part_ids.size()]
	PlantLab.add_part(part_id, 1)
	PlantLab.on_surge_completed()

	var world: GardenWorld = GardenWorld.find(get_tree())
	if world != null:
		world.heal_blooms()   # surviving Creep Blooms grow back between surges
	# Albie mode: a nest still standing after the last scripted surge = one
	# catch-up grant (once per run), so falling behind isn't a slow death.
	var catchup: int = 0
	if Scope.on("albie") and not _catchup_given and surge_number >= scripted_surges() and nests_left() > 0:
		catchup = int(DataFile.num(PACING_PATH, "catchup_biomass", 0.0))
		if catchup > 0:
			_catchup_given = true
			GardenNetwork.add_biomass(catchup)
			GardenNetwork.log_event("A nest is still standing. Albie scrounges a second wind: +%d Biomass." % catchup, Color(0.75, 0.95, 0.7))
	# Albie mode: some surges leave a new seed behind (data/seeds.json).
	var new_seed: String = RunSeeds.on_surge_ended(surge_number)
	if new_seed != "":
		var seed_form: UnitFormData = PlantLab.catalog.forms.get(new_seed)
		var seed_name: String = seed_form.display_name if seed_form != null else new_seed
		var slot: int = Planting.SEEDS.find(new_seed) + 1
		GardenNetwork.log_event("[New seed] A %s seed sprouts from the leftovers. Plant it with F%d." % [seed_name, slot], Color(0.75, 0.95, 0.7))

	var revived: int = 0
	for h: int in GardenNetwork.get_heart_uids():
		if not GardenNetwork.is_heart_alive(h):
			GardenNetwork.heal_heart(h, GardenNetwork.get_heart_max_hp(h) * econ.heart_revive_fraction)
			revived += 1

	PlantLab.surge_active = false
	var report: Dictionary = {
		"surge": surge_number,
		"result": result,
		"waves": wave_count,
		"kills": _stats["kills"],
		"absorbed_biomass": absorbed,
		"reward_biomass": reward_biomass,
		"reward_energy": econ.surge_reward_energy,
		"reward_xp": reward_xp,
		"plants_lost": PlantLab.saved_lines.size() - int(_stats["lost_start"]),
		"roots_severed": maxi(0, _count_severed() - int(_stats["severed_start"])),
		"hearts_revived": revived,
		"will_knockdowns": int(_stats["will_knockdowns"]),
		"ready_in_storage": PlantLab.surge_ready_count,
		"materials": _stats["materials"],
		"part": part_id,
		"new_seed": new_seed,
		"catchup": catchup,
	}
	_reset_countdown()
	_set_phase(Phase.COUNTDOWN)
	surge_ended.emit(report)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## Albie mode: waves from data/surges.json. Classic: the old [DEFAULT] plan below.
func _plan_waves(n: int) -> Array:
	if Scope.on("albie"):
		var planned: Array = _plan_waves_albie(n)
		if not planned.is_empty():
			return planned
	return _plan_waves_classic(n)


## Surge n from the scripted list; past the end, the last one grows by
## growth_per_surge for every overtime surge.
func _plan_waves_albie(n: int) -> Array:
	var p: Dictionary = DataFile.load_json(PACING_PATH)
	var surges: Array = p.get("surges", [])
	if surges.is_empty():
		return []
	var idx: int = mini(n - 1, surges.size() - 1)
	var mult: float = 1.0
	# With a "budget" table the size of each wave is set when it starts (_budgeted);
	# the old growth_per_surge only applies without one.
	if n > surges.size() and not p.has("budget"):
		var overtime: Dictionary = p.get("overtime", {})
		mult += float(overtime.get("growth_per_surge", 0.35)) * float(n - surges.size())
	var waves: Array = []
	for w: Variant in (surges[idx] as Dictionary).get("waves", []):
		var wave: Array = []
		for kind: String in (w as Dictionary).keys():
			if Vermin.type_data(kind).is_empty():
				push_warning("surges.json: unknown vermin type '%s'" % kind)
				continue
			for i: int in ceili(float(w[kind]) * mult):
				wave.append(kind)
		wave.shuffle()
		waves.append(wave)
	return waves


var _nests_total: int = 0        # most nests seen alive this run (Albie mode)
var _catchup_given: bool = false


## Albie mode: how big a wave is right now, as a fraction of the scripted wave
## (data/surges.json "budget"): a dead nest takes its share with it (the survivor
## only gets a little angrier), and overtime grows to a cap instead of forever.
func budget_factor() -> float:
	var p: Dictionary = DataFile.load_json(PACING_PATH)
	var bud: Dictionary = p.get("budget", {})
	if bud.is_empty():
		return 1.0
	var alive: int = nests_left()
	_nests_total = maxi(_nests_total, alive)
	var all_alive: bool = alive >= _nests_total
	var ot: int = surge_number - scripted_surges()
	if ot <= 0:
		return float(bud.get("all_nests", 1.0)) if all_alive else float(bud.get("one_nest_lost", 0.625))
	var steps: Array = bud.get("overtime_all_nests" if all_alive else "overtime_one_nest_lost", [1.0])
	if steps.is_empty():
		return 1.0
	return float(steps[mini(ot - 1, steps.size() - 1)])


## The scripted wave scaled by budget_factor(), keeping at least one of each kind.
func _budgeted(wave: Array) -> Array:
	var f: float = budget_factor()
	var counts: Dictionary = {}
	for kind: Variant in wave:
		counts[kind] = int(counts.get(kind, 0)) + 1
	var out: Array = []
	for kind: Variant in counts.keys():
		for i: int in maxi(1, roundi(float(counts[kind]) * f)):
			out.append(kind)
	out.shuffle()
	return out


## How many surges the layer scripts before overtime (0 in classic mode).
func scripted_surges() -> int:
	if not Scope.on("albie"):
		return 0
	return (DataFile.load_json(PACING_PATH).get("surges", []) as Array).size()


## Surges climb out of nests; none left = no more surges (Albie mode).
func nests_left() -> int:
	return get_tree().get_nodes_in_group(SurgeEntrance.GROUP).size()


## Quiet time before surge n (Albie mode).
func _calm_before(n: int) -> float:
	var p: Dictionary = DataFile.load_json(PACING_PATH)
	var surges: Array = p.get("surges", [])
	if n >= 1 and n <= surges.size():
		return float((surges[n - 1] as Dictionary).get("calm_sec", 60.0))
	return float((p.get("overtime", {}) as Dictionary).get("calm_sec", 45.0))


func _warning_sec() -> float:
	if Scope.on("albie"):
		return DataFile.num(PACING_PATH, "warning_sec", 15.0)
	return GardenNetwork.economy.minor_surge_warning_sec


func _wave_gap_sec() -> float:
	if Scope.on("albie"):
		return DataFile.num(PACING_PATH, "wave_gap_sec", 18.0)
	return GardenNetwork.economy.minor_surge_wave_gap_sec


func _timeout_sec() -> float:
	if Scope.on("albie"):
		return DataFile.num(PACING_PATH, "leftover_timeout_sec", 60.0)
	return GardenNetwork.economy.minor_surge_timeout_sec


## [DEFAULT] classic wave plan: rats every wave, roaches from the third wave of
## surge 1, gnats (flying: Needle Spitters and Will) from surge 2.
func _plan_waves_classic(n: int) -> Array:
	var waves: Array = []
	for w: int in range(1, GardenNetwork.economy.minor_surge_waves + 1):
		var wave: Array = []
		for i: int in range(2 + n + w):
			wave.append("rat")
		for i: int in range(maxi(0, (n - 1) + (w - 2))):
			wave.append("roach")
		if n >= 2:
			for i: int in range(w - 1):
				wave.append("gnat")
		wave.shuffle()
		waves.append(wave)
	return waves


func _regen(delta: float) -> void:
	# Once per second: healing emits network_changed, which redraws the garden.
	_regen_tick += delta
	if _regen_tick < 1.0:
		return
	delta = _regen_tick
	_regen_tick = 0.0
	var econ: EconomyConfig = GardenNetwork.economy
	for h: int in GardenNetwork.get_heart_uids():
		if GardenNetwork.is_heart_alive(h) and GardenNetwork.get_heart_hp(h) < GardenNetwork.get_heart_max_hp(h):
			GardenNetwork.heal_heart(h, econ.heart_regen_per_sec * delta)
	if PlayerProgress.hp > 0.0 and PlayerProgress.hp < PlayerProgress.max_hp():
		PlayerProgress.heal(econ.will_regen_per_sec * delta)


func _reset_countdown() -> void:
	if Scope.on("albie"):
		countdown = _calm_before(surge_number + 1)
		return
	var interval: Vector2 = GardenNetwork.economy.minor_surge_interval_sec
	countdown = randf_range(interval.x, interval.y)


func _count_severed() -> int:
	var n: int = 0
	for e: int in GardenNetwork.get_edge_uids():
		if GardenNetwork.is_root_severed(e):
			n += 1
	return n


func _set_phase(p: int) -> void:
	phase = p
	phase_changed.emit(p)
