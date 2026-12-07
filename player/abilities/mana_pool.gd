class_name ManaPool
extends RefCounted
## Mana of the run (M3.1). Pure logic, driven by `tick(delta)` so it follows the game clock:
## with Engine.time_scale < 1 (the ritual's slow-down) regeneration slows down by the same factor.

signal changed(current: float, maximum: float)
## Mana actually gained (after the cap) and its source; mana actually spent. The HUD's juice listens to these.
signal gained(amount: float, source: StringName)
signal spent(amount: float)

var maximum: float
var current: float
var regen_per_second: float
## Observation counters (telemetry / balance measurement; never read by gameplay). MP.
var recovered_natural := 0.0
var recovered_kills := 0.0
var recovered_orbs := 0.0
var wasted_at_full := 0.0
## seconds (game clock) with less mana than the cheapest paid card (`STARVED_BELOW`) and with the pool full
var seconds_starved := 0.0
var seconds_full := 0.0


const STARVED_BELOW := 8.0


func _init(max_mana := AbilityTuning.MAX_MANA, regen := AbilityTuning.MANA_REGEN_PER_SECOND) -> void:
	maximum = max_mana
	current = max_mana
	regen_per_second = regen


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
	add(regen_per_second * delta, &"natural")


func fraction() -> float:
	return current / maximum if maximum > 0.0 else 0.0
