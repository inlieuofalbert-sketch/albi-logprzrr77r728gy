extends "res://scripts/hex/hex_floor_35.gd"
## V3.5 Individual Vermin experiment: the V3.4 board (drawing, HUD, controls) running HexRulesIndividual.
## Temporary art: each creature uses the existing small-pack sprite. Nothing in V2 or V3.4 changes.
## Adds: HP in every creature's name label, a queue badge on each pipe, and faint markers on the hexes
## the queue will release onto next, so emergence is always predictable.


func _ready() -> void:
	super._ready()
	game = HexRulesIndividual.new()
	_restart()
	_refresh()


func _name_of(h: Vector2i) -> String:
	var p: Dictionary = game.pack_at(h)
	if not p.is_empty() and h != game.heart_pos and game.plant_at(h).is_empty():
		return _pack_name(p)
	return super._name_of(h)


func _pack_name(p: Dictionary) -> String:
	return "%s (%d/%d HP)%s" % [String(p["kind"]).capitalize(), int(p.get("hp", 1)), int(p.get("max", 1)),
			" - major wave" if bool(p.get("wave", false)) else ""]


func _instinct(type: String) -> String:
	return {"brute": "bites the creature nearest the pot; ties go to the weakest. Vermin beside it must fight it",
			"spitter": "spits at the weakest creature within 3 hexes; ties go to the one nearest the pot",
			"vat": "splashes acid on every creature beside it, ignores shells, sprays back when bitten"}.get(type, "bites the nearest creature")


func _inspect(h: Vector2i) -> Array[String]:
	var out: Array[String] = super._inspect(h)
	if not game.in_board(h):
		return out
	var p: Dictionary = game.pack_at(h)
	if not p.is_empty():
		var plan: Dictionary = game.plan(p)
		var v: Dictionary = game.data.get("vermin", {}).get(p["kind"], {})
		var body: String = "HP %d / %d. Bite %d. %s\nGoes for %s.\n\n[b]Next:[/b] %s\n\n[b]Worth:[/b] %d nutrition killed, %d swallowed whole, %d %s nutrient." % [
			int(p["hp"]), int(p["max"]), game.pack_damage(p),
			"Shell: 1 less damage from plants." if int(v.get("armor", 0)) > 0 else "No shell.",
			"Albie" if String(v.get("target", "heart")) == "heart" else "plants",
			_plan_text(plan), game.meal_value(p, false), game.meal_value(p, true), game.nutrient_value(p, false), p["kind"]]
		var hits: Array[String] = []
		for step: Dictionary in game.plants_preview():
			for hit: Dictionary in step["hits"]:
				if int(hit["target"]) == int(p["id"]):
					hits.append("%s hits it for %d" % [String(step["type"]).capitalize() if step["type"] != "blank" else "Seedling", int(hit["damage"])])
		body += "\n\n[b]Plants this turn:[/b] %s." % ("nothing reaches it" if hits.is_empty() else ", then ".join(PackedStringArray(hits)))
		if bool(p.get("wave", false)):
			body += "\n[color=#ff8070]Major-wave vermin: barely worth eating.[/color]"
		return [_pack_name(p), body]
	var pipe: Dictionary = game.pipe_at(h)
	if not pipe.is_empty():
		var q: Array = pipe.get("queue", [])
		if not q.is_empty():
			var kinds: Dictionary = {}
			for e: Dictionary in q:
				kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
			var parts: Array[String] = []
			for k: String in kinds:
				parts.append("%d %s" % [int(kinds[k]), k if int(kinds[k]) == 1 else HexRules.plural(k).to_lower()])
			out[1] = "[color=#ffbf60]Waiting in the pipe: %s.[/color] They come out onto the pipe or a free hex beside it, never anywhere else; %d can come out right now.\n\n%s" % [
				", ".join(PackedStringArray(parts)), game.release_preview(pipe).size(), out[1]]
		out[1] += "\n\nSeedlings cannot grow on a pipe."
	return out


func _draw() -> void:
	super._draw()
	if game == null or not game is HexRulesIndividual:
		return
	# queue badges and next-emergence markers
	for pipe: Dictionary in game.pipes:
		var q: Array = pipe.get("queue", [])
		if q.is_empty():
			continue
		var base: Vector2 = _hex_base(pipe["pos"]) + Vector2(34, -64)
		draw_circle(base, 17.0, Color(0.15, 0.1, 0.08, 0.92))
		draw_arc(base, 17.0, 0, TAU, 24, Color(1.0, 0.75, 0.35), 2.5)
		var label: String = "+%d" % q.size()
		draw_string(font, base + Vector2(-13, 7), label, HORIZONTAL_ALIGNMENT_CENTER, 26, 18, Color(1.0, 0.9, 0.7))
		for h: Vector2i in game.release_preview(pipe):
			var c: Vector2 = _hex_base(h)
			draw_arc(c + Vector2(0, -4), 26.0, 0, TAU, 24, Color(1.0, 0.6, 0.3, 0.55), 2.0)
