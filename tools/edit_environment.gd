extends SceneTree
## Cria/edita perfis ambientais (`environment/profiles/<id>.tres`) pelo ResourceSaver: tools/edit-environment.ps1.
## Entrada: --config <json>: objeto ou lista de {"id": "...", "from": "<base, opcional>", "set": {campo: valor}}.
## Valores: numero, bool, texto, "#rrggbb" (Color), lista de textos (props). Valida antes de gravar; preserva o resto.
## Saida: linhas EDITENV_OK <id> | EDITENV_CHANGE ... | EDITENV_ERROR ... | EDITENV_SHOW <json>

const DIR := "res://environment/profiles/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var spec_path := ""
	var show_id := ""
	for i in args.size():
		if args[i] == "--config":
			spec_path = args[i + 1]
		elif args[i] == "--show":
			show_id = args[i + 1]
	var code := 0
	if show_id != "":
		code = _show(show_id)
	else:
		code = _apply(spec_path)
	quit(code)


func _show(id: String) -> int:
	var profile := load(DIR + id + ".tres") as EnvironmentProfile
	if profile == null:
		print("EDITENV_ERROR profile not found: ", id)
		return 1
	var out := {}
	for prop in profile.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_EDITOR and prop["name"] != "script":
			var value: Variant = profile.get(prop["name"])
			out[prop["name"]] = ("#" + (value as Color).to_html(false)) if value is Color else value
	print("EDITENV_SHOW ", JSON.stringify(out))
	return 0


func _apply(spec_path: String) -> int:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	var specs: Array = parsed if parsed is Array else [parsed]
	var failed := false
	for spec: Dictionary in specs:
		var id: String = spec.get("id", "")
		var base_id: String = spec.get("from", id)
		var base := load(DIR + base_id + ".tres") as EnvironmentProfile
		var profile: EnvironmentProfile = (
			base.duplicate() as EnvironmentProfile if base != null else EnvironmentProfile.new()
		)
		if base == null and spec.has("from"):
			print("EDITENV_ERROR base profile not found: ", base_id)
			failed = true
			continue
		profile.id = StringName(id)
		var changes := _set_all(profile, spec.get("set", {}))
		var problems := profile.problems()
		if not problems.is_empty():
			for problem in problems:
				print("EDITENV_ERROR ", id, ": ", problem)
			failed = true
			continue
		profile.take_over_path(DIR + id + ".tres")
		var err := ResourceSaver.save(profile, DIR + id + ".tres")
		if err != OK:
			print("EDITENV_ERROR could not save ", id, " (", err, ")")
			failed = true
			continue
		for change in changes:
			print("EDITENV_CHANGE ", id, ": ", change)
		print("EDITENV_OK ", id)
	return 1 if failed else 0


func _set_all(profile: EnvironmentProfile, values: Dictionary) -> Array[String]:
	var changes: Array[String] = []
	var known := {}
	for prop in profile.get_property_list():
		known[prop["name"]] = prop
	for key: String in values:
		if not known.has(key):
			print("EDITENV_ERROR unknown field: ", key)
			continue
		var raw: Variant = values[key]
		var current: Variant = profile.get(key)
		var value: Variant = raw
		if current is Color:
			value = Color(str(raw))
		elif current is StringName:
			value = StringName(str(raw))
		elif current is int:
			value = int(raw)
		elif current is float:
			value = float(raw)
		elif key == "props" or key == "rim_props":
			var list: Array[StringName] = []
			for item in raw:
				list.append(StringName(str(item)))
			value = list
		profile.set(key, value)
		changes.append("%s = %s" % [key, str(value)])
	return changes
