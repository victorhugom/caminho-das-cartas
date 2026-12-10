class_name SoundCatalog
extends RefCounted
## Registro dos `audio/events/*.tres` (Sprint 11): `SoundCatalog.get_event(&"combat.hit_enemy")`. Um
## evento novo e so um .tres na pasta.
## Nada de caminho de arquivo de som nos scripts de gameplay: eles conhecem apenas o id do evento.

const DIR := "res://audio/events/"

static var _events: Dictionary = {}
static var _loaded := false


static func reload() -> void:
	_events.clear()
	_loaded = true
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	for file in dir.get_files():
		var name := file.trim_suffix(".remap")  # exportado: o .tres vira .tres.remap
		if not name.ends_with(".tres"):
			continue
		var event := load(DIR + name) as SoundEvent
		if event != null and not String(event.id).is_empty():
			_events[event.id] = event


static func get_event(id: StringName) -> SoundEvent:
	if not _loaded:
		reload()
	return _events.get(id) as SoundEvent


static func ids() -> Array[StringName]:
	if not _loaded:
		reload()
	var out: Array[StringName] = []
	for key: StringName in _events:
		out.append(key)
	out.sort()
	return out


## Todos os problemas de todos os eventos (vazio = catalogo integro).
static func problems() -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids():
		out.append_array((_events[id] as SoundEvent).problems())
	return out
