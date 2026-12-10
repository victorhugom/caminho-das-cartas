class_name MenuPanelRanking
extends MenuPanel
## Ranking global. Mostra SO o que o `RankingService` entrega: carregando, indisponivel, erro, vazio ou lista real.
## Nunca exibe pontuacoes fabricadas. Hoje o servico devolve UNAVAILABLE (nao ha backend: dependencia externa).

var service: RankingService
var status: Label
var list: VBoxContainer


func _init(ranking: RankingService = null) -> void:
	super._init("Ranking global")
	service = ranking if ranking != null else RankingService.new()
	status = add_text("Consultando o ranking…", 20, MenuStyle.BLUE_TEXT)
	list = VBoxContainer.new()
	body.add_child(list)
	default_focus = add_back()
	service.fetch(_on_fetched)


func _on_fetched(result: RankingService) -> void:
	if not is_inside_tree() and not is_instance_valid(status):
		return
	for child in list.get_children():
		child.queue_free()
	match result.state:
		RankingService.State.LOADING:
			status.text = "Consultando o ranking…"
		RankingService.State.UNAVAILABLE:
			status.text = result.message if result.message != "" else "Ranking indisponível no momento."
			status.add_theme_color_override("font_color", MenuStyle.GOLD_DIM)
		RankingService.State.ERROR:
			status.text = "Não foi possível conectar ao ranking. Verifique a conexão e tente novamente."
			status.add_theme_color_override("font_color", Color("e0a0a0"))
		RankingService.State.EMPTY:
			status.text = "Ainda não há pontuações registradas."
		RankingService.State.OK:
			status.text = "Melhores jornadas"
			for entry: Dictionary in result.entries:
				list.add_child(MenuStyle.label("%d.  %s   %d" % [entry["rank"], entry["name"], entry["score"]], 18))
