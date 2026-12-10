class_name CardCharges
extends RefCounted
## Prepaid charges of the card UNITS of a run (Android playtest V0.1): one mana payment buys
## `AbilityDef.charges_per_activation` uses. The counts are runtime state of the instance (never of the shared
## Resource), only equipped units may hold them (`prune`), and they are never saved: no swap, shuffle, pause or
## save/load can duplicate or resurrect charges. Pure rules, no scene.

var _counts := {}  # unit index -> int


func of(unit: int) -> int:
	return int(_counts.get(unit, 0))


## Replaces the batch of a unit (never adds: no unbounded accumulation).
func grant(unit: int, amount: int) -> void:
	_counts[unit] = maxi(amount, 0)


## Uses one prepaid charge; false (nothing changes) when there is none.
func consume(unit: int) -> bool:
	var left := of(unit)
	if left <= 0:
		return false
	_counts[unit] = left - 1
	return true


func clear() -> void:
	_counts.clear()


func forget(unit: int) -> void:
	_counts.erase(unit)


## Keeps only the units that are still in the hand.
func prune(equipped: Array[int]) -> void:
	for unit: int in _counts.keys():
		if not equipped.has(unit) or _counts[unit] <= 0:
			_counts.erase(unit)


## A unit was removed from the run: the indexes above it shift down.
func shift_after_removal(removed: int) -> void:
	var shifted := {}
	for unit: int in _counts:
		if unit < removed:
			shifted[unit] = _counts[unit]
		elif unit > removed:
			shifted[unit - 1] = _counts[unit]
	_counts = shifted


## First EQUIPPED unit of the hand holding card `id` (-1 = none): the charges belong to that unit.
static func unit_of(cards: RunCardState, id: StringName) -> int:
	for unit in cards.equipped:
		if unit >= 0 and unit < cards.owned.size() and cards.owned[unit] == id:
			return unit
	return -1


## true when a use of `def` could be paid now: a prepaid charge is left, or the mana for a new batch is there.
static func can_afford(cards: RunCardState, mana: ManaPool, def: AbilityDef) -> bool:
	var unit := unit_of(cards, def.id)
	return (unit >= 0 and cards.charges.of(unit) > 0) or mana.can_spend(def.mana_cost)


## Settles ONE use that really happened: with no charge left a new batch is bought with mana, then a charge is used.
## Returns the mana spent (0 for a prepaid charge). A card that is not in the hand (test double) pays every use.
static func pay(cards: RunCardState, mana: ManaPool, def: AbilityDef) -> float:
	var unit := unit_of(cards, def.id)
	var spent := 0.0
	if unit < 0 or cards.charges.of(unit) <= 0:
		mana.spend(def.mana_cost)
		spent = def.mana_cost
		if unit >= 0:
			cards.charges.grant(unit, maxi(def.charges_per_activation, 1))
	if unit >= 0:
		cards.charges.consume(unit)
	return spent
