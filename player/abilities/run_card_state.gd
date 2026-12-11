class_name RunCardState
extends RefCounted
## Cards of the current run (M3.3): pure rules, no scene. The UI only displays and asks.
##
## Model: `owned` holds one entry per card UNIT (duplicates allowed, capacity includes the equipped ones).
## `equipped` are 3 unit indexes (-1 = empty hand position). The reserve is every unit that is not equipped.
## Static card data (AbilityTuning) never lives here; cooldowns are keyed by ability id in AbilityCooldowns, so
## moving a card to the reserve or back neither resets nor duplicates its cooldown.
##
## THE SWAP RULE (documented in docs/demo-1.0/m3-cards-mana-inventory/deck-rules.md):
##  * a draw puts up to 3 reserve units on the table (`options`); the first draw of the run is free, any new one is a
##    paid shuffle (1 HP, refused at 1 HP, nothing changes when refused);
##  * a free swap exchanges an option with a hand position: the hand card takes the option's place on the table.
##    It is a permutation of the same 6 units, so however many swaps and menu reopenings happen, the player can never
##    see a card that was not already equipped or on the table: only a paid shuffle reveals new cards;
##  * cards acquired during exploration go straight to the reserve (not to the table).
##
## THE BASIC CARD (D-84 revised by D-88) is an ordinary deck unit: the first card received, free and infinite,
## but it may be moved, returned to the reserve, replaced or swapped away like any other. What can never happen is a
## dead end (D-88): while the journey runs, no swap may leave the hand WITHOUT a shot card (`Result.NO_SHOT`), and the
## deck screen refuses to start a journey with no shot card in hand. Any shot card satisfies it; none is mandatory.

signal changed

enum Result {
	OK,
	FULL,
	BAD_UNIT,
	BAD_SLOT,
	BAD_OPTION,
	NO_DRAW,
	LOW_HP,
	NEEDS_PAYMENT,
	BAD_CARD,
	NO_SHOT,
}

const HAND_SIZE := AbilityTuning.EQUIPPED_SLOTS
const OPTIONS := 3
const SHUFFLE_HP_COST := 1

var capacity := AbilityTuning.INVENTORY_CAPACITY
var owned: Array[StringName] = []
var equipped: Array[int] = []
var draw := DrawState.new()
## Remaining prepaid charges per card UNIT (Android playtest V0.1): runtime state of the instance, never of the shared
## Resource. Only equipped units can hold charges (_prune) and a unit that leaves the hand loses them, so no swap /
## shuffle can duplicate or resurrect charges. Save V0.5: `to_dict` records them by HAND SLOT + card id and `from_dict`
## only accepts an entry whose slot still holds that card, with at most `charges_per_activation - 1` left (a batch
## already paid and partly used): a save/load can neither duplicate a charge, move it to another card or slot, nor
## refund mana (mana is not part of this state).
var charges := CardCharges.new()


func _init() -> void:
	for i in HAND_SIZE:
		equipped.append(-1)


## A new run: the 3 chosen abilities are equipped, the starting reserve fills the rest (AbilityTuning values).
static func new_run(
	chosen: Array[StringName] = AbilityTuning.DEFAULT_LOADOUT,
	reserve: Array[StringName] = AbilityTuning.STARTING_RESERVE,
	seed_value := 0
) -> RunCardState:
	var state := RunCardState.new()
	for i in HAND_SIZE:
		if i < chosen.size() and AbilityTuning.is_card(chosen[i]):
			state.equipped[i] = state.owned.size()
			state.owned.append(chosen[i])
	for id in reserve:
		if AbilityTuning.is_card(id) and state.owned.size() < state.capacity:
			state.owned.append(id)
	state.draw.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec()) ^ randi()
	return state


## Initial build (before the journey): the chosen cards are equipped, `reserve` fills the rest, the draw starts clean.
## In place (same object): whoever listens to `changed` keeps listening.
func reset_build(chosen: Array[StringName], reserve: Array[StringName], seed_value := 0) -> void:
	var fresh := RunCardState.new_run(chosen, reserve, seed_value)
	owned = fresh.owned
	equipped = fresh.equipped
	draw = fresh.draw
	charges.clear()
	changed.emit()


## true when at least one of the equipped cards is a SHOT card (the player can always attack): the no-dead-end rule.
func hand_has_shot() -> bool:
	for unit in equipped:
		if unit >= 0 and unit < owned.size():
			var def := AbilityTuning.get_def(owned[unit])
			if def != null and def.is_shot():
				return true
	return false


## First shot card of the hand (hand order), or &"" when there is none.
func first_shot_id() -> StringName:
	for id in equipped_ids():
		var def := AbilityTuning.get_def(id) if id != &"" else null
		if def != null and def.is_shot():
			return id
	return &""


## Deck management (before the journey): puts `unit` (reserve or already equipped) into hand position `slot`.
## From the reserve it REPLACES the occupant (which goes back to the reserve); from another position the two swap.
func equip(unit: int, slot: int) -> Result:
	if unit < 0 or unit >= owned.size():
		return Result.BAD_UNIT
	if slot < 0 or slot >= HAND_SIZE:
		return Result.BAD_SLOT
	var occupant := equipped[slot]
	if occupant == unit:
		return Result.OK
	var from_slot := equipped.find(unit)
	if from_slot >= 0:
		equipped[from_slot] = occupant
		equipped[slot] = unit
	else:
		equipped[slot] = unit
		draw.options.erase(unit)
	charges.prune(equipped)
	changed.emit()
	return Result.OK


## Deck management: takes the card out of hand position `slot` back to the reserve (refused for the basic card).
func unequip(slot: int) -> Result:
	if slot < 0 or slot >= HAND_SIZE:
		return Result.BAD_SLOT
	var unit := equipped[slot]
	if unit < 0:
		return Result.BAD_UNIT
	equipped[slot] = -1
	charges.prune(equipped)
	changed.emit()
	return Result.OK


func equipped_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for unit in equipped:
		out.append(owned[unit] if unit >= 0 and unit < owned.size() else &"")
	return out


func reserve_units() -> Array[int]:
	var out: Array[int] = []
	for unit in owned.size():
		if not equipped.has(unit):
			out.append(unit)
	return out


func option_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for unit in draw.options:
		out.append(owned[unit])
	return out


func is_full() -> bool:
	return owned.size() >= capacity


func free_spaces() -> int:
	return capacity - owned.size()


## Units the player can currently see (hand + table): the bound of what swaps can reveal.
func visible_units() -> Array[int]:
	var out: Array[int] = []
	for unit in equipped:
		if unit >= 0:
			out.append(unit)
	for unit in draw.options:
		out.append(unit)
	return out


## Cards found while exploring. Goes to the reserve; FULL = the caller must offer replace-or-refuse.
func acquire(id: StringName) -> Result:
	if not AbilityTuning.is_card(id):
		return Result.BAD_CARD
	if is_full():
		return Result.FULL
	owned.append(id)
	changed.emit()
	return Result.OK


## Journey preparation (M4.3): takes `unit` out of THIS journey's deck (the permanent collection is untouched).
## The hand position it occupied becomes empty; the other units keep their cards (indexes are shifted).
func remove_unit(unit: int) -> Result:
	if unit < 0 or unit >= owned.size():
		return Result.BAD_UNIT
	owned.remove_at(unit)
	charges.shift_after_removal(unit)
	for slot in equipped.size():
		if equipped[slot] == unit:
			equipped[slot] = -1
		elif equipped[slot] > unit:
			equipped[slot] -= 1
	var options: Array[int] = []
	for option in draw.options:
		if option != unit:
			options.append(option - 1 if option > unit else option)
	draw.options = options
	changed.emit()
	return Result.OK


## Full inventory: the player chose to REPLACE `unit` by the new card (the replaced one is lost).
## The new card takes the exact role of the old one (hand position / table option / reserve).
func replace_unit(unit: int, id: StringName) -> Result:
	if not AbilityTuning.is_card(id):
		return Result.BAD_CARD
	if unit < 0 or unit >= owned.size():
		return Result.BAD_UNIT
	var previous := owned[unit]
	owned[unit] = id
	if equipped.has(unit) and not hand_has_shot():
		owned[unit] = previous  # no dead end: refused, nothing changes
		return Result.NO_SHOT
	charges.forget(unit)  # a new card never inherits the old card's charges
	changed.emit()
	return Result.OK


## Opens the draw. The first one of the run is free; afterwards the SAME options are shown again (closing and
## reopening the menu never renews them). Returns the result plus whether options were just created.
func open_draw() -> Dictionary:
	if draw.drawn:
		return {"result": Result.OK, "created": false, "cost": 0}
	if draw.free_used:
		return {"result": Result.NEEDS_PAYMENT, "created": false, "cost": SHUFFLE_HP_COST}
	draw.free_used = true
	_roll_options()
	changed.emit()
	return {"result": Result.OK, "created": true, "cost": 0}


## Paid shuffle: new options for SHUFFLE_HP_COST. Refused (no cost, no change) when hp <= 1 or before the free draw.
## The caller subtracts the returned "cost" from the player's health.
func shuffle(hp: int) -> Dictionary:
	if not draw.drawn:
		return {"result": Result.NO_DRAW, "cost": 0}
	if hp <= SHUFFLE_HP_COST:
		return {"result": Result.LOW_HP, "cost": 0}
	draw.shuffles += 1
	_roll_options()
	changed.emit()
	return {"result": Result.OK, "cost": SHUFFLE_HP_COST}


## Free swap: option `option_index` <-> hand position `slot`. The hand card takes the option's place on the table
## (an empty hand position just consumes the option). A permutation: it never reveals anything new.
func swap(option_index: int, slot: int) -> Result:
	if not draw.drawn:
		return Result.NO_DRAW
	if slot < 0 or slot >= HAND_SIZE:
		return Result.BAD_SLOT
	if option_index < 0 or option_index >= draw.options.size():
		return Result.BAD_OPTION
	var incoming := draw.options[option_index]
	var outgoing := equipped[slot]
	equipped[slot] = incoming
	if not hand_has_shot():
		equipped[slot] = outgoing  # no dead end: refused, nothing changes
		return Result.NO_SHOT
	if outgoing >= 0:
		draw.options[option_index] = outgoing
	else:
		draw.options.remove_at(option_index)
	charges.prune(equipped)
	changed.emit()
	return Result.OK


## Next options: a pure function of the persisted seed, drawn from the reserve (never the hand).
func _roll_options() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = draw.seed
	var pool := reserve_units()
	var picked: Array[int] = []
	while picked.size() < OPTIONS and not pool.is_empty():
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	draw.options = picked
	draw.drawn = true
	draw.draw_id += 1
	draw.seed = int(rng.randi())  # advance: the next shuffle differs, a reload cannot re-roll this one


func to_dict() -> Dictionary:
	var ids: Array = []
	for id in owned:
		ids.append(String(id))
	var saved_charges: Array = []
	for slot in HAND_SIZE:
		var unit := equipped[slot]
		if unit >= 0 and unit < owned.size() and charges.of(unit) > 0:
			saved_charges.append({"slot": slot, "card": String(owned[unit]), "left": charges.of(unit)})
	return {
		"version": 2,
		"capacity": capacity,
		"owned": ids,
		"equipped": equipped.duplicate(),
		"draw": draw.to_dict(),
		"charges": saved_charges,
	}


static func from_dict(data: Dictionary) -> RunCardState:
	var state := RunCardState.new()
	state.capacity = int(data.get("capacity", AbilityTuning.INVENTORY_CAPACITY))
	for id: Variant in data.get("owned", []):
		if AbilityTuning.is_card(StringName(id)) and state.owned.size() < state.capacity:
			state.owned.append(StringName(id))
	var saved: Array = data.get("equipped", [])
	for i in HAND_SIZE:
		var unit := int(saved[i]) if i < saved.size() else -1
		state.equipped[i] = unit if unit < state.owned.size() else -1
	state.draw = DrawState.from_dict(data.get("draw", {}))
	var valid: Array[int] = []
	for unit in state.draw.options:
		if unit >= 0 and unit < state.owned.size() and not state.equipped.has(unit):
			valid.append(unit)
	state.draw.options = valid
	state._restore_charges(data.get("charges", []))  # a version 1 file has none: charges start empty
	return state


## Accepts only what the rules could have produced (see `charges`): anything else is ignored, never repaired upward.
func _restore_charges(raw: Variant) -> void:
	if not raw is Array:
		return
	var seen_slots := {}
	for entry: Variant in raw:
		if not entry is Dictionary:
			continue
		var slot := int((entry as Dictionary).get("slot", -1))
		var left := int((entry as Dictionary).get("left", 0))
		if slot < 0 or slot >= HAND_SIZE or seen_slots.has(slot):
			continue
		var unit := equipped[slot]
		if unit < 0 or unit >= owned.size() or str((entry as Dictionary).get("card", "")) != String(owned[unit]):
			continue
		var def := AbilityTuning.get_def(owned[unit])
		if def == null:
			continue
		seen_slots[slot] = true
		var most := maxi(def.charges_per_activation - 1, 0)
		if left > 0 and most > 0:
			charges.grant(unit, mini(left, most))
