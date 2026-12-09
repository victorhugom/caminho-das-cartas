extends SceneTree
## Creates one CardDefinition (.tres) from a JSON config, through ResourceSaver (never by editing text). Run by
## tools\new-card.ps1 inside the testbed copy of the project:
##   godot --headless --path <testbed> -s res://tools/new_card.gd -- --config <file.json>
## Prints one result line: `NEWCARD_OK <res path>` or `NEWCARD_ERROR <message>` (one per problem); exit code 0 / 1.
## Config keys: id, name, description, element, rarity, damage, mana, cooldown, range_min, range_max, area_radius,
## delivery (projectile|sequential|meteor|area_burst), params {module field: value}, from (an existing card id: catalog
## or original, used as template), art {card_bg, card_icon, sheet_dir}, sounds {cast, travel, impact},
## experimental, placeholder, playtest_reserve, in_collection, provisional (same keys as CardEditor).
## See docs/card-creation.md.

const OUT_DIR := "res://cards/defs/"


func _initialize() -> void:
	var errors := _run()
	if errors.is_empty():
		quit(0)
	else:
		for error in errors:
			print("NEWCARD_ERROR ", error)
		quit(1)


func _run() -> PackedStringArray:
	var errors := PackedStringArray()
	var cfg := _read_config(errors)
	if not errors.is_empty():
		return errors
	var id := StringName(str(cfg.get("id", "")))
	var path := OUT_DIR + String(id) + ".tres"
	CardCatalog.reload()
	if FileAccess.file_exists(path) or CardCatalog.has(id):
		errors.append("card '%s' already exists (%s): refusing to overwrite; choose another id" % [id, path])
	if AbilityTuning.is_legacy_id(id):
		errors.append("id '%s' belongs to an original card or upgrade (persistent identifier)" % id)
	if not errors.is_empty():
		return errors
	var card := _build(cfg, id, errors)
	if not errors.is_empty():
		return errors
	errors.append_array(CardCatalog.validate(card, String(id)))
	if not errors.is_empty():
		return errors
	var code := ResourceSaver.save(card, path)
	if code != OK:
		return PackedStringArray(["could not save %s (error %d)" % [path, code]])
	print("NEWCARD_OK ", path)
	return errors


func _read_config(errors: PackedStringArray) -> Dictionary:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--config")
	if at < 0 or at + 1 >= args.size():
		errors.append("missing --config <file.json>")
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[at + 1]))
	if not parsed is Dictionary:
		errors.append("the config is not a valid JSON object")
		return {}
	if str((parsed as Dictionary).get("id", "")) == "":
		errors.append("config needs an id")
	return parsed


func _build(cfg: Dictionary, id: StringName, errors: PackedStringArray) -> CardDefinition:
	var card := _from_template(str(cfg["from"]), errors) if cfg.has("from") else CardDefinition.new()
	if card == null:
		return null
	card.id = id
	_apply(card, cfg, errors)
	return card


## Duplicates an existing card of the catalog (the six originals are catalog cards too). The copy is experimental and
## stays out of the collection and the reserves until its flags say otherwise.
func _from_template(source: String, errors: PackedStringArray) -> CardDefinition:
	var key := StringName(source)
	if not CardCatalog.has(key):
		errors.append("template '%s' is not a card of the catalog (%s)" % [source, ", ".join(CardCatalog.ordered_ids())])
		return null
	var copy := CardCatalog.card(key).duplicate(true) as CardDefinition
	copy.in_collection = false
	copy.playtest_reserve = false
	copy.experimental = true
	copy.sort_order = 100
	return copy


func _apply(card: CardDefinition, cfg: Dictionary, errors: PackedStringArray) -> void:
	CardEditor.apply(card, cfg, errors)
	if card.kind == AbilityDef.Kind.SHOT and card.delivery == null:
		errors.append("config needs a delivery (%s) or a template (from)" % ", ".join(DeliveryModule.KINDS.keys()))
		return
	# art left empty = explicit placeholder (only legal on experimental cards, which is the default of this tool)
	if (card.card_bg == null or card.card_icon == null) and not cfg.has("placeholder"):
		card.placeholder = true
	if not cfg.has("experimental") and not cfg.has("from"):
		card.experimental = true
