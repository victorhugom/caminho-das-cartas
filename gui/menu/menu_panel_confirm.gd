class_name MenuPanelConfirm
extends MenuPanel
## Confirmacao simples (Novo jogo sobre progresso existente, Sair). O foco inicial e SEMPRE o botao seguro ("Voltar"),
## para que Enter/A nunca confirme uma acao destrutiva sem intencao.


func _init(title: String, message: String, confirm_text: String, back_text := "Voltar") -> void:
	super._init(title)
	add_text(message)
	var ok := add_button(confirm_text, func() -> void: confirmed.emit())
	var back := add_back(back_text)
	ok.name = "Confirm"
	back.name = "Back"
	default_focus = back
