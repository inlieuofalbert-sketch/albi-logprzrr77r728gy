class_name UIState
extends RefCounted
## Shared "is a menu / dialogue / cutscene blocking play?" flags.
## - Player ignores movement and clicks while any of these are open.
## - The minor-surge scheduler holds its timer and warning while any are open
##   (Stage 4: never warn or start during a menu, dialogue or cutscene).
## Windows call push_menu()/pop_menu() when they open/close.

static var menus_open: int = 0
static var dialogue_open: bool = false
static var cutscene_playing: bool = false
## True during a story/major encounter: minor surges hold (Stage 4).
static var encounter_active: bool = false
## True while a world-placement tool owns left click (deploying a unit).
static var placing_unit: bool = false
## True while a targeted F1–F9 skill owns left click.
static var targeting_skill: bool = false


static func push_menu() -> void:
	menus_open += 1


static func pop_menu() -> void:
	menus_open = maxi(0, menus_open - 1)


## True when the player is in free play (no menu, dialogue or cutscene).
static func is_free_play() -> bool:
	return menus_open == 0 and not dialogue_open and not cutscene_playing
