extends SceneTree
## Engine-rendered screenshots of the sunlight test scene (needs a display; xvfb is fine).
var s: Node
var n := 0
func _initialize() -> void:
	OS.set_environment("RT_SEED", "5")
	s = load("res://scenes/rt/sun_test/SunTest.tscn").instantiate(); root.add_child(s)
func _process(_d: float) -> bool:
	n += 1
	var g: RtSim = s.sim
	if n == 2:
		g.food = 60.0
		var pats: Array = g.cfg["sunlight"]["patches"]["b1f"]
		g.plant("sprout", Vector2(pats[0]["pos"][0], pats[0]["pos"][1]))
		g.plant("sprout", Vector2(pats[2]["pos"][0], pats[2]["pos"][1]))
		g.plant("sprout", g.fl()["heart"] + Vector2(-190, 40))  # in shade
		g.plant("spitter", g.fl()["heart"] + Vector2(190, 60))
	if n == 2 + 60 * 6:
		for c in g.fl()["plants"]:
			if c["species"] == "sprout":
				g.evolve(int(c["id"]))
	if n == 2 + 60 * 14:
		s.selected = int(g.fl()["plants"][2]["id"])  # the shaded sprout: shows "Sunfan: Requires sunlight"
		s._refresh_ui()
	if n == 2 + 60 * 14 + 3:
		root.get_viewport().get_texture().get_image().save_png("/tmp/sun/sun_test_screenshot.png")
		print("food sun %.2f hunt %.2f" % [g.stats["food_sun"], float(g.stats["food_swallowed"]) + float(g.stats["food_digested"])])
		quit()
	return false
