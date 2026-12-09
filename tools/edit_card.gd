extends SceneTree
## Edits ONE existing CardDefinition (.tres) in place, or prints it, through ResourceSaver (never by editing text).
## Run by tools\edit-card.ps1 inside the testbed copy of the project:
##   godot --headless --path <testbed> -s res://tools/edit_card.gd -- --id <id> [--config <json>] [--show] [--dry-run]
## Prints `EDITCARD_SHOW <json>` / `EDITCARD_CHANGE <field>: <old> -> <new>` / `EDITCARD_OK <path>` (or
## `EDITCARD_DRYRUN_OK`) / `EDITCARD_ERROR <problem>`; exit code 0 / 1. The card is loaded, changed and saved back:
## every value that is not in the config stays as it was, and the resource uid in the file header is preserved.

const DIR := "res://cards/defs/"


func _initialize() -> void:
	var errors := _run()
	for error in errors:
		print("EDITCARD_ERROR ", error)
	quit(0 if errors.is_empty() else 1)


func _arg(name: String) -> String:
	var args := OS.get_cmdline_user_args()
	var at := args.find(name)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else ""


func _run() -> PackedStringArray:
	var errors := PackedStringArray()
	var id := _arg("--id")
	var path := DIR + id + ".tres"
	var card := _load_card(id, path, errors)
	if card == null:
		return errors
	var before := CardEditor.describe(card)
	if OS.get_cmdline_user_args().has("--show"):
		print("EDITCARD_SHOW ", JSON.stringify(before))
		return errors
	var cfg := _read_config(errors)
	cfg.erase("id")  # the id is the persistent identifier: it never changes
	if errors.is_empty():
		CardEditor.apply(card, cfg, errors)
	if errors.is_empty():
		errors.append_array(CardCatalog.validate(card, id))
	if not errors.is_empty():
		return errors
	_print_changes(before, CardEditor.describe(card))
	if OS.get_cmdline_user_args().has("--dry-run"):
		print("EDITCARD_DRYRUN_OK ", path)
		return errors
	_save(card, path, errors)
	return errors


func _load_card(id: String, path: String, errors: PackedStringArray) -> CardDefinition:
	if id == "" or not FileAccess.file_exists(path):
		errors.append("card '%s' not found (%s)" % [id, path])
		return null
	var card := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardDefinition
	if card == null:
		errors.append("%s is not a CardDefinition" % path)
	return card


func _read_config(errors: PackedStringArray) -> Dictionary:
	var file := _arg("--config")
	if file == "":
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not parsed is Dictionary:
		errors.append("the config is not a valid JSON object")
		return {}
	return parsed


func _print_changes(before: Dictionary, after: Dictionary) -> void:
	var changed := 0
	for key: String in after:
		if after[key] != before.get(key):
			changed += 1
			print("EDITCARD_CHANGE ", key, ": ", JSON.stringify(before.get(key)), " -> ", JSON.stringify(after[key]))
	if changed == 0:
		print("EDITCARD_NOCHANGE")


func _save(card: CardDefinition, path: String, errors: PackedStringArray) -> void:
	var uid := _header_uid(path)
	var code := ResourceSaver.save(card, path)
	if code != OK:
		errors.append("could not save %s (error %d)" % [path, code])
		return
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)  # the identifier of the resource file survives the edit
	print("EDITCARD_OK ", path)


func _header_uid(path: String) -> int:
	var head := FileAccess.get_file_as_string(path).get_slice("\n", 0)
	var at := head.find('uid="')
	if at < 0:
		return ResourceUID.INVALID_ID
	return ResourceUID.text_to_id(head.substr(at + 5).get_slice('"', 0))
