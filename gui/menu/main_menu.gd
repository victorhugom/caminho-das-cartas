class_name MainMenu
extends Control
## Menu principal V0.2 (controlador). Responsabilidades: fases (splash -> menu -> painel -> transicao), navegacao
## (mouse/teclado/controle, foco), som de interface e ligacao com `MenuFlow`. A arte vive em `MenuBackdrop`, os paineis
## em
## `MenuPanel*`, as configuracoes em `MenuSettings`, a transicao em `MenuTransition`. Cena: gui/menu/main_menu.tscn.

signal action_requested(action_id: String)
signal game_requested(new_game: bool)

enum Phase { SPLASH, MENU, PANEL, TRANSITION }

const ITEMS: Array = [
	{"id": "continue", "label": "Continuar", "glyph": "▷"},
	{"id": "new_game", "label": "Novo jogo", "glyph": "+"},
	{"id": "deck", "label": "Baralho", "glyph": "◇"},
	{"id": "ranking", "label": "Ranking global", "glyph": "☆"},
	{"id": "options", "label": "Opções", "glyph": "◈"},
	{"id": "credits", "label": "Créditos", "glyph": "≡"},
	{"id": "quit", "label": "Sair", "glyph": "↪"},
]
const TITLE := preload("res://gui/menu/assets/title.png")
const WORLD_NAME := "Mundo do Vazio"
const WORLD_NOTE := "Demo Alpha"

var phase := Phase.SPLASH
var backdrop: MenuBackdrop
var column: VBoxContainer
var title_rect: TextureRect
var prompt: Label
var button_box: VBoxContainer
var help_label: Label
var world_label: PanelContainer
var fade: ColorRect
var panel_layer: Control
var dim: ColorRect
var panel: MenuPanel
var buttons: Array[OmdcMenuButton] = []
var selected := 1
var transition: MenuTransition
var ranking_service := RankingService.new()
var skip_audio := false  # testes: nao toca musica
var enter_override := Callable()  # testes: substitui a troca de cena real
var parallax_debug := Vector2.INF  # testes/cenarios: fixa a entrada do parallax (INF = usa o mouse)
var _canvas: CanvasLayer
var _opener: OmdcMenuButton
var _nav_armed := false
var _prev_aspect := Window.CONTENT_SCALE_ASPECT_KEEP
var _blink := 0.0


func _ready() -> void:
	name = "MainMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	MenuSettings.load_and_apply()
	_prev_aspect = get_window().content_scale_aspect
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND  # a arte cobre qualquer proporcao, sem barras
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()
	resized.connect(_layout)
	_layout()
	_refresh_availability()
	selected = 0 if buttons[0].disabled == false else 1  # abre sobre Continuar quando existe progresso
	if not skip_audio:
		GlobalAudio.play_menu()  # MUS_002 (provisoria: master unico, sem stems); o Vazio cruza a partir do lobby
	if WorldRouteCheck.requested() or WorldBalanceBot.bot_requested():
		_begin_game.call_deferred(false, true)  # DEBUG: pilotos automaticos entram direto (sem clique nem animacao)


func _exit_tree() -> void:
	if is_inside_tree() or get_window() != null:
		get_window().content_scale_aspect = _prev_aspect


# ---------------------------------------------------------------- construcao


func _build() -> void:
	_canvas = CanvasLayer.new()  # acima do HUD global (autoload): o menu nunca mostra dicas/chaves do jogo
	_canvas.name = "Layers"
	_canvas.layer = 60
	add_child(_canvas)
	backdrop = MenuBackdrop.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(backdrop)
	backdrop.cards.visible = false  # as cartas so aparecem com o menu (a splash e a arte aprovada limpa)
	column = VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	_canvas.add_child(column)
	title_rect = TextureRect.new()
	title_rect.name = "Title"
	title_rect.texture = TITLE
	title_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(title_rect)
	prompt = MenuStyle.label(splash_prompt(), 22, MenuStyle.GOLD)
	prompt.name = "SplashPrompt"
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(prompt)
	button_box = VBoxContainer.new()
	button_box.name = "Buttons"
	button_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button_box.visible = false
	column.add_child(button_box)
	for i in ITEMS.size():
		var b := OmdcMenuButton.new()
		b.name = "Btn_%s" % ITEMS[i]["id"]
		b.setup(ITEMS[i]["glyph"], ITEMS[i]["label"], MenuStyle.font())
		b.pressed.connect(_activate.bind(i))
		b.denied.connect(_on_denied)
		b.mouse_entered.connect(_on_hover.bind(i))
		b.focus_entered.connect(_on_focus.bind(i))
		button_box.add_child(b)
		buttons.append(b)
	help_label = MenuStyle.label("↑ ↓ Navegar   ·   Enter Confirmar   ·   Esc Voltar", 17, MenuStyle.GOLD)
	help_label.name = "Help"
	help_label.visible = false
	column.add_child(help_label)
	world_label = PanelContainer.new()
	world_label.name = "WorldLabel"
	world_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wl := StyleBoxFlat.new()
	wl.bg_color = Color(0.04, 0.08, 0.18, 0.83)
	wl.border_color = MenuStyle.GOLD_DIM
	wl.set_border_width_all(1)
	wl.content_margin_left = 16
	wl.content_margin_right = 16
	wl.content_margin_top = 8
	wl.content_margin_bottom = 8
	world_label.add_theme_stylebox_override("panel", wl)
	var wb := VBoxContainer.new()
	wb.add_child(MenuStyle.label(WORLD_NAME, 22, MenuStyle.GOLD))
	wb.add_child(MenuStyle.label(WORLD_NOTE, 15, MenuStyle.BLUE_TEXT))
	world_label.add_child(wb)
	world_label.visible = false
	_canvas.add_child(world_label)
	panel_layer = Control.new()
	panel_layer.name = "PanelLayer"
	panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(panel_layer)
	dim = ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.01, 0.03, 0.08, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # com um painel aberto, o menu atras nao recebe clique
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	panel_layer.add_child(dim)
	fade = ColorRect.new()
	fade.name = "Fade"
	fade.color = Color(0.015, 0.025, 0.065, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(fade)
	transition = MenuTransition.new()
	transition.name = "Transition"
	add_child(transition)
	transition.finished.connect(_on_transition_finished)


## The splash instruction follows the input device: a touch screen has no Enter key. Keyboard, mouse and gamepad keep
## the original text (all three still work on a PC).
static func splash_prompt() -> String:
	if TouchControls.wanted():
		return "Toque na tela para iniciar"
	return "Pressione Enter, clique ou um botão do controle para iniciar"


## Alvos maiores em dispositivo touch (altura do botao ~47 unidades = ~8 mm num celular de 400 dpi).
const TOUCH_BOOST := 1.2


## Escala de interface relativa ao desenho de 1280x720 (limites: legivel em janelas pequenas, nao gigante em 4K).
func ui_scale() -> float:
	var s := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.75, 2.0)
	return s * TOUCH_BOOST if TouchControls.wanted() else s  # fingers need bigger targets than a mouse (~8 mm)


func _layout() -> void:
	var s := ui_scale()
	var col_w := clampf(size.x * 0.285, 300.0, 620.0)
	var title_w := size.x * 0.355
	title_rect.position = Vector2(size.x * 0.062, size.y * 0.07)
	title_rect.size = Vector2(title_w, title_w * 159.0 / 455.0)
	column.position = Vector2(size.x * 0.097, size.y * 0.355)
	column.size = Vector2(col_w, size.y * 0.58)
	column.add_theme_constant_override("separation", int(10 * s))
	prompt.add_theme_font_size_override("font_size", int(22 * s))
	prompt.custom_minimum_size.x = col_w
	button_box.add_theme_constant_override("separation", int(4 * s))
	for b in buttons:
		b.custom_minimum_size = Vector2(col_w, 44.0 * s)
		b.add_theme_font_size_override("font_size", int(22 * s))
	help_label.add_theme_font_size_override("font_size", int(17 * s))
	world_label.reset_size()
	var wl := world_label.get_combined_minimum_size()
	world_label.position = Vector2(size.x - wl.x - size.x * 0.03, size.y - wl.y - size.y * 0.04)
	if panel != null:
		_place_panel()


## Diagnostico de responsividade (cenarios/testes): retangulos em unidades do viewport e tamanhos efetivos em pixels.
var layout_report: Dictionary:
	get:
		return _make_layout_report()


func _make_layout_report() -> Dictionary:
	var view := get_viewport_rect().size
	var win := Vector2(get_viewport().size)  # pixels reais do viewport (janela ou SubViewport do harness de resolucao)
	var px := win.x / maxf(view.x, 1.0)  # unidades do viewport -> pixels da janela
	var inside := true
	var overlap := false
	var rects: Array[Rect2] = []
	for b in buttons:
		var r := b.get_global_rect()
		rects.append(r)
		inside = inside and Rect2(Vector2.ZERO, view).encloses(r)
	for i in range(1, rects.size()):
		overlap = overlap or rects[i - 1].end.y > rects[i].position.y + 0.5
	var bottom: float = help_label.get_global_rect().end.y if help_label.visible else rects.back().end.y
	return {
		"window_px": win,
		"viewport_units": view,
		"px_per_unit": snappedf(px, 0.001),
		"ui_scale": snappedf(ui_scale(), 0.001),
		"buttons_inside_view": inside,
		"buttons_overlap": overlap,
		"button_px": Vector2(rects[0].size * px).round(),
		"font_px": snappedf(22.0 * ui_scale() * px, 0.1),
		"column_bottom_margin_units": snappedf(view.y - bottom, 0.1),
		"title_rect": title_rect.get_global_rect(),
		"title_inside": Rect2(Vector2.ZERO, view).encloses(title_rect.get_global_rect()),
		"world_label_inside": Rect2(Vector2.ZERO, view).encloses(world_label.get_global_rect()),
		"title_clear_of_buttons": title_rect.get_global_rect().end.y <= rects[0].position.y,
	}


func _place_panel() -> void:
	if panel == null:
		return
	panel.reset_size()
	var s := panel.get_combined_minimum_size()
	panel.size = s
	# a direita da coluna de botoes sempre que couber; paineis largos (Baralho) avancam so o necessario
	var x := clampf(size.x * 0.45, 0.0, maxf(size.x * 0.97 - s.x, 0.0))
	panel.position = Vector2(x, (size.y - s.y) * 0.5).clamp(Vector2.ZERO, (size - s).max(Vector2.ZERO))


# ---------------------------------------------------------------- estado


func _refresh_availability() -> void:
	var can := MenuFlow.can_continue(Globals.current_profile())
	buttons[0].set_enabled(can)
	if not can and selected == 0:
		selected = 1
	_wire_focus()


## Cima/baixo circulam entre os botoes habilitados (o Continuar desabilitado nao entra na navegacao).
func _wire_focus() -> void:
	var live: Array[OmdcMenuButton] = []
	for b in buttons:
		if not b.disabled:
			live.append(b)
	for i in live.size():
		live[i].focus_neighbor_top = live[(i - 1 + live.size()) % live.size()].get_path()
		live[i].focus_neighbor_bottom = live[(i + 1) % live.size()].get_path()
		live[i].focus_previous = live[i].focus_neighbor_top
		live[i].focus_next = live[i].focus_neighbor_bottom


func reveal_menu() -> void:
	if phase != Phase.SPLASH:
		return
	phase = Phase.MENU
	prompt.visible = false
	button_box.visible = true
	help_label.visible = not TouchControls.wanted()  # keyboard hints mean nothing on a touch screen
	world_label.visible = true
	backdrop.cards.visible = true
	_cue(&"confirm")
	var fade_in := create_tween().set_parallel(true)
	var d := UiTokens.dur(0.5)
	for node: CanvasItem in [button_box, help_label, world_label]:
		node.modulate.a = 0.0 if d > 0.0 else 1.0
		fade_in.tween_property(node, "modulate:a", 1.0, maxf(d, 0.001))
	_nav_armed = false
	_focus_selected()
	_nav_armed = true
	_layout()


func _focus_selected() -> void:
	var b := buttons[selected]
	if b.disabled:
		selected = 1
		b = buttons[1]
	b.grab_focus()
	_mark_selected()


func _mark_selected() -> void:
	for i in buttons.size():
		buttons[i].selected = (i == selected)


func _process(delta: float) -> void:
	var half := size / 2.0
	if parallax_debug != Vector2.INF:
		backdrop.parallax_input = parallax_debug
	elif half.x > 0.0 and half.y > 0.0:
		backdrop.parallax_input = ((get_local_mouse_position() - half) / half).clamp(Vector2(-1, -1), Vector2.ONE)
	if phase == Phase.SPLASH and MenuSettings.motion_on():
		_blink += delta
		prompt.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_blink * 2.2))
	else:
		prompt.modulate.a = 1.0


# ---------------------------------------------------------------- entrada


func _input(event: InputEvent) -> void:
	match phase:
		Phase.TRANSITION:
			get_viewport().set_input_as_handled()
		Phase.SPLASH:
			if _is_confirm_event(event):
				reveal_menu()
				get_viewport().set_input_as_handled()
		Phase.MENU:
			# sem foco (clique no vazio): qualquer navegacao devolve o foco ao item atual
			if (
				get_viewport().gui_get_focus_owner() == null
				and (
					event.is_action_pressed("ui_up")
					or event.is_action_pressed("ui_down")
					or event.is_action_pressed("ui_accept")
				)
			):
				_focus_selected()
				get_viewport().set_input_as_handled()


static func _is_confirm_event(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_select"):
		return true
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventJoypadButton:
		return event.pressed
	return false


func _on_hover(index: int) -> void:
	if phase == Phase.MENU and not buttons[index].disabled:
		buttons[index].grab_focus()


func _on_focus(index: int) -> void:
	if phase != Phase.MENU:
		return
	var changed := selected != index
	selected = index
	_mark_selected()
	if _nav_armed and changed:
		_cue(&"navigate")
		var b := buttons[index]
		var target := b.global_position + b.size * 0.5 - backdrop.global_position
		backdrop.cards.react_to(target)


func _on_denied() -> void:
	_cue(&"unavailable")


# ---------------------------------------------------------------- acoes


func _activate(index: int) -> void:
	if phase != Phase.MENU:
		return
	var id: String = ITEMS[index]["id"]
	_opener = buttons[index]
	_cue(&"confirm")
	action_requested.emit(id)
	match id:
		"continue":
			_begin_game(false)
		"new_game":
			if MenuFlow.needs_overwrite_confirmation(Globals.current_profile()):
				var p := (
					MenuPanelConfirm
					. new(
						"Novo jogo",
						(
							"Já existe progresso salvo. Começar uma nova jornada arquiva o progresso atual (uma cópia é mantida) "
							+ "e reinicia a coleção de cartas."
						),
						"Começar do zero"
					)
				)
				p.confirmed.connect(
					func() -> void:
						_close_panel(false)
						_begin_game(true)
				)
				_open_panel(p)
			else:
				_begin_game(true)
		"deck":
			_open_panel(MenuPanelCollection.new())
		"ranking":
			_open_panel(MenuPanelRanking.new(ranking_service))
		"options":
			_open_panel(MenuPanelOptions.new())
		"credits":
			_open_panel(MenuPanelCredits.new())
		"quit":
			var q := MenuPanelConfirm.new("Sair", "Deseja encerrar o jogo?", "Sair", "Voltar")
			q.confirmed.connect(_quit)
			_open_panel(q)


func _open_panel(p: MenuPanel) -> void:
	if panel != null:
		return
	phase = Phase.PANEL
	panel = p
	panel.cue.connect(_cue)
	panel.closed.connect(_close_panel.bind(true))
	panel_layer.add_child(panel)
	dim.visible = true
	for b in buttons:
		b.focus_mode = Control.FOCUS_NONE
	_place_panel()
	panel.focus_first()
	# `_place_panel` depende do tamanho final (fontes/conteudo): repete no proximo quadro
	_place_panel.call_deferred()
	var d := UiTokens.dur(0.18)
	panel.modulate.a = 0.0 if d > 0.0 else 1.0
	create_tween().tween_property(panel, "modulate:a", 1.0, maxf(d, 0.001))
	_veil_menu(true)


## Com um painel aberto, titulo e botoes recuam (nunca aparecem "fantasmas" por tras/ao lado do painel).
func _veil_menu(on: bool) -> void:
	var target := 0.3 if on else 1.0
	var d := UiTokens.dur(0.18)
	if d <= 0.0:
		title_rect.modulate.a = target
		column.modulate.a = target
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(title_rect, "modulate:a", target, d)
	tw.tween_property(column, "modulate:a", target, d)


func _close_panel(restore_focus := true) -> void:
	if panel == null:
		return
	panel.queue_free()
	panel = null
	dim.visible = false
	phase = Phase.MENU
	_veil_menu(false)
	for b in buttons:
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
	_refresh_availability()
	if restore_focus:
		_nav_armed = false
		if is_instance_valid(_opener) and not _opener.disabled:
			selected = buttons.find(_opener)
		_focus_selected()
		_nav_armed = true


func _begin_game(new_game: bool, instant := false) -> void:
	if phase == Phase.TRANSITION:
		return
	phase = Phase.TRANSITION
	game_requested.emit(new_game)
	_pending_new = new_game
	if instant:
		_on_transition_finished()
		return
	transition.play(self)


var _pending_new := false


func _on_transition_finished() -> void:
	if _pending_new and not MenuFlow.begin_new_profile():
		# perfil de versao futura (somente leitura): nao sobrescreve; o jogo segue com o que existe
		push_warning("MainMenu: perfil somente leitura; novo jogo sem arquivar")
	if enter_override.is_valid():
		enter_override.call()
	else:
		MenuFlow.enter_game(get_tree())


func _quit() -> void:
	get_tree().quit()


func _cue(kind: StringName) -> void:
	if skip_audio:
		return
	match kind:
		&"navigate":
			GlobalAudio.cue(&"ui.navigate")
		&"confirm":
			GlobalAudio.cue(&"ui.confirm")
		&"cancel":
			GlobalAudio.cue(&"ui.cancel")
		&"unavailable":
			GlobalAudio.cue(&"ui.unavailable")
