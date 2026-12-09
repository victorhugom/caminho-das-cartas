# gdlint: disable=max-returns
extends SceneTree
## Cria/edita encontros (`encounters/defs/<id>.tres`) e gera as cenas de regiao (`levels/world/*.tscn`) pelo Godot:
## tools/edit-encounter.ps1. Entrada --config <json>: objeto ou lista de {"id","from","set":{campo: valor}}.
## Valores: numero, bool, texto, dicionarios/listas JSON (budget, intro_after, max_alive_per_id, intro_order),
## activation = ENTER|MANUAL, reward = NONE|CARD|MANA_ORB|HEAL. Valida antes de gravar.
## Saida: ENC_OK / ENC_CHANGE / ENC_ERROR / ENC_SHOW / ENC_LIST / SCENE_OK.

const DIR := "res://encounters/defs/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var spec_path := ""
	var show_id := ""
	var mode := "apply"
	for i in args.size():
		if args[i] == "--config":
			spec_path = args[i + 1]
		elif args[i] == "--show":
			show_id = args[i + 1]
			mode = "show"
		elif args[i] == "--list":
			mode = "list"
		elif args[i] == "--regions":
			mode = "regions"
	var code := 0
	match mode:
		"list":
			code = _list()
		"show":
			code = _show(show_id)
		"regions":
			code = _regions()
		_:
			code = _apply(spec_path)
	quit(code)


func _dump(def: EncounterDefinition) -> Dictionary:
	var out := {}
	for prop in def.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_EDITOR and prop["name"] != "script":
			var value: Variant = def.get(prop["name"])
			if prop["name"] == "activation":
				value = EncounterDefinition.Activation.keys()[value]
			elif prop["name"] == "reward":
				value = EncounterDefinition.Reward.keys()[value]
			out[prop["name"]] = value
	out["total"] = def.total()
	return out


func _list() -> int:
	for id in EncounterCatalog.ids():
		var def := EncounterCatalog.get_def(id)
		print(
			(
				"ENC_LIST %s total=%d max_alive=%d interval=%s reward=%s"
				% [id, def.total(), def.max_alive, def.spawn_interval, EncounterDefinition.Reward.keys()[def.reward]]
			)
		)
	return 0


func _show(id: String) -> int:
	var def := EncounterCatalog.get_def(StringName(id))
	if def == null:
		print("ENC_ERROR encounter not found: ", id)
		return 1
	print("ENC_SHOW ", JSON.stringify(_dump(def)))
	return 0


func _apply(spec_path: String) -> int:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	var entries: Array = parsed if parsed is Array else [parsed]
	var failed := false
	for entry: Dictionary in entries:
		if not _apply_one(entry):
			failed = true
	return 1 if failed else 0


func _apply_one(entry: Dictionary) -> bool:
	var id := String(entry.get("id", ""))
	var path := DIR + id + ".tres"
	var def: EncounterDefinition
	if entry.has("from"):
		var base := EncounterCatalog.get_def(StringName(String(entry["from"])))
		if base == null:
			print("ENC_ERROR base not found: ", entry["from"])
			return false
		def = base.duplicate(true) as EncounterDefinition
		def.id = StringName(id)
	elif ResourceLoader.exists(path):
		def = (load(path) as EncounterDefinition).duplicate(true) as EncounterDefinition
	else:
		def = EncounterDefinition.new()
		def.id = StringName(id)
	var settings: Dictionary = entry.get("set", {})
	for key: String in settings:
		if not (key in def):
			print("ENC_ERROR unknown field: ", key)
			return false
		var old: Variant = def.get(key)
		var value: Variant = settings[key]
		if key == "activation":
			if not EncounterDefinition.Activation.has(String(value)):
				print("ENC_ERROR activation must be one of ", EncounterDefinition.Activation.keys())
				return false
			value = EncounterDefinition.Activation[String(value)]
		elif key == "reward":
			if not EncounterDefinition.Reward.has(String(value)):
				print("ENC_ERROR reward must be one of ", EncounterDefinition.Reward.keys())
				return false
			value = EncounterDefinition.Reward[String(value)]
		elif key == "intro_order":
			var typed: Array[String] = []
			for item: Variant in value:
				typed.append(String(item))
			value = typed
		elif old is StringName:
			value = StringName(String(value))
		elif old is int:
			value = int(value)
		elif old is float:
			value = float(value)
		elif old is Dictionary:
			var clean := {}
			for k: Variant in value as Dictionary:
				clean[String(k)] = int((value as Dictionary)[k])
			value = clean
		def.set(key, value)
		print("ENC_CHANGE %s.%s: %s -> %s" % [id, key, old, def.get(key)])
	var problems := def.problems()
	if not problems.is_empty():
		for problem in problems:
			print("ENC_ERROR %s: %s" % [id, problem])
		return false
	var err := ResourceSaver.save(def, path)
	if err != OK:
		print("ENC_ERROR could not save ", path, " (", err, ")")
		return false
	print("ENC_OK ", id)
	return true


## Gera as cenas de regiao: so a raiz com o script `Region` e o `region_id` (todo o resto vem dos dados).
func _regions() -> int:
	var failed := false
	for id: String in WorldMap.REGIONS:
		var root := Region.new()
		root.name = "Region"
		root.region_id = id
		var packed := PackedScene.new()
		if packed.pack(root) != OK:
			print("ENC_ERROR could not pack ", id)
			failed = true
			continue
		var path: String = WorldMap.REGIONS[id]["scene"]
		if ResourceSaver.save(packed, path) != OK:
			print("ENC_ERROR could not save ", path)
			failed = true
			continue
		print("SCENE_OK ", path)
		root.free()
	return 1 if failed else 0
