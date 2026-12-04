extends SceneTree
## 1x clip: a rat walks a fixed lane behind Albi (hidden, outlined, emerging) while a graft is aimed.
## Run with Godot's movie maker so every frame advances exactly 1/30 s of game time:
##   RT_SEED=3 godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 30 -s res://tools/rt/clip_rat_behind_albi.gd
## Prints per-frame visibility of the rat (fraction of its opaque pixels not covered by Albi or a plant).
var s: Node
var n := 0
var rat: Dictionary
var vis_log: Array = []
const FRAMES := 390

func _initialize() -> void:
	s = load("res://scenes/rt/RtGame.tscn").instantiate(); root.add_child(s)

func _process(_d: float) -> bool:
	n += 1
	var g = s.sim
	var h: Vector2 = g.fl().heart
	if n == 1:
		g.fl().calm_left = 99999.0  # no wave: only the test rat is on the floor
		g.plant("spitter", h + Vector2(-190, 40))
		for i in 30 * 8: g.step(1.0 / 30.0)
		g.food = 12.0
		rat = g.spawn_at("rat", h + Vector2(-330, -66))
		rat.hp = 40.0; rat.max_hp = 40.0
		rat.path_to = h + Vector2(340, -66)
		s.selected = g.fl().plants[0].id
		s.mode = "graft"
		s.fx.clear(); g.events.clear()
	if n >= 2:
		var u := clampf(float(n) / FRAMES, 0.0, 1.0)
		s.mouse = h + Vector2(-120 + 240 * u, -262)  # aiming slides along the rear edge of the creep
		if g.fl().enemies.has(rat):
			vis_log.append(_visible_fraction())
	if n == FRAMES:
		var hidden := []
		for i in vis_log.size():
			if vis_log[i] <= 0.0: hidden.append(i)
		print("frames=", vis_log.size(), " min_visible=", snappedf(vis_log.min(), 0.001), " fully_hidden_frames=", hidden.size(),
			" first_hidden_frame=", hidden[0] if hidden.size() > 0 else -1, " last_hidden_frame=", hidden[-1] if hidden.size() > 0 else -1,
			" visible_at_end=", snappedf(vis_log[-1], 0.01), " rat_alive=", g.fl().enemies.has(rat), " rat_hp=", rat.hp, " mode=", s.mode, " legal_aim='", g.why_not_spot(g.fl(), s.mouse, s.selected), "'")
		var f := FileAccess.open("/tmp/rt/clip_visibility.json", FileAccess.WRITE); f.store_string(JSON.stringify(vis_log)); f.close()
		quit()
	return false

## Fraction of the rat's opaque texels that are NOT covered by an opaque texel of any occluder in front of it.
func _visible_fraction() -> float:
	var es: Dictionary = s._enemy_sprite(rat)
	var rimg: Image = es.tex.get_image()
	var occs: Array = []
	for pr in s.occlusion_pairs():
		for v in pr.vermin:
			if v.id == rat.id:
				occs.append(pr.occ)
	var total := 0
	var shown := 0
	var src: Rect2 = es.src
	for ty in range(int(src.position.y), int(src.end.y)):
		for tx in range(int(src.position.x), int(src.end.x)):
			if rimg.get_pixel(tx, ty).a < 0.5: continue
			total += 1
			var local: Vector2 = es.rect.position + (Vector2(tx, ty) + Vector2(0.5, 0.5) - src.position) / src.size * es.rect.size
			var scr: Vector2 = es.xf * local
			var covered := false
			for o in occs:
				var lp: Vector2 = o.xf.affine_inverse() * scr
				if not o.rect.has_point(lp): continue
				var uv: Vector2 = (lp - o.rect.position) / o.rect.size
				var oi: Image = o.tex.get_image()
				if oi.get_pixel(clampi(int(uv.x * oi.get_width()), 0, oi.get_width() - 1), clampi(int(uv.y * oi.get_height()), 0, oi.get_height() - 1)).a >= 0.5:
					covered = true; break
			if not covered: shown += 1
	return float(shown) / maxf(1.0, total)
