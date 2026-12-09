extends SceneTree
## Creates one CardDefinition (.tres) from a JSON config, through ResourceSaver (never by editing text). Run by
## tools\new-card.ps1 inside the testbed copy of the project:
##   godot --headless --path <testbed> -s res://tools/new_card.gd -- --config <file.json>
## Prints one result line: `NEWCARD_OK <res path>` or `NEWCARD_ERROR <message>` (one per problem); exit code 0 / 1.
## Config keys: id, name, description, element, rarity, damage, mana, cooldown, range_min, range_max, area_radius,
## delivery (projectile|sequential|meteor|area_burst), params {module field: value}, from (an existing card id: catalog
## or original, used as template), art {card_bg, card_icon, sheet_dir}, sounds {cast, travel, impact},
## experimental, placeholder, playtest_reserve, in_collection, provisional. See docs/card-creation.md.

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


## Duplicates an existing card: a catalog card (CardDefinition) or one of the original cards (built from its
## AbilityDef).
func _from_template(source: String, errors: PackedStringArray) -> CardDefinition:
	var key := StringName(source)
	if CardCatalog.has(key):
		var copy := CardCatalog.card(key).duplicate(true) as CardDefinition
		copy.in_collection = false
		copy.playtest_reserve = false
		copy.experimental = true
		return copy
	var def := AbilityTuning.get_def(key)
	if def == null or not def.is_shot():
		errors.append("template '%s' is not a shot card of the catalog or of the original cards" % source)
		return null
	var card := CardDefinition.new()
	card.display_name = def.display_name
	card.description = def.description
	card.element = def.element
	card.damage_mult = def.damage_mult
	card.mana_cost = def.mana_cost
	card.cooldown = def.cooldown
	card.range_min = def.target_range_min
	card.range_max = def.target_range if def.get_module().ground_point() else 0.0
	card.area_radius = def.area_radius
	card.card_bg = def.card_art
	card.card_icon = def.card_icon
	card.sheet_dir = def.sheet_dir
	var module := def.get_module().duplicate() as DeliveryModule
	if module is ProjectileDelivery:  # original projectile cards keep their numbers in the AbilityDef
		var shot := module as ProjectileDelivery
		shot.count = def.projectiles
		shot.interval = def.shoot_interval
		shot.speed = def.projectile_speed
		shot.scale = def.projectile_scale
		shot.behavior = def.behavior
		shot.projectile_config = def.projectile_config
	card.delivery = module
	card.experimental = true
	card.in_collection = false
	card.playtest_reserve = false
	return card


func _apply(card: CardDefinition, cfg: Dictionary, errors: PackedStringArray) -> void:
	if cfg.has("name"):
		card.display_name = str(cfg["name"])
	if cfg.has("description"):
		card.description = str(cfg["description"])
	if cfg.has("element"):
		var elements := Enums.ELEMENTS.keys()
		var element := elements.find(str(cfg["element"]).capitalize())
		if element < 0:
			errors.append("unknown element '%s' (%s)" % [cfg["element"], ", ".join(elements)])
		else:
			card.element = element as Enums.ELEMENTS
	if cfg.has("rarity"):
		var rarities := CardDefinition.Rarity.keys()
		var rarity := rarities.find(str(cfg["rarity"]).to_upper())
		if rarity < 0:
			errors.append("unknown rarity '%s' (%s)" % [cfg["rarity"], ", ".join(rarities)])
		else:
			card.rarity = rarity as CardDefinition.Rarity
	for pair: Array in [
		["damage", "damage_mult"],
		["mana", "mana_cost"],
		["cooldown", "cooldown"],
		["range_min", "range_min"],
		["range_max", "range_max"],
		["area_radius", "area_radius"],
	]:
		if cfg.has(pair[0]):
			card.set(pair[1], float(cfg[pair[0]]))
	for flag: String in ["experimental", "placeholder", "playtest_reserve", "in_collection", "provisional"]:
		if cfg.has(flag):
			card.set(flag, bool(cfg[flag]))
	if cfg.has("delivery"):
		var kind := StringName(str(cfg["delivery"]))
		var module := DeliveryModule.create(kind)
		if module == null:
			errors.append("unknown delivery '%s' (%s)" % [kind, ", ".join(DeliveryModule.KINDS.keys())])
		else:
			card.delivery = module
	if card.delivery == null:
		errors.append("config needs a delivery (%s) or a template (from)" % ", ".join(DeliveryModule.KINDS.keys()))
		return
	_apply_params(card.delivery, cfg.get("params", {}), errors)
	var art: Dictionary = cfg.get("art", {})
	for key: String in art:
		var value := str(art[key])
		if key == "sheet_dir":
			card.sheet_dir = value
		elif key == "orbit_key":
			card.orbit_key = StringName(value)
		elif key in ["card_bg", "card_icon"]:
			card.set(key, _texture(value, errors))
		else:
			errors.append("unknown art key '%s' (card_bg, card_icon, sheet_dir, orbit_key)" % key)
	var sounds: Dictionary = cfg.get("sounds", {})
	for key: String in sounds:
		if key in ["cast", "travel", "impact"]:
			var stream := load(str(sounds[key])) as AudioStream
			if stream == null:
				errors.append("sound '%s' not found: %s" % [key, sounds[key]])
			else:
				card.set("sfx_" + key, stream)
		else:
			errors.append("unknown sound key '%s' (cast, travel, impact)" % key)
	# art left empty = explicit placeholder (only legal on experimental cards, which is the default of this tool)
	if (card.card_bg == null or card.card_icon == null) and not cfg.has("placeholder"):
		card.placeholder = true
	if not cfg.has("experimental") and not cfg.has("from"):
		card.experimental = true


func _apply_params(module: DeliveryModule, params: Dictionary, errors: PackedStringArray) -> void:
	var fields := {}
	for prop in module.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			fields[prop["name"]] = prop["type"]
	for key: String in params:
		if not fields.has(key):
			errors.append("unknown parameter '%s' for %s (%s)" % [key, module.kind_name(), ", ".join(fields.keys())])
			continue
		var value: Variant = params[key]
		match int(fields[key]):
			TYPE_INT:
				module.set(key, int(value))
			TYPE_FLOAT:
				module.set(key, float(value))
			TYPE_OBJECT:
				var resource := load(str(value))
				if resource == null:
					errors.append("parameter '%s': resource not found: %s" % [key, value])
				else:
					module.set(key, resource)
			_:
				module.set(key, value)


func _texture(path: String, errors: PackedStringArray) -> Texture2D:
	var texture := load(path) as Texture2D
	if texture == null:
		errors.append("texture not found: %s" % path)
	return texture
