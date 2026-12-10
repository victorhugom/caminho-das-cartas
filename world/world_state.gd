class_name WorldState
extends RefCounted
## Estado do percurso do Mundo do Vazio DENTRO de uma run (Sprint 09C). Vive em RunState.world: sobrevive a troca
## de cena,
## morre com a run (nova run = tudo de novo). Nunca vai para o perfil permanente.

enum Encounter { READY, ACTIVE, CLEARED }

var encounters: Dictionary = {}  # id -> {"state": int, "spawned": int, "killed": int, "reward_claimed": bool}
var claimed: Dictionary = {}  # recompensas/recuperacoes de uso unico (chave estavel -> true)
var time_by_region: Dictionary = {}  # region id -> segundos de jogo dentro dela
var visits: Dictionary = {}  # region id -> quantas vezes entrou
var kills_by_id: Dictionary = {}  # enemy id -> abates
var current_region := ""
var dungeon_return: Dictionary = {}  # {"region": id, "entrance": no} da entrada usada; a saida da dungeon volta para la
var arrival := ""  # id do portal por onde o jogador chegou ("" = marcador de inicio da regiao)
var debug_jumps := 0  # saltos de depuracao (so playtest); nunca em release
var started_msec := 0


func entry(id: StringName) -> Dictionary:
	if not encounters.has(id):
		encounters[id] = {"state": Encounter.READY, "spawned": 0, "killed": 0, "reward_claimed": false}
	return encounters[id]


func state_of(id: StringName) -> Encounter:
	return int(entry(id)["state"]) as Encounter


func set_state(id: StringName, value: Encounter) -> void:
	entry(id)["state"] = value


func is_cleared(id: StringName) -> bool:
	return state_of(id) == Encounter.CLEARED


func claim(key: String) -> bool:
	if claimed.has(key):
		return false
	claimed[key] = true
	return true


func is_claimed(key: String) -> bool:
	return claimed.has(key)


func add_time(region_id: String, seconds: float) -> void:
	time_by_region[region_id] = float(time_by_region.get(region_id, 0.0)) + seconds


func count_kill(enemy_id: String) -> void:
	kills_by_id[enemy_id] = int(kills_by_id.get(enemy_id, 0)) + 1


func total_kills() -> int:
	var sum := 0
	for key: Variant in kills_by_id:
		sum += int(kills_by_id[key])
	return sum
