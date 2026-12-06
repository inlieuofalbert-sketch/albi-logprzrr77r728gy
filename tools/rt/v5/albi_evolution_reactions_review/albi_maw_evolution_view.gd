extends "res://tools/rt/v5/wide_maw_evolve_review/wide_maw_evolve_view.gd"

const ALBI := preload("res://art/albi_sprout_reactions_v1/albi_sprout_reaction_visual.gd")
const GROWTH_SECONDS := 1.60


func phase_label() -> String:
	var phase := super.phase_label()
	if phase == "WIDE MAW":
		phase = "READY"
	elif phase == "WIDE MAW OPENS":
		phase = "WINDUP"
	return "WIDE MAW  %s" % phase


func _draw_heart(f: Dictionary) -> void:
	if legacy_view or f["garden"]:
		super._draw_heart(f)
		return
	var base: Texture2D = _heart_sprite(f)["tex"]
	var growth := (cue_time - EVOLVE_AT) / GROWTH_SECONDS
	var hit_age := cue_time - ATTACK_AT - float(META.data["contact_frame"]) / FPS
	ALBI.draw_evolution(self, base, P(f["heart"]), S, -1.0, growth, hit_age, cue_time)
