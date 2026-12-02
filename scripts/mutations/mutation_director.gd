class_name MutationDirector
extends Node
## Level-up → mutation offer (Mutation_System_v1, Locked Decision 18):
## level-ups during a surge or the boss fight wait for the next break (a gold
## "evolution waiting" line), then the game pauses, three cards (the run's first offer has one per path), pick
## with a click or 1 / 2 / 3, no repeats. Also runs Bramble Border, and lists
## the run's mutations above the ability slots. Created by Albie (Albie mode).

var _pending: int = 0
var _offer: Array[String] = []
var _showing: bool = false
var _layer: CanvasLayer
var _title: Label
var _cards: HBoxContainer
var _list: Label
var _waiting: Label
var _bramble_used: Dictionary = {}   # creep node uid -> wave key ("surge:wave")
var _bramble_tick: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the offer works while the game is paused
	PlayerProgress.leveled_up.connect(_on_level_up)
	_build_ui()
	_refresh_list()


func _on_level_up(_level: int) -> void:
	_pending += 1
	if not _can_offer_now():
		GardenNetwork.log_event("Evolution ready! Albie will change once this fight is over.", Color(0.75, 0.95, 0.7))
	_refresh_waiting()


## Picks wait for a break: never during a surge or while the floor boss is out
## (playtest problem 32: the pause mid-fight swallowed keys and broke the flow).
func _can_offer_now() -> bool:
	if SurgeDirector.phase == SurgeDirector.Phase.ACTIVE:
		return false
	var home: PlateRoom = PlateRoom.home()
	return home == null or not home.boss_out()


func _process(delta: float) -> void:
	if not _showing and _pending > 0 and not get_tree().paused and _can_offer_now():
		_show_offer()
	if not get_tree().paused:
		_bramble_border(delta)


func _input(event: InputEvent) -> void:
	if not _showing:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var i: int = key.keycode - KEY_1
		if i >= 0 and i < _offer.size():
			_choose(i)
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# The offer
# ---------------------------------------------------------------------------

func _show_offer() -> void:
	_pending -= 1
	_refresh_waiting()
	_offer = Mutations.make_offer()
	if _offer.is_empty():
		return   # every mutation already taken
	_showing = true
	_refresh_waiting()
	get_tree().paused = true
	# Queued picks come one per level, in order (Lv 2, then Lv 3...).
	var lv: int = PlayerProgress.level - _pending
	_title.text = ("Lv %d: choose what Albie becomes" % lv) + ("   (%d more after this)" % _pending if _pending > 0 else "")
	for c: Node in _cards.get_children():
		c.queue_free()
	for i: int in _offer.size():
		_cards.add_child(_make_card(i, _offer[i]))
	_layer.visible = true


func _choose(i: int) -> void:
	if not _showing or i < 0 or i >= _offer.size():
		return
	var id: String = _offer[i]
	Mutations.pick(id)
	_showing = false
	_refresh_waiting()
	_layer.visible = false
	get_tree().paused = false
	var d: Dictionary = Mutations.def(id)
	GardenNetwork.log_event("[Mutation acquired: %s] %s" % [d.get("name", id), d.get("system", "")],
		Mutations.path_color(Mutations.path_of(id)))
	_refresh_list()


func _make_card(i: int, id: String) -> Button:
	var d: Dictionary = Mutations.def(id)
	var path: String = Mutations.path_of(id)
	var color: Color = Mutations.path_color(path)
	var card := Button.new()
	card.custom_minimum_size = Vector2(380, 290)
	card.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.07, 0.05, 0.96) if state == "normal" else Color(0.17, 0.12, 0.08, 0.98)
		sb.border_color = color.darkened(0.35) if state == "normal" else color
		sb.set_border_width_all(3 if state == "normal" else 5)
		sb.set_corner_radius_all(10)
		card.add_theme_stylebox_override(state, sb)
	card.pressed.connect(_choose.bind(i))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var head: Label = HudKit.label("%s · %s" % [Mutations.path_name(path).to_upper(), Mutations.path_question(path)], 18, color)
	box.add_child(head)
	var name_label: Label = HudKit.label(String(d.get("name", id)), 34)
	box.add_child(name_label)
	var text: Label = HudKit.label(String(d.get("text", "")), 21, Color(0.92, 0.88, 0.8))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(340, 0)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(text)
	var key_hint: Label = HudKit.label("[%d]" % (i + 1), 22, Color(1.0, 0.85, 0.4))
	key_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(key_hint)
	return card


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 50
	_layer.visible = false
	add_child(_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.02, 0.78)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 28)
	shade.add_child(col)
	var system: Label = HudKit.label("[Evolution available]", 24, Color(0.75, 0.95, 0.7))
	system.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(system)
	_title = HudKit.label("", 40)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 30)
	col.add_child(_cards)
	# The run's mutations, small, above the ability slots.
	var hud := CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	var root: Control = HudKit.root(hud)
	_list = HudKit.label("", 17, Color(0.85, 0.8, 0.7))
	root.add_child(_list)
	_list.anchor_top = 1.0
	_list.anchor_bottom = 1.0
	_list.offset_left = 300
	_list.offset_right = 900
	_list.offset_top = -200
	_list.offset_bottom = -172
	_waiting = HudKit.label("", 19, Color(1.0, 0.85, 0.4))
	root.add_child(_waiting)
	_waiting.anchor_top = 1.0
	_waiting.anchor_bottom = 1.0
	_waiting.offset_left = 300
	_waiting.offset_right = 900
	_waiting.offset_top = -228
	_waiting.offset_bottom = -200


## "★ 2 evolutions waiting": shown while picks are held back for the break.
func _refresh_waiting() -> void:
	if _waiting == null:
		return
	if _pending <= 0 or _showing:
		_waiting.text = ""
	else:
		_waiting.text = "★ %d evolution%s waiting (after this fight)" % [_pending, "" if _pending == 1 else "s"]


func _refresh_list() -> void:
	var names: PackedStringArray = []
	for id: String in Mutations.picked:
		names.append(String(Mutations.def(id).get("name", id)))
	_list.text = ("Mutations: " + ", ".join(names)) if not names.is_empty() else ""


# ---------------------------------------------------------------------------
# Bramble Border: the first ground vermin crossing into each creep patch per
# wave is tangled for a moment.
# ---------------------------------------------------------------------------

func _bramble_border(delta: float) -> void:
	if not Mutations.has("bramble_border"):
		return
	_bramble_tick -= delta
	if _bramble_tick > 0.0:
		return
	_bramble_tick = 0.1
	var world: GardenWorld = GardenWorld.find(get_tree())
	if world == null:
		return
	var director: SurgeDirector = SurgeDirector.instance
	var wave_key: String = ("%d:%d" % [director.surge_number, director.wave_index]) if director != null else "0:0"
	var stun: float = Mutations.num("bramble_border", "entangle_sec", 2.0)
	for n: Node in get_tree().get_nodes_in_group(&"vermin"):
		var v := n as Vermin
		if v == null or v.is_dead() or v.is_static() or v.is_boss() or v.flying:
			continue
		var inside: int = world.creep_node_at(v.global_position)
		var before: int = int(v.get_meta(&"creep_uid", -1))
		v.set_meta(&"creep_uid", inside)
		if before != 0 or inside == 0:
			continue   # first sighting (-1), still on creep, or still off it
		if String(_bramble_used.get(inside, "")) == wave_key:
			continue
		_bramble_used[inside] = wave_key
		v.apply_stun(stun)
		Fx.damage_number(get_tree(), v.global_position + Vector3.UP * 0.9, 0.0, Color(0.6, 0.95, 0.45), "Entangled!")
