class_name EnemyBuffMark
extends Node2D
## Sprint 09B: marca discreta de "encantado" sobre o inimigo: duas setas verdes (pixel art), um anel curto ao receber,
## pisca nos ultimos segundos e solta pixels ao acabar (cinza-esverdeado = acabou o tempo; vermelho-escuro = o
## Xama morreu).
## Nao e um orbe nem uma aura permanente: so as setas ficam enquanto o efeito dura.

const PULSE_SECONDS := 0.35
const COLOR_EXPIRED := Color(0.55, 0.7, 0.55)
const COLOR_DISPELLED := Color(0.75, 0.25, 0.25)

var buffs: EnemyBuffs
var _spec: EnemyBuffSpec
var _pulse := 0.0
var _clock := 0.0
var _remaining := 0.0


func _ready() -> void:
	z_index = 10
	visible = false
	# sinal de jogo, nao objeto da cena: fora da escuridao do ambiente (CanvasModulate/luzes), senao some no breu
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	position = Vector2(0, _head_y())
	buffs.applied.connect(_on_applied)
	buffs.renewed.connect(_on_renewed)
	buffs.ended.connect(_on_ended)


## acima da barra de vida do inimigo (cada cena tem a sua altura); sem barra, um valor padrao
func _head_y() -> float:
	var bar := buffs.get_parent().get_node_or_null("HealthBar") as Control
	return (bar.position.y - 9.0) if bar != null else -48.0


func _on_applied(spec: EnemyBuffSpec) -> void:
	_spec = spec
	visible = true
	_pulse = PULSE_SECONDS
	CombatFx.burst(_world(), global_position + Vector2(0, 8), spec.color, Vector2.UP, 5, 45.0, 0.3, 60.0)


func _on_renewed(spec: EnemyBuffSpec) -> void:
	_spec = spec
	_pulse = PULSE_SECONDS * 0.6


func _on_ended(_spec_ended: EnemyBuffSpec, reason: String) -> void:
	visible = false
	var tint := COLOR_DISPELLED if reason == "dispelled" else COLOR_EXPIRED
	CombatFx.burst(
		_world(),
		global_position + Vector2(0, 8),
		tint,
		Vector2.DOWN,
		8 if reason == "dispelled" else 4,
		40.0,
		0.35,
		70.0
	)
	_spec = null


func _world() -> Node:
	return get_tree().current_scene if get_tree().current_scene != null else get_parent()


func _process(delta: float) -> void:
	if _spec == null:
		return
	_clock += delta
	_pulse = maxf(_pulse - delta, 0.0)
	_remaining = buffs.remaining(_spec.id)
	# pisca a 8 Hz so nos ultimos segundos: "vai acabar"
	visible = _remaining > EnemyBuffs.WARN_SECONDS or int(_clock * 8.0) % 2 == 0
	queue_redraw()


func _draw() -> void:
	if _spec == null:
		return
	var bob := roundf(sin(_clock * 5.0))
	var color := _spec.color
	# duas setas empilhadas (3x2 px cada), ponta para cima: "mais forte"
	for row in 2:
		var y := bob - 4.0 * row
		draw_rect(Rect2(-0.5, y - 2.0, 1.0, 1.0), color)
		draw_rect(Rect2(-1.5, y - 1.0, 3.0, 1.0), color)
		draw_rect(Rect2(-2.5, y, 5.0, 1.0), color.darkened(0.25))
	if _pulse > 0.0:
		var t := 1.0 - _pulse / PULSE_SECONDS
		draw_arc(Vector2(0, 14), 6.0 + 12.0 * t, 0.0, TAU, 24, Color(color, 1.0 - t), 1.0)
