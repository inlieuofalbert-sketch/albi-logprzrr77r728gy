extends SceneTree
## Writes the reusable botanical UI v1 theme resource (styleboxes + colours; the font is set at runtime).
##   godot --headless --path . -s res://tools/rt/integration/save_botanical_theme.gd
func _initialize() -> void:
	var err: int = ResourceSaver.save(BotanicalHud.make_theme(), BotanicalHud.THEME_PATH)
	print("saved ", BotanicalHud.THEME_PATH, " err=", err)
	quit()
