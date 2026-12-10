class_name TouchCombat
extends RefCounted
## Android playtest V0.1: the bridge between the touch router and the SHARED gameplay of the Player. It holds no combat
## rules: it only selects, aims and asks the Player to use the card (try_fire / confirm_preparation / press_slot), so
## cooldown, mana, charges, walls and effects behave exactly as with the mouse. Pure of OS input and of any scene
## except the Player it drives, which makes it testable with a real Player and simulated gestures.
##
## Per card kind (AbilityDef.Kind):
##   SHOT     press selects the card, dragging aims the orbiting card, releasing fires ONCE (try_fire)
##   TARGETED press opens the preparation, dragging places the target, releasing confirms it
##   INSTANT  no direction: a tap (release inside the neutral zone) uses it; dragging out of the zone cancels

var player: Player
var move_stick := Vector2.ZERO
var _slot := -1  # card being prepared (-1 = none)
var _aimed := false  # a direction was received since the press

## counters for tests / telemetry
var fired := 0
var cancelled := 0


func _init(target: Player = null) -> void:
	player = target


func is_preparing() -> bool:
	return _slot >= 0


func prepared_slot() -> int:
	return _slot


## Stick of the left hand.
func set_move(vector: Vector2) -> void:
	move_stick = vector
	if player != null:
		player.touch_move = vector


## A finger went down on the card of hand position `slot`. false = nothing prepared (empty slot, controls blocked).
func begin(slot: int) -> bool:
	if _slot >= 0:
		cancel()
	var def := _def(slot)
	if def == null or player == null or not player.abilities_enabled() or player._controls_blocked():
		return false
	match def.kind:
		AbilityDef.Kind.SHOT:
			player.select_shot(def.id)
		AbilityDef.Kind.TARGETED:
			if not player.begin_preparation(def):
				return false
		AbilityDef.Kind.INSTANT:
			pass
		_:
			return false  # one-time unlock cards keep their hold gesture, not handled here
	_slot = slot
	_aimed = false
	return true


## The finger moved: `direction` is a unit vector, `strength` 0..1 of the drag radius.
func aim(slot: int, direction: Vector2, strength: float) -> void:
	if slot != _slot or player == null:
		return
	var def := _def(slot)
	if def == null or def.kind == AbilityDef.Kind.INSTANT:
		return
	_aimed = true
	player.card_aim.aim_override = direction
	if _ground_point(def):
		var near := def.target_range_min
		var far := def.target_range
		player.card_aim.aim_distance_override = lerpf(near, far, clampf(strength, 0.0, 1.0))


## The finger lifted outside the neutral zone: use the card once. Returns true when something really happened.
func release_fire(slot: int, direction: Vector2, strength: float) -> bool:
	if slot != _slot or player == null:
		return false
	aim(slot, direction, strength)
	var def := _def(slot)
	var ok := false
	if def != null and not player._controls_blocked():
		match def.kind:
			AbilityDef.Kind.SHOT:
				ok = player.try_fire()
			AbilityDef.Kind.TARGETED:
				ok = player.confirm_preparation()
	if def != null and def.kind == AbilityDef.Kind.TARGETED and not ok:
		player.cancel_preparation()  # a refused target never leaves the card half open on a touch screen
	_finish()
	fired += 1 if ok else 0
	return ok


## The finger lifted inside the neutral zone. SHOT / TARGETED: cancel (nothing spent). INSTANT: the tap uses it.
func release_neutral(slot: int) -> bool:
	if slot != _slot or player == null:
		return false
	var def := _def(slot)
	var ok := false
	if def != null and def.kind == AbilityDef.Kind.INSTANT and not player._controls_blocked():
		ok = player.press_slot(slot)
		fired += 1 if ok else 0
	else:
		cancelled += 1
		if def != null and def.kind == AbilityDef.Kind.TARGETED:
			player.cancel_preparation()
	_finish()
	return ok


## Cancels whatever is being prepared: nothing is spent, nothing leaves.
func cancel() -> void:
	if _slot < 0:
		return
	var def := _def(_slot)
	if def != null and def.kind == AbilityDef.Kind.TARGETED and player != null:
		player.cancel_preparation()
	cancelled += 1
	_finish()


func _finish() -> void:
	_slot = -1
	_aimed = false
	if player != null and player.card_aim != null:
		player.card_aim.aim_override = Vector2.ZERO
		player.card_aim.aim_distance_override = -1.0


func _def(slot: int) -> AbilityDef:
	if player == null or slot < 0 or slot >= AbilityTuning.EQUIPPED_SLOTS:
		return null
	var id := player.loadout.ability_at(slot)
	return AbilityTuning.get_def(id) if id != &"" else null


func _ground_point(def: AbilityDef) -> bool:
	return def.kind == AbilityDef.Kind.TARGETED or def.get_module().ground_point()
