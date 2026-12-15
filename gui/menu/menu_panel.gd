class_name MenuPanel
extends PanelContainer
## Painel modal do menu (base): titulo, conteudo e botoes. Foco preso ao painel (os botoes do menu ficam inertes
## enquanto
## ele existe), `ui_cancel` (Esc / B) fecha, e fechar devolve o foco ao botao que o abriu (feito pelo controlador).
## Subclasses preenchem `body` em `build()`. Todo o resto e responsabilidade do MainMenu (navegacao).

signal closed
signal confirmed
signal cue(kind: StringName)  # &"confirm" | &"cancel" | &"navigate" | &"unavailable": o controlador toca o som

var title_text := ""
var body: VBoxContainer
var buttons: HBoxContainer
var default_focus: Control
var _closing := false


func _init(title := "") -> void:
	title_text = title
	name = "MenuPanel"
	custom_minimum_size = Vector2(540, 0)
	add_theme_stylebox_override("panel", UiOrnament.panel_style(UiOrnament.Frame.MODAL, 26.0))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	root.add_child(MenuStyle.label(title_text, 30, MenuStyle.GOLD))
	var rule := ColorRect.new()
	rule.color = Color(MenuStyle.GOLD_DIM, 0.55)
	rule.custom_minimum_size = Vector2(0, 1)
	root.add_child(rule)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	root.add_child(buttons)


func add_button(text: String, callback: Callable, is_back := false) -> OmdcMenuButton:
	var b := MenuStyle.button(text)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(
		func() -> void:
			cue.emit(&"cancel" if is_back else &"confirm")
			callback.call()
	)
	buttons.add_child(b)
	return b


func add_back(text := "Voltar") -> OmdcMenuButton:
	return add_button(text, close, true)


func add_text(text: String, size := 20, color := Color("e9edf6")) -> Label:
	var l := MenuStyle.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 480
	body.add_child(l)
	return l


func focus_first() -> void:
	if is_instance_valid(default_focus) and default_focus.is_inside_tree():
		default_focus.grab_focus()
		return
	for b in buttons.get_children():
		if b is Control and (b as Control).focus_mode != Control.FOCUS_NONE:
			(b as Control).grab_focus()
			return


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _closing:
		cue.emit(&"cancel")
		close()
		get_viewport().set_input_as_handled()
