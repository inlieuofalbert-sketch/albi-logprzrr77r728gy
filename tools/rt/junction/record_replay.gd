extends SceneTree
## Records the standalone replay at 1x with Godot's movie maker (fixed fps => exact game time).
##   godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 60 -s res://tools/rt/junction/record_replay.gd
## Env: CLOSE=1 close-up, PREY="" approved baseline prey (default grip fix), FRAMES total frames.
var s: Node
var n := 0
func _initialize() -> void:
	s = load("res://scenes/rt/junction/JunctionFeedReplay_v1.tscn").instantiate(); root.add_child(s)
func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		if OS.has_environment("PREY"): s.clip.use_prey_variant(OS.get_environment("PREY"))
		if OS.get_environment("CLOSE") == "1": s.closeup = true; s._apply_view()
	if n == 15: s.replay()  # 0.25 s of idle first
	if n >= int(OS.get_environment("FRAMES")): quit()
	return false
