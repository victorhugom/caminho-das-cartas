class_name OmdcMenuButton
extends Button
## Botao ornamental do menu. Estados distintos (nunca so cor): normal, hover, foco, pressionado, desabilitado,
## selecionado.
##  - normal/desabilitado: moldura apagada (desabilitado tambem escurece o texto);
##  - hover/foco: moldura ativa + expansao sutil + brilho azul/dourado + losangos laterais pulsantes + fagulhas
## discretas;
##  - pressionado: moldura ativa mais escura e leve compressao;
##  - selecionado (`selected`): o item atual do menu (losangos fixos), mesmo sem foco, p.ex. enquanto um painel esta
## aberto.
## Sinais `denied` (acionado desabilitado) e `focus_changed_by_user` servem ao feedback sonoro; o botao nao toca som
## sozinho.

signal denied

const FRAME := preload("res://gui/menu/assets/frame.svg")
const FRAME_ACTIVE := preload("res://gui/menu/assets/frame_active.svg")
const GOLD := Color("f4dfad")
const GLOW_BLUE := Color(0.22, 0.68, 1.0)
const SPARK_COUNT := 5

var selected := false:
	set(value):
		selected = value
		queue_redraw()
var glyph := ""
var label_text := ""
var _scale_target := 1.0
var _pulse := 0.0
var _sparks: CPUParticles2D
var _was_focused := false


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "disabled"]:
		add_theme_stylebox_override(state, _frame(FRAME))
	for state in ["hover", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, _frame(FRAME_ACTIVE))
	var pressed_style := _frame(FRAME_ACTIVE)
	pressed_style.modulate_color = Color(0.72, 0.8, 1.0)
	add_theme_stylebox_override("pressed", pressed_style)
	add_theme_color_override("font_color", GOLD)
	add_theme_color_override("font_hover_color", Color.WHITE)
	add_theme_color_override("font_focus_color", Color.WHITE)
	add_theme_color_override("font_pressed_color", Color(0.85, 0.92, 1.0))
	add_theme_color_override("font_disabled_color", Color("8490a3"))
	add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
	add_theme_constant_override("outline_size", 3)


func setup(glyph_text: String, text_label: String, font: Font) -> void:
	glyph = glyph_text
	label_text = text_label
	add_theme_font_override("font", font)
	_refresh_text()


func set_enabled(enabled: bool) -> void:
	disabled = not enabled
	focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	_refresh_text()


func _refresh_text() -> void:
	text = "%s    %s" % [glyph, label_text]


func _ready() -> void:
	pivot_offset = size / 2.0
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	_sparks = CPUParticles2D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = SPARK_COUNT
	_sparks.lifetime = 0.7
	_sparks.explosiveness = 0.9
	_sparks.direction = Vector2.UP
	_sparks.spread = 70.0
	_sparks.gravity = Vector2(0, -14)
	_sparks.initial_velocity_min = 12.0
	_sparks.initial_velocity_max = 30.0
	_sparks.scale_amount_min = 1.0
	_sparks.scale_amount_max = 2.0
	_sparks.color = Color(0.7, 0.92, 1.0, 0.8)
	add_child(_sparks)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(_on_down)
	button_up.connect(_on_up)


func _process(delta: float) -> void:
	var lit := (has_focus() or is_hovered()) and not disabled
	var motion := MenuSettings.motion_on()
	_scale_target = 1.03 if (lit and motion) else 1.0
	if button_pressed and motion:
		_scale_target = 0.985
	var k := minf(delta * 12.0, 1.0)
	scale = scale.lerp(Vector2.ONE * _scale_target, k)
	if lit and motion:
		_pulse += delta * 3.0
	if lit or selected:
		queue_redraw()
	if _sparks != null:
		_sparks.position = Vector2(size.x * 0.5, size.y * 0.5)


func _gui_input(event: InputEvent) -> void:
	if not disabled:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed("ui_accept"):
		denied.emit()


func _draw() -> void:
	var lit := (has_focus() or is_hovered()) and not disabled
	if not (lit or selected) or disabled:
		return
	var pulse := 0.65 + 0.25 * sin(_pulse) if MenuSettings.motion_on() else 0.8
	var y := size.y * 0.5
	if lit:
		# brilho: halo azul em 3 camadas (borda suave, sem caixa visivel) + filete dourado; so retangulos translucidos
		for i in 3:
			var grow := 2.0 + 4.0 * i
			draw_rect(
				Rect2(-grow, 1.0 - grow * 0.5, size.x + grow * 2.0, size.y - 2.0 + grow),
				Color(GLOW_BLUE, 0.03 * pulse),
				true
			)
		draw_rect(Rect2(2, size.y - 3, size.x - 4, 1.5), Color(GOLD, 0.35 * pulse), true)
	for x in [-6.0, size.x + 6.0]:
		var p := Vector2(x, y)
		if lit:
			draw_circle(p, 8.0, Color(GLOW_BLUE, pulse * 0.13))
		var c := Color(0.66, 0.9, 1.0, pulse if lit else 0.55)
		draw_colored_polygon(
			PackedVector2Array([p + Vector2(0, -8), p + Vector2(3, 0), p + Vector2(0, 8), p + Vector2(-3, 0)]), c
		)


func _on_focus_entered() -> void:
	queue_redraw()
	if MenuSettings.motion_on() and not _was_focused:
		_sparks.restart()
		_sparks.emitting = true
	_was_focused = true


func _on_focus_exited() -> void:
	_was_focused = false
	queue_redraw()


func _on_down() -> void:
	queue_redraw()


func _on_up() -> void:
	queue_redraw()


func _frame(texture: Texture2D) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 16.0)
	style.content_margin_left = 22.0  # a moldura tem 16 px de ornamento; o texto nao precisa dessa folga vertical
	style.content_margin_right = 22.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style
