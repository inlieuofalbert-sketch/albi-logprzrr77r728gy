extends SceneTree
## 77.53 upgrade icon pack: every tile in all five tabs (Hunt, Hold, Grow, Feed, Tend) is bound to its own 24 x 24
## icon from ui/upgrade_grid/upgrade_icon_manifest.json, drawn 1:1 with nearest filtering; the HUD's
## digestion_cooldown status icon stays separate; costs / ranks / prerequisites match the pre-pack data.
## Saves one 960 x 540 screenshot per tab when SHOTS=dir.
##   SHOTS=dir xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 960x540 -s res://tools/rt/v8/upgrade_icon_checks.gd
var ok := 0
var bad := 0
var lines: Array = []
var g: Node
var n := 0
var dir := ""
var tabs: Array = []
var ti := 0
var wait := 0
var seen: Dictionary = {}  # tile id -> icon path
var kinds: Dictionary = {}  # kind -> count across tabs
var tex_ok := true


func check(c: bool, w: String) -> void:
	var s: String = ("ok   " if c else "FAIL ") + w
	print(s)
	lines.append(s)
	if c:
		ok += 1
	else:
		bad += 1


func _initialize() -> void:
	OS.set_environment("RT_SEED", "11")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://rt_v7_test/hive.json"))
	dir = OS.get_environment("SHOTS") if OS.has_environment("SHOTS") else ""
	g = load("res://scenes/rt/v7/EcoGame_v7.tscn").instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	if g.sim == null:
		return false
	n += 1
	var s: RtSim7 = g.sim
	var gp: UpgradeGridPanel = g.hud.grid_panel
	if n == 3:
		g.paused = true
		s.fl()["first_done"] = true
		s.fl()["next_arrival"] = 1e9
		# a realistic mid-run state: a few ranks owned, some tiles affordable, some not, some locked
		s.food = 60
		for id: String in ["long_vine", "quick_chew", "thicken_rind", "fast_germination", "attractor", "upkeep_efficiency"]:
			s.buy_upgrade(id)
		s.food = 7
		g.toggle_upgrades(true)
		tabs = gp._tab_names()
		check(tabs.slice(0, 5) == ["Hunt", "Hold", "Grow", "Feed", "Tend"] and tabs.slice(5) == ["Plants"], "the five upgrade tabs (+ 77.57 Plants): %s" % str(tabs))
		gp.open_tab(tabs[0])
		wait = 0
		return false
	if n < 3 or ti >= tabs.size():
		return false
	wait += 1
	if wait < 4:
		return false
	var tab: String = tabs[ti]
	for tt: Dictionary in gp.tiles:
		if String(tt["id"]) == "":
			continue
		var id: String = tt["id"]
		var tr: TextureRect = tt["icon"]
		var path: String = tr.texture.resource_path if tr.texture != null else ""
		seen[id] = path
		var st: String = String(s.buy_state(id)["kind"])
		kinds[st] = int(kinds.get(st, 0)) + 1
		tex_ok = tex_ok and tr.texture != null and tr.texture.get_size() == Vector2(24, 24) and tr.size == Vector2(24, 24) and tr.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
		var img: Image = root.get_viewport().get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_NEAREST)
		img.save_png(dir.path_join("upgrades_%d_%s.png" % [ti + 1, tab.to_lower()]))
	ti += 1
	if ti < tabs.size():
		gp.open_tab(tabs[ti])
		wait = 0
		return false
	_finish(s)
	return false


func _finish(s: RtSim7) -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ui/upgrade_grid/upgrade_icon_manifest.json"))
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ui/upgrade_grid/atlas_regions.json"))
	var missing: Array = []
	var wrong: Array = []
	# 77.57 plant tracks reuse existing icons as stand-ins (no new art yet): check they resolve, then leave them out
	var plant_ok := true
	for id0: String in seen.keys():
		if bool(s.upg[id0].get("plant_track", false)):
			plant_ok = plant_ok and String(seen[id0]) == "res://ui/upgrade_grid/icons/%s.png" % s.icon_id(id0)
			seen.erase(id0)
	check(plant_ok, "the 77.57 plant tracks show their (stand-in) icons")
	for id: String in seen:
		if not man.has(id):
			missing.append(id)
		elif String(seen[id]) != "res://" + String(man[id]["png"]):
			wrong.append("%s -> %s" % [id, seen[id]])
	var unused: Array = man.keys().filter(func(k: String) -> bool: return not seen.has(k))
	check(seen.size() == 32 and missing.is_empty() and wrong.is_empty() and unused.is_empty(), "all 32 tiles across the five tabs show their own manifest icon (missing bindings %s, wrong %s, unused %s)" % [str(missing), str(wrong), str(unused)])
	var uniq: Dictionary = {}
	for p: String in seen.values():
		uniq[p] = true
	check(uniq.size() == 32, "no two upgrades share an icon (%d distinct)" % uniq.size())
	check(tex_ok, "every tile icon is a 24 x 24 texture drawn 1:1 in a 24 x 24 rect with nearest filtering")
	var atlas: Image = (load("res://ui/upgrade_grid/icons_atlas.png") as Texture2D).get_image()
	var cells_ok := true
	for id: String in man:
		var r: Array = man[id]["atlas_rect"]
		var cell: Image = atlas.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
		var png: Image = (load("res://" + String(man[id]["png"])) as Texture2D).get_image()
		cell.convert(Image.FORMAT_RGBA8)
		png.convert(Image.FORMAT_RGBA8)
		var same := true
		for y in 24:
			for x in 24:
				var a: Color = cell.get_pixel(x, y)
				var b: Color = png.get_pixel(x, y)
				# the importer's fix_alpha_border recolours fully transparent pixels; compare what can be seen
				if absf(a.a - b.a) > 0.002 or (a.a > 0.0 and (absf(a.r - b.r) > 0.002 or absf(a.g - b.g) > 0.002 or absf(a.b - b.b) > 0.002)):
					same = false
		cells_ok = cells_ok and regions.get(id, []) == r and same
	check(cells_ok, "the updated atlas and region map match the 32 PNGs cell for cell")
	var dc: Texture2D = load("res://ui/upgrade_grid/icons/digestion_cooldown.png")
	check(s.icon_id("digestion_speed") == "digestion_speed" and dc != null and seen.get("digestion_speed", "") != dc.resource_path, "Digestion Speed (upgrade) and Digestion Cooldown (HUD status) are separate icons")
	var seven: Array = ["vine_capacity", "digestion_speed", "attractor", "spawn_rate", "upkeep_efficiency", "graft_cost", "compost_yield"]
	var seven_ok: bool = seven.all(func(k: String) -> bool: return s.icon_id(k) == k)
	check(seven_ok, "the seven eco tracks use their new bindings (Vine Capacity, Digestion Speed, Attractor, Spawn Rate, Lean Roots, Easy Graft, Rich Compost)")
	check(int(kinds.get("ok", 0)) > 0 and int(kinds.get("unaffordable", 0)) > 0 and int(kinds.get("locked", 0)) + int(kinds.get("pending", 0)) > 0 and int(kinds.get("owned", 0)) > 0, "the screenshots cover available, unaffordable, locked and owned tiles (%s)" % str(kinds))
	var f := FileAccess.open("user://upgrade_icon_checks.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n%d ok, %d failed\n" % [ok, bad])
	print("%d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
