class_name EconomyConfig
extends Resource
## Single source of truth for every economy number in the plant systems.
## Values come from Stage 4 Hand-off v1.3. Edit res://data/economy.tres to tune;
## never hard-code these numbers anywhere else.
## [SLICE] = vertical-slice value, [DEFAULT] = placeholder to tune in playtesting.

@export_group("Start")
@export var start_biomass: int = 60
@export var start_energy: int = 40

@export_group("Sunlight")
## Nature energy per minute, per connected ivy endpoint.
@export var ivy_rate_day: float = 2.0
@export var ivy_rate_night: float = 1.0

@export_group("Costs (biomass / nature energy)")
@export var strain_unlock_biomass: int = 15
@export var strain_unlock_energy: int = 10
@export var regrow_biomass: int = 15            ## [SLICE] flat saved-line regrow
@export var regrow_energy: int = 10
@export var graft_biomass: int = 12
@export var graft_energy: int = 8
@export var graft_remove_biomass: int = 5
@export var evolve_biomass: int = 25
@export var evolve_energy: int = 20
@export var mutate_biomass: int = 20
@export var mutate_energy: int = 15
@export var root_repair_biomass: int = 5
@export var nursery_build_biomass: int = 30     ## [DEFAULT]
@export var nursery_build_energy: int = 15      ## [DEFAULT]

@export_group("Root Nursery")
@export var nursery_queue_max: int = 3
@export var templates_per_unit_form_max: int = 3   ## [SLICE]
@export var trait_cap: int = 4
@export var trait_min_confirm: int = 1
@export_range(0.0, 1.0) var cancel_refund_before_start: float = 1.0   ## [SLICE]
@export_range(0.0, 1.0) var cancel_refund_after_start: float = 0.5    ## [SLICE]
@export var storage_capacity: int = -1             ## -1 = unlimited [SLICE]

@export_group("Surge loadout & placement")
@export var loadout_base_slots: int = 3
@export var loadout_unlock_levels: PackedInt32Array = PackedInt32Array([3, 5, 7, 9, 11])
@export var place_radius_will_m: float = 12.0      ## [SLICE]
@export var place_radius_heart_m: float = 24.0     ## [SLICE]

@export_group("Minor surges")
## Random interval between minor surges, in seconds of active play (x = min, y = max).
@export var minor_surge_interval_sec: Vector2 = Vector2(600.0, 900.0)
@export var minor_surge_warning_sec: float = 90.0  ## [SLICE]
@export var minor_surge_waves: int = 3                  ## [DEFAULT]
@export var minor_surge_wave_gap_sec: float = 20.0      ## [DEFAULT] max wait before the next wave
@export var minor_surge_timeout_sec: float = 240.0      ## [DEFAULT] leftovers retreat after the last wave
@export var surge_reward_biomass_base: int = 20         ## [DEFAULT] guaranteed: base + per_surge × surge #
@export var surge_reward_biomass_per_surge: int = 5
@export var surge_reward_energy: int = 10               ## [DEFAULT]
@export var surge_reward_xp_base: int = 30              ## [DEFAULT] Will XP: base + per_surge × surge #
@export var surge_reward_xp_per_surge: int = 10
@export_range(0.0, 1.0) var heart_revive_fraction: float = 0.25  ## [DEFAULT] dead Hearts after a surge
@export var heart_regen_per_sec: float = 1.0            ## [DEFAULT] between surges only
@export var will_regen_per_sec: float = 2.0             ## [DEFAULT] between surges only


## Loadout slots available at a given Will level (3 → 8).
func loadout_slots_for_level(will_level: int) -> int:
	var slots: int = loadout_base_slots
	for unlock_level: int in loadout_unlock_levels:
		if will_level >= unlock_level:
			slots += 1
	return slots
