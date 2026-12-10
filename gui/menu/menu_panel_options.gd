class_name MenuPanelOptions
extends MenuPanel
## Opcoes: volume geral/musica/efeitos (GlobalAudio, persistidos por ele), modo de janela, resolucao e reducao de
## movimento
## (MenuSettings, persistidos em user://settings.cfg). Controles de teclado/controle: sliders com esquerda/direita;
## modo,
## resolucao e movimento sao botoes que alternam o valor (Enter/A, ou esquerda/direita nos sliders).

const ROWS: Array = [["Geral", &"Master"], ["Música", &"Music"], ["Efeitos", &"SFX"]]

var sliders: Dictionary = {}  # bus -> HSlider
var mode_button: OmdcMenuButton
var resolution_button: OmdcMenuButton
var motion_button: OmdcMenuButton


func _init() -> void:
	super._init("Opções")
	for row: Array in ROWS:
		body.add_child(_slider_row(row[0], row[1]))
	mode_button = _cycle_button(_cycle_mode)
	resolution_button = _cycle_button(_cycle_resolution)
	motion_button = _cycle_button(_toggle_motion)
	body.add_child(mode_button)
	body.add_child(resolution_button)
	body.add_child(motion_button)
	default_focus = add_back()
	refresh()


func _slider_row(caption: String, bus: StringName) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var name_label := MenuStyle.label(caption, 20, MenuStyle.GOLD)
	name_label.custom_minimum_size.x = 96
	var slider := HSlider.new()
	slider.name = String(bus)
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(240, 28)
	slider.focus_mode = Control.FOCUS_ALL
	var value_label := MenuStyle.label("", 18, MenuStyle.BLUE_TEXT)
	value_label.custom_minimum_size.x = 52
	slider.value_changed.connect(
		func(v: float) -> void:
			GlobalAudio.set_user_volume(bus, v, false)
			value_label.text = "%d%%" % roundi(v * 100.0)
	)
	slider.drag_ended.connect(func(_c: bool) -> void: _commit(bus))
	slider.focus_exited.connect(func() -> void: _commit(bus))
	slider.gui_input.connect(
		func(e: InputEvent) -> void:
			if e.is_action_released("ui_left") or e.is_action_released("ui_right"):
				_commit(bus)
	)
	slider.set_meta("value_label", value_label)
	sliders[bus] = slider
	line.add_child(name_label)
	line.add_child(slider)
	line.add_child(value_label)
	return line


func _commit(bus: StringName) -> void:
	GlobalAudio.save_settings()
	if bus != &"Music":
		cue.emit(&"navigate")  # amostra do nivel (efeitos/geral); a musica se ouve ao vivo


func _cycle_button(callback: Callable) -> OmdcMenuButton:
	var b := MenuStyle.button("")
	b.pressed.connect(
		func() -> void:
			cue.emit(&"confirm")
			callback.call()
			refresh()
	)
	return b


## Relê o estado real (ao abrir e depois de cada mudanca): nada fica defasado.
func refresh() -> void:
	for bus: StringName in sliders:
		var slider := sliders[bus] as HSlider
		slider.set_value_no_signal(GlobalAudio.get_user_volume(bus))
		(slider.get_meta("value_label") as Label).text = "%d%%" % roundi(slider.value * 100.0)
	mode_button.text = "Modo de janela: %s" % MenuSettings.MODES[1 if MenuSettings.fullscreen else 0]
	var r := MenuSettings.resolution
	resolution_button.text = "Resolução: %d × %d%s" % [r.x, r.y, "  (em janela)" if MenuSettings.fullscreen else ""]
	resolution_button.disabled = MenuSettings.fullscreen
	motion_button.text = "Reduzir movimento: %s" % ("Ligado" if MenuSettings.reduce_motion else "Desligado")


func _cycle_mode() -> void:
	MenuSettings.set_fullscreen(not MenuSettings.fullscreen)


func _cycle_resolution() -> void:
	var next := (MenuSettings.resolution_index() + 1) % MenuSettings.RESOLUTIONS.size()
	MenuSettings.set_resolution(MenuSettings.RESOLUTIONS[next])


func _toggle_motion() -> void:
	MenuSettings.set_reduce_motion(not MenuSettings.reduce_motion)
