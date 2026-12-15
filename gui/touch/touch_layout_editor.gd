class_name TouchLayoutEditor
extends CanvasLayer
## Visual editor of the touch layout (V02). It opens over the paused game (the game itself is the preview), shows every
## control as a ghost on its current spot, lets the player select one and drag it, and offers size, opacity and
## dead zone sliders plus Save, Cancel and Restore default. Combat input is off while it is open (the tree is paused
## and this layer swallows every pointer event). It edits a COPY of the preferences: nothing changes until Save.
##
## Works with the mouse and with a finger (the engine's emulated mouse), one control at a time.

signal closed(saved: bool)

const GHOST := Color(0.85, 0.8, 1.0)
const WARN := Color(1.0, 0.3, 0.3)

var controls: TouchControls
var working: TouchLayoutPrefs
var selected := ""
var warnings: Array = []  # [id_a, id_b] pairs, refreshed after every change

var _canvas: _Surface
var _panel: OrnatePanel
var _title: Label
var _warn_label: Label
var _scale_slider: HSlider
var _opacity_slider: HSlider
var _move_dead_slider: HSlider
var _aim_dead_slider: HSlider
var _layout := {}
var _dragging := false
var _grab := Vector2.ZERO
var _syncing := false


func _init() -> void:
	name = "TouchLayoutEditor"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


## Opens the editor for `target` (the live controls). The edited copy starts from the saved preferences.
func open(target: TouchControls) -> void:
	controls = target
	working = TouchLayoutPrefs.current().duplicate_prefs()
	selected = ""
	_build_once()
	visible = true
	_refresh()


func is_open() -> bool:
	return visible


func select(id: String) -> void:
	selected = id if TouchLayoutPrefs.IDS.has(id) else ""
	_sync_sliders()
	_canvas.queue_redraw()


## Moves the selected control so its centre is at `view_point` (viewport units); clamped inside the safe area.
func move_selected_to(view_point: Vector2) -> void:
	if selected == "":
		return
	var area: Rect2 = _layout["area"]
	var radius := TouchLayout.radius_of(_layout, selected)
	var centre := TouchLayout.clamp_centre(area, view_point, radius)
	working.set_position_of(selected, (centre - area.position) / area.size)
	_refresh()


## Same, with the position normalised to the safe area (what the file stores).
func move_selected_to_normalized(nx: float, ny: float) -> void:
	if selected != "":
		var area: Rect2 = _layout["area"]
		move_selected_to(area.position + Vector2(nx, ny) * area.size)


func set_selected_scale(value: float) -> void:
	if selected != "":
		working.set_scale_of(selected, value)
		_refresh()


func restore_default() -> void:
	working.reset()
	_refresh()


func save() -> void:
	working.save()
	TouchLayoutPrefs.set_current(working.duplicate_prefs())
	controls.apply_prefs(TouchLayoutPrefs.current())
	_finish(true)


func cancel() -> void:
	controls.apply_prefs(TouchLayoutPrefs.current())  # drop the preview of the unsaved edit
	_finish(false)


## Which control is under `point` (buttons win over the sticks); "" = none.
func control_at(point: Vector2) -> String:
	var order := ["action", "ultimate", "dodge", "interact", "inventory", "aim", "move"]
	for id: String in order:
		if point.distance_to(TouchLayout.center_of(_layout, id)) <= TouchLayout.radius_of(_layout, id):
			return id
	return ""


func layout() -> Dictionary:
	return _layout


func _finish(saved: bool) -> void:
	visible = false
	_dragging = false
	closed.emit(saved)


func _refresh() -> void:
	if controls == null:
		return
	var view := controls.get_viewport().get_visible_rect().size
	_layout = TouchLayout.compute(view, controls._insets, working)
	warnings = TouchLayout.overlaps(_layout)
	controls.layout = _layout  # the live overlay follows the edit (same code path as the real thing)
	controls._canvas.queue_redraw()
	_update_labels()
	if _canvas != null:
		_canvas.queue_redraw()


func _update_labels() -> void:
	if _warn_label == null:
		return
	if warnings.is_empty():
		_warn_label.text = ""
		return
	var pair: Array = warnings[0]
	_warn_label.text = "Atenção: %s se sobrepõe a %s" % [_name_of(pair[0]), _name_of(pair[1])]


func _name_of(id: String) -> String:
	return "à mão de cartas" if id == "hand" else String(TouchLayoutPrefs.LABELS.get(id, id)).to_lower()


func _sync_sliders() -> void:
	_syncing = true
	_title.text = (
		"Toque em um controle e arraste" if selected == "" else "Selecionado: %s" % TouchLayoutPrefs.LABELS[selected]
	)
	_scale_slider.editable = selected != ""
	_scale_slider.value = working.scale_of(selected) if selected != "" else 1.0
	_opacity_slider.value = working.opacity
	_move_dead_slider.value = working.move_dead_zone
	_aim_dead_slider.value = working.aim_dead_zone
	_syncing = false


func _build_once() -> void:
	if _canvas != null:
		return
	_canvas = _Surface.new()
	_canvas.editor = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.theme = UiTokens.theme()  # the ornamental buttons / sliders of the kit
	_canvas.gui_input.connect(_on_gui_input)
	add_child(_canvas)
	_panel = OrnatePanel.new()
	_panel.name = "EditorPanel"
	_panel.kind = UiOrnament.Frame.NEBULA
	_panel.size = Vector2(660.0, 150.0)
	_canvas.add_child(_panel)
	_canvas.resized.connect(_place_panel)
	_title = UiTokens.label("", UiTokens.FONT_BODY, UiTokens.GOLD)
	_title.position = Vector2(20.0, 14.0)
	_title.size = Vector2(620.0, 22.0)
	_panel.add_child(_title)
	_warn_label = UiTokens.label("", 14, UiTokens.DANGER)
	_warn_label.name = "Warning"
	_warn_label.position = Vector2(20.0, 36.0)
	_warn_label.size = Vector2(620.0, 18.0)
	_panel.add_child(_warn_label)
	_scale_slider = _slider("Tamanho", Vector2(20.0, 58.0), TouchLayoutPrefs.SCALE_MIN, TouchLayoutPrefs.SCALE_MAX)
	_opacity_slider = _slider("Opacidade", Vector2(340.0, 58.0), TouchLayoutPrefs.OPACITY_MIN, 1.0)
	_move_dead_slider = _slider(
		"Zona morta mov.", Vector2(20.0, 84.0), TouchLayoutPrefs.MOVE_DEAD_RANGE.x, TouchLayoutPrefs.MOVE_DEAD_RANGE.y
	)
	_aim_dead_slider = _slider(
		"Zona morta mira", Vector2(340.0, 84.0), TouchLayoutPrefs.AIM_DEAD_RANGE.x, TouchLayoutPrefs.AIM_DEAD_RANGE.y
	)
	_scale_slider.value_changed.connect(func(v: float) -> void: _edit(func() -> void: set_selected_scale(v)))
	_opacity_slider.value_changed.connect(func(v: float) -> void: _edit(func() -> void: working.opacity = v))
	_move_dead_slider.value_changed.connect(func(v: float) -> void: _edit(func() -> void: working.move_dead_zone = v))
	_aim_dead_slider.value_changed.connect(func(v: float) -> void: _edit(func() -> void: working.aim_dead_zone = v))
	_button("Restaurar padrão", Vector2(20.0, 112.0), restore_default).name = "RestoreButton"
	_button("Cancelar", Vector2(380.0, 112.0), cancel).name = "CancelButton"
	_button("Salvar", Vector2(520.0, 112.0), save).name = "SaveButton"
	_place_panel()


func _edit(change: Callable) -> void:
	if _syncing:
		return
	change.call()
	_refresh()
	if controls != null:
		controls.prefs = working
		controls._apply_overlay_prefs()


func _slider(caption: String, at: Vector2, low: float, high: float) -> HSlider:
	var label := UiTokens.label(caption, 13, UiTokens.PAPER)
	label.position = at
	label.size = Vector2(122.0, 20.0)
	_panel.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.position = at + Vector2(126.0, 2.0)
	slider.size = Vector2(170.0, 18.0)
	_panel.add_child(slider)
	return slider


func _button(text: String, at: Vector2, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = at
	b.size = Vector2(150.0 if text.length() > 8 else 120.0, 32.0)
	b.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	b.pressed.connect(callback)
	_panel.add_child(b)
	return b


func _place_panel() -> void:
	if _panel == null or _canvas == null:
		return
	_panel.position = Vector2((_canvas.size.x - _panel.size.x) * 0.5, 10.0)


func _on_gui_input(event: InputEvent) -> void:
	if _layout.is_empty():
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var at := (event as InputEventMouseButton).position
		if (event as InputEventMouseButton).pressed:
			var hit := control_at(at)
			select(hit)
			_dragging = hit != ""
			_grab = at - TouchLayout.center_of(_layout, hit) if hit != "" else Vector2.ZERO
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		move_selected_to((event as InputEventMouseMotion).position - _grab)


## Draws the ghosts, the safe area, the hand strip and the selection on top of the paused game.
class _Surface:
	extends Control

	var editor: TouchLayoutEditor

	func _draw() -> void:
		if editor == null or editor._layout.is_empty():
			return
		var layout := editor._layout
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.06, 0.42))
		var area: Rect2 = layout["area"]
		draw_rect(area, Color(UiTokens.LINE, 0.55), false, 1.0)
		var keep: Rect2 = layout["hand_keepout"]
		var fan := Rect2(keep.position.x, area.end.y - area.size.y * 0.35, keep.size.x, area.size.y * 0.35)
		draw_rect(fan, Color(UiTokens.GOLD, 0.10))
		draw_rect(fan, Color(UiTokens.GOLD, 0.45), false, 1.0)
		var font := UiTokens.font()
		draw_string(
			font,
			fan.position + Vector2(8.0, 18.0),
			"Mão de cartas (fixa)",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13,
			UiTokens.GOLD
		)
		var warned := {}
		for pair: Array in editor.warnings:
			warned[pair[0]] = true
			warned[pair[1]] = true
		for id in TouchLayoutPrefs.IDS:
			_ghost(id, warned.has(id), id == editor.selected)

	func _ghost(id: String, warned: bool, picked: bool) -> void:
		var layout := editor._layout
		var c := TouchLayout.center_of(layout, id)
		var r := TouchLayout.radius_of(layout, id)
		draw_circle(c, r, Color(UiTokens.INK, 0.72))
		var ring: Color = TouchLayoutEditor.WARN if warned else (UiTokens.GOLD if picked else TouchLayoutEditor.GHOST)
		draw_arc(c, r, 0.0, TAU, 40, ring, 4.0 if picked else 2.0)
		if picked:
			draw_arc(c, r + 6.0, 0.0, TAU, 40, Color(UiTokens.GOLD, 0.6), 2.0)
		var text: String = TouchLayoutPrefs.LABELS[id]
		var font := UiTokens.font()
		var short := text.split(" ")[-1]
		var px := 13 if short.length() <= 6 else 10
		var w := font.get_string_size(short, HORIZONTAL_ALIGNMENT_CENTER, -1, px).x
		draw_string(font, c + Vector2(-w * 0.5, 5.0), short, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UiTokens.PAPER)
