class_name DemoEnd
extends CanvasLayer
## Encerramento da demonstracao (Sprint 10): tela final depois do portal para o Mundo da Terra. Pausa o jogo (ALWAYS) e
## oferece voltar ao Lobby (nova run). Texto provisorio: a direcao de animacao confirma a redacao e a transicao.

signal back_pressed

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
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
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
	tween.tween_property(dim, "color:a", 0.92, 1.2)
	tween.parallel().tween_property(box, "modulate:a", 1.0, 1.6)


func _on_back() -> void:
	back_pressed.emit()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	Globals.next_scence_path = "res://levels/lobby.tscn"
	get_tree().change_scene_to_packed(Globals.loading_screen)
