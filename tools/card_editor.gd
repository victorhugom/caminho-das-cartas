class_name CardEditor
extends RefCounted
## Shared by tools\new-card.ps1 and tools\edit-card.ps1 (Sprint 06): turns the JSON config of a card into changes on a
## CardDefinition and back (`describe`). Works on a LOADED resource, so editing never regenerates a card from defaults.
## Config keys: name, description, element, rarity, kind, sort_order, damage, mana, cooldown, range_min, range_max,
## area_radius, uses, delivery (replaces the module), params {module field: value}, effect_params {effect field: value},
## art {card_bg, card_icon, sheet_dir, orbit_key}, sounds {cast, travel, impact}, flags (experimental, placeholder,
## playtest_reserve, in_collection, provisional) and `set` {"mana_cost": 3, "delivery.count": 2, "effect.amount": 4}
## (any property of the card, or "delivery." / "effect." + a field of the module / effect). tools/ never ships.

const ALIASES := [
	["damage", "damage_mult"],
	["mana", "mana_cost"],
	["cooldown", "cooldown"],
	["charges", "charges_per_activation"],
	["range_min", "range_min"],
	["range_max", "range_max"],
	["area_radius", "area_radius"],
	["uses", "uses"],
	["sort_order", "sort_order"],
]
const FLAGS := ["experimental", "placeholder", "playtest_reserve", "in_collection", "provisional"]
const MODULE_SKIP := ["resource_local_to_scene", "resource_name", "resource_path", "script"]


## The whole configuration of a card as JSON-friendly data (same shape `apply` reads).
static func describe(card: CardDefinition) -> Dictionary:
	var out := {
		"id": String(card.id),
		"name": card.display_name,
		"short_name": card.short_name,
		"description": card.description,
		"kind": AbilityDef.Kind.keys()[card.kind],
		"element": String(Enums.ELEMENTS.keys()[card.element]),
		"rarity": String(CardDefinition.Rarity.keys()[card.rarity]),
		"sort_order": card.sort_order,
		"damage": card.damage_mult,
		"mana": card.mana_cost,
		"cooldown": card.cooldown,
		"charges": card.charges_per_activation,
		"range_min": card.range_min,
		"range_max": card.range_max,
		"area_radius": card.area_radius,
		"uses": card.uses,
		"art":
		{
			"card_bg": _path(card.card_bg),
			"card_icon": _path(card.card_icon),
			"face_art": _path(card.face_art),
			"sheet_dir": card.sheet_dir,
			"orbit_key": String(card.orbit_key),
		},
		"sounds": {"cast": _path(card.sfx_cast), "travel": _path(card.sfx_travel), "impact": _path(card.sfx_impact)},
	}
	for flag: String in FLAGS:
		out[flag] = card.get(flag)
	if card.delivery != null:
		out["delivery"] = String(card.delivery.kind_name())
		out["params"] = _fields(card.delivery)
	if card.effect != null:
		out["effect"] = card.effect.get_script().resource_path.get_file().get_basename()
		out["effect_params"] = _fields(card.effect)
	return out


## Applies a config to the card; every problem goes to `errors` (the card may be half-changed then: do not save it).
static func apply(card: CardDefinition, cfg: Dictionary, errors: PackedStringArray) -> void:
	if cfg.has("name"):
		card.display_name = str(cfg["name"])
	if cfg.has("short_name"):
		card.short_name = str(cfg["short_name"])
	if cfg.has("description"):
		card.description = str(cfg["description"])
	_enum(card, "element", "element", cfg, errors)
	_enum(card, "rarity", "rarity", cfg, errors)
	_enum(card, "kind", "kind", cfg, errors)
	for pair: Array in ALIASES:
		if cfg.has(pair[0]):
			_assign(card, pair[1], cfg[pair[0]], errors)
	for flag: String in FLAGS:
		if cfg.has(flag):
			card.set(flag, bool(cfg[flag]))
	if cfg.has("delivery"):
		var module := DeliveryModule.create(StringName(str(cfg["delivery"])))
		if module == null:
			errors.append("unknown delivery '%s' (%s)" % [cfg["delivery"], ", ".join(DeliveryModule.KINDS.keys())])
		elif card.delivery == null or card.delivery.kind_name() != module.kind_name():
			card.delivery = module  # a different kind starts from that module's defaults; the same kind keeps its values
	_fields_from(card.delivery, cfg.get("params", {}), "params", errors)
	if cfg.has("effect_params") and card.effect == null:
		errors.append("effect_params: the card has no effect")
	_fields_from(card.effect, cfg.get("effect_params", {}), "effect_params", errors)
	_art(card, cfg.get("art", {}), errors)
	var sounds: Dictionary = cfg.get("sounds", {})
	for key: String in sounds:
		if key not in ["cast", "travel", "impact"]:
			errors.append("unknown sound key '%s' (cast, travel, impact)" % key)
			continue
		var stream: AudioStream = null
		if str(sounds[key]) != "":
			stream = load(str(sounds[key])) as AudioStream
			if stream == null:
				errors.append("sound '%s' not found: %s" % [key, sounds[key]])
				continue
		card.set("sfx_" + key, stream)
	var generic: Dictionary = cfg.get("set", {})
	for path: String in generic:
		_assign_path(card, path, generic[path], errors)


static func _path(resource: Resource) -> String:
	return "" if resource == null else resource.resource_path


static func _fields(object: Object) -> Dictionary:
	var out := {}
	for prop in object.get_property_list():
		if (prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) and prop["name"] not in MODULE_SKIP:
			var value: Variant = object.get(prop["name"])
			if value is Resource:
				value = _path(value)
			elif prop["hint"] == PROPERTY_HINT_ENUM and prop["type"] == TYPE_INT:
				value = int(value)
			out[prop["name"]] = value
	return out


static func _enum(card: CardDefinition, key: String, prop: String, cfg: Dictionary, errors: PackedStringArray) -> void:
	if not cfg.has(key):
		return
	var names: Array = (
		Enums.ELEMENTS.keys()
		if prop == "element"
		else (CardDefinition.Rarity.keys() if prop == "rarity" else AbilityDef.Kind.keys())
	)
	var at := names.find(str(cfg[key]).to_upper() if prop != "element" else str(cfg[key]).capitalize())
	if at < 0:
		errors.append("unknown %s '%s' (%s)" % [key, cfg[key], ", ".join(names)])
	else:
		card.set(prop, at)


static func _assign(object: Object, prop: String, value: Variant, errors: PackedStringArray) -> void:
	var info := _property(object, prop)
	if info.is_empty():
		errors.append("unknown property '%s' on %s" % [prop, object.get_class()])
		return
	match int(info["type"]):
		TYPE_INT:
			object.set(prop, _enum_name(info, value) if value is String else int(value))
		TYPE_FLOAT:
			object.set(prop, float(value))
		TYPE_BOOL:
			object.set(prop, bool(value))
		TYPE_STRING_NAME:
			object.set(prop, StringName(str(value)))
		TYPE_OBJECT:
			if str(value) == "":
				object.set(prop, null)
				return
			var resource := load(str(value))
			if resource == null:
				errors.append("%s: resource not found: %s" % [prop, value])
			else:
				object.set(prop, resource)
		_:
			object.set(prop, value)


static func _enum_name(info: Dictionary, value: String) -> int:
	if value.is_valid_int():
		return int(value)
	var at := 0
	for part in str(info["hint_string"]).split(","):
		var pieces := part.split(":")
		var number := int(pieces[1]) if pieces.size() > 1 else at
		if pieces[0].strip_edges().to_lower() == value.to_lower():
			return number
		at = number + 1
	return int(value)


static func _property(object: Object, prop: String) -> Dictionary:
	for info in object.get_property_list():
		if info["name"] == prop and (info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
			return info
	return {}


static func _fields_from(object: Object, values: Dictionary, label: String, errors: PackedStringArray) -> void:
	for key: String in values:
		if object == null:
			errors.append("%s: the card has none" % label)
			return
		if _property(object, key).is_empty() or key in MODULE_SKIP:
			errors.append("unknown %s '%s' (%s)" % [label, key, ", ".join(_fields(object).keys())])
		else:
			_assign(object, key, values[key], errors)


static func _assign_path(card: CardDefinition, path: String, value: Variant, errors: PackedStringArray) -> void:
	var parts := path.split(".")
	if parts.size() == 1:
		_assign(card, parts[0], value, errors)
	elif parts.size() == 2 and parts[0] in ["delivery", "effect"]:
		_fields_from(card.get(parts[0]), {parts[1]: value}, path, errors)
	else:
		errors.append("bad path '%s' (property, delivery.<field> or effect.<field>)" % path)


static func _art(card: CardDefinition, art: Dictionary, errors: PackedStringArray) -> void:
	for key: String in art:
		var value := str(art[key])
		if key == "sheet_dir":
			card.sheet_dir = value
		elif key == "orbit_key":
			card.orbit_key = StringName(value)
		elif key in ["card_bg", "card_icon", "face_art"]:
			var texture := load(value) as Texture2D if value != "" else null
			if texture == null and value != "":
				errors.append("texture not found: %s" % value)
			else:
				card.set(key, texture)
		else:
			errors.append("unknown art key '%s' (card_bg, card_icon, face_art, sheet_dir, orbit_key)" % key)
