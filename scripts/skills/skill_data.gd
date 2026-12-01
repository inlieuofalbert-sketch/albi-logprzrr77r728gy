class_name SkillData
extends Resource
## One of Will's F1–F9 skills (Stage 4 §2 SkillData; names/effects [SLICE],
## numbers [DEFAULT] until the skill balancing pass).

enum Target { ENEMY, PLANT, AREA, ROOT_SEGMENT, CREEP_PATH }

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var hotkey: int = 1                 ## 1..9 → F1..F9
@export var sp_cost: int = 0
@export var cooldown_sec: float = 1.0
@export var energy_cost: int = 0            ## Nature energy (Sunflash).
@export var target: Target = Target.ENEMY
@export var effect_id: String = ""
@export var cast_range: float = 8.0         ## Will walks into this range first (RO style).

@export_group("Effect numbers [DEFAULT]")
@export var power: float = 0.0              ## Damage / heal / shield amount at Lv 0.
@export var power_per_level: float = 0.0    ## Added per Will level.
@export var radius: float = 0.0             ## Area skills.
@export var duration: float = 0.0           ## Slows, buffs, shields, clouds.
@export var magnitude: float = 0.0          ## Slow multiplier, attack-speed multiplier, stun seconds…


func power_at(level: int) -> float:
	return power + power_per_level * level
