extends SceneTree
## Checks for the cactus-seedling presentation (77.25 kits) in the integration game.
##   godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 -s res://tools/rt/integration/sprout_checks.gd
var g: Node
var n := 0
var ok := 0
var bad := 0
var pid := -1
var seen_stages: Dictionary = {}
var wake_frames: Array = []
var legacy_after_wake := false
var attacked_while_growing := false

func check(c: bool, w: String) -> void:
	if c:
		ok += 1; print("ok   ", w)
	else:
		bad += 1; print("FAIL ", w)

func _initialize() -> void:
	OS.set_environment("RT_SEED", "3")
	g = load("res://scenes/rt/integration/IntegrationGame_v1.tscn").instantiate()
	root.add_child(g)

func _process(_d: float) -> bool:
	n += 1
	var sim: RtSim = g.sim
	if n == 2:
		for k: String in ["stage1_sleep", "stage2_sleep", "stage3_sleep", "stage4_sleep", "wake"]:
			var t: Texture2D = load(g.SPROUT + k + "/atlas.png")
			check(t != null and t.get_size() == Vector2(640, 168), "%s atlas loads 640x168" % k)
		sim.food = 40.0
		check(sim.plant("spitter", sim.fl()["heart"] + Vector2(-190, 40)) == "", "plant a Spitter")
		pid = int(sim.fl()["plants"][-1]["id"])
	if n > 2 and pid >= 0:
		var c: Dictionary = sim.plant_by_id(sim.fl(), pid)
		var end: Dictionary = sim.plant_ends(c)[0]
		var ps: Dictionary = g._plant_sprite(c, end)
		var path: String = ps["tex"].atlas.resource_path if ps["tex"] is AtlasTexture else ps["tex"].resource_path
		if float(c["grow"]) < 1.0:
			seen_stages[path.get_base_dir().get_file()] = true
			if c["targets"].size() > 0 and int(c["targets"][0]) >= 0:
				attacked_while_growing = true
		elif path.contains("/wake/"):
			wake_frames.append(int(ps["tex"].region.position.x / 80) + int(ps["tex"].region.position.y / 56) * 8)
		elif wake_frames.size() > 0:
			legacy_after_wake = not path.contains("cactus_sprout")
	if n == 60 * 9:
		check(seen_stages.keys().size() == 4, "all four seedling stages shown while growing (%s)" % ", ".join(PackedStringArray(seen_stages.keys())))
		check(not attacked_while_growing, "the simulation never targets with a growing plant (seedlings stay non-attacking)")
		check(wake_frames.size() >= 50 and wake_frames.size() <= 52 and wake_frames[0] == 0 and wake_frames[-1] == 16, "wake plays once, frames 0..16 over ~0.85 s (%d ticks)" % wake_frames.size())
		var mono := true
		for i in range(1, wake_frames.size()):
			if wake_frames[i] < wake_frames[i - 1]:
				mono = false
		check(mono, "wake never loops back")
		check(legacy_after_wake, "after the wake the species sprite takes over")
		print("SPROUT CHECKS: %d ok, %d failed" % [ok, bad])
		quit(1 if bad > 0 else 0)
	return false
