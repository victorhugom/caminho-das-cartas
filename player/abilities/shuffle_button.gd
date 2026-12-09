class_name ShuffleButton
extends Button
## The "Embaralhar" control of the tarot draw (Sprint 07): ONE component with two states.
##   enabled  : title, heart icon + "-N" (the life cost) and "Revela outras 3"
##   disabled : same footprint, muted, a red X over the heart, the life left and "precisa de 2+"
## Costs are not decided here: the caller passes the cost (RunCardState.SHUFFLE_HP_COST) and the current life.

const SIZE := Vector2(140, 96)

var cost := 1
var life := 0
var busy := false

var _title: Label
var _icon: TextureRect
var _cost_label: Label
var _note: Label
var _cross: Cross


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_NONE
	_title = _line("Title", Vector2(0, 10), 22)
	_icon = TextureRect.new()
	_icon.name = "Heart"
	_icon.texture = UiTokens.icon("vitalidade", 24)
	_icon.position = Vector2(34, 38)
	_icon.size = Vector2(24, 24)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_cost_label = _line("Cost", Vector2(66, 38), 24)
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cost_label.size.x = 60
	_note = _line("Note", Vector2(0, 68), 22)
	_cross = Cross.new()
	_cross.size = SIZE
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cross)
	refresh(0, false)


## Updates the state: `current_life` is the player's life now, `is_busy` = an animation is running.
func refresh(current_life: int, is_busy: bool) -> void:
	life = current_life
	busy = is_busy
	var allowed := can_shuffle()
	disabled = not allowed
	_title.text = "Embaralhar"
	if allowed:
		_cost_label.text = "-%d" % cost
		_note.text = "Revela outras 3"
		_note.add_theme_color_override("font_color", UiTokens.MUTED)
		_icon.modulate = Color.WHITE
		_cost_label.add_theme_color_override("font_color", UiTokens.PAPER)
		tooltip_text = ""
	else:
		_cost_label.text = "%d vida" % current_life
		_note.text = "precisa de %d+" % (cost + 1)
		_note.add_theme_color_override("font_color", UiTokens.DANGER)
		_icon.modulate = Color(0.5, 0.5, 0.55)
		_cost_label.add_theme_color_override("font_color", UiTokens.DANGER)
		tooltip_text = "Bloqueado: resta %d de vida" % current_life
	_cross.visible = not allowed and not busy
	_cross.queue_redraw()


## The rule's side of the button: the life must stay above the cost, and nothing may be running.
func can_shuffle() -> bool:
	return not busy and life > cost


func title_text() -> String:
	return _title.text


func note_text() -> String:
	return _note.text


func cost_text() -> String:
	return _cost_label.text


func shows_cross() -> bool:
	return _cross.visible


func _line(node_name: String, at: Vector2, height: float) -> Label:
	var label := UiTokens.label("")
	label.name = node_name
	label.position = at
	label.size = Vector2(SIZE.x, height)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)
	return label


## The red X over the heart: a shape, so "blocked" does not depend on colour.
class Cross:
	extends Control

	func _draw() -> void:
		var c := Vector2(46, 50)
		for width: float in [6.0, 3.0]:
			var color := UiTokens.OUTLINE if width > 3.0 else UiTokens.DANGER
			draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), color, width)
			draw_line(c + Vector2(-9, 9), c + Vector2(9, -9), color, width)
