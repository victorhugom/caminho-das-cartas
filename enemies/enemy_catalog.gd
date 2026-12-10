class_name EnemyCatalog
extends RefCounted
## Sprint 09A: registro das variantes de inimigo (`enemies/defs/*.tres`). Mapas, testes, arena de playtest e a
## Sprint 09B criam inimigos por aqui: `EnemyCatalog.spawn(&"eye_t2", parent, position)`.
## As cenas originais (enemyEye.tscn, enemyTriEye.tscn) continuam validas sem definicao: sao o tier 1.

const DIR := "res://enemies/defs/"


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for file in dir.get_files():
		var name := file.trim_suffix(".remap")
		if name.ends_with(".tres"):
			out.append(StringName(name.trim_suffix(".tres")))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


static func get_def(id: StringName) -> EnemyDefinition:
	var path := DIR + String(id) + ".tres"
	return load(path) as EnemyDefinition if ResourceLoader.exists(path) else null


static func all() -> Array[EnemyDefinition]:
	var out: Array[EnemyDefinition] = []
	for id in ids():
		var def := get_def(id)
		if def != null:
			out.append(def)
	return out


## definicoes de uma familia, em ordem de tier
static func family(name: StringName) -> Array[EnemyDefinition]:
	var out: Array[EnemyDefinition] = []
	for def in all():
		if def.family == name:
			out.append(def)
	out.sort_custom(func(a: EnemyDefinition, b: EnemyDefinition) -> bool: return a.tier < b.tier)
	return out


## Instancia a cena base da variante e a configura ANTES de entrar na arvore (o `_ready` do inimigo aplica a definicao).
## Devolve o inimigo ja adicionado em `parent`, ou null se o id nao existe.
static func spawn(id: StringName, parent: Node, world_position: Vector2) -> Node2D:
	var def := get_def(id)
	if def == null:
		push_warning("EnemyCatalog: variante desconhecida '%s'" % id)
		return null
	var enemy := (load(def.scene_path) as PackedScene).instantiate() as Node2D
	enemy.set(&"definition", def)
	parent.add_child(enemy)
	enemy.global_position = world_position
	EnemyMaterialization.begin(enemy)  # no-op while materialization is disabled (the shipped default)
	return enemy
