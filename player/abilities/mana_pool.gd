class_name ManaPool
extends RefCounted
## Mana of the run (M3.1). Pure logic, driven by `tick(delta)` so it follows the game clock:
## with Engine.time_scale < 1 (the ritual's slow-down) regeneration slows down by the same factor.

signal changed(current: float, maximum: float)

var maximum: float
var current: float
var regen_per_second: float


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
	current = maxf(current - amount, 0.0)
	changed.emit(current, maximum)
	return true


func add(amount: float) -> void:
	if amount <= 0.0 or current >= maximum:
		return
	current = minf(current + amount, maximum)
	changed.emit(current, maximum)


func tick(delta: float) -> void:
	add(regen_per_second * delta)


func fraction() -> float:
	return current / maximum if maximum > 0.0 else 0.0
