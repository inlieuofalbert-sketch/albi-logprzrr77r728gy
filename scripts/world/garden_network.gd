extends Node
## GardenNetwork (autoload).
## The single source of truth for the shared garden resources (biomass, nature
## energy) and the root network's connectivity. Pure data: Hearts, plants,
## Root Nurseries and ivy endpoints register here as graph nodes, and visuals
## and UI listen to the signals.
##
## Rules (Stage 4 Hand-off v1.3):
## - A node is CONNECTED if its primary Heart is alive and reachable over intact roots.
## - BACKUP (greatly weakened) if it can only reach a different living Heart.
## - INACTIVE if it reaches no living Heart.
## - Nature energy: connected ivy endpoints × (day 2 / night 1) per minute, minus
##   upkeep of active plants. Never below zero.

signal resources_changed(biomass: int, energy: float)
signal network_changed()
## Short messages for the HUD event feed ("Root severed", "+4 Biomass", ...).
signal event_logged(text: String, color: Color)

enum NodeKind { HEART, JUNCTION, PLANT, NURSERY, IVY }
enum Status { CONNECTED, BACKUP, INACTIVE }

const ECONOMY_PATH: String = "res://data/economy.tres"

var economy: EconomyConfig
var biomass: int = 0
var energy: float = 0.0
var is_day: bool = true:
	set(value):
		is_day = value
		network_changed.emit()

var _next_uid: int = 1
var _kinds: Dictionary = {}          # uid -> NodeKind
var _primary_heart: Dictionary = {}  # uid -> heart uid (0 = assign on first connection)
var _upkeep: Dictionary = {}         # uid -> nature energy per minute (plants)
var _heart_hp: Dictionary = {}       # heart uid -> current hp
var _heart_max_hp: Dictionary = {}   # heart uid -> max hp
var _edges: Dictionary = {}          # edge uid -> {"a": int, "b": int, "severed": bool}
var _adjacency: Dictionary = {}      # node uid -> Array of edge uids
var _status: Dictionary = {}         # node uid -> Status


func _ready() -> void:
	if ResourceLoader.exists(ECONOMY_PATH):
		economy = load(ECONOMY_PATH) as EconomyConfig
	if economy == null:
		push_warning("GardenNetwork: %s missing; using default EconomyConfig." % ECONOMY_PATH)
		economy = EconomyConfig.new()
	biomass = economy.start_biomass
	energy = float(economy.start_energy)


## A fresh run (RunState): forget every node and root, start Biomass over.
## Uids keep counting up so nothing from the old level can collide.
func reset_run() -> void:
	_kinds.clear()
	_primary_heart.clear()
	_upkeep.clear()
	_heart_hp.clear()
	_heart_max_hp.clear()
	_edges.clear()
	_adjacency.clear()
	_status.clear()
	biomass = economy.start_biomass
	energy = float(economy.start_energy)
	network_changed.emit()
	resources_changed.emit(biomass, energy)


func _process(delta: float) -> void:
	var net_per_min: float = get_energy_rate_per_min() - get_upkeep_per_min()
	var before: float = energy
	energy = maxf(0.0, energy + net_per_min * delta / 60.0)
	if int(energy) != int(before):
		resources_changed.emit(biomass, energy)


# ---------------------------------------------------------------------------
# Building the graph
# ---------------------------------------------------------------------------

func add_heart(max_hp: float = 100.0) -> int:
	var uid: int = _new_node(NodeKind.HEART)
	_heart_max_hp[uid] = max_hp
	_heart_hp[uid] = max_hp
	_recompute()
	return uid


## Adds a non-Heart node. `upkeep_per_min` only matters for plants.
## `primary_heart` = 0 means "the first Heart that reaches it becomes primary".
func add_node(kind: NodeKind, upkeep_per_min: float = 0.0, primary_heart: int = 0) -> int:
	assert(kind != NodeKind.HEART, "Use add_heart() for Hearts.")
	var uid: int = _new_node(kind)
	_upkeep[uid] = upkeep_per_min
	_primary_heart[uid] = primary_heart
	_recompute()
	return uid


func remove_node(uid: int) -> void:
	if not _kinds.has(uid):
		return
	for edge_uid: int in (_adjacency.get(uid, []) as Array).duplicate():
		_remove_edge(edge_uid)
	_kinds.erase(uid)
	_adjacency.erase(uid)
	_primary_heart.erase(uid)
	_upkeep.erase(uid)
	_heart_hp.erase(uid)
	_heart_max_hp.erase(uid)
	_status.erase(uid)
	_recompute()


## Connects two nodes with a root segment. Returns the edge uid.
func connect_nodes(a: int, b: int) -> int:
	assert(_kinds.has(a) and _kinds.has(b), "connect_nodes: unknown node.")
	var edge_uid: int = _next_uid
	_next_uid += 1
	_edges[edge_uid] = {"a": a, "b": b, "severed": false}
	(_adjacency[a] as Array).append(edge_uid)
	(_adjacency[b] as Array).append(edge_uid)
	_recompute()
	return edge_uid


# ---------------------------------------------------------------------------
# Damage & repair
# ---------------------------------------------------------------------------

func sever_root(edge_uid: int) -> void:
	if _edges.has(edge_uid) and not _edges[edge_uid]["severed"]:
		_edges[edge_uid]["severed"] = true
		_recompute()


## Repairs a severed root for EconomyConfig.root_repair_biomass. Returns false if
## the root isn't severed or the player can't afford it.
## free = Will's Reconnect skill (paid with SP).
func repair_root(edge_uid: int, free: bool = false) -> bool:
	if not _edges.has(edge_uid) or not _edges[edge_uid]["severed"]:
		return false
	if not free and not try_spend(economy.root_repair_biomass, 0):
		return false
	_edges[edge_uid]["severed"] = false
	_recompute()
	return true


func is_root_severed(edge_uid: int) -> bool:
	return _edges.has(edge_uid) and bool(_edges[edge_uid]["severed"])


func damage_heart(heart_uid: int, amount: float) -> void:
	if not _heart_hp.has(heart_uid):
		return
	var was_alive: bool = is_heart_alive(heart_uid)
	_heart_hp[heart_uid] = maxf(0.0, float(_heart_hp[heart_uid]) - amount)
	if was_alive != is_heart_alive(heart_uid):
		_recompute()
	else:
		network_changed.emit()


func heal_heart(heart_uid: int, amount: float) -> void:
	if not _heart_hp.has(heart_uid):
		return
	var was_alive: bool = is_heart_alive(heart_uid)
	_heart_hp[heart_uid] = minf(float(_heart_max_hp[heart_uid]), float(_heart_hp[heart_uid]) + amount)
	if was_alive != is_heart_alive(heart_uid):
		_recompute()
	else:
		network_changed.emit()


# ---------------------------------------------------------------------------
# Resources
# ---------------------------------------------------------------------------

func can_afford(biomass_cost: int, energy_cost: int) -> bool:
	return biomass >= biomass_cost and energy >= float(energy_cost)


## Spends both resources atomically. Returns false (and spends nothing) if short.
func try_spend(biomass_cost: int, energy_cost: int) -> bool:
	if not can_afford(biomass_cost, energy_cost):
		return false
	biomass -= biomass_cost
	energy -= float(energy_cost)
	resources_changed.emit(biomass, energy)
	return true


func log_event(text: String, color: Color = Color.WHITE) -> void:
	event_logged.emit(text, color)


func add_biomass(amount: int) -> void:
	biomass = maxi(0, biomass + amount)
	resources_changed.emit(biomass, energy)


func add_energy(amount: float) -> void:
	energy = maxf(0.0, energy + amount)
	resources_changed.emit(biomass, energy)


# ---------------------------------------------------------------------------
# Queries (used by UI)
# ---------------------------------------------------------------------------

func has_graph_node(uid: int) -> bool:
	return _kinds.has(uid)


func get_kind(uid: int) -> NodeKind:
	return _kinds.get(uid, NodeKind.JUNCTION)


func get_edge_uids() -> Array:
	return _edges.keys()


## Returns Vector2i(a, b) = the two node uids a root segment connects.
func get_edge_ends(edge_uid: int) -> Vector2i:
	if not _edges.has(edge_uid):
		return Vector2i.ZERO
	return Vector2i(int(_edges[edge_uid]["a"]), int(_edges[edge_uid]["b"]))


func get_status(uid: int) -> Status:
	return _status.get(uid, Status.INACTIVE)


func is_heart_alive(heart_uid: int) -> bool:
	return float(_heart_hp.get(heart_uid, 0.0)) > 0.0


func get_heart_uids() -> Array:
	return _heart_hp.keys()


func get_heart_hp(heart_uid: int) -> float:
	return float(_heart_hp.get(heart_uid, 0.0))


func get_heart_max_hp(heart_uid: int) -> float:
	return float(_heart_max_hp.get(heart_uid, 0.0))


func get_living_heart_count() -> int:
	var count: int = 0
	for h: int in _heart_hp.keys():
		if is_heart_alive(h):
			count += 1
	return count


func get_rate_per_endpoint() -> float:
	return economy.ivy_rate_day if is_day else economy.ivy_rate_night


func get_connected_ivy_count() -> int:
	var count: int = 0
	for uid: int in _kinds.keys():
		if _kinds[uid] == NodeKind.IVY and get_status(uid) != Status.INACTIVE:
			count += 1
	return count


## Total sunlight income per minute (before upkeep).
func get_energy_rate_per_min() -> float:
	return float(get_connected_ivy_count()) * get_rate_per_endpoint()


## A plant's upkeep changes (graft parts add upkeep).
func set_upkeep(uid: int, per_min: float) -> void:
	if _kinds.has(uid):
		_upkeep[uid] = per_min
		network_changed.emit()


## Nature energy used per minute by active (connected or backup) plants.
func get_upkeep_per_min() -> float:
	var total: float = 0.0
	for uid: int in _kinds.keys():
		if _kinds[uid] == NodeKind.PLANT and get_status(uid) != Status.INACTIVE:
			total += float(_upkeep.get(uid, 0.0))
	return total


func count_by_status(kind: NodeKind, status: Status) -> int:
	var count: int = 0
	for uid: int in _kinds.keys():
		if _kinds[uid] == kind and get_status(uid) == status:
			count += 1
	return count


# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

func _new_node(kind: NodeKind) -> int:
	var uid: int = _next_uid
	_next_uid += 1
	_kinds[uid] = kind
	_adjacency[uid] = []
	return uid


func _remove_edge(edge_uid: int) -> void:
	if not _edges.has(edge_uid):
		return
	var edge: Dictionary = _edges[edge_uid]
	for end: int in [int(edge["a"]), int(edge["b"])]:
		if _adjacency.has(end):
			(_adjacency[end] as Array).erase(edge_uid)
	_edges.erase(edge_uid)


## Every node reachable from `start` over intact roots.
func _flood(start: int) -> Dictionary:
	var seen: Dictionary = {start: true}
	var frontier: Array = [start]
	while not frontier.is_empty():
		var current: int = frontier.pop_back()
		for edge_uid: int in _adjacency.get(current, []):
			var edge: Dictionary = _edges[edge_uid]
			if edge["severed"]:
				continue
			var other: int = int(edge["b"]) if int(edge["a"]) == current else int(edge["a"])
			if not seen.has(other):
				seen[other] = true
				frontier.append(other)
	return seen


func _recompute() -> void:
	var reach: Dictionary = {}  # living heart uid -> reachable set
	for h: int in _heart_hp.keys():
		if is_heart_alive(h):
			reach[h] = _flood(h)

	for uid: int in _kinds.keys():
		if _kinds[uid] == NodeKind.HEART:
			_status[uid] = Status.CONNECTED if is_heart_alive(uid) else Status.INACTIVE
			continue

		var reaching_heart: int = 0
		for h: int in reach.keys():
			if (reach[h] as Dictionary).has(uid):
				reaching_heart = h
				break

		var primary: int = int(_primary_heart.get(uid, 0))
		if primary == 0 and reaching_heart != 0:
			_primary_heart[uid] = reaching_heart
			primary = reaching_heart

		if primary != 0 and reach.has(primary) and (reach[primary] as Dictionary).has(uid):
			_status[uid] = Status.CONNECTED
		elif reaching_heart != 0:
			_status[uid] = Status.BACKUP
		else:
			_status[uid] = Status.INACTIVE

	network_changed.emit()
	resources_changed.emit(biomass, energy)
