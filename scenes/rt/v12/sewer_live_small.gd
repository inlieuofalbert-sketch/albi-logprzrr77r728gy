extends "res://scenes/rt/v12/sewer_live_mage.gd"
## 77.127 (Will): Albi, plants, ants and vegetation drawn at 50% (data: small_scale.scale). Only the art shrinks:
## positions, ranges, creep and reach stay where they were. Albi shrinks around his root contact, plants and ants
## around their ground point, glowing mushrooms / moss around their foot.

var SS := 1.0


func _glow_plant(n: String, foot: Vector2, with_light: bool) -> void:
	if SS == 1.0 and L.has("small_scale"):
		SS = float(L["small_scale"]["scale"])
	var before_root := get_child_count()
	var before_ys := ys.get_child_count() if ys != null else 0
	var before_glows := glows.size()
	super._glow_plant(n, foot, with_light)
	var news: Array = []
	for i in range(before_root, get_child_count()):
		news.append(get_child(i))
	if ys != null:
		for i2 in range(before_ys, ys.get_child_count()):
			news.append(ys.get_child(i2))
	for nd in news:
		if nd is Node2D and not (nd is PointLight2D):
			(nd as Node2D).position = foot + ((nd as Node2D).position - foot) * SS
			(nd as Node2D).scale *= SS
	if glows.size() > before_glows:
		var g: Dictionary = glows[-1]
		for k: String in ["emit", "halo"]:
			var s = g.get(k)
			if s is Node2D and not news.has(s):
				(s as Node2D).position = foot + ((s as Node2D).position - foot) * SS
				(s as Node2D).scale *= SS
		var l = g.get("light")
		if l is PointLight2D:
			(l as PointLight2D).texture_scale *= SS


func _ready() -> void:
	SS = float(L["small_scale"]["scale"]) if L.has("small_scale") else 0.5
	super._ready()
	albi_holder.scale = Vector2.ONE * SS
	for sd: String in feeders:
		(feeders[sd]["stem"] as Line2D).width *= SS


## Albi's native-art points (vine sockets, prey and mouth anchors) follow his smaller body.
func _nat(v: Array) -> Vector2:
	var so: Array = RVM["shared_origin_native"]
	return albi_holder.position + (albi.offset + Vector2(float(v[0]) - float(so[0]), float(v[1]) - float(so[1]))) * albi_holder.scale.x


func _process(dt: float) -> void:
	super._process(dt)
	var v := Vector2.ONE * SS
	for d: Dictionary in sprouts + defenders:
		var h: Node2D = d["holder"]
		if h.scale != v:
			h.scale = v
	for n: Dictionary in nurseries:
		var p := (n["sprite"] as Node).get_parent() as Node2D
		if p != null and p != ys and p.scale != v:
			p.scale = v
	for a: Dictionary in ants:
		if (a["holder"] as Node2D).scale != v:
			(a["holder"] as Node2D).scale = v
	for w: Dictionary in workers:
		if (w["holder"] as Node2D).scale != v:
			(w["holder"] as Node2D).scale = v
