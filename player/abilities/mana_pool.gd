class_name ManaPool
extends RefCounted
## Mana of the run: THE single source of truth (M3.1, reformulated in Sprint 05, D-115). Units, not points: a card costs
## a whole number of units (1..10), the balance is fractional because it regenerates continuously. `maximum` is the
## UNLOCKED capacity (starts at 3, grows through upgrades up to `hard_cap` = 10); `current` is the balance, never
## above it.
## Pure logic driven by `tick(delta)`, so it follows the game clock: the ritual's slow motion slows it, and a paused
## game
## (the Player stops ticking) freezes it. Every number is configurable (AbilityTuning) and changeable at run time
## (expand_capacity, set_base_regen, scale_regen, add_modifier, restore): the debug arena and future upgrades use these.

signal changed(current: float, maximum: float)
## The unlocked capacity changed (an upgrade, or the debug arena). The HUD adds/removes spheres on it.
signal capacity_changed(new_capacity: float, old_capacity: float)
## The effective regeneration changed (units/s).
signal regen_changed(rate: float)
## Mana actually gained (after the cap) and its source; mana actually spent. The HUD's juice listens to these.
signal gained(amount: float, source: StringName)
signal spent(amount: float)

## unlocked capacity (units) and the balance (units, fractional)
var maximum: float
var current: float
## largest capacity any upgrade can unlock
var hard_cap: float
## BASE regeneration (units/s); the effective rate is base * regen_scale * the timed modifiers (see regen_rate)
var regen_per_second: float
## permanent multiplier of the regeneration (upgrades)
var regen_scale := 1.0
var _modifiers := {}  # id -> [multiplier, seconds left (<= 0: until cleared)]
## Observation counters (telemetry / balance measurement; never read by gameplay). MP.
var recovered_natural := 0.0
var recovered_kills := 0.0
var recovered_orbs := 0.0
var wasted_at_full := 0.0
## seconds (game clock) with less mana than the cheapest paid card (`STARVED_BELOW`) and with the pool full
var seconds_starved := 0.0
var seconds_full := 0.0


## the cheapest paid card (1 unit)
const STARVED_BELOW := 1.0


func _init(start_capacity := AbilityTuning.MANA_START_CAPACITY, regen := AbilityTuning.MANA_REGEN_PER_SECOND) -> void:
	maximum = start_capacity
	current = start_capacity
	regen_per_second = regen
	hard_cap = maxf(AbilityTuning.MANA_MAX_CAPACITY, start_capacity)


## Whole units available now (what a cost is compared against: 2.9 units pay for a 2-unit card, never a 3-unit one).
func whole_units() -> int:
	return floori(current + 1e-6)


## Unlocks `units` more capacity (never above hard_cap). The new unit starts EMPTY: natural regeneration fills it.
## Returns the capacity really added.
func expand_capacity(units := 1.0) -> float:
	var before := maximum
	set_capacity(maximum + units)
	return maximum - before


## Sets the unlocked capacity (0..hard_cap, whole units). Lowering it clamps the balance.
func set_capacity(units: float) -> void:
	var old := maximum
	maximum = clampf(roundf(units), 0.0, hard_cap)
	if is_equal_approx(old, maximum):
		return
	current = minf(current, maximum)
	capacity_changed.emit(maximum, old)
	changed.emit(current, maximum)


## Effective regeneration in units per second.
func regen_rate() -> float:
	var rate := regen_per_second * regen_scale
	for id: StringName in _modifiers:
		rate *= float(_modifiers[id][0])
	return rate


func set_base_regen(per_second: float) -> void:
	regen_per_second = maxf(per_second, 0.0)
	regen_changed.emit(regen_rate())


## Permanent multiplier (a future upgrade: x1.25...). 1.0 = none.
func scale_regen(multiplier: float) -> void:
	regen_scale = maxf(multiplier, 0.0)
	regen_changed.emit(regen_rate())


## Temporary (or, with seconds <= 0, until cleared) multiplier. The same id replaces its previous modifier.
func add_modifier(id: StringName, multiplier: float, seconds := 0.0) -> void:
	_modifiers[id] = [maxf(multiplier, 0.0), seconds]
	regen_changed.emit(regen_rate())


func clear_modifiers() -> void:
	if _modifiers.is_empty():
		return
	_modifiers.clear()
	regen_changed.emit(regen_rate())


func modifier_ids() -> Array:
	return _modifiers.keys()


## Instant recovery (a potion, an orb): never above the capacity. Returns the units really gained.
func restore(units: float, source: StringName = &"restore") -> float:
	return add(units, source)


func can_spend(amount: float) -> bool:
	return current + 1e-6 >= amount


## All-or-nothing: returns false and changes nothing when there is not enough mana.
func spend(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if not can_spend(amount):
		return false
	var before := current
	current = maxf(current - amount, 0.0)
	changed.emit(current, maximum)
	spent.emit(before - current)
	return true


## `source`: &"natural" (regeneration), &"kill" (reward), &"orb" (mana orb pickup) or &"" (anything else).
## Returns the MP really gained (0 at full mana: the caller keeps whatever it was going to consume).
func add(amount: float, source: StringName = &"") -> float:
	if amount <= 0.0:
		return 0.0
	var got := minf(amount, maxf(maximum - current, 0.0))
	wasted_at_full += amount - got
	if source == &"natural":
		recovered_natural += got
	elif source == &"kill":
		recovered_kills += got
	elif source == &"orb":
		recovered_orbs += got
	if got <= 0.0:
		return 0.0
	current += got
	changed.emit(current, maximum)
	gained.emit(got, source)
	return got


func tick(delta: float) -> void:
	if current < STARVED_BELOW:
		seconds_starved += delta
	if current >= maximum - 1e-6:
		seconds_full += delta
	add(regen_rate() * delta, &"natural")
	_expire_modifiers(delta)


func _expire_modifiers(delta: float) -> void:
	var expired := false
	for id: StringName in _modifiers.keys():
		var left := float(_modifiers[id][1])
		if left <= 0.0:
			continue  # no duration: stays until cleared
		left -= delta
		if left <= 0.0:
			_modifiers.erase(id)
			expired = true
		else:
			_modifiers[id][1] = left
	if expired:
		regen_changed.emit(regen_rate())


func fraction() -> float:
	return current / maximum if maximum > 0.0 else 0.0
