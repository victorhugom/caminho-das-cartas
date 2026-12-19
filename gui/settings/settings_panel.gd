class_name SettingsPanel
extends Control
## The ONE settings screen of the pause menu (V02): Áudio, Vídeo and Controles in an ornamental modal. It reuses what
## the game already has: `AudioSettingsPanel` (volumes) and `MenuSettings` (window mode, resolution, reduced motion),
## so no setting or logic is duplicated. On touch devices the Controles tab offers "Personalizar controles touch".
## Works with the tree paused.

signal closed
signal customize_touch_requested

const SIZE := Vector2(620.0, 424.0)
const TABS: Array[String] = ["Áudio", "Vídeo", "Controles"]
const KEYS: Array[String] = [
	"WASD / setas: mover",
	"Mouse: mirar e atirar",
	"Botão direito / Shift: esquiva",
	"E: interagir     Q: Ultimate",
	"1 2 3: escolher carta     Tab / Esc: pausa",
]

var audio: AudioSettingsPanel
var pages: Array[Control] = []
var tab_buttons: Array[Button] = []
var fullscreen_box: CheckButton
var motion_box: CheckButton
var open_world_box: CheckButton
var quality_option: OptionButton
var universe_option: OptionButton
var fps_box: CheckButton
var resolution_option: OptionButton
var customize_button: Button
var current_tab := 0

var _panel: OrnatePanel
var _back: Button


func _init() -> void:
	name = "SettingsPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	z_index = 150
	mouse_filter = Control.MOUSE_FILTER_STOP  # a modal: the menu under it is unreachable while it is open
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.04, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = OrnatePanel.new()
	_panel.name = "Panel"
	_panel.kind = UiOrnament.Frame.MODAL
	_panel.size = SIZE
	add_child(_panel)
	var title := UiTokens.label("CONFIGURAÇÕES", UiTokens.FONT_BODY, UiTokens.GOLD)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(16.0, 20.0)
	title.size = Vector2(SIZE.x - 32.0, 24.0)
	_panel.add_child(title)
	var rule := OrnateDivider.new()
	rule.position = Vector2((SIZE.x - rule.size.x) * 0.5, 46.0)
	_panel.add_child(rule)
	_build_tabs()
	_build_audio_page()
	_build_video_page()
	_build_controls_page()
	_back = Button.new()
	_back.name = "BackButton"
	_back.text = "Voltar"
	_back.size = Vector2(160.0, 44.0 if TouchControls.wanted() else 34.0)
	_back.position = Vector2((SIZE.x - _back.size.x) * 0.5, SIZE.y - _back.size.y - 22.0)
	_back.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	_back.pressed.connect(close)
	_panel.add_child(_back)
	resized.connect(_center)
	show_tab(0)


func open() -> void:
	visible = true
	_center()
	refresh()
	show_tab(current_tab)
	tab_buttons[current_tab].grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	audio.visible = false
	closed.emit()


func show_tab(index: int) -> void:
	current_tab = clampi(index, 0, TABS.size() - 1)
	for i in pages.size():
		pages[i].visible = i == current_tab
		tab_buttons[i].set_pressed_no_signal(i == current_tab)
	audio.visible = visible and current_tab == 0
	if audio.visible:
		audio.refresh()


## Reads the real state again (video options may have changed through the menu or the F11 key).
func refresh() -> void:
	fullscreen_box.set_pressed_no_signal(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	motion_box.set_pressed_no_signal(MenuSettings.reduce_motion)
	open_world_box.set_pressed_no_signal(MenuSettings.open_world)
	resolution_option.select(MenuSettings.resolution_index())
	quality_option.select(int(PerfProfile.quality))
	universe_option.select(VoidUniverse.current_mode())
	fps_box.set_pressed_no_signal(PerfProfile.show_fps)


func _center() -> void:
	_panel.position = ((size - SIZE) * 0.5).round()


func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.name = "Tabs"
	row.add_theme_constant_override("separation", 8)
	row.position = Vector2(40.0, 58.0)
	row.size = Vector2(SIZE.x - 80.0, 36.0)
	_panel.add_child(row)
	for i in TABS.size():
		var b := Button.new()
		b.name = "Tab%d" % i
		b.text = TABS[i]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 44.0 if TouchControls.wanted() else 34.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
		var picked := UiOrnament.button_style(UiOrnament.Btn.SELECTED)
		b.add_theme_stylebox_override("pressed", picked)
		b.add_theme_stylebox_override("hover_pressed", picked)
		b.pressed.connect(show_tab.bind(i))
		row.add_child(b)
		tab_buttons.append(b)


func _page(page_name: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = page_name
	page.position = Vector2(48.0, 112.0)
	page.size = Vector2(SIZE.x - 96.0, SIZE.y - 112.0 - 80.0)
	page.add_theme_constant_override("separation", 10)
	_panel.add_child(page)
	pages.append(page)
	return page


func _build_audio_page() -> void:
	var page := _page("AudioPage")
	audio = AudioSettingsPanel.new()  # the existing volume sliders, here without their own frame
	audio.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	page.add_child(audio)


func _build_video_page() -> void:
	var page := _page("VideoPage")
	fullscreen_box = CheckButton.new()
	fullscreen_box.name = "Fullscreen"
	fullscreen_box.text = "Tela cheia"
	fullscreen_box.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	fullscreen_box.toggled.connect(func(on: bool) -> void: MenuSettings.set_fullscreen(on))
	page.add_child(fullscreen_box)
	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 12)
	res_row.visible = not MenuSettings.is_mobile()  # a phone's window is the screen
	var caption := UiTokens.label("Resolução", UiTokens.FONT_BODY)
	caption.custom_minimum_size = Vector2(120, 0)
	res_row.add_child(caption)
	resolution_option = OptionButton.new()
	resolution_option.name = "Resolution"
	resolution_option.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	for res in MenuSettings.RESOLUTIONS:
		resolution_option.add_item("%d × %d" % [res.x, res.y])
	resolution_option.item_selected.connect(
		func(i: int) -> void: MenuSettings.set_resolution(MenuSettings.RESOLUTIONS[i])
	)
	res_row.add_child(resolution_option)
	page.add_child(res_row)
	motion_box = CheckButton.new()
	motion_box.name = "ReduceMotion"
	motion_box.text = "Reduzir movimento"
	motion_box.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	motion_box.toggled.connect(func(on: bool) -> void: MenuSettings.set_reduce_motion(on))
	page.add_child(motion_box)
	open_world_box = CheckButton.new()
	open_world_box.name = "OpenWorld"
	open_world_box.text = "Mapa contínuo do Vazio"
	open_world_box.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	open_world_box.toggled.connect(func(on: bool) -> void: MenuSettings.set_open_world(on))
	page.add_child(open_world_box)
	var quality_row := HBoxContainer.new()
	quality_row.add_theme_constant_override("separation", 12)
	var quality_caption := UiTokens.label("Qualidade gráfica", UiTokens.FONT_BODY)
	quality_caption.custom_minimum_size = Vector2(160, 0)
	quality_row.add_child(quality_caption)
	quality_option = OptionButton.new()
	quality_option.name = "Quality"
	quality_option.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	for quality_name in PerfProfile.NAMES:
		quality_option.add_item(quality_name)
	quality_option.item_selected.connect(
		func(i: int) -> void: PerfProfile.set_quality(i as PerfProfile.Quality, get_tree())
	)
	quality_row.add_child(quality_option)
	page.add_child(quality_row)
	var universe_row := HBoxContainer.new()
	universe_row.add_theme_constant_override("separation", 12)
	var universe_caption := UiTokens.label("Universo", UiTokens.FONT_BODY)
	universe_caption.custom_minimum_size = Vector2(160, 0)
	universe_row.add_child(universe_caption)
	universe_option = OptionButton.new()
	universe_option.name = "Universe"
	universe_option.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	for mode_index in VoidUniverse.NAMES.size() + (VoidUniverse.DEBUG_NAMES.size() if OS.is_debug_build() else 0):
		universe_option.add_item(VoidUniverse.mode_name(mode_index), mode_index)
	universe_option.item_selected.connect(func(i: int) -> void: VoidUniverse.set_mode(i, get_tree()))
	universe_row.add_child(universe_option)
	page.add_child(universe_row)
	fps_box = CheckButton.new()
	fps_box.name = "ShowFps"
	fps_box.text = "Mostrar FPS"
	fps_box.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
	fps_box.toggled.connect(func(on: bool) -> void: PerfProfile.set_show_fps(on))
	page.add_child(fps_box)


func _build_controls_page() -> void:
	var page := _page("ControlsPage")
	if TouchControls.wanted():
		var note := UiTokens.label(
			"Mova, redimensione e ajuste a opacidade dos controles de toque.", UiTokens.FONT_BODY, UiTokens.MUTED
		)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(note)
		customize_button = Button.new()
		customize_button.name = "CustomizeTouch"
		customize_button.text = "Personalizar controles touch"
		customize_button.custom_minimum_size = Vector2(0, 46.0)
		customize_button.add_theme_font_size_override("font_size", UiTokens.FONT_BODY)
		customize_button.pressed.connect(func() -> void: customize_touch_requested.emit())
		page.add_child(customize_button)
		return
	for line in KEYS:
		page.add_child(UiTokens.label(line, UiTokens.FONT_BODY, UiTokens.PAPER))
