class_name SkillBook
extends RefCounted
## Will's hotbar content (Stage 4 §1 table). Code-built like PlantCatalog so the
## numbers live in one place; every number here is [DEFAULT].

var skills: Array[SkillData] = []


func _init() -> void:
	# Hotbar F1–F6 are the plants (see Planting); Will's few spells sit on F7–F9.
	# Seed Shot is now Will's auto-attack (player.gd), not a hotbar spell.
	if not Scope.on("will_spells"):
		return   # Parked (scope freeze): F7–F8 become Big Bite / Tongue Grab in week 2.
	_add(7, "mend", "Mend", "Restores health to one plant.",
		SkillData.Target.PLANT, "heal_plant", 10, 6.0, 0, 10.0, 30.0, 5.0)
	_add(8, "root_lash", "Root Lash", "A root whips up under one vermin: damage, and it's slowed.",
		SkillData.Target.ENEMY, "lash_slow", 8, 5.0, 0, 6.0, 14.0, 3.0, 0.0, 3.0, 0.5)
	_add(9, "sunflash", "Sunflash", "Spends Nature energy: a burst of stored sunlight damages and stuns vermin in an area.",
		SkillData.Target.AREA, "sun_burst", 0, 10.0, 8, 8.0, 20.0, 3.0, 3.0, 0.0, 1.5)
	# Retired from the hotbar (kept here for later): Rapid Growth, Root Ward, Spore Cloud,
	# Creep Surge (the Creep Bloom plant does this now), Reconnect.


func _add(key: int, id: String, name: String, description: String, target: SkillData.Target,
		effect: String, sp: int, cooldown: float, energy: int, cast_range: float,
		power: float = 0.0, per_level: float = 0.0, radius: float = 0.0, duration: float = 0.0,
		magnitude: float = 0.0) -> void:
	var s := SkillData.new()
	s.hotkey = key
	s.id = id
	s.display_name = name
	s.description = description
	s.target = target
	s.effect_id = effect
	s.sp_cost = sp
	s.cooldown_sec = cooldown
	s.energy_cost = energy
	s.cast_range = cast_range
	s.power = power
	s.power_per_level = per_level
	s.radius = radius
	s.duration = duration
	s.magnitude = magnitude
	skills.append(s)
