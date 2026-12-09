# gdlint: disable=max-returns
extends SceneTree
## Cria/edita variantes de inimigo (`enemies/defs/<id>.tres`) pelo ResourceSaver: tools/new-enemy.ps1 e edit-enemy.ps1.
## Entrada: --config <json>: objeto ou lista de {"id": "...", "from": "<base, opcional>", "set": {campo: valor}}.
## Valores: numero, bool, texto, "#rrggbb" (Color), "res://...png" (Texture2D), attack_behavior = STRAIGHT|HOMING|MELEE.
## Valida antes de gravar; preserva o resto. Saida: ENEMY_OK / ENEMY_CHANGE / ENEMY_ERROR / ENEMY_SHOW / ENEMY_LIST.

const DIR := "res://enemies/defs/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var spec_path := ""
	var show_id := ""
	var list := false
	for i in args.size():
		if args[i] == "--config":
			spec_path = args[i + 1]
		elif args[i] == "--show":
			show_id = args[i + 1]
		elif args[i] == "--list":
			list = true
	var code := 0
	if list:
		code = _list()
	elif show_id != "":
		code = _show(show_id)
	else:
		code = _apply(spec_path)
	quit(code)


func _dump(def: EnemyDefinition) -> Dictionary:
	var out := {}
	for prop in def.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_EDITOR and prop["name"] != "script":
			var value: Variant = def.get(prop["name"])
			if value is Color:
				value = "#" + (value as Color).to_html(false)
			elif value is Texture2D:
				value = (value as Texture2D).resource_path
			elif prop["name"] == "attack_behavior":
				value = EnemyDefinition.Attack.keys()[value]
			out[prop["name"]] = value
	return out


func _list() -> int:
	for id in EnemyCatalog.ids():
		var def := EnemyCatalog.get_def(id)
		print(
			(
				"ENEMY_LIST %s family=%s tier=%d hp=%d speed_x=%s dmg=%d attack=%s"
				% [
					id,
					def.family,
					def.tier,
					def.max_health,
					def.speed_scale,
					def.damage,
					EnemyDefinition.Attack.keys()[def.attack_behavior]
				]
			)
		)
	return 0


func _show(id: String) -> int:
	var def := EnemyCatalog.get_def(StringName(id))
	if def == null:
		print("ENEMY_ERROR variant not found: ", id)
		return 1
	print("ENEMY_SHOW ", JSON.stringify(_dump(def)))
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
	var def: EnemyDefinition
	if entry.has("from"):
		var base := EnemyCatalog.get_def(StringName(String(entry["from"])))
		if base == null:
			print("ENEMY_ERROR base not found: ", entry["from"])
			return false
		def = base.duplicate() as EnemyDefinition
		def.id = StringName(id)
	elif ResourceLoader.exists(path):
		def = load(path) as EnemyDefinition
	else:
		def = EnemyDefinition.new()
		def.id = StringName(id)
	var settings: Dictionary = entry.get("set", {})
	for key: String in settings:
		if not (key in def):
			print("ENEMY_ERROR unknown field: ", key)
			return false
		var old: Variant = def.get(key)
		var value: Variant = settings[key]
		if key == "attack_behavior":
			if not EnemyDefinition.Attack.has(String(value)):
				print("ENEMY_ERROR attack_behavior must be one of ", EnemyDefinition.Attack.keys())
				return false
			value = EnemyDefinition.Attack[String(value)]
		elif old is Color:
			value = Color(String(value))
		elif old is Texture2D or (old == null and (key.ends_with("_sheet") or key.begins_with("aura_"))):
			value = null if String(value) == "" else (load(String(value)) as Texture2D)
			if value == null and String(settings[key]) != "":
				print("ENEMY_ERROR texture not found for ", key)
				return false
		elif old is Vector2:
			value = Vector2(float(value[0]), float(value[1]))  # [x, y]
		elif old is StringName:
			value = StringName(String(value))
		elif old is int:
			value = int(value)
		elif old is float:
			value = float(value)
		def.set(key, value)
		print("ENEMY_CHANGE %s.%s: %s -> %s" % [id, key, old, def.get(key)])
	var problems := def.problems()
	if not problems.is_empty():
		for problem in problems:
			print("ENEMY_ERROR %s: %s" % [id, problem])
		return false
	var err := ResourceSaver.save(def, path)
	if err != OK:
		print("ENEMY_ERROR could not save ", path, " (", err, ")")
		return false
	print("ENEMY_OK ", id)
	return true
