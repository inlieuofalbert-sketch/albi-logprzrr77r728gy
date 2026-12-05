extends SceneTree
## 1x recording of the isolated feed-runtime-v2 test during ordinary waves (unchanged rules).
##   RT_SEED=9 START=44 FRAMES=960 godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 60 -s res://tools/rt/feed_v2/record_feed_v2_wave.gd
## The run is played headlessly to START seconds first (same fixed 60 Hz steps); no player input.
## Prints the feed runtime log for the recorded window (holds, bites, payments, chains).
var s: Node
var n := 0
var start := 0.0
var t0_tick := 0

func _initialize() -> void:
	s = load("res://scenes/rt/feed_v2/FeedV2Test.tscn").instantiate(); root.add_child(s)

func _process(_d: float) -> bool:
	n += 1
	var g = s.sim
	if n == 1:
		start = float(OS.get_environment("START"))
		while g.t < start - 0.0001:
			g.step(1.0 / 60.0); s.bridge.update(g); g.events.clear()
		t0_tick = s.bridge.rt.ticks
	if n == int(OS.get_environment("FRAMES")):
		var ev: Array = s.bridge.rt.log.filter(func(x): return x["tick"] >= t0_tick).map(func(x): return "%s@%.2f" % [x["what"], start + (x["tick"] - t0_tick) / 60.0])
		print("window %.1f-%.1f s, seed %s: food %s, albi hp %s" % [start, g.t, OS.get_environment("RT_SEED"), g.food, g.albi.hp])
		print("feed log: ", " ".join(ev))
		print("species: ", s.bridge.log.filter(func(x): return x["what"] == "start" and x["t"] >= start).map(func(x): return x["body"]))
		quit()
	return false
