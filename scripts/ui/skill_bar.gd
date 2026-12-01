extends CanvasLayer
## The hotbar F1–F9 (bottom-centre), in the concept art's wood + brass style.
##   F1–F6: the plants you can plant (Planting): plant art, Biomass cost, greyed
##          when you can't afford it, gold outline while it's in your hand.
##   F7–F9: Will's spells (WillSkills): icon, cooldown shade + seconds.
## Number keys 1–9 do the same. Click a slot = press its key.

## Hotbar art (hotbar_2x.png is 1120×205; slot squares measured on it).
const ART_SIZE := Vector2(1120, 205)
const SLOT_X: PackedFloat32Array = [87, 197, 308, 418, 527, 639, 748, 860, 968]
const SLOT_Y: float = 63.0
const SLOT_W: float = 86.0
const DISPLAY_WIDTH: float = 930.0
const BOTTOM_MARGIN: float = 6.0
## Spell icons cut from the concept's hotbar (by the slot they had there).
const SPELL_ICONS: Dictionary = {"mend": "skill_f5", "root_lash": "skill_f2", "sunflash": "skill_f7"}

@export var skills_path: NodePath

var _skills: WillSkills
var _slots: Array[Dictionary] = []   # {kind, index, button, icon, shade, cd_label, cost_label, armed}


func _ready() -> void:
	layer = 9
	_skills = get_node_or_null(skills_path) as WillSkills
	_build_ui.call_deferred()   # after Planting is in the tree


func _process(_delta: float) -> void:
	var planting: Planting = Planting.instance
	for s: Dictionary in _slots:
		var icon := s["icon"] as TextureRect
		var shade := s["shade"] as ColorRect
		var cd_label := s["cd_label"] as Label
		var armed := s["armed"] as Panel
		if String(s["kind"]) == "seed":
			if planting == null:
				continue
			var i: int = int(s["index"])
			var reason: String = planting.seed_reason(i)
			var locked: bool = planting.seed_locked(i)
			# Locked: only the art goes dark (self_modulate), so the "?" on top stays readable.
			icon.self_modulate = Color(0.08, 0.08, 0.08) if locked else Color.WHITE
			icon.modulate = Color.WHITE if locked or reason == "" else Color(0.4, 0.4, 0.4)
			shade.visible = false
			cd_label.text = "?" if locked else ""
			armed.visible = planting.selected_seed() == i
			var c: Vector2i = planting.seed_cost(i)
			(s["cost_label"] as Label).text = "" if locked else str(c.x)
			var tip: String = ("F%d  ???\nA seed you haven't found yet. Seeds turn up after some surges." % (i + 1)) if locked \
				else "F%d  %s\n%s\nCost: %d Biomass%s" % [i + 1, planting.seed_name(i), planting.seed_description(i),
				c.x, (" · %d Nature" % c.y) if c.y > 0 else ""]
			if reason != "" and not locked:
				tip += "\n\n" + reason
			(s["button"] as Control).tooltip_text = tip
		elif _skills != null:
			var skill: SkillData = _skills.book.skills[int(s["index"])]
			var reason: String = _skills.ready_reason(skill)
			var cd: float = _skills.cooldown_left(skill)
			var frac: float = clampf(cd / maxf(0.01, skill.cooldown_sec), 0.0, 1.0)
			shade.visible = frac > 0.0
			shade.anchor_top = 1.0 - frac
			cd_label.text = ("%.0f" % ceilf(cd)) if cd > 0.0 else ""
			icon.modulate = Color.WHITE if reason == "" else Color(0.45, 0.45, 0.45)
			armed.visible = _skills.armed_index == int(s["index"])
			var cost: String = ("%d Nature" % skill.energy_cost) if skill.energy_cost > 0 else ("%d SP" % skill.sp_cost)
			var tip: String = "F%d  %s\n%s\nCost: %s · Cooldown %.1f s · Range %.0f m" % [
				skill.hotkey, skill.display_name, skill.description, cost, skill.cooldown_sec, skill.cast_range]
			if reason != "":
				tip += "\n\n" + reason
			(s["button"] as Control).tooltip_text = tip


func _press(kind: String, index: int) -> void:
	if kind == "seed":
		if Planting.instance != null:
			Planting.instance.select(index)
	elif _skills != null:
		_skills.activate(index)


func _build_ui() -> void:
	var root: Control = HudKit.root(self)
	var k: float = DISPLAY_WIDTH / ART_SIZE.x
	var size: Vector2 = ART_SIZE * k
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -size.x * 0.5
	bar.offset_right = size.x * 0.5
	bar.offset_top = -size.y - BOTTOM_MARGIN
	bar.offset_bottom = -BOTTOM_MARGIN
	HudKit.frame(bar, "hotbar_2x", Vector2.ZERO, size)

	for slot: int in 9:
		var kind: String = ""
		var index: int = -1
		var tex: Texture2D = null
		if Planting.instance != null and slot < Planting.instance.seed_count():
			kind = "seed"
			index = slot
			tex = Planting.instance.seed_icon(slot)
		elif _skills != null and _skills.index_for_hotkey(slot + 1) >= 0:
			kind = "spell"
			index = _skills.index_for_hotkey(slot + 1)
			tex = HudKit.icon(String(SPELL_ICONS.get(_skills.book.skills[index].id, "skill_f%d" % (slot + 1))))
		var pos := Vector2(SLOT_X[slot], SLOT_Y) * k
		var w: float = SLOT_W * k

		var key := HudKit.label("F%d" % (slot + 1), 23)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.position = Vector2(pos.x, 22.0 * k)
		key.size = Vector2(w, 38.0 * k)
		bar.add_child(key)
		if kind == "":
			continue

		var button := Button.new()
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.position = pos
		button.size = Vector2(w, w)
		button.pressed.connect(_press.bind(kind, index))
		var empty := StyleBoxEmpty.new()
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, empty)
		bar.add_child(button)

		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if kind == "seed":
			# Plant art is crisp pixel art: keep its shape, centred in the slot.
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		else:
			icon.stretch_mode = TextureRect.STRETCH_SCALE
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 4
		icon.offset_top = 4
		icon.offset_right = -4
		icon.offset_bottom = -4 if kind == "spell" else -14

		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.6)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.visible = false

		var cd_label := HudKit.label("", 26)
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.add_child(cd_label)
		cd_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		# Seeds: Biomass cost along the bottom of the slot.
		var cost_label := HudKit.label("", 15, Color(0.75, 1.0, 0.55))
		cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cost_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		button.add_child(cost_label)
		cost_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cost_label.offset_right = -4
		cost_label.offset_bottom = 0

		var armed := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Color(1.0, 0.85, 0.35)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(4)
		armed.add_theme_stylebox_override("panel", sb)
		armed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(armed)
		armed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		armed.visible = false

		_slots.append({"kind": kind, "index": index, "button": button, "icon": icon, "shade": shade,
			"cd_label": cd_label, "cost_label": cost_label, "armed": armed})
