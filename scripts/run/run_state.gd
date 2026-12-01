class_name RunState
extends Node
## One run of Albie Must Eat (Locked Decision 24): no game-over screen.
## When Albie dies there's a short regrow moment ("Germination attempt #N."),
## then a fresh run from the start. The attempt counter is saved in
## user://albie_runs.json, so it carries over between sessions.
## Lives under the scene tree root (not the level scene), so it survives the
## reload. Created by the player script in Albie mode (RunState.ensure).

const SAVE_PATH := "user://albie_runs.json"
const FADE_IN: float = 0.8
const HOLD: float = 2.2
const FADE_OUT: float = 0.9

static var _instance: RunState = null

var attempt: int = 0
var run_time: float = 0.0   # seconds played this run (pauses don't count)
var _regrowing: bool = false
var _layer: CanvasLayer
var _shade: ColorRect
var _title: Label
var _line: Label


## Makes sure the run tracker exists (first call of the session starts attempt N).
static func ensure(tree: SceneTree) -> void:
	if _instance != null and is_instance_valid(_instance):
		return
	var rs := RunState.new()
	rs.name = "RunState"
	_instance = rs
	tree.root.add_child.call_deferred(rs)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps running while the regrow moment pauses the game
	attempt = _load_attempts() + 1
	_save_attempts()
	_build_overlay()
	_announce_later()


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


## Seconds played in the current run (0 if there's no run tracker).
static func elapsed() -> float:
	return _instance.run_time if _instance != null and is_instance_valid(_instance) else 0.0


## "m:ss" for the current run time.
static func clock_text() -> String:
	var t: int = int(elapsed())
	return "%d:%02d" % [floori(t / 60.0), t % 60]


## This run's attempt number (0 if there's no run tracker).
static func attempt_number() -> int:
	return _instance.attempt if _instance != null and is_instance_valid(_instance) else 0


func _process(delta: float) -> void:
	if _regrowing or get_tree().paused or not Scope.on("albie"):
		return
	run_time += delta
	# Albie's life is the Heart's. Hearts register once the level is up.
	if GardenNetwork.get_heart_uids().is_empty():
		return
	if GardenNetwork.get_living_heart_count() == 0:
		_regrow()


# ---------------------------------------------------------------------------
# The regrow moment
# ---------------------------------------------------------------------------

func _regrow() -> void:
	_regrowing = true
	get_tree().paused = true
	attempt += 1
	_save_attempts()
	_title.text = "Albie withers."
	_line.text = "Germination attempt #%d." % attempt
	_layer.visible = true
	_shade.modulate.a = 0.0
	var t: Tween = create_tween()
	t.tween_property(_shade, "modulate:a", 1.0, FADE_IN)
	await t.finished
	await get_tree().create_timer(HOLD).timeout

	# Fresh run: drop the level, reset the run's data, load the level again.
	var path: String = get_tree().current_scene.scene_file_path
	get_tree().unload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame
	_reset_run_data()
	get_tree().paused = false
	run_time = 0.0
	get_tree().change_scene_to_file(path)
	await get_tree().create_timer(0.3).timeout
	var out: Tween = create_tween()
	out.tween_property(_shade, "modulate:a", 0.0, FADE_OUT)
	await out.finished
	_layer.visible = false
	_regrowing = false
	_announce_later()


## Everything that belongs to one run goes back to its starting state.
## (Autoloads outlive the level scene, so they reset by hand.)
func _reset_run_data() -> void:
	GardenNetwork.reset_run()
	PlantLab.reset_run()
	PlayerProgress.reset_run()
	Mutations.reset()
	RunSeeds.reset()
	UIState.menus_open = 0
	UIState.dialogue_open = false
	UIState.cutscene_playing = false
	UIState.encounter_active = false
	UIState.placing_unit = false
	UIState.targeting_skill = false
	GardenEditMode.active = false


## The System notes the attempt once the new level's HUD is listening.
func _announce_later() -> void:
	await get_tree().create_timer(0.8).timeout
	GardenNetwork.log_event("Germination attempt #%d." % attempt, Color(0.75, 0.95, 0.7))


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	_layer.visible = false
	add_child(_layer)
	_shade = ColorRect.new()
	_shade.color = Color(0.03, 0.05, 0.03, 0.94)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_shade)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	_shade.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = HudKit.label("", 54, Color(0.85, 0.55, 0.6))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_line = HudKit.label("", 34, Color(0.75, 0.95, 0.7))
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_line)


# ---------------------------------------------------------------------------
# Attempt counter (persists between sessions)
# ---------------------------------------------------------------------------

func _load_attempts() -> int:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return 0
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return int((parsed as Dictionary).get("attempts", 0))
	return 0


func _save_attempts() -> void:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("RunState: can't write %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify({"attempts": attempt}))
