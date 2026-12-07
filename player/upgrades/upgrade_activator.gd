class_name UpgradeActivator
extends Node
## The "hold the key" confirmation of a single-use card (M4.4, hypothesis O-15: 0.5 s). Pure timing, no game rules:
## `begin` on the key press, `release` on the key release (cancels), `tick` every physics frame (cancels when the
## controls are blocked, completes after HOLD_SECONDS). The Player listens to `completed` and runs UpgradeActivation.

signal completed(slot: int, card: StringName)
signal cancelled(slot: int)

const HOLD_SECONDS := 0.5

var slot := -1
var card: StringName = &""
var elapsed := 0.0
var is_holding: bool:
	get:
		return slot >= 0


## 0..1 of the confirmation (0 when nothing is held), for the HUD.
func progress() -> float:
	return clampf(elapsed / HOLD_SECONDS, 0.0, 1.0) if is_holding else 0.0


func begin(new_slot: int, id: StringName) -> bool:
	if is_holding or id == &"":
		return false
	slot = new_slot
	card = id
	elapsed = 0.0
	return true


## The key of `released_slot` went up: releasing before the time is up cancels.
func release(released_slot: int) -> void:
	if is_holding and released_slot == slot:
		cancel()


func cancel() -> void:
	if not is_holding:
		return
	var old := slot
	_reset()
	cancelled.emit(old)


func tick(delta: float, blocked: bool) -> void:
	if not is_holding:
		return
	if blocked:
		cancel()
		return
	elapsed += delta
	if elapsed >= HOLD_SECONDS:
		var done_slot := slot
		var done_card := card
		_reset()
		completed.emit(done_slot, done_card)


func _reset() -> void:
	slot = -1
	card = &""
	elapsed = 0.0
