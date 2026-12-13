class_name DemoEnd
extends CanvasLayer
## Encerramento da demonstracao (Sprint 10): tela final depois do portal para o Mundo da Terra. Pausa o jogo (ALWAYS) e
## oferece voltar ao Lobby (nova run). Texto provisorio: a direcao de animacao confirma a redacao e a transicao.

signal back_pressed

const ART := preload("res://assets/ui/tela_final/vazio_conclusao_demo_1152x648.png")  # 3x exato de 384x216
const TITLE := "FIM DA DEMONSTRAÇÃO"
const BODY := (
	"O Maguinho não destruiu a sombra: aprendeu a carregá-la.\n" + "Adiante, o portal se abre para o Mundo da Terra."
)

var button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.04, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var art := TextureRect.new()  # a arte entrega a metade esquerda livre para titulo e botao
	art.name = "EndArt"
	art.texture = ART
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.modulate.a = 0.0
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	var box := VBoxContainer.new()
	box.name = "EndBox"
	box.anchor_left = 0.04
	box.anchor_right = 0.46
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	box.modulate.a = 0.0
	var title := UiTokens.label(TITLE, UiTokens.FONT_TITLE, UiTokens.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body := UiTokens.label(BODY.replace("\\n", "\n"), UiTokens.FONT_BODY, UiTokens.PAPER)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button = Button.new()
	button.text = "Voltar ao início"
	button.custom_minimum_size = Vector2(200, 34)
	button.pressed.connect(_on_back)
	box.add_child(title)
	box.add_child(body)
	box.add_child(button)
	add_child(box)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	var tween := create_tween()
	tween.tween_property(dim, "color:a", 0.92, 0.6)
	tween.parallel().tween_property(art, "modulate:a", 1.0, 1.6).set_delay(0.4)
	tween.parallel().tween_property(box, "modulate:a", 1.0, 1.6)


func _on_back() -> void:
	back_pressed.emit()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	Globals.next_scence_path = "res://levels/lobby.tscn"
	get_tree().change_scene_to_packed(Globals.loading_screen)
