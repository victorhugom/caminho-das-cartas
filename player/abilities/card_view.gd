class_name CardView
extends RefCounted
## The face-up card widget shared by the draw ritual and the build selection (one look, one place).

const SIZE := Vector2(84, 118)
const PANEL := Color(0.07, 0.07, 0.16, 0.96)
const BORDER := Color(0.45, 0.38, 0.85)
const GOLD := Color(1.0, 0.85, 0.45)
const TEXT := Color(0.92, 0.9, 1.0)


## `click` = what a left click does (empty Callable = not clickable and the mouse passes through).
static func build(id: StringName, click := Callable()) -> Control:
	var def := AbilityTuning.get_def(id)
	var card := Control.new()
	card.size = SIZE
	card.pivot_offset = SIZE / 2.0
	card.mouse_filter = Control.MOUSE_FILTER_STOP if click.is_valid() else Control.MOUSE_FILTER_IGNORE
	var panel := Panel.new()
	panel.name = "Face"
	panel.size = SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", box(Color(0, 0, 0, 0), BORDER, 2))
	card.add_child(panel)
	# the ORIGINAL art of the legacy Card: element background + its shoot / hp icon (no drawn replacement)
	var bg := TextureRect.new()
	bg.name = "Art"
	bg.texture = def.card_art
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = def.card_icon
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = Vector2(40, 40)
	icon.position = Vector2(SIZE.x / 2.0 - 20.0, 34)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(icon)
	var lines := [
		[def.display_name, 12, 70],
		[kind_caption(def), 10, 84],
		["poder" if def.kind == AbilityDef.Kind.UNLOCK else "%d MP" % roundi(def.mana_cost), 11, 96],
	]
	for line: Array in lines:
		var label := Label.new()
		label.text = line[0]
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", line[1])
		label.add_theme_color_override("font_color", TEXT)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		label.add_theme_constant_override("outline_size", 4)
		label.position = Vector2(0, line[2])
		label.size = Vector2(SIZE.x, 18)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(label)
	card.move_child(panel, -1)  # the frame (and the selection glow) draws over the art
	if click.is_valid():
		card.gui_input.connect(
			func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					click.call()
		)
	return card


## Short caption telling HOW the card is used: shots are selected, abilities act.
static func kind_caption(def: AbilityDef) -> String:
	match def.kind:
		AbilityDef.Kind.SHOT:
			return "tiro · seleciona"
		AbilityDef.Kind.INSTANT:
			return "habilidade · ativa"
		AbilityDef.Kind.UNLOCK:
			return "desbloqueio · única"
		_:
			return "habilidade · mira"


static func set_glow(card: Control, on: bool) -> void:
	var face := card.get_node_or_null("Face") as Panel
	if face:
		face.add_theme_stylebox_override("panel", box(Color(0, 0, 0, 0), GOLD if on else BORDER, 3 if on else 2))
	card.scale = Vector2.ONE * (1.1 if on else 1.0)


static func box(fill: Color, border: Color, width := 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(5)
	return style
