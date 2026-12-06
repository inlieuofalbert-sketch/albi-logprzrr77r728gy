extends SceneTree
## Dumps every upgrade track of the active build (RtSim7) with per-rank effect text, costs and prerequisites,
## for the balance sheet. Output: docs/rt/v7/upgrades_dump.json
func _initialize() -> void:
	var s := RtSim7.new({}, 1)
	var out: Array = []
	for tab: String in s.tabs():
		for n: Dictionary in s.grid[tab]:
			var id: String = n["id"]
			var u: Dictionary = s.upg[id]
			var fx: Array = []
			for r in int(u["max"]) + 1:
				fx.append(s.effect_text(id, r) if bool(u["live"]) else "")
			out.append({"tab": tab, "id": id, "label": n["label"], "requires": n["requires"], "live": u["live"], "max": u["max"], "costs": u["costs"], "values": u["values"], "fx": fx, "why": u.get("why", ""), "icon": s.icon_id(id), "src": "data/rt_upgrades_v7.json" if s.upg7["tracks"].has(id) or s.upg7["extend"].has(id) else "data/rt_upgrades_v1.json"})
	var f := FileAccess.open("res://docs/rt/v7/upgrades_dump.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	quit()
