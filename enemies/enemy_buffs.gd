class_name EnemyBuffs
extends Node2D
## (Node2D, nao Node: a marca verde e filha deste no e so herda a posicao do inimigo se o pai for um CanvasItem)
## Sprint 09B: componente de modificadores temporarios de um inimigo (filho "Buffs", criado sob demanda por `ensure`).
## Regras: nunca muda o atributo original (os scripts leem `damage_multiplier()`/`speed_multiplier()` na hora de usar);
## o mesmo encantamento NAO acumula (varios Xamas ou reaplicacoes = a mesma intensidade; so renova o tempo); cada fonte
## sustenta o efeito por `duration` s e o efeito acaba quando nao resta fonte valida (fonte morta, liberada ou
## expirada).
## Quem recebe varios efeitos distintos usa o MAIOR multiplicador de cada atributo (sem produto).

signal applied(spec: EnemyBuffSpec)
signal renewed(spec: EnemyBuffSpec)
## reason: "expired" (acabou o tempo) | "dispelled" (a fonte morreu/sumiu)
signal ended(spec: EnemyBuffSpec, reason: String)

## segundos finais em que a marca pisca (aviso de que o encantamento vai acabar)
const WARN_SECONDS := 1.0

## id do efeito -> {"spec": EnemyBuffSpec, "sources": {instance_id: segundos restantes}}
var _entries := {}
var _melee: MeleeCollisionBox
var _mark: EnemyBuffMark


static func of(enemy: Node) -> EnemyBuffs:
	return enemy.get_node_or_null("Buffs") as EnemyBuffs


static func ensure(enemy: Node) -> EnemyBuffs:
	var existing := of(enemy)
	if existing != null:
		return existing
	var buffs := EnemyBuffs.new()
	buffs.name = "Buffs"
	enemy.add_child(buffs)
	return buffs


## Aplica (ou renova) `spec` vindo de `source`. Devolve true se o efeito era novo neste inimigo.
func apply(spec: EnemyBuffSpec, source: Node) -> bool:
	if not is_instance_valid(source):
		return false
	var entry: Dictionary = _entries.get(spec.id, {})
	var is_new := entry.is_empty()
	if is_new:
		entry = {"spec": spec, "sources": {}}
		_entries[spec.id] = entry
	(entry["sources"] as Dictionary)[source.get_instance_id()] = spec.duration
	_refresh()
	if is_new:
		applied.emit(spec)
	else:
		renewed.emit(spec)
	return is_new


func is_active(id: StringName = &"") -> bool:
	return not _entries.is_empty() if id == &"" else _entries.has(id)


## segundos restantes do efeito (o maior entre as fontes); 0 se inativo
func remaining(id: StringName) -> float:
	var entry: Dictionary = _entries.get(id, {})
	var best := 0.0
	for left: float in (entry.get("sources", {}) as Dictionary).values():
		best = maxf(best, left)
	return best


func source_count(id: StringName) -> int:
	return ((_entries.get(id, {}) as Dictionary).get("sources", {}) as Dictionary).size()


func damage_multiplier() -> float:
	var best := 1.0
	for entry: Dictionary in _entries.values():
		best = maxf(best, (entry["spec"] as EnemyBuffSpec).damage_multiplier)
	return best


func speed_multiplier() -> float:
	var best := 1.0
	for entry: Dictionary in _entries.values():
		best = maxf(best, (entry["spec"] as EnemyBuffSpec).speed_multiplier)
	return best


## Remove a contribuicao de uma fonte (ex.: o Xama morreu). O efeito acaba se ela era a unica.
func remove_source(source: Node) -> void:
	if source == null:
		return
	var source_id := source.get_instance_id()
	for id: StringName in _entries.keys():
		var sources: Dictionary = _entries[id]["sources"]
		if sources.erase(source_id):
			_end_if_empty(id, "dispelled")
	_refresh()


func clear() -> void:
	for id: StringName in _entries.keys():
		_entries[id]["sources"].clear()
		_end_if_empty(id, "dispelled")
	_refresh()


func _process(delta: float) -> void:
	if _entries.is_empty():
		return
	for id: StringName in _entries.keys():
		var sources: Dictionary = _entries[id]["sources"]
		var reason := ""
		for source_id: int in sources.keys():
			sources[source_id] -= delta
			var source := instance_from_id(source_id) as Node
			if not is_instance_valid(source) or bool(source.get("is_dying")):
				sources.erase(source_id)
				reason = "dispelled"
			elif sources[source_id] <= 0.0:
				sources.erase(source_id)
				if reason == "":
					reason = "expired"
		if sources.is_empty():
			_end_if_empty(id, reason if reason != "" else "expired")
	_refresh()


func _end_if_empty(id: StringName, reason: String) -> void:
	var entry: Dictionary = _entries.get(id, {})
	if entry.is_empty() or not (entry["sources"] as Dictionary).is_empty():
		return
	_entries.erase(id)
	ended.emit(entry["spec"], reason)


## o golpe corpo a corpo le o multiplicador da caixa (o dano base continua o da cena/variante)
func _refresh() -> void:
	if _melee == null or not is_instance_valid(_melee):
		_melee = get_parent().get_node_or_null("MeleeCollisionBox") as MeleeCollisionBox
	if _melee != null:
		_melee.damage_multiplier = damage_multiplier()


func _exit_tree() -> void:
	if _melee != null and is_instance_valid(_melee):
		_melee.damage_multiplier = 1.0


func _ready() -> void:
	_mark = EnemyBuffMark.new()
	_mark.buffs = self
	add_child(_mark)
