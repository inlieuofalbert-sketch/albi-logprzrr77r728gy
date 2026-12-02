extends Node
## TEMPORARY test network so the Resource Bar and network rules have real data
## before Garden Edit Mode exists. Delete this node once real Hearts/creep exist.
##
## Test network:  Heart A ── Junction ── Heart B
##                   │           │
##               3 ivy ☀      Test plant (primary Heart = B, upkeep 1/min)
##
## Debug keys:
##   F10  sever / repair the Junction–Plant root (repair costs 5 biomass)
##   F11  kill / revive Heart B   (plant should go BACKUP via Heart A)
##   F12  toggle day / night      (ivy +2 ↔ +1 per endpoint)

var _heart_a: int = 0
var _heart_b: int = 0
var _junction: int = 0
var _plant: int = 0
var _plant_root: int = 0
var _label: Label


func _ready() -> void:
	_heart_a = GardenNetwork.add_heart(100.0)
	_heart_b = GardenNetwork.add_heart(100.0)
	_junction = GardenNetwork.add_node(GardenNetwork.NodeKind.JUNCTION)
	GardenNetwork.connect_nodes(_heart_a, _junction)
	GardenNetwork.connect_nodes(_heart_b, _junction)

	for _i: int in 3:
		var ivy: int = GardenNetwork.add_node(GardenNetwork.NodeKind.IVY)
		GardenNetwork.connect_nodes(_heart_a, ivy)

	_plant = GardenNetwork.add_node(GardenNetwork.NodeKind.PLANT, 1.0, _heart_b)
	_plant_root = GardenNetwork.connect_nodes(_junction, _plant)

	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 18)
	_label.position = Vector2(16, 16)
	canvas.add_child(_label)

	GardenNetwork.network_changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo or not OS.is_debug_build():
		return   # test keys only in the editor / debug exports
	match key.keycode:
		KEY_F10:
			if GardenNetwork.is_root_severed(_plant_root):
				if not GardenNetwork.repair_root(_plant_root):
					print("Can't repair: need %d biomass." % GardenNetwork.economy.root_repair_biomass)
			else:
				GardenNetwork.sever_root(_plant_root)
		KEY_F11:
			if GardenNetwork.is_heart_alive(_heart_b):
				GardenNetwork.damage_heart(_heart_b, 9999.0)
			else:
				GardenNetwork.heal_heart(_heart_b, 9999.0)
		KEY_F12:
			GardenNetwork.is_day = not GardenNetwork.is_day
		_:
			return
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	var status_names: PackedStringArray = ["CONNECTED", "BACKUP (weakened)", "INACTIVE"]
	_label.text = "DEBUG NETWORK  (F10 sever/repair root · F11 kill/revive Heart B · F12 day/night)\n" + \
		"Heart B: %s   Plant root: %s   Plant: %s" % [
			"alive" if GardenNetwork.is_heart_alive(_heart_b) else "DEAD",
			"SEVERED" if GardenNetwork.is_root_severed(_plant_root) else "intact",
			status_names[GardenNetwork.get_status(_plant)],
		]
