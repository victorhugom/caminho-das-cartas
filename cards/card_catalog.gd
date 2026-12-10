class_name CardCatalog
extends RefCounted
## Registry of the CardDefinitions in `res://cards/defs/` (Sprint 03, D-113; the six original cards since Sprint 06).
## Scans the folder once, validates every card and registers the valid ones where the game looks:
## AbilityTuning.get_def / is_card, ProfileCatalog (collection) and the playtest reserve. A NEW card is NOT in
## progression, loot or any reserve unless its flags say so.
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


## `as_release` makes a debug binary behave like a release build (experimental cards excluded).
static func reload(as_release := false) -> void:
	var scanned := scan(as_release)
	CardCatalog._commit(scanned["cards"], scanned["errors"])
	for message: String in scanned["errors"]:
		push_warning("[CardCatalog] " + message)


## Reads and validates every card of the folder WITHOUT touching the registry: {"cards": {id: CardDefinition},
## "errors": Array[String]}. Everything is collected in locals and stored at the end through `CardCatalog._commit`
## (loading the card scripts reloads this script through cyclic references, so the statics of the running copy of a
## function are stale by then). Tests and the smoke test use it to check what a release build would hold.
static func scan(as_release := false) -> Dictionary:
	var skip_experimental := as_release or not OS.is_debug_build()
	var found := {}
	var problems: Array[String] = []
	var names := ResourceLoader.list_directory(DIR)
	names.sort()
	for file in names:
		if not file.ends_with(".tres"):
			continue
		var card := ResourceLoader.load(DIR + file) as CardDefinition
		if card == null:
			problems.append("%s: not a CardDefinition" % file)
			continue
		if card.experimental and skip_experimental:
			continue  # experimental cards never ship in a release build
		var issues := validate(card, file.get_basename())
		if found.has(card.id):
			issues.append("duplicate id '%s' (already registered by another file)" % card.id)
		if issues.is_empty():
			found[card.id] = card
		for issue in issues:
			problems.append("%s: %s" % [file, issue])
	return {"cards": found, "errors": problems}


static func _commit(found: Dictionary, problems: Array[String]) -> void:
	_cards = found
	_defs = {}
	_errors = problems
	_loaded = true


## Validates a card and registers it when valid; returns its problems (a second card with the same id is a problem).
static func try_add(card: CardDefinition, file_id: String) -> PackedStringArray:
	var problems := validate(card, file_id)
	if _cards.has(card.id):
		problems.append("duplicate id '%s' (already registered by another file)" % card.id)
	if problems.is_empty():
		_cards[card.id] = card
	return problems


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


## cards of the permanent collection (flag `in_collection`), in the stable UI order (`sort_order`, then id)
static func collection_ids() -> Array[StringName]:
	ensure()
	var out: Array[StringName] = []
	for id in ordered_ids():
		if (_cards[id] as CardDefinition).in_collection:
			out.append(id)
	return out


## every card of the catalog in the stable order (`sort_order`, then id): what the playtest arena cycles through
static func ordered_ids() -> Array[StringName]:
	ensure()
	var out := ids()
	out.sort_custom(
		func(a: StringName, b: StringName) -> bool:
			var ca := _cards[a] as CardDefinition
			var cb := _cards[b] as CardDefinition
			return ca.sort_order < cb.sort_order if ca.sort_order != cb.sort_order else String(a) < String(b)
	)
	return out


## the cards fired with the attack button (SHOT), in the stable order
static func shot_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ordered_ids():
		if (_cards[id] as CardDefinition).kind == AbilityDef.Kind.SHOT:
			out.append(id)
	return out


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
		errors.append("id '%s' belongs to an upgrade or unlock card (persistent identifiers cannot be reused)" % card.id)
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
	if card.charges_per_activation < 1 or card.charges_per_activation > 20:
		errors.append("charges_per_activation %s outside 1..20" % card.charges_per_activation)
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
	if card.kind == AbilityDef.Kind.INSTANT:
		if card.effect == null:
			errors.append("an INSTANT card needs an effect")
	elif card.kind != AbilityDef.Kind.SHOT:
		errors.append("kind must be SHOT or INSTANT")
	elif card.delivery == null:
		errors.append("delivery module missing")
	else:
		errors.append_array(card.delivery.validate(card.to_ability_def()))
	return errors
