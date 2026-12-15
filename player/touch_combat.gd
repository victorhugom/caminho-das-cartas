class_name TouchCombat
extends RefCounted
## Twin-stick bridge (RC3) between the touch router and the SHARED gameplay of the Player. It holds no combat rules: it
## only tells the Player where the player aims, when the aim was released (the basic shot), and which card the
## action button uses, so cadence, mana, cooldown, charges, walls and effects behave exactly as with the mouse.
## Pure of OS input and of any scene except the Player it drives, so it is testable with a real Player and gestures.
##
## Independence of the three systems:
##   movement   `set_move` -> Player.touch_move (the left stick)
##   aim + fire `set_aim`  -> CardAim.aim_override while dragging; `fire_released` casts the SELECTED card ONCE when the
##                            stick is let go (Básico, Água, Fogo... the same mechanism for every card, V02-fb1)
##   cards      `select`   -> only chooses which card the stick will cast; never fires, moves or aims
##   action     `use_action` -> only the hold-type powers (UNLOCK cards), the one thing a stick release cannot do
## Projectiles are born where the Player's orbiting card muzzle is (CardAim.solve_shot): the card widgets of the
## interface are never a position or an aiming reference.

## seconds the last aim direction is kept after the aim stick is released (the action button still points there)
const AIM_LINGER := 1.5
## how long a release waits for the basic cadence before it is dropped
const FIRE_BUFFER := 0.3

var player: Player
var move_stick := Vector2.ZERO
var selected_slot := -1  # hand position the action button uses (-1 = none)

## last aim the player gave (kept for AIM_LINGER s after release); ZERO = none
var aim_direction := Vector2.ZERO
var aim_strength := 0.0
var aim_active := false
var _linger := 0.0
var _pending := 0.0  # seconds a released shot may still wait for the cadence
var _action_slot := -1  # hold-type card (UNLOCK) currently held by the action button

## counters for tests / telemetry
var actions_used := 0
var selections := 0


func _init(target: Player = null) -> void:
	player = target


## Stick of the left hand.
func set_move(vector: Vector2) -> void:
	move_stick = vector
	if player != null:
		player.touch_move = vector


## Aim stick of the right hand. `active` = beyond the dead zone: the direction is applied and the aim line is shown.
## Nothing fires here: the shot leaves when the stick is let go (`fire_released`).
func set_aim(direction: Vector2, strength: float, active: bool) -> void:
	if active and direction != Vector2.ZERO:
		aim_strength = strength
		aim_direction = direction.normalized()
		_linger = AIM_LINGER
	aim_active = active
	_apply_aim()


## The aim stick was let go past its dead zone: ONE basic shot leaves along the final direction. If the basic cadence is
## still cooling down the shot waits for it (at most FIRE_BUFFER s), so a release is never swallowed by the cooldown.
func fire_released(direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		aim_direction = direction.normalized()
		_linger = AIM_LINGER
		_apply_aim()
	_pending = FIRE_BUFFER
	fire_tick(0.0)


## Every physics frame: delivers the pending release through the SAME entry points the keyboard and the mouse use
## (cadence, mana, cooldown, charges, walls, sound, effects). This only asks for it; it never decides anything. A cast
## refused by a point-blank wall is NOT retried (one fizzle, like a click).
func fire_tick(delta := 0.016) -> bool:
	if _pending <= 0.0 or player == null or not player.is_inside_tree():
		return false
	_pending -= delta
	var blocked_before := player.shots_blocked
	player._aim_face_timer = player.aim_face_duration  # the body faces the aim while it fires
	if _cast_selected():
		_pending = 0.0
		return true
	if player.shots_blocked != blocked_before or player._controls_blocked():
		_pending = 0.0
	return false


## V02-fb1: what the stick casts is the SELECTED card (the basic card when it is the selected one, or when nothing
## with an ability of its own is selected). The hold-type powers (UNLOCK) cannot be released from a stick: they keep
## the action button, so the stick falls back to the basic shot.
func _cast_selected() -> bool:
	var def := selected_def()
	if def == null or def.kind == AbilityDef.Kind.UNLOCK:
		return player._cast(fire_id(), true)
	match def.kind:
		AbilityDef.Kind.SHOT:
			# a refusal is voiced once (the first try); the retries inside the buffer stay silent
			return _cast_shot(def, def.id == AbilityTuning.BASIC or _pending < FIRE_BUFFER - 0.0001)
		AbilityDef.Kind.INSTANT:
			return player.press_slot(selected_slot)
		AbilityDef.Kind.TARGETED:
			return _cast_targeted(def)
	return false


## The card the stick casts now: the selected shot, else the free basic card (never nothing).
func fire_id() -> StringName:
	var def := selected_def()
	if def != null and def.kind == AbilityDef.Kind.SHOT:
		return def.id
	if player.run_cards != null and player.run_cards.equipped_ids().has(AbilityTuning.BASIC):
		return AbilityTuning.BASIC
	return player.selected_shot


## Ticks the linger: after AIM_LINGER s without the stick, the orbit goes back to following the movement / facing.
func update(delta: float) -> void:
	if aim_active or aim_direction == Vector2.ZERO:
		return
	_linger -= delta
	if _linger <= 0.0:
		aim_direction = Vector2.ZERO
		aim_strength = 0.0
		_apply_aim()


## Taps on the card of hand position `slot`: it becomes the card of the action button. Nothing is used.
func select(slot: int) -> bool:
	if _def(slot) == null:
		return false
	selected_slot = slot
	selections += 1
	_apply_aim()  # V02: the stored aim is re-read for the new card (a ground-point card keeps the stick strength)
	return true


## Keeps the selection pointing at something real: it follows the hand when a card leaves, and starts on the basic card
## when it is in the hand (the stick keeps casting what it always cast), else on the first card.
func sync_selection() -> void:
	if player == null:
		return
	if selected_slot >= 0 and _def(selected_slot) != null:
		return
	selected_slot = -1
	for i in AbilityTuning.EQUIPPED_SLOTS:
		var def := _def(i)
		if def != null and def.id == AbilityTuning.BASIC:
			selected_slot = i
			return
	for i in AbilityTuning.EQUIPPED_SLOTS:
		if _def(i) != null:
			selected_slot = i
			return


func selected_def() -> AbilityDef:
	return _def(selected_slot)


## The action button exists only for the hold-type powers (UNLOCK): every other card is cast by the aim stick.
func action_available() -> bool:
	var def := _def(selected_slot)
	return def != null and def.kind == AbilityDef.Kind.UNLOCK


## Action button pressed: the selected card's ability, once, along the current aim. Returns true when it happened.
func use_action() -> bool:
	if player == null or not action_available() or not player.abilities_enabled() or player._controls_blocked():
		return false
	var def := _def(selected_slot)
	var ok := false
	match def.kind:
		AbilityDef.Kind.SHOT:
			ok = _cast_shot(def)
		AbilityDef.Kind.INSTANT:
			ok = player.press_slot(selected_slot)
		AbilityDef.Kind.TARGETED:
			ok = _cast_targeted(def)
		AbilityDef.Kind.UNLOCK:
			ok = player.press_slot(selected_slot)  # one-time power: hold the button (see release_action)
			_action_slot = selected_slot if ok else -1
	actions_used += 1 if ok else 0
	return ok


## Action button lifted: a hold-type card (UNLOCK) is let go before its hold time = cancelled, as with the key.
func release_action() -> void:
	if _action_slot >= 0 and player != null:
		player.upgrade_activator.release(_action_slot)
	_action_slot = -1


## Everything stops: no basic shot, no movement, no half-used ability; the aim is forgotten.
func cancel() -> void:
	release_action()
	set_move(Vector2.ZERO)
	_pending = 0.0
	aim_active = false
	aim_direction = Vector2.ZERO
	aim_strength = 0.0
	_apply_aim()


func _cast_shot(def: AbilityDef, held := false) -> bool:
	var ground := def.get_module().ground_point()
	if ground:
		_open_ground_preview(def)
	var ok := player._cast(def.id, held)
	if ground:
		player.card_aim.clear_preview()
	return ok


func _cast_targeted(def: AbilityDef) -> bool:
	if not player.begin_preparation(def):
		return false
	_apply_aim()
	var ok := player.confirm_preparation()
	if not ok:
		player.cancel_preparation()  # a refused target never leaves the card half open on a touch screen
	return ok


func _open_ground_preview(def: AbilityDef) -> void:
	var aim := player.card_aim
	aim.show_preview(def.target_range, def.area_radius, true, CardAim.PreviewStyle.METEOR, def.target_range_min)
	_apply_aim()


## Pushes the aim to the Player's CardAim (direction and, for ground-point cards, how far from the stick strength).
func _apply_aim() -> void:
	if player == null or player.card_aim == null:
		return
	var aim := player.card_aim
	aim.aim_override = aim_direction
	var def := _def(selected_slot)
	if aim_direction != Vector2.ZERO and def != null and ground_point(def):
		var near := def.target_range_min
		var far := def.target_range
		aim.aim_distance_override = lerpf(near, far, clampf(aim_strength, 0.0, 1.0))
	else:
		aim.aim_distance_override = -1.0


func _def(slot: int) -> AbilityDef:
	if player == null or slot < 0 or slot >= AbilityTuning.EQUIPPED_SLOTS:
		return null
	var id := player.loadout.ability_at(slot)
	return AbilityTuning.get_def(id) if id != &"" else null


## The card lands on a ground point (meteor, targeted): the stick strength sets how far.
func ground_point(def: AbilityDef) -> bool:
	return def.kind == AbilityDef.Kind.TARGETED or def.get_module().ground_point()
