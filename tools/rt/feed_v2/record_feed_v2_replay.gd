extends SceneTree
## Records the feed runtime v2 replay with Godot's movie maker (fixed 60 fps => exact ticks).
##   FEEDV2_SEQ="1:rat:corpse,2:roach:corpse,9:rat:live" CLOSE=1 FRAMES=1200 godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 60 -s res://tools/rt/feed_v2/record_feed_v2_replay.gd
var s: Node
var n := 0
func _initialize() -> void:
	s = load("res://scenes/rt/feed_v2/FeedV2Replay.tscn").instantiate(); root.add_child(s)
func _process(_d: float) -> bool:
	n += 1
	if n == 1 and OS.get_environment("CLOSE") == "1":
		s.closeup = true; s._apply_view()
	if n >= int(OS.get_environment("FRAMES")) or (s.done and s.auto_queue.is_empty() and n > 30 and s.get_meta("end", 0) == 0 and _hold_end()):
		quit()
	return false
var _end_wait := 0
func _hold_end() -> bool:
	_end_wait += 1
	return _end_wait > 45
