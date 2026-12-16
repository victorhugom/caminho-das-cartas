class_name EnemyUnstick
extends RefCounted
## Recuperacao de travamento (RC11), ultimo recurso para obstaculos que a malha de navegacao NAO conhece (corpo dinamico,
## aglomeracao). A causa dos travamentos medidos (props e colisoes de tile fora da malha) esta corrigida na `Region`; isto
## so age quando a INTENCAO de andar nao vira deslocamento: compara a distancia pedida (velocidade x tempo, so enquanto o
## inimigo tenta andar) com o deslocamento real numa janela. Pausa de ataque/dano nao conta (nao chama `step`); a distancia
## ao jogador, sozinha, nunca define travamento.
## Reacao: desvio lateral de duracao crescente, SEMPRE para o mesmo lado enquanto as tentativas se encadeiam (sem
## alternar de lado a cada quadro); so troca de lado se o desvio maior ainda nao liberou.

const WINDOW := 0.8  # s de tentativa de movimento avaliados juntos
const MIN_PROGRESS := 0.2  # fracao da distancia pedida que precisa virar deslocamento
const DETOUR_BASE := 0.6  # s do primeiro desvio; cresce a cada tentativa encadeada
const DETOUR_MAX := 1.8
const CHAIN_WINDOW := 3.0  # s: um novo travamento dentro disso conta como a mesma situacao
const SWITCH_SIDE_AFTER := 3  # tentativas no mesmo lado antes de tentar o outro

var enabled := true  # interruptor (diagnostico/teste: medir sem a recuperacao)
var recoveries := 0  # total (sonda de teste/telemetria)
var _elapsed := 0.0
var _intended := 0.0
var _anchor := Vector2.ZERO
var _anchored := false
var _detour_left := 0.0
var _detour_dir := Vector2.ZERO
var _side := 1.0
var _chain := 0
var _since_last := 99.0


## Velocidade a usar neste quadro: a pedida, ou o desvio lateral em curso. Chamar so quando o inimigo vai andar.
func step(enemy: Node2D, delta: float, wanted: Vector2) -> Vector2:
	if not enabled:
		return wanted
	_since_last += delta
	if _detour_left > 0.0:
		_detour_left -= delta
		return _detour_dir * wanted.length()
	if wanted.length_squared() < 1.0:
		return wanted
	if not _anchored:
		_anchor = enemy.global_position
		_anchored = true
	_elapsed += delta
	_intended += wanted.length() * delta
	if _elapsed >= WINDOW:
		var moved := enemy.global_position.distance_to(_anchor)
		var stuck := moved < _intended * MIN_PROGRESS
		reset_window()
		if stuck:
			_begin_detour(wanted)
			return _detour_dir * wanted.length()
	return wanted


func reset_window() -> void:
	_elapsed = 0.0
	_intended = 0.0
	_anchored = false


func _begin_detour(wanted: Vector2) -> void:
	_chain = _chain + 1 if _since_last <= CHAIN_WINDOW else 1
	_since_last = 0.0
	if _chain > 1 and (_chain - 1) % SWITCH_SIDE_AFTER == 0:
		_side = -_side
	recoveries += 1
	var forward := wanted.normalized()
	_detour_dir = (forward.orthogonal() * _side + forward * 0.25).normalized()
	_detour_left = minf(DETOUR_BASE * float(_chain), DETOUR_MAX)
