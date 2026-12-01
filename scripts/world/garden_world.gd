class_name GardenWorld
extends Node3D
## World-side view of the garden network (GardenNetwork holds the data).
## Knows where every Heart, Root Knot and ivy endpoint sits, how far its creep
## reaches, draws creep discs and root segments in status colours, and answers
## placement questions for Garden Edit Mode (and, later, plant placement).
##
## Colours: green = connected, amber = backup (weakened), grey = inactive,
## red = severed root.
##
## [DEFAULT] values below were chosen by Claude (not yet in the design docs).

const GROUP: StringName = &"garden_world"

const ROOT_KNOT_CREEP_RADIUS: float = 3.0   ## [DEFAULT]
const MAX_LINK_DISTANCE: float = 6.0        ## [DEFAULT] longest new root segment
const MIN_NODE_SPACING: float = 1.0         ## [DEFAULT]
const ROOT_KNOT_COST_BIOMASS: int = 5       ## [DEFAULT]
const CREEP_DATA := "res://data/creep.json"   ## bloom radius / cost / HP, claimed nest radius
const CREEP_BLOOM_STRIP: String = "res://assets/sprites/plants/creep_bloom.png"
const IVY_COST_BIOMASS: int = 5             ## [DEFAULT]
const PICK_DISTANCE: float = 0.9            ## How close the cursor must be to pick a root/knot.
const NURSERY_SPACING: float = 1.6          ## [DEFAULT] min distance from other garden objects.
const PLANT_SPACING: float = 0.9            ## [DEFAULT] min distance between units/objects.

var _positions: Dictionary = {}      # node uid -> Vector3
var _creep_radius: Dictionary = {}   # node uid -> float (0 = no creep, e.g. ivy)
var _draws_knot: Dictionary = {}     # node uid -> bool (Root Knots get a knot mesh)
var _node_visuals: Dictionary = {}   # node uid -> Node3D
var _edge_visuals: Dictionary = {}   # edge uid -> MeshInstance3D

var _mat_creep: Array[Material] = []   # by GardenNetwork.Status
## Creep art (top-down vine patch, transparent). Missing file = flat placeholder disc.
const CREEP_TEXTURE: String = "res://assets/sprites/garden/creep_patch.png"
const CREEP_SHADER: Shader = preload("res://shaders/creep.gdshader")
## The growing area is mostly invisible (Will: "semi invisible area plants can grow
## near the Grove Heart"); it shows clearly in Garden Edit and while placing a plant.
const CREEP_OPACITY_IDLE: float = 0.18
const CREEP_OPACITY_EDIT: float = 0.85
var _creep_opacity: float = CREEP_OPACITY_IDLE
var _creep_tex: Texture2D
var _mat_root: Array[StandardMaterial3D] = []    # by GardenNetwork.Status
var _mat_severed: StandardMaterial3D
var _mat_knot: StandardMaterial3D


func _enter_tree() -> void:
	# Joined in _enter_tree (not _ready) so child Hearts can find us in their _ready.
	add_to_group(GROUP)


func _ready() -> void:
	var green := Color(0.35, 0.95, 0.45)
	var amber := Color(1.0, 0.72, 0.2)
	var grey := Color(0.55, 0.55, 0.55)
	_creep_tex = Art.texture(CREEP_TEXTURE)
	for c: Color in [green, amber, grey]:
		var root_color: Color = c
		if _creep_tex != null:
			_mat_creep.append(_make_creep_material(c))
			# Roots read as faint vines like the creep; clear in Garden Edit / placing.
			root_color = Color(c.r * 0.55, c.g * 0.75, c.b * 0.45, CREEP_OPACITY_IDLE + 0.1)
		else:
			_mat_creep.append(_make_material(Color(c.r, c.g, c.b, 0.22)))
		_mat_root.append(_make_material(root_color))
	_mat_severed = _make_material(Color(1.0, 0.2, 0.2))
	_mat_knot = _make_material(Color(0.45, 0.3, 0.2))
	GardenNetwork.network_changed.connect(_refresh_visuals)
	_refresh_visuals()


static func find(tree: SceneTree) -> GardenWorld:
	return tree.get_first_node_in_group(GROUP) as GardenWorld


## How far a Creep Bloom spreads the creep (data/creep.json).
static func bloom_radius() -> float:
	return DataFile.num(CREEP_DATA, "bloom_radius", 4.5)


static func bloom_cost() -> int:
	return int(DataFile.num(CREEP_DATA, "bloom_cost", 12))


static func bloom_max_hp() -> float:
	return DataFile.num(CREEP_DATA, "bloom_hp", 40.0)


# ---------------------------------------------------------------------------
# Registration (Hearts call this; Root Knots and ivy are created here)
# ---------------------------------------------------------------------------

func register_node(uid: int, world_pos: Vector3, creep_radius: float, draw_knot: bool = false) -> void:
	_positions[uid] = world_pos
	_creep_radius[uid] = creep_radius
	_draws_knot[uid] = draw_knot
	_refresh_visuals()


## Forgets a node's position and visuals (call before GardenNetwork.remove_node).
func unregister_node(uid: int) -> void:
	_positions.erase(uid)
	_creep_radius.erase(uid)
	_draws_knot.erase(uid)
	if _node_visuals.has(uid):
		(_node_visuals[uid] as Node3D).queue_free()
		_node_visuals.erase(uid)


func get_node_position(uid: int) -> Vector3:
	return _positions.get(uid, Vector3.ZERO)


# ---------------------------------------------------------------------------
# Queries
# ---------------------------------------------------------------------------

## True if `pos` lies on creep belonging to a connected (or backup) Heart/Root Knot.
func is_on_connected_creep(pos: Vector3) -> bool:
	for uid: int in _positions.keys():
		var radius: float = float(_creep_radius[uid])
		if radius <= 0.0 or not _is_live(uid):
			continue
		if _flat_distance(pos, _positions[uid]) <= radius:
			return true
	return false


## The live creep node whose patch contains `pos` (nearest centre), or 0.
func creep_node_at(pos: Vector3) -> int:
	var best: int = 0
	var best_d: float = INF
	for uid: int in _positions.keys():
		var radius: float = float(_creep_radius[uid])
		if radius <= 0.0 or not _is_live(uid):
			continue
		var d: float = _flat_distance(pos, _positions[uid])
		if d <= radius and d < best_d:
			best_d = d
			best = uid
	return best


## Placement range rule (Stage 4): within R_will of Will OR within R_heart of a connected Heart.
func is_in_build_range(pos: Vector3, will_pos: Vector3) -> bool:
	var econ: EconomyConfig = GardenNetwork.economy
	if _flat_distance(pos, will_pos) <= econ.place_radius_will_m:
		return true
	for uid: int in _positions.keys():
		if GardenNetwork.get_kind(uid) == GardenNetwork.NodeKind.HEART and _is_live(uid):
			if _flat_distance(pos, _positions[uid]) <= econ.place_radius_heart_m:
				return true
	return false


## Nearest connected Heart or Root Knot that reaches `pos`: within MAX_LINK_DISTANCE,
## or inside that node's own creep (a Creep Bloom reaches as far as its creep). 0 if none.
func find_link_target(pos: Vector3, exclude_uid: int = 0) -> int:
	var best_uid: int = 0
	var best_dist: float = INF
	for uid: int in _positions.keys():
		if uid == exclude_uid or not _is_live(uid):
			continue
		var kind: int = GardenNetwork.get_kind(uid)
		if kind != GardenNetwork.NodeKind.HEART and kind != GardenNetwork.NodeKind.JUNCTION:
			continue
		var d: float = _flat_distance(pos, _positions[uid])
		var reach: float = maxf(MAX_LINK_DISTANCE, float(_creep_radius.get(uid, 0.0)))
		if d <= reach and d < best_dist:
			best_dist = d
			best_uid = uid
	return best_uid


## Root segment closest to `pos` within PICK_DISTANCE (0 if none).
func pick_edge(pos: Vector3) -> int:
	var best_uid: int = 0
	var best_dist: float = PICK_DISTANCE
	for edge_uid: int in GardenNetwork.get_edge_uids():
		var ends: Vector2i = GardenNetwork.get_edge_ends(edge_uid)
		if not (_positions.has(ends.x) and _positions.has(ends.y)):
			continue
		var d: float = _distance_to_segment(pos, _positions[ends.x], _positions[ends.y])
		if d <= best_dist:
			best_dist = d
			best_uid = edge_uid
	return best_uid


## Root Knot closest to `pos` within PICK_DISTANCE (0 if none).
func pick_root_knot(pos: Vector3) -> int:
	var best_uid: int = 0
	var best_dist: float = PICK_DISTANCE
	for uid: int in _positions.keys():
		if GardenNetwork.get_kind(uid) != GardenNetwork.NodeKind.JUNCTION:
			continue
		var d: float = _flat_distance(pos, _positions[uid])
		if d <= best_dist:
			best_dist = d
			best_uid = uid
	return best_uid


## How hard a root is to chew through: 2× if a plant with Root Anchor stands
## within 3 m of it (trait "root_harden" tag), else 1×. [DEFAULT]
func root_hardness(edge_uid: int) -> float:
	var mid: Vector3 = edge_midpoint(edge_uid)
	for node: Node in get_tree().get_nodes_in_group(&"garden_plant"):
		var p := node as GardenPlant
		if p == null or _flat_distance(p.global_position, mid) > 3.0:
			continue
		for t: String in p.plant.get("traits", PackedStringArray()):
			var data: TraitData = PlantLab.catalog.traits.get(t)
			if data != null and data.network_tags.has("root_harden"):
				return 2.0
	return 1.0


func edge_midpoint(edge_uid: int) -> Vector3:
	var ends: Vector2i = GardenNetwork.get_edge_ends(edge_uid)
	return (get_node_position(ends.x) + get_node_position(ends.y)) * 0.5


# ---------------------------------------------------------------------------
# Validation (returns "" when allowed, otherwise the reason shown to the player)
# ---------------------------------------------------------------------------

func check_root_knot(pos: Vector3, will_pos: Vector3, free: bool = false) -> String:
	if not is_in_build_range(pos, will_pos):
		return "Too far: move closer or use a Heart"
	if find_link_target(pos) == 0:
		return "Too far from connected roots (max %.0f m)" % MAX_LINK_DISTANCE
	for uid: int in _positions.keys():
		if _flat_distance(pos, _positions[uid]) < MIN_NODE_SPACING:
			return "Too close to another root"
	if not free and GardenNetwork.biomass < ROOT_KNOT_COST_BIOMASS:
		return "Need %d more Biomass" % (ROOT_KNOT_COST_BIOMASS - GardenNetwork.biomass)
	return ""


func check_ivy(shaft: SunShaft, will_pos: Vector3) -> String:
	if shaft == null:
		return "Point at a sun shaft"
	if shaft.ivy_uid != 0:
		return "Ivy already grows here"
	if not is_in_build_range(shaft.global_position, will_pos):
		return "Too far: move closer or use a Heart"
	if find_link_target(shaft.global_position) == 0:
		return "No connected root within %.0f m" % MAX_LINK_DISTANCE
	if GardenNetwork.biomass < IVY_COST_BIOMASS:
		return "Need %d more Biomass" % (IVY_COST_BIOMASS - GardenNetwork.biomass)
	return ""


func check_repair(edge_uid: int, will_pos: Vector3) -> String:
	if edge_uid == 0:
		return "Point at a root"
	if not GardenNetwork.is_root_severed(edge_uid):
		return "This root is healthy"
	if not is_in_build_range(edge_midpoint(edge_uid), will_pos):
		return "Too far: move closer or use a Heart"
	var cost: int = GardenNetwork.economy.root_repair_biomass
	if GardenNetwork.biomass < cost:
		return "Need %d more Biomass" % (cost - GardenNetwork.biomass)
	return ""


func check_nursery(pos: Vector3, will_pos: Vector3) -> String:
	var econ: EconomyConfig = GardenNetwork.economy
	if not is_in_build_range(pos, will_pos):
		return "Too far: move closer or use a Heart"
	if not is_on_connected_creep(pos):
		return "Must be on connected creep"
	if find_link_target(pos) == 0:
		return "No connected root within %.0f m" % MAX_LINK_DISTANCE
	for uid: int in _positions.keys():
		if _flat_distance(pos, _positions[uid]) < NURSERY_SPACING:
			return "Too close to something else"
	if GardenNetwork.biomass < econ.nursery_build_biomass:
		return "Need %d more Biomass" % (econ.nursery_build_biomass - GardenNetwork.biomass)
	if GardenNetwork.energy < float(econ.nursery_build_energy):
		return "Need %d more Nature energy" % ceili(float(econ.nursery_build_energy) - GardenNetwork.energy)
	return ""


## Deploying a grown unit (surge or between surges): connected creep, free spot,
## within 12 m of Will OR 24 m of a connected Heart (Stage 4 placement rule).
func check_unit_placement(pos: Vector3, will_pos: Vector3) -> String:
	if not is_in_build_range(pos, will_pos):
		return "Too far: move closer or use a Heart"
	if not is_on_connected_creep(pos):
		return "No connected creep here"
	if find_link_target(pos) == 0:
		return "Not connected"
	for uid: int in _positions.keys():
		if _flat_distance(pos, _positions[uid]) < PLANT_SPACING:
			return "Occupied"
	return ""


func check_remove(knot_uid: int) -> String:
	return "Point at a Root Knot" if knot_uid == 0 else ""


# ---------------------------------------------------------------------------
# Actions (call only after the matching check_* returned "")
# ---------------------------------------------------------------------------

## free = Will's Creep Surge skill (paid with SP instead of Biomass).
func add_root_knot(pos: Vector3, free: bool = false, radius: float = ROOT_KNOT_CREEP_RADIUS, draw_knot: bool = true) -> int:
	var target: int = find_link_target(pos)
	if target == 0 or not (free or GardenNetwork.try_spend(ROOT_KNOT_COST_BIOMASS, 0)):
		return 0
	var uid: int = GardenNetwork.add_node(GardenNetwork.NodeKind.JUNCTION)
	register_node(uid, pos, radius, draw_knot)
	GardenNetwork.connect_nodes(target, uid)
	relink_orphans()   # creep is back here: cut-off buds and blooms reconnect
	return uid


## Creep Bloom: a plant that spreads the creep zone (a bigger Root Knot with its
## own sprite). Paid for by the caller. Returns its uid (0 if it can't link).
var _blooms: Dictionary = {}   # uid -> AnimatedSprite3D
var _bloom_hp: Dictionary = {}   # uid -> float (gnats eat blooms)


var _runners: Dictionary = {}  # bloom uid -> runner uid (Seeking Roots)


func add_creep_bloom(pos: Vector3) -> int:
	# Seeking Roots: a smaller patch at the bloom plus one long runner outward
	# (away from the creep it hangs off).
	var seeking: bool = Mutations.has("seeking_roots")
	var parent: int = find_link_target(pos) if seeking else 0
	var radius: float = bloom_radius() * (Mutations.num("seeking_roots", "bloom_radius_mult", 0.6) if seeking else 1.0)
	var uid: int = add_root_knot(pos, true, radius, false)
	if uid == 0:
		return 0
	_bloom_hp[uid] = bloom_max_hp()
	if seeking and parent != 0:
		var side: float = signf(pos.x - get_node_position(parent).x)
		if side == 0.0:
			side = 1.0
		var full: float = bloom_radius()
		var runner_pos: Vector3 = pos + Vector3(side * full * Mutations.num("seeking_roots", "runner_offset_mult", 1.0), 0.0, 0.0)
		var runner: int = GardenNetwork.add_node(GardenNetwork.NodeKind.JUNCTION)
		register_node(runner, runner_pos, full * Mutations.num("seeking_roots", "runner_radius_mult", 0.75), false)
		GardenNetwork.connect_nodes(uid, runner)
		_runners[uid] = runner
		relink_orphans()
	var s: AnimatedSprite3D = SideSprite.make(CREEP_BLOOM_STRIP, 4, 4.0)
	if s != null:
		add_child(s)
		s.global_position = pos
		_blooms[uid] = s
	else:
		_draws_knot[uid] = true
		_refresh_visuals()
	return uid


func is_creep_bloom(uid: int) -> bool:
	return _blooms.has(uid)


func get_blooms() -> Array:
	return _blooms.keys()


## Nearest Creep Bloom to `pos` (0 if there are none). Gnats go for these.
func nearest_bloom(pos: Vector3) -> int:
	var best: int = 0
	var best_d: float = INF
	for uid: int in _blooms.keys():
		var d: float = _flat_distance(pos, _positions.get(uid, pos))
		if d < best_d:
			best_d = d
			best = uid
	return best


func bloom_hp(uid: int) -> float:
	return float(_bloom_hp.get(uid, 0.0))


## A vermin bites a Creep Bloom. At 0 HP the bloom dies and its creep withers;
## anything that hung off it goes dark until creep reaches it again.
func damage_bloom(uid: int, amount: float) -> void:
	if not _blooms.has(uid):
		return
	var hp: float = float(_bloom_hp.get(uid, bloom_max_hp())) - amount
	var pos: Vector3 = _positions.get(uid, Vector3.ZERO)
	ThreatAlerts.report(pos, "bloom%d" % uid, "Creep Bloom")
	Fx.damage_number(get_tree(), pos + Vector3.UP * 1.3, amount, Color(1.0, 0.75, 0.45))
	var s := _blooms[uid] as AnimatedSprite3D
	if is_instance_valid(s):
		s.modulate = Color(1.0, 0.55, 0.55)
		var t: Tween = s.create_tween()
		t.tween_property(s, "modulate", Color.WHITE, 0.25)
	if hp > 0.0:
		_bloom_hp[uid] = hp
		return
	GardenNetwork.log_event("Gnats ate a Creep Bloom! Its creep withers.", Color(1.0, 0.5, 0.4))
	Fx.play(get_tree(), "hit_spark", pos + Vector3.UP * 0.6, 14.0)
	remove_root_knot(uid)


## Blooms grow back to full health (after a surge).
func heal_blooms() -> void:
	for uid: int in _blooms.keys():
		_bloom_hp[uid] = bloom_max_hp()


## A destroyed nest's ground becomes Albie's: a patch of creep linked to the
## nearest live creep (however far). Returns its uid (0 if there's no live creep).
func claim_ground(pos: Vector3, radius: float) -> int:
	var best: int = 0
	var best_d: float = INF
	for uid: int in _positions.keys():
		if not _is_live(uid):
			continue
		var kind: int = GardenNetwork.get_kind(uid)
		if kind != GardenNetwork.NodeKind.HEART and kind != GardenNetwork.NodeKind.JUNCTION:
			continue
		var d: float = _flat_distance(pos, _positions[uid])
		if d < best_d:
			best_d = d
			best = uid
	if best == 0:
		return 0
	var uid: int = GardenNetwork.add_node(GardenNetwork.NodeKind.JUNCTION)
	register_node(uid, pos, radius, false)
	GardenNetwork.connect_nodes(best, uid)
	relink_orphans()
	return uid


## Buds and blooms cut off from Albie (the bloom they hung from was eaten) grab
## the nearest live creep that reaches them. Chains relight in a few passes.
func relink_orphans() -> void:
	for _pass: int in 8:
		var changed: bool = false
		for uid: int in _positions.keys():
			if not GardenNetwork.has_graph_node(uid):
				continue
			var kind: int = GardenNetwork.get_kind(uid)
			if kind == GardenNetwork.NodeKind.HEART or kind == GardenNetwork.NodeKind.IVY:
				continue
			if GardenNetwork.get_status(uid) != GardenNetwork.Status.INACTIVE:
				continue
			var link: int = find_link_target(_positions[uid], uid)
			if link != 0:
				GardenNetwork.connect_nodes(link, uid)
				changed = true
		if not changed:
			return


func bloom_sprite(uid: int) -> AnimatedSprite3D:
	return _blooms.get(uid) as AnimatedSprite3D


func grow_ivy(shaft: SunShaft) -> int:
	var target: int = find_link_target(shaft.global_position)
	if target == 0 or not GardenNetwork.try_spend(IVY_COST_BIOMASS, 0):
		return 0
	var uid: int = GardenNetwork.add_node(GardenNetwork.NodeKind.IVY)
	shaft.ivy_uid = uid
	register_node(uid, shaft.global_position, 0.0, false)
	GardenNetwork.connect_nodes(target, uid)
	return uid


func add_nursery(pos: Vector3) -> RootNursery:
	var econ: EconomyConfig = GardenNetwork.economy
	if not GardenNetwork.try_spend(econ.nursery_build_biomass, econ.nursery_build_energy):
		return null
	var nursery := RootNursery.new()
	nursery.position = to_local(pos)
	add_child(nursery)  # Registers itself with GardenNetwork and PlantLab in _ready.
	return nursery


## A free spot on connected creep within ~2.5 m of `center`, or Vector3.INF if none.
func find_free_spot_near(center: Vector3) -> Vector3:
	for ring: float in [1.4, 2.2]:
		for i: int in 10:
			var angle: float = TAU * float(i) / 10.0
			var spot := Vector3(center.x + cos(angle) * ring, center.y, center.z + sin(angle) * ring)
			if not is_on_connected_creep(spot):
				continue
			var free: bool = true
			for uid: int in _positions.keys():
				if _flat_distance(spot, _positions[uid]) < PLANT_SPACING:
					free = false
					break
			if free:
				return spot
	return Vector3.INF


func remove_root_knot(uid: int) -> void:
	if _blooms.has(uid):
		var s: Node = _blooms[uid]
		if is_instance_valid(s):
			s.queue_free()
		_blooms.erase(uid)
	_bloom_hp.erase(uid)
	if _runners.has(uid):   # a Seeking Roots runner dies with its bloom
		var runner: int = int(_runners[uid])
		_runners.erase(uid)
		unregister_node(runner)
		GardenNetwork.remove_node(runner)
	unregister_node(uid)
	GardenNetwork.remove_node(uid)  # Also removes its root segments.
	relink_orphans()   # whatever hung off it looks for other creep
	_refresh_visuals()


# ---------------------------------------------------------------------------
# Visuals
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _creep_tex == null:
		return
	var want: float = CREEP_OPACITY_EDIT if (GardenEditMode.active or UIState.placing_unit) else CREEP_OPACITY_IDLE
	if not is_equal_approx(want, _creep_opacity):
		_creep_opacity = move_toward(_creep_opacity, want, delta * 3.0)
		for m: Material in _mat_creep:
			var sm := m as ShaderMaterial
			if sm != null:
				sm.set_shader_parameter("opacity", _creep_opacity)
		for m: StandardMaterial3D in _mat_root:
			m.albedo_color.a = _creep_opacity + 0.1


func _refresh_visuals() -> void:
	if _mat_creep.is_empty():
		return  # Not ready yet.

	# Nodes: creep disc + optional knot mesh.
	for uid: int in _positions.keys():
		if not GardenNetwork.has_graph_node(uid):
			continue
		var visual: Node3D = _node_visuals.get(uid) as Node3D
		if visual == null:
			visual = _build_node_visual(uid)
			_node_visuals[uid] = visual
		var status: int = GardenNetwork.get_status(uid)
		var disc: MeshInstance3D = visual.get_node_or_null("Creep") as MeshInstance3D
		if disc != null:
			disc.material_override = _mat_creep[status]

	# Root segments.
	var live_edges: Dictionary = {}
	for edge_uid: int in GardenNetwork.get_edge_uids():
		var ends: Vector2i = GardenNetwork.get_edge_ends(edge_uid)
		if not (_positions.has(ends.x) and _positions.has(ends.y)):
			continue
		live_edges[edge_uid] = true
		var mi: MeshInstance3D = _edge_visuals.get(edge_uid) as MeshInstance3D
		if mi == null:
			mi = _build_edge_visual(_positions[ends.x], _positions[ends.y])
			_edge_visuals[edge_uid] = mi
		mi.material_override = _edge_material(edge_uid, ends)

	for edge_uid: int in _edge_visuals.keys():
		if not live_edges.has(edge_uid):
			(_edge_visuals[edge_uid] as Node3D).queue_free()
			_edge_visuals.erase(edge_uid)

	# Sun shafts show their ivy in the ivy node's status colour.
	for node: Node in get_tree().get_nodes_in_group(SunShaft.GROUP):
		var shaft := node as SunShaft
		if shaft != null and shaft.ivy_uid != 0:
			shaft.show_ivy(_mat_root[GardenNetwork.get_status(shaft.ivy_uid)])


func _edge_material(edge_uid: int, ends: Vector2i) -> StandardMaterial3D:
	if GardenNetwork.is_root_severed(edge_uid):
		return _mat_severed
	var worst: int = maxi(GardenNetwork.get_status(ends.x), GardenNetwork.get_status(ends.y))
	return _mat_root[worst]


func _build_node_visual(uid: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.global_position = _positions[uid]

	var radius: float = float(_creep_radius[uid])
	if radius > 0.0:
		var disc := MeshInstance3D.new()
		disc.name = "Creep"
		if _creep_tex != null:
			var plane := PlaneMesh.new()
			# The art is dense to ~75% of its half-width and frays out to 100%, so a
			# 2r plane puts the ragged edge right at the plantable edge (was 2.3r: the
			# visible patch overhung the plantable area by ~15%).
			plane.size = Vector2.ONE * radius * 2.0
			disc.mesh = plane
			disc.rotation.y = float(uid % 7) * 0.9    # vary the patches
		else:
			var cyl := CylinderMesh.new()
			cyl.top_radius = radius
			cyl.bottom_radius = radius
			cyl.height = 0.02
			cyl.radial_segments = 32
			disc.mesh = cyl
		disc.position.y = 0.012
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(disc)

	if bool(_draws_knot.get(uid, false)):
		var knot := MeshInstance3D.new()
		var knot_mesh := CylinderMesh.new()
		knot_mesh.top_radius = 0.2
		knot_mesh.bottom_radius = 0.38
		knot_mesh.height = 0.35
		knot.mesh = knot_mesh
		knot.material_override = _mat_knot
		knot.position.y = 0.175
		root.add_child(knot)
	return root


func _build_edge_visual(a: Vector3, b: Vector3) -> MeshInstance3D:
	var flat_a := Vector3(a.x, 0.06, a.z)
	var flat_b := Vector3(b.x, 0.06, b.z)
	var length: float = flat_a.distance_to(flat_b)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.09, 0.03, maxf(length, 0.01))
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = (flat_a + flat_b) * 0.5
	if length > 0.01:
		mi.look_at(flat_b, Vector3.UP)
	return mi


## Creep art tinted by status: connected = as painted, backup = amber, dead = grey.
## Clipped to PlateRoom's walk mask when a plate screen is active.
func _make_creep_material(status_color: Color) -> Material:
	var mat := ShaderMaterial.new()
	mat.shader = CREEP_SHADER
	mat.set_shader_parameter("tex", _creep_tex)
	var tint := Color(0.55, 0.5, 0.45)
	if status_color.g > 0.9:
		tint = Color(1, 1, 1)
	elif status_color.r > 0.9:
		tint = Color(1.0, 0.75, 0.4)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("opacity", CREEP_OPACITY_IDLE)
	if PlateRoom.walk_mask != null:
		mat.set_shader_parameter("walk_mask", PlateRoom.walk_mask)
		var r: Rect2 = PlateRoom.walk_mask_rect
		mat.set_shader_parameter("mask_rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		mat.set_shader_parameter("use_mask", true)
	return mat


func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func _is_live(uid: int) -> bool:
	if not GardenNetwork.has_graph_node(uid):
		return false
	if GardenNetwork.get_kind(uid) == GardenNetwork.NodeKind.HEART and not GardenNetwork.is_heart_alive(uid):
		return false
	return GardenNetwork.get_status(uid) != GardenNetwork.Status.INACTIVE


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _distance_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab: Vector2 = b2 - a2
	var t: float = 0.0
	if ab.length_squared() > 0.0001:
		t = clampf((p2 - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)
