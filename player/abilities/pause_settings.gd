class_name PauseSettings
extends Control
## Glue between the pause menu and the settings: owns the `SettingsPanel` (Áudio / Vídeo / Controles) and, on touch,
## the `TouchLayoutEditor`. The menu only asks it to open, close and whether it is taking the input.

signal editor_visibility_changed(open: bool)

var player: Player
var panel: SettingsPanel
var _editor: TouchLayoutEditor


func _init() -> void:
	name = "PauseSettings"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = SettingsPanel.new()
	panel.customize_touch_requested.connect(_open_editor)
	add_child(panel)


func open() -> void:
	panel.open()


func close() -> void:
	panel.close()
	if _editor != null and _editor.is_open():
		_editor.cancel()


## Settings or the layout editor are on screen: Esc / Tab must not close the whole menu behind them.
func takes_input() -> bool:
	return panel.visible or editor_open()


func editor_open() -> bool:
	return _editor != null and _editor.is_open()


## Esc / Tab: the editor answers with its own buttons; the settings step out.
func back() -> void:
	if not editor_open():
		panel.close()


func _open_editor() -> void:
	var controls: TouchControls = (
		player.ability_hud.touch_controls if player != null and player.ability_hud != null else null
	)
	if controls == null:
		return
	if _editor == null:
		_editor = TouchLayoutEditor.new()
		_editor.closed.connect(func(_saved: bool) -> void: editor_visibility_changed.emit(false))
		add_child(_editor)
	editor_visibility_changed.emit(true)
	_editor.open(controls)
