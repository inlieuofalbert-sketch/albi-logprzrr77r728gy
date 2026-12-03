class_name MusicDirector
extends Node
## Music architecture for decision 102 (AI-assisted experiments first, curated or commissioned later).
## Reads data/music.json. A track plays only if its file exists AND rights.cleared is true, so an
## uncleared experiment can sit in the project without ever reaching a build's speakers.
## play_context("title") picks a cleared track for that context and crossfades to it.

const DATA_PATH: String = "res://data/music.json"
const FADE: float = 1.5

var tracks: Array = []
var players: Array[AudioStreamPlayer] = []
var active: int = 0
var current_id: String = ""
var enabled: bool = true
var skipped: Array[String] = []  # ids left out, with the reason, for the settings screen


func _ready() -> void:
	for i: int in range(2):
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		players.append(p)
	_load()


func _load() -> void:
	tracks.clear()
	skipped.clear()
	if not FileAccess.file_exists(DATA_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (parsed is Dictionary):
		return
	for t: Variant in parsed.get("tracks", []):
		if not (t is Dictionary):
			continue
		var why: String = playable_reason(t)
		if why == "":
			tracks.append(t)
		else:
			skipped.append("%s: %s" % [t.get("id", "?"), why])


## "" if the track may play, otherwise why not.
static func playable_reason(t: Dictionary) -> String:
	var r: Dictionary = t.get("rights", {})
	if not bool(r.get("cleared", false)):
		return "rights not cleared"
	if not bool(r.get("commercial_use", false)):
		return "no commercial-use grant recorded"
	if String(r.get("licence", "")) == "" or String(r.get("source", "")) == "":
		return "licence or source missing"
	if not ResourceLoader.exists(String(t.get("path", ""))):
		return "file missing"
	return ""


func play_context(context: String) -> void:
	if not enabled:
		return
	var pool: Array = tracks.filter(func(t: Dictionary) -> bool: return (t.get("contexts", []) as Array).has(context))
	if pool.is_empty():
		stop()
		return
	var pick: Dictionary = pool[randi() % pool.size()]
	if String(pick["id"]) == current_id:
		return
	current_id = String(pick["id"])
	var stream: AudioStream = load(String(pick["path"]))
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = bool(pick.get("loop", true))
	var old: AudioStreamPlayer = players[active]
	active = 1 - active
	var new: AudioStreamPlayer = players[active]
	new.stream = stream
	new.volume_db = -40.0
	new.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(new, "volume_db", float(pick.get("volume_db", -8.0)), FADE)
	tw.tween_property(old, "volume_db", -80.0, FADE)
	tw.chain().tween_callback(old.stop)


func stop() -> void:
	current_id = ""
	for p: AudioStreamPlayer in players:
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -80.0, FADE)
		tw.tween_callback(p.stop)


func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		stop()
