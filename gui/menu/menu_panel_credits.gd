class_name MenuPanelCredits
extends MenuPanel
## Creditos reais (MenuCreditsData). Rolagem por teclado/controle: o foco fica no botao Voltar; cima/baixo rolam o
## texto.

var scroll: ScrollContainer


func _init() -> void:
	super._init("Créditos")
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(480, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_NONE
	body.add_child(scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	for section: Dictionary in MenuCreditsData.SECTIONS:
		var head := MenuStyle.label(section["title"], 18, MenuStyle.GOLD)
		head.custom_minimum_size.y = 28
		col.add_child(head)
		for line: String in section["lines"]:
			var l := MenuStyle.label(line, 18, Color("e9edf6"))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 460
			col.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		col.add_child(gap)
	col.add_child(MenuStyle.label(MenuCreditsData.FOOTER, 16, MenuStyle.BLUE_TEXT))
	default_focus = add_back()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var step := 0.0
	if event.is_action_pressed("ui_down"):
		step = 40.0
	elif event.is_action_pressed("ui_up"):
		step = -40.0
	if step != 0.0:
		scroll.scroll_vertical += int(step)
		get_viewport().set_input_as_handled()
