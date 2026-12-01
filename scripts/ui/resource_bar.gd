extends CanvasLayer
## Top-right HUD in the concept art's style (always the same place on every screen):
##   - Hearts counter: Grove Heart icon + "Hearts 1/1"
##   - Resources panel: Biomass (seeds), Nature energy (leaf), surge materials (drop)
##     Hover for the sunlight / upkeep breakdown (Stage 4 v1.1 readout).
##   - Minimap: the screen's walkable floor, Will (green), Grove Hearts (pink),
##     vermin (red), floor name (B1F).

const MARGIN: float = 10.0
const RES_SIZE := Vector2(132, 158)
const HEARTS_SIZE := Vector2(236, 80)
const MAP_SIZE := Vector2(250, 216)

var _hearts_label: Label
var _res_labels: Array[Label] = []
var _res_holder: Control
var _map: Control
var _map_timer: float = 0.0


var _floor_label: Label

func _ready() -> void:
	layer = 10
	_build_ui()
	GardenNetwork.resources_changed.connect(_on_resources_changed)
	GardenNetwork.network_changed.connect(_refresh)
	PlantLab.lab_changed.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	_map_timer -= delta
	if _map_timer <= 0.0:
		_map_timer = 0.1
		_map.queue_redraw()


func _on_resources_changed(_biomass: int, _energy: float) -> void:
	_refresh()


func _refresh() -> void:
	var endpoints: int = GardenNetwork.get_connected_ivy_count()
	var per_endpoint: float = GardenNetwork.get_rate_per_endpoint()
	var income: float = GardenNetwork.get_energy_rate_per_min()
	var upkeep: float = GardenNetwork.get_upkeep_per_min()
	var net: float = income - upkeep
	var time_word: String = "Day" if GardenNetwork.is_day else "Night"
	_hearts_label.text = "Albie" if Scope.on("albie") else \
		"Hearts %d/%d" % [GardenNetwork.get_living_heart_count(), GardenNetwork.get_heart_uids().size()]
	var mats: int = 0
	for mid: String in PlantLab.inventory.keys():
		mats += int(PlantLab.inventory[mid])
	_res_labels[0].text = "×%d" % GardenNetwork.biomass
	_res_labels[1].text = "×%d" % int(GardenNetwork.energy)
	_res_labels[2].text = "×%d" % mats
	if not Scope.on("nature_energy"):
		_res_holder.tooltip_text = "Biomass %d: eat vermin to get more; spend it on buds, Creep Blooms and upgrades." % GardenNetwork.biomass
		return
	_res_holder.tooltip_text = (
		"Biomass %d · Nature %d · Materials %d\n"
		+ "Sunlight (%s): +%.0f/min per endpoint × %d connected endpoints = +%.0f/min\n"
		+ "Plant upkeep: -%.1f/min\nNet: %+.1f/min"
	) % [GardenNetwork.biomass, int(GardenNetwork.energy), mats, time_word, per_endpoint, endpoints, income, upkeep, net]


func _build_ui() -> void:
	var root: Control = HudKit.root(self)
	var right := Control.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -(HEARTS_SIZE.x + RES_SIZE.x + MARGIN * 2.0)
	right.offset_right = 0.0
	right.offset_top = 0.0
	right.offset_bottom = RES_SIZE.y + MAP_SIZE.y + 30.0
	var w: float = HEARTS_SIZE.x + RES_SIZE.x + MARGIN * 2.0

	# Hearts counter.
	var hearts: TextureRect = HudKit.frame(right, "counter_panel", Vector2(0, 14), HEARTS_SIZE)
	var hr: Rect2 = HudKit.inner(hearts, 0.13, 0.31, 0.89, 0.80)
	var hicon := TextureRect.new()
	hicon.texture = HudKit.icon("icon_heart")
	hicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hicon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hicon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hicon.position = hr.position + Vector2(0, -6)
	hicon.size = Vector2(hr.size.y + 12, hr.size.y + 12)
	right.add_child(hicon)
	_hearts_label = HudKit.label("Hearts 0/0", 24)
	_hearts_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hearts_label.position = hr.position + Vector2(hr.size.y + 16, 0)
	_hearts_label.size = Vector2(hr.size.x - hr.size.y - 16, hr.size.y)
	right.add_child(_hearts_label)

	# Resources panel.
	var res: TextureRect = HudKit.frame(right, "resource_panel", Vector2(HEARTS_SIZE.x + MARGIN, 6), RES_SIZE)
	var rr: Rect2 = HudKit.inner(res, 0.22, 0.15, 0.86, 0.90)
	_res_holder = Control.new()
	_res_holder.position = res.position
	_res_holder.size = res.size
	_res_holder.mouse_filter = Control.MOUSE_FILTER_STOP   # tooltip + blocks world clicks
	right.add_child(_res_holder)
	var row_h: float = rr.size.y / 3.0
	var icons: Array[String] = ["res_biomass", "res_nature", "res_water"]
	for i: int in 3:
		var ic := TextureRect.new()
		ic.texture = HudKit.icon(icons[i])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = rr.position + Vector2(0, row_h * i + 2)
		ic.size = Vector2(row_h - 4, row_h - 4)
		right.add_child(ic)
		# Biomass-only economy: Nature and surge materials are hidden while parked.
		var shown: bool = i == 0 or (i == 1 and Scope.on("nature_energy")) or (i == 2 and Scope.on("surge_materials"))
		ic.visible = shown
		var l := HudKit.label("×0", 21)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.position = rr.position + Vector2(row_h + 2, row_h * i)
		l.size = Vector2(rr.size.x - row_h, row_h)
		l.visible = shown
		right.add_child(l)
		_res_labels.append(l)

	# Minimap.
	var frame: TextureRect = HudKit.frame(right, "minimap_frame_2x", Vector2(w - MAP_SIZE.x, RES_SIZE.y + 12), MAP_SIZE)
	var mr: Rect2 = HudKit.inner(frame, 0.19, 0.16, 0.86, 0.87)
	_map = Control.new()
	_map.position = mr.position
	_map.size = mr.size
	_map.clip_contents = true
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.draw.connect(_draw_map)
	right.add_child(_map)
	var floor_label := HudKit.label(PlateRoom.instance.get_floor_name() if PlateRoom.instance != null else "B1F", 16)
	_floor_label = floor_label
	floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	floor_label.position = mr.position + Vector2(0, mr.size.y - 24)
	floor_label.size = Vector2(mr.size.x - 4, 22)
	right.add_child(floor_label)
	frame.set_meta("map", true)   # (map draws over the frame's dark inside)


## Minimap: walkable floor fitted to the box (long tunnels are drawn as a band,
## a window of ~90 m centred on Will so dots stay readable).
func _draw_map() -> void:
	var size: Vector2 = _map.size
	_map.draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.07, 0.06))
	var room: PlateRoom = PlateRoom.instance
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null and get_tree().current_scene != null:
		player = get_tree().current_scene.get_node_or_null("Actors/Player") as Node3D
	if room == null or player == null:
		return
	if _floor_label != null:
		_floor_label.text = room.get_floor_name()
	var polys: Array[PackedVector2Array] = room.get_walk_polys()
	if polys.is_empty():
		return
	var bounds := Rect2(polys[0][0], Vector2.ZERO)
	for poly: PackedVector2Array in polys:
		for v: Vector2 in poly:
			bounds = bounds.expand(v)
	var window_w: float = minf(bounds.size.x, 90.0)
	var cx: float = clampf(player.global_position.x, bounds.position.x + window_w * 0.5, bounds.end.x - window_w * 0.5)
	var view := Rect2(cx - window_w * 0.5, bounds.position.y, window_w, maxf(bounds.size.y, 1.0))
	var s: float = size.x / view.size.x
	var band_h: float = clampf(view.size.y * s, 26.0, size.y * 0.8)
	var sy: float = band_h / view.size.y
	var oy: float = (size.y - band_h) * 0.5
	var to_map := func(p: Vector2) -> Vector2:
		return Vector2((p.x - view.position.x) * s, oy + (p.y - view.position.y) * sy)
	for poly: PackedVector2Array in polys:
		var pts := PackedVector2Array()
		for v: Vector2 in poly:
			pts.append(to_map.call(v))
		_map.draw_colored_polygon(pts, Color(0.55, 0.52, 0.45))
	for h: Node in get_tree().get_nodes_in_group(GardenHeart.GROUP):
		var p3: Vector3 = (h as Node3D).global_position
		_map.draw_circle(to_map.call(Vector2(p3.x, p3.z)), 5.0, Color(1.0, 0.45, 0.7))
	for v: Node in get_tree().get_nodes_in_group(&"vermin"):
		var p3: Vector3 = (v as Node3D).global_position
		_map.draw_circle(to_map.call(Vector2(p3.x, p3.z)), 3.0, Color(0.9, 0.15, 0.15))
	var pp: Vector3 = player.global_position
	_map.draw_circle(to_map.call(Vector2(pp.x, pp.z)), 5.0, Color(0.35, 1.0, 0.4))
	_map.draw_arc(to_map.call(Vector2(pp.x, pp.z)), 7.0, 0.0, TAU, 16, Color(0.1, 0.3, 0.1), 1.5)
