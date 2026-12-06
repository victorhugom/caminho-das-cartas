class_name AbilityCooldowns
extends RefCounted
## Individual cooldown of every ability, keyed by ability id (M3.1). It lives in the RUN state, not in the equipped
## slot: swapping a card in or out of the hand neither resets nor shares a cooldown.

var _remaining := {}  # StringName -> seconds
var _total := {}  # StringName -> seconds the last start() used (for the HUD fill)


func is_ready(id: StringName) -> bool:
	return remaining(id) <= 0.0


func remaining(id: StringName) -> float:
	return _remaining.get(id, 0.0)


## 0 = ready, 1 = just used.
func fraction(id: StringName) -> float:
	var total: float = _total.get(id, 0.0)
	return clampf(remaining(id) / total, 0.0, 1.0) if total > 0.0 else 0.0


func start(id: StringName, seconds: float) -> void:
	_remaining[id] = seconds
	_total[id] = seconds


func tick(delta: float) -> void:
	for id: StringName in _remaining:
		_remaining[id] = maxf(_remaining[id] - delta, 0.0)
