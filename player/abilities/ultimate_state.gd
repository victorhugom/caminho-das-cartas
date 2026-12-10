class_name UltimateState
extends RefCounted
## A Ultimate do Maguinho (Sprint 10): a transformacao monstruosa. INDEPENDENTE do baralho e da mana: nao ocupa slot da
## mao, nao e sorteada nem embaralhada; so existe depois que o Maguinho integra a sombra do Monstro
## (desbloqueio narrativo)
## e carrega por ABATES (nunca por tempo). Vive na run (RunState.ultimate): trocar de cena nao a perde;
## uma run nova a zera.
## Os numeros (abates para carregar, duracao da forma) estao em AbilityTuning (Sprint 12 balanceia ali).

signal changed
signal unlocked
signal activated

var is_unlocked := false
## abates acumulados na carga atual (fracionario: o peso de cada abate vem do chamador)
var kills := 0.0
var activations := 0


func needed() -> float:
	return AbilityTuning.ULTIMATE_KILLS_TO_CHARGE


## 0..1
func fraction() -> float:
	return clampf(kills / maxf(needed(), 0.001), 0.0, 1.0)


func is_ready() -> bool:
	return is_unlocked and kills >= needed() - 1e-6


func unlock() -> void:
	if is_unlocked:
		return
	is_unlocked = true
	unlocked.emit()
	changed.emit()


## um abate comum carrega; antes do desbloqueio nada acumula; cheia, nao passa do maximo
func add_kill(weight := 1.0) -> void:
	if not is_unlocked or is_ready():
		return
	kills = minf(kills + weight, needed())
	changed.emit()


## so a demonstracao controlada e os testes enchem a carga direto
func fill() -> void:
	if not is_unlocked:
		return
	kills = needed()
	changed.emit()


## gasta a carga inteira e devolve true se estava pronta
func consume() -> bool:
	if not is_ready():
		return false
	kills = 0.0
	activations += 1
	activated.emit()
	changed.emit()
	return true
