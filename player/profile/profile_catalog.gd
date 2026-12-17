class_name ProfileCatalog
extends RefCounted
## What the permanent profile is allowed to hold: the ids it accepts and the limits it enforces on load.
## Unknown ids found in a save file (a card removed from the game) are dropped with a warning, never fatal.
##
## Units: nothing here is a gameplay number. The profile stores WHAT the player achieved (ids), never HP, hearts or
## mana. (1 heart = 3 HP everywhere in the game; any future attribute upgrade states its unit in its own definition.)

## Single-use cards (permanent unlocks and, later, attribute upgrades): found once, consumed once.
## The Salsicha (D-99; behaviour in M5) and the 3 upgrades of batch 1 (UpgradeCatalog; a test keeps both lists in
## step). The other 14 upgrade cards of the conceptual catalog (metaprogression.md section 5) are NOT registered.
const SINGLE_USE_IDS: Array[StringName] = [
	&"unlock_monster",
	&"upg_vitality_1",
	&"upg_vitality_2",
	&"upg_vitality_3",
	&"upg_vitality_4",
	&"upg_vitality_5",
	&"upg_vitality_6",
	&"upg_arcane_1",
	&"upg_arcane_2",
	&"upg_arcane_3",
	&"upg_arcane_4",
	&"upg_agility_1",
]
## Copies of one card the collection can hold (1 = owning it or not). Raised per card when a rule needs more.
const DEFAULT_MAX_COPIES := 1

## ids registered by tests (or future content) on top of the constants; cleared by `reset_extra`
static var _extra_collection: Array[StringName] = []
static var _extra_single_use: Array[StringName] = []


## Cards that go to the permanent collection (shots and skills): the catalog cards flagged `in_collection` (the six
## originals; ids are persistent) in the stable UI order.
static func collection_ids() -> Array[StringName]:
	return CardCatalog.collection_ids()


static func is_collection_card(id: String) -> bool:
	var key := StringName(id)
	return _extra_collection.has(key) or CardCatalog.in_collection(key)


static func is_single_use(id: String) -> bool:
	var key := StringName(id)
	return SINGLE_USE_IDS.has(key) or _extra_single_use.has(key)


static func max_copies(_id: String) -> int:
	return DEFAULT_MAX_COPIES


static func register_collection(id: StringName) -> void:
	if not _extra_collection.has(id):
		_extra_collection.append(id)


static func register_single_use(id: StringName) -> void:
	if not _extra_single_use.has(id):
		_extra_single_use.append(id)


static func reset_extra() -> void:
	_extra_collection.clear()
	_extra_single_use.clear()
