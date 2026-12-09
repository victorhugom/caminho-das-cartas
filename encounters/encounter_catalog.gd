class_name EncounterCatalog
extends RefCounted
## Registro dos encontros (encounters/defs/<id>.tres), como EnemyCatalog. Tudo que e valido entra; o resto e
## ignorado e avisado.

const DIR := "res://encounters/defs/"

static var _cache: Dictionary = {}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for file in DirAccess.get_files_at(DIR):
		var clean := file.trim_suffix(".remap")
		if clean.ends_with(".tres"):
			out.append(StringName(clean.trim_suffix(".tres")))
	out.sort()
	return out


static func has(id: StringName) -> bool:
	return get_def(id) != null


static func get_def(id: StringName) -> EncounterDefinition:
	if _cache.has(id):
		return _cache[id]
	var path := DIR + String(id) + ".tres"
	if not ResourceLoader.exists(path):
		return null
	var def := load(path) as EncounterDefinition
	if def != null:
		_cache[id] = def
	return def


static func clear_cache() -> void:
	_cache.clear()
