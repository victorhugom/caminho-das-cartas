class_name CardView
extends RefCounted
## Factory of the face-up card widget shared by the draw ritual, the build selection and the replace grid (one look, one
## place: CardWidget). Kept as the stable entry point other code and tests already call.

const SIZE := CardWidget.SIZE
const GOLD := UiTokens.GOLD
const TEXT := UiTokens.PAPER


## `click` = what a left click does (empty Callable = not clickable and the mouse passes through).
static func build(id: StringName, click := Callable()) -> CardWidget:
	var card := CardWidget.new()
	card.bind(AbilityTuning.get_def(id))
	if click.is_valid():
		card.mouse_filter = Control.MOUSE_FILTER_STOP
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


## Panel style kept for the screens that frame cards (deck screen).
static func box(fill: Color, border: Color, width := 2) -> StyleBoxFlat:
	return UiTokens.box(fill, border, width)


static func set_glow(card: Control, on: bool) -> void:
	var widget := card as CardWidget
	if widget != null:
		widget.set_selected(on)
