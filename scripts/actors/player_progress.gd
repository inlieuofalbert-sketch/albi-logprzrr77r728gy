extends Node
## PlayerProgress (autoload): Will's level and XP.
## Level drives surge-loadout slots (3 → 8 at Lv 3/5/7/9/11, Stage 4).
## XP sources (surges, quests, kills) arrive with the surge milestone.

signal progress_changed()
signal knocked_out()
signal revived()
## Every level gained (Albie mode: a mutation offer follows).
signal leveled_up(new_level: int)

const KNOCKOUT_SECONDS: float = 5.0   ## [DEFAULT] Will gets back up at a Heart.

var level: int = 1
var xp: int = 0
var hp: float = 120.0
var sp: float = 50.0
const SP_REGEN_PER_SEC: float = 1.5   ## [DEFAULT] always on (no pause, no sitting)
var _knockout_timer: float = 0.0


## A fresh run (RunState): back to level 1, full health.
func reset_run() -> void:
	level = 1
	xp = 0
	hp = max_hp()
	sp = max_sp()
	_knockout_timer = 0.0
	progress_changed.emit()


## [DEFAULT] Will's basic-attack damage (staff swat) grows with level.
func attack_damage() -> float:
	return 8.0 + 2.0 * level


## [DEFAULT] Will's max SP grows with level.
func max_sp() -> float:
	return 40.0 + 10.0 * level


func try_spend_sp(amount: int) -> bool:
	if sp < float(amount):
		return false
	sp -= float(amount)
	progress_changed.emit()
	return true


## [DEFAULT] Will's max HP grows with level.
func max_hp() -> float:
	return 100.0 + 20.0 * level


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	progress_changed.emit()
	if hp <= 0.0:
		_knockout_timer = KNOCKOUT_SECONDS
		GardenNetwork.log_event("Will was knocked down! Back up in %d s" % int(KNOCKOUT_SECONDS), Color(1.0, 0.4, 0.4))
		knocked_out.emit()


func heal(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = minf(max_hp(), hp + amount)
	progress_changed.emit()


func _process(delta: float) -> void:
	if hp > 0.0 and sp < max_sp():
		var before: int = int(sp)
		sp = minf(max_sp(), sp + SP_REGEN_PER_SEC * delta)
		if int(sp) != before:
			progress_changed.emit()
	if _knockout_timer > 0.0:
		_knockout_timer -= delta
		if _knockout_timer <= 0.0:
			hp = max_hp()
			progress_changed.emit()
			revived.emit()


## XP needed to go from `lvl` to `lvl + 1`. [DEFAULT] simple curve, tune later.
func xp_to_next(lvl: int) -> int:
	if Scope.on("albie"):
		# data/mutations.json: tuned for about 4 mutation picks per layer.
		var c: Dictionary = DataFile.load_json("res://data/mutations.json").get("xp_curve", {})
		return int(c.get("base", 60)) + int(c.get("per_level", 40)) * (lvl - 1)
	return 100 * lvl


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		hp = max_hp()
		sp = max_sp()
		GardenNetwork.log_event("%s reached Lv %d!" % ["Albie" if Scope.on("albie") else "Will", level], Color(1.0, 0.9, 0.4))
		leveled_up.emit(level)
	progress_changed.emit()


func loadout_slots() -> int:
	return GardenNetwork.economy.loadout_slots_for_level(level)


## Level at which the next loadout slot unlocks (0 if all unlocked).
func next_slot_level() -> int:
	for unlock_level: int in GardenNetwork.economy.loadout_unlock_levels:
		if unlock_level > level:
			return unlock_level
	return 0
