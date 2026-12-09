class_name CardCatalog
extends RefCounted
## Registry of the CardDefinitions in `res://cards/defs/` (Sprint 03, D-113). Scans the folder once, validates every
## card and
## registers the valid ones where the game already looks: AbilityTuning.get_def / is_card, ProfileCatalog (collection)
## and the playtest reserve. A card in the catalog is NOT in progression, loot or any reserve unless its flags say so.
## Works in exports: the folder is listed with ResourceLoader.list_directory (handles the .remap files of a build).
## Invalid cards are skipped with a warning and listed in `errors()`; the generic test fails on any of them.

const DIR := "res://cards/defs/"
const ID_PATTERN := "^[a-z][a-z0-9_]{1,31}$"

static var _loaded := false
static var _cards := {}  # id -> CardDefinition (valid)
static var _defs := {}  # id -> AbilityDef (built once)
static var _errors: Array[String] = []


static func ensure() -> void:
	if not _loaded:
		reload()


static func reload() -> void:
	_loaded = true
	_cards.clear()
	_defs.clear()
	_errors.clear()
	var names := ResourceLoader.list_directory(DIR)
	names.sort()
	for file in names:
		if not file.ends_with(".tres"):
			continue
		var card := ResourceLoader.load(DIR + file) as CardDefinition
		if card == null:
			_fail("%s: not a CardDefinition" % file)
			continue
		if card.experimental and not OS.is_debug_build():
			continue  # experimental cards never ship in a release build
		for problem in try_add(card, file.get_basename()):
			_fail("%s: %s" % [file, problem])


## Validates a card and registers it when valid; returns its problems (a second card with the same id is a problem).
static func try_add(card: CardDefinition, file_id: String) -> PackedStringArray:
	var problems := validate(card, file_id)
	if _cards.has(card.id):
		problems.append("duplicate id '%s' (already registered by another file)" % card.id)
	if problems.is_empty():
		_cards[card.id] = card
	return problems


static func _fail(message: String) -> void:
	_errors.append(message)
	push_warning("[CardCatalog] " + message)


static func has(id: StringName) -> bool:
	ensure()
	return _cards.has(id)


static func card(id: StringName) -> CardDefinition:
	ensure()
	return _cards.get(id)


static func ids() -> Array[StringName]:
	ensure()
	var out: Array[StringName] = []
	for id in _cards:
		out.append(id)
	return out


static func errors() -> Array[String]:
	ensure()
	return _errors


## The runtime AbilityDef of a catalog card (null if unknown).
static func ability_def(id: StringName) -> AbilityDef:
	ensure()
	if not _cards.has(id):
		return null
	if not _defs.has(id):
		_defs[id] = (_cards[id] as CardDefinition).to_ability_def()
	return _defs[id]


static func in_collection(id: StringName) -> bool:
	ensure()
	return _cards.has(id) and (_cards[id] as CardDefinition).in_collection


## cards flagged for the reserve of the playtest builds
static func playtest_ids() -> Array[StringName]:
	ensure()
	var out: Array[StringName] = []
	for id in _cards:
		if (_cards[id] as CardDefinition).playtest_reserve:
			out.append(id)
	return out


## Data errors of one card (empty = valid). `file_id` = the file name without extension ("" = skip that check).
static func validate(card: CardDefinition, file_id := "") -> PackedStringArray:
	var errors := PackedStringArray()
	var regex := RegEx.create_from_string(ID_PATTERN)
	if regex.search(String(card.id)) == null:
		errors.append("id '%s' must match %s" % [card.id, ID_PATTERN])
	elif AbilityTuning.is_legacy_id(card.id):
		errors.append(
			"id '%s' belongs to an original card or upgrade (persistent identifiers cannot be reused)" % card.id
		)
	if file_id != "" and String(card.id) != file_id:
		errors.append("file name '%s.tres' must equal the id '%s'" % [file_id, card.id])
	if card.display_name.strip_edges() == "":
		errors.append("display_name is empty")
	if card.damage_mult < 0.0 or card.damage_mult > 20.0:
		errors.append("damage_mult %s outside 0..20" % card.damage_mult)
	if (
		card.mana_cost != roundf(card.mana_cost)
		or card.mana_cost < AbilityTuning.MANA_COST_MIN
		or card.mana_cost > AbilityTuning.MANA_COST_MAX
	):
		errors.append(
			(
				"mana_cost %s must be a whole number %d..%d"
				% [card.mana_cost, AbilityTuning.MANA_COST_MIN, AbilityTuning.MANA_COST_MAX]
			)
		)
	if card.cooldown < 0.05 or card.cooldown > 60.0:
		errors.append("cooldown %s outside 0.05..60" % card.cooldown)
	if card.range_max > 0.0 and card.range_min > card.range_max:
		errors.append("range_min %s is greater than range_max %s" % [card.range_min, card.range_max])
	if card.area_radius < 0.0 or card.area_radius > 256.0:
		errors.append("area_radius %s outside 0..256" % card.area_radius)
	if card.placeholder and not card.experimental:
		errors.append("placeholder art is only allowed on experimental cards")
	if card.experimental and card.in_collection:
		errors.append("an experimental card cannot join the permanent collection")
	if (card.card_bg == null or card.card_icon == null) and not card.placeholder:
		errors.append("card art missing (card_bg/card_icon): provide it or mark the card placeholder + experimental")
	if card.sheet_dir != "" and not DirAccess.dir_exists_absolute(card.sheet_dir):
		errors.append("sheet_dir '%s' does not exist" % card.sheet_dir)
	if card.orbit_key != &"" and OrbitalArt.layers(card.orbit_key, 0).is_empty():
		errors.append("orbit_key '%s' is not a weapon of the orbital pack" % card.orbit_key)
	if card.delivery == null:
		errors.append("delivery module missing")
	else:
		errors.append_array(card.delivery.validate(card.to_ability_def()))
	return errors
