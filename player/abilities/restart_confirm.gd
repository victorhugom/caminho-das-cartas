class_name RestartConfirm
extends Control
## "Reiniciar" confirmation of the pause menu: a modal panel (the HUD's own frame) that covers the whole menu so nothing
## behind it can be clicked, and says plainly what is lost. Esc/Tab or "Cancelar" dismiss it; only "Reiniciar" confirms.
## It holds no game logic: the menu decides what a confirmation does.

signal confirmed
signal cancelled

const PANEL := Vector2(500.0, 190.0)

var _panel: OrnatePanel
var _confirm: Button
var _cancel: Button


func _init() -> void:
	name = "RestartConfirm"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP  # a modal: the menu under it is unreachable while it is open
	z_index = 200  # above the raised cards of the table (z 60)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.04, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = OrnatePanel.new()
	_panel.name = "Panel"
	_panel.size = PANEL
	_panel.kind = UiOrnament.Frame.MODAL
	add_child(_panel)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rule := OrnateDivider.new()
	rule.name = "TitleRule"
	rule.position = Vector2((PANEL.x - rule.size.x) * 0.5, 46.0)
	_panel.add_child(rule)
	var title := UiTokens.label("REINICIAR A PARTIDA?", UiTokens.FONT_BODY, UiTokens.GOLD)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(16.0, 20.0)
	title.size = Vector2(PANEL.x - 32.0, 24.0)
	_panel.add_child(title)
	var body := UiTokens.label(
		"O progresso desta partida será perdido.\nVida, mana, cartas e encontros recomeçam.",
		UiTokens.FONT_BODY,
		UiTokens.PAPER
	)
	body.name = "Body"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.position = Vector2(16.0, 62.0)
	body.size = Vector2(PANEL.x - 32.0, 48.0)
	_panel.add_child(body)
	var height := 44.0 if TouchControls.wanted() else 32.0
	_cancel = _make_button("Cancelar", Vector2(PANEL.x * 0.5 - 150.0, PANEL.y - height - 18.0), height)
	_cancel.pressed.connect(dismiss)
	_confirm = _make_button("Reiniciar", Vector2(PANEL.x * 0.5 + 10.0, PANEL.y - height - 18.0), height)
	_confirm.pressed.connect(_on_confirm_pressed)
	resized.connect(_center)


## The real scene change: through the loading screen, like every other one.
static func load_scene(path: String) -> void:
	Globals.next_scence_path = path
	(Engine.get_main_loop() as SceneTree).change_scene_to_packed(Globals.loading_screen)


## What a confirmation does: a NEW run (life, mana, cards, encounters from scratch) and the scene starts over.
static func restart(scene: Node, scene_changer: Callable) -> void:
	var path := scene.scene_file_path if scene != null else ""
	Globals.start_new_run()
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	scene_changer.call(path if path != "" else "res://levels/lobby.tscn")


## Shows the question. The safe answer has the focus, so a stray Enter/Space cancels instead of wiping the run.
func ask() -> void:
	visible = true
	_center()
	_cancel.grab_focus()


func dismiss() -> void:
	if not visible:
		return
	visible = false
	cancelled.emit()


func _on_confirm_pressed() -> void:
	visible = false
	confirmed.emit()


func _make_button(text: String, at: Vector2, height: float) -> Button:
	var button := Button.new()
	button.text = text
	button.name = text
	button.position = at
	button.size = Vector2(140.0, height)
	_panel.add_child(button)
	return button


func _center() -> void:
	_panel.position = ((size - PANEL) * 0.5).round()
	_panel.px = maxf(roundf(size.y / 270.0), 1.0)
