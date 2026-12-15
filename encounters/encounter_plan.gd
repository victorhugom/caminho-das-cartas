class_name EncounterPlan
extends RefCounted
## Logica PURA (sem cena) de um encontro finito: qual inimigo e o proximo, quanto resta, quando acabou.
## Contabilidade: gerados (spawned) + pendentes (reservados no telegraph) nunca passam do orcamento; vivos nunca passam
## de max_alive; terminou = orcamento esgotado E zero vivos E zero pendentes.

var definition: EncounterDefinition
var remaining: Dictionary = {}  # id -> quantos ainda faltam aparecer
var spawned := 0
var pending := 0
var alive := 0
var killed := 0
var lost := 0  # inimigos que saíram da cena sem morrer (invalidos); contam como baixa sem pagar nada
var alive_by_id: Dictionary = {}
var _queue: Array[String] = []


func _init(def: EncounterDefinition) -> void:
	definition = def
	for key: Variant in def.budget:
		if int(def.budget[key]) > 0:
			remaining[String(key)] = int(def.budget[key])
	_queue = _build_queue()


## Ordem fixa e deterministica: primeiro a introducao (uma de cada variante na ordem pedida), depois o resto sorteado
## com a semente do encontro. `intro_after` e `max_alive_per_id` sao aplicados ao escolher, nao aqui.
func _build_queue() -> Array[String]:
	var counts := remaining.duplicate()
	var out: Array[String] = []
	for entry in definition.intro_order:
		if int(counts.get(entry, 0)) > 0:
			out.append(entry)
			counts[entry] = int(counts[entry]) - 1
	var rest: Array[String] = []
	var ids: Array = counts.keys()
	ids.sort()  # ordem estavel independente do dicionario
	for key: Variant in ids:
		for i in int(counts[key]):
			rest.append(String(key))
	var rng := RandomNumberGenerator.new()
	rng.seed = definition.seed_value
	for i in range(rest.size() - 1, 0, -1):  # Fisher-Yates com a semente do encontro
		var j := rng.randi_range(0, i)
		var tmp := rest[i]
		rest[i] = rest[j]
		rest[j] = tmp
	out.append_array(rest)
	return out


## RC2: coming back to a region left half-way. Enemies already killed (per id) are paid and gone: they leave the
## budget, so leaving and returning never refills it and never duplicates a reward. The queue is rebuilt from the rest
## (same seed: deterministic).
func apply_progress(killed_by_id: Dictionary) -> void:
	for key: Variant in killed_by_id:
		var id := String(key)
		var count := mini(int(killed_by_id[key]), int(remaining.get(id, 0)))
		if count <= 0:
			continue
		remaining[id] = int(remaining[id]) - count
		spawned += count
		killed += count
	_queue = _build_queue()


func total() -> int:
	return definition.total()


func left_to_reserve() -> int:
	return total() - spawned - pending


func budget_spent() -> bool:
	return left_to_reserve() <= 0


func has_room() -> bool:
	return alive + pending < definition.max_alive and left_to_reserve() > 0


## Proximo id que pode aparecer agora, respeitando introducao tardia e teto por id; "" = ninguem agora.
## NAO reserva: use reserve(). Se so sobram ids bloqueados mas nenhum esta vivo, o bloqueio e ignorado (nao trava).
func peek_next() -> String:
	if not has_room():
		return ""
	var emitted := spawned + pending
	for index in _queue.size():
		var candidate := _queue[index]
		if _allowed(candidate, emitted):
			return candidate
	# nada permitido agora: so vale ignorar o bloqueio por "intro_after" se ninguem mais pode aparecer
	if alive + pending == 0 and not _queue.is_empty():
		return _queue[0]
	return ""


func _allowed(enemy_id: String, emitted: int) -> bool:
	if emitted < int(definition.intro_after.get(enemy_id, 0)):
		return false
	var cap := int(definition.max_alive_per_id.get(enemy_id, 0))
	if cap > 0 and int(alive_by_id.get(enemy_id, 0)) + _pending_of(enemy_id) >= cap:
		return false
	return true


var _pending_ids: Array[String] = []


func _pending_of(enemy_id: String) -> int:
	return _pending_ids.count(enemy_id)


## Reserva uma vaga (comeca o telegraph). Devolve o id reservado ou "" se nao pode.
func reserve() -> String:
	var enemy_id := peek_next()
	if enemy_id == "":
		return ""
	_queue.remove_at(_queue.find(enemy_id))
	remaining[enemy_id] = int(remaining.get(enemy_id, 0)) - 1
	pending += 1
	_pending_ids.append(enemy_id)
	return enemy_id


## O inimigo reservado passou a existir.
func confirm(enemy_id: String) -> void:
	if pending > 0:
		pending -= 1
		_pending_ids.erase(enemy_id)
	spawned += 1
	alive += 1
	alive_by_id[enemy_id] = int(alive_by_id.get(enemy_id, 0)) + 1


## A reserva falhou (sem ponto valido): devolve o id para a fila, sem gastar orcamento.
func release(enemy_id: String) -> void:
	if pending > 0:
		pending -= 1
		_pending_ids.erase(enemy_id)
	remaining[enemy_id] = int(remaining.get(enemy_id, 0)) + 1
	_queue.push_front(enemy_id)


## Um inimigo vivo saiu de jogo. `died` = morreu em combate; senao e uma baixa invalida (sem recompensa propria).
func remove(enemy_id: String, died: bool) -> void:
	if alive <= 0:
		return
	alive -= 1
	alive_by_id[enemy_id] = maxi(int(alive_by_id.get(enemy_id, 0)) - 1, 0)
	if died:
		killed += 1
	else:
		lost += 1


func is_complete() -> bool:
	return budget_spent() and alive == 0 and pending == 0


## So Xamas (ou outros de suporte) restam vivos e nada mais vai aparecer: o jogador nao pode ter de caca-los.
func only_support_alive(support_ids: Array[String]) -> bool:
	if alive <= 0 or not budget_spent() or pending > 0:
		return false
	for key: Variant in alive_by_id:
		if int(alive_by_id[key]) > 0 and not support_ids.has(String(key)):
			return false
	return true


func snapshot() -> Dictionary:
	return {"spawned": spawned, "killed": killed, "lost": lost}
