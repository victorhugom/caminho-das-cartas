class_name AudioSettingsPanel
extends PanelContainer
## Configuracoes de audio acessiveis pelo inventario/menu de pausa (Sprint 12A): Geral, Musica, Efeitos e Ambiente.
## Cada controle e um HSlider (mouse ou teclado: setas) ligado ao bus do jogador de `GlobalAudio` (Sprint 11); o valor e
## persistido ao soltar. Nao conhece arquivos de som nem a direcao sonora: so volumes. Funciona com a arvore pausada.

const ROWS: Array = [
	["Geral", &"Master"],
	["Música", &"Music"],
	["Efeitos", &"SFX"],
	["Ambiente", &"Ambience"],
]
const STEP := 0.05

var sliders: Dictionary = {}  # bus -> HSlider
var mute_box: CheckButton


func _init() -> void:
	name = "AudioSettings"
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_theme_stylebox_override("panel", UiTokens.box(Color(0.05, 0.04, 0.09, 0.92), UiTokens.GOLD_DARK, 2, 2))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	box.add_child(UiTokens.label("Áudio", UiTokens.FONT_BODY, UiTokens.GOLD))
	for row: Array in ROWS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var caption := UiTokens.label(row[0], UiTokens.FONT_BODY)
		caption.custom_minimum_size = Vector2(76, 0)
		var slider := HSlider.new()
		slider.name = String(row[1])
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = STEP
		slider.custom_minimum_size = Vector2(160, 20)
		slider.focus_mode = Control.FOCUS_ALL
		slider.value_changed.connect(_on_value_changed.bind(row[1]))
		slider.drag_ended.connect(_on_drag_ended.bind(row[1]))
		line.add_child(caption)
		line.add_child(slider)
		box.add_child(line)
		sliders[row[1]] = slider
	mute_box = CheckButton.new()
	mute_box.text = "Silenciar tudo"
	mute_box.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	mute_box.toggled.connect(_on_mute_toggled)
	box.add_child(mute_box)


## Volta a ler o estado real (ao abrir): nada fica defasado em relacao a GlobalAudio.
func refresh() -> void:
	for bus: StringName in sliders:
		(sliders[bus] as HSlider).set_value_no_signal(GlobalAudio.get_user_volume(bus))
	mute_box.set_pressed_no_signal(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")))


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


func _on_value_changed(value: float, bus: StringName) -> void:
	GlobalAudio.set_user_volume(bus, value, false)  # ao vivo, sem gravar a cada pixel
	if not (sliders[bus] as HSlider).has_focus() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		GlobalAudio.save_settings()  # teclado/programatico: grava ja


func _on_drag_ended(_changed: bool, _bus: StringName) -> void:
	GlobalAudio.save_settings()


func _on_mute_toggled(on: bool) -> void:
	if on != AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")):
		GlobalAudio.toggle_mute()
