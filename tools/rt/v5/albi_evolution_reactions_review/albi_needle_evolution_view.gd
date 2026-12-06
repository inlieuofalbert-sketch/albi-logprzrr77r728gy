extends "res://tools/rt/v5/needle_cactus_evolve_review/needle_cactus_evolve_view.gd"

const ALBI := preload("res://art/albi_sprout_reactions_v1/albi_sprout_reaction_visual.gd")


func phase_label() -> String:
	var phase := super.phase_label()
	return "NEEDLE CACTUS  %s" % ("READY" if phase == "NEEDLE CACTUS" else phase)


func _draw_heart(f: Dictionary) -> void:
	if legacy_view or f["garden"]:
		super._draw_heart(f)
		return
	var base: Texture2D = _heart_sprite(f)["tex"]
	var growth := (cue_time - EVOLVE_AT) / EVOLVE_DURATION
	var hit_age := cue_time - RELEASE - FLIGHT
	ALBI.draw_evolution(self, base, P(f["heart"]), S, -1.0, growth, hit_age, cue_time)
