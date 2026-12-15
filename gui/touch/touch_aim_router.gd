class_name TouchAimRouter
extends RefCounted
## Twin-stick multitouch rules (RC3): pure (no scene, no OS input), shared by every touch control.
##
## Each finger (touch index) is CAPTURED by the control it first pressed and keeps that control until it lifts or the
## touch is cancelled, wherever it travels; a control holds at most one finger and a finger at most one control, so a
## finger can never steal (or be stolen by) another control. Controls:
##   MOVE    left stick, 360 degrees, floating origin
##   AIM     right stick, 360 degrees; dragged beyond the dead zone it is "active" (the aim line shows); LETTING GO
##           while active fires (`aim_released`); letting go inside the dead zone, or a cancelled touch, fires nothing
##   CARD_n  a hand card: a TAP (release near where it went down) selects it. It never aims, moves or fires.
## The router only DECIDES and emits; the presentation and the Player (shared gameplay) consume the events.

signal moved(vector: Vector2)
## direction: unit vector of the last valid drag; strength: 0..1 of the radius; active: beyond the dead zone
signal aimed(direction: Vector2, strength: float, active: bool)
signal card_selected(slot: int)
## the aim stick was LET GO past its dead zone (a real release, never a cancel): direction + strength at that instant
signal aim_released(direction: Vector2, strength: float)

enum Pad { MOVE = -1, AIM = -2, CARD_0 = 0, CARD_1 = 1, CARD_2 = 2 }

## movement stick dead zone (fraction of the radius)
const STICK_DEAD_ZONE := 0.12
## aim stick dead zone: inside it nothing fires and the aim does not change
const AIM_DEAD_ZONE := 0.22
## a card tap may wander this far (viewport units) before it stops being a tap
const TAP_SLOP := 28.0

var move_dead_zone := STICK_DEAD_ZONE
var aim_dead_zone := AIM_DEAD_ZONE
var enabled := true

## touch index -> {"control", "origin", "radius", "dir", "strength", "moved"}
var _fingers := {}
var _control_finger := {}  # control -> touch index


static func is_card(control: int) -> bool:
	return control >= Pad.CARD_0


## A finger went down on `control`, with touch origin `origin` and drag radius `radius`. Returns true when captured
## (false: disabled, finger already captured, or the control already has a finger).
func press(finger: int, control: int, origin: Vector2, radius: float) -> bool:
	if not enabled or _fingers.has(finger) or _control_finger.has(control) or radius <= 0.0:
		return false
	_fingers[finger] = {
		"control": control, "origin": origin, "radius": radius, "dir": Vector2.ZERO, "strength": 0.0, "moved": false
	}
	_control_finger[control] = finger
	if control == Pad.MOVE:
		moved.emit(Vector2.ZERO)
	elif control == Pad.AIM:
		aimed.emit(Vector2.ZERO, 0.0, false)
	return true


## The finger moved. Ignored for fingers that were not captured by a control (no stray events).
func drag(finger: int, position: Vector2) -> void:
	if not _fingers.has(finger):
		return
	var f: Dictionary = _fingers[finger]
	var offset: Vector2 = position - (f["origin"] as Vector2)
	var strength := clampf(offset.length() / float(f["radius"]), 0.0, 1.0)
	var control: int = f["control"]
	if control == Pad.MOVE:
		var vector := Vector2.ZERO
		if strength > move_dead_zone:
			# rescale so the stick ramps from 0 right after the dead zone to 1 at the rim: no jump at the edge
			vector = offset.normalized() * ((strength - move_dead_zone) / (1.0 - move_dead_zone))
		f["dir"] = vector
		f["strength"] = strength
		moved.emit(vector)
	elif control == Pad.AIM:
		var active := strength > aim_dead_zone
		if active:
			f["dir"] = offset.normalized()
		f["strength"] = strength
		aimed.emit(f["dir"], strength, active)
	elif offset.length() > TAP_SLOP:
		f["moved"] = true  # a card finger that travels is not a tap


## The finger lifted. A card is selected only by a tap (it stayed near its press point).
func release(finger: int) -> void:
	if not _fingers.has(finger):
		return
	var f: Dictionary = _fingers[finger]
	var control: int = f["control"]
	_forget(finger)
	_finish(control, not bool(f["moved"]))
	if control == Pad.AIM and float(f["strength"]) > aim_dead_zone and (f["dir"] as Vector2) != Vector2.ZERO:
		aim_released.emit(f["dir"], float(f["strength"]))


## The OS took the touch away (call, gesture, notification shade): same as lifting WITHOUT any effect.
func touch_cancelled(finger: int) -> void:
	if not _fingers.has(finger):
		return
	var control: int = (_fingers[finger] as Dictionary)["control"]
	_forget(finger)
	_finish(control, false)


## Focus lost, pause, menu opened, scene change: every finger is dropped, nothing is selected, the sticks stop.
func cancel_all() -> void:
	for finger: int in _fingers.keys():
		touch_cancelled(finger)


func is_held(control: int) -> bool:
	return _control_finger.has(control)


func finger_of(control: int) -> int:
	return int(_control_finger.get(control, -1))


## Current drag strength (0..1) of the finger holding `control`; 0 when none.
func strength_of(control: int) -> float:
	if not _control_finger.has(control):
		return 0.0
	return float((_fingers[_control_finger[control]] as Dictionary)["strength"])


func finger_known(finger: int) -> bool:
	return _fingers.has(finger)


func active_fingers() -> int:
	return _fingers.size()


func _finish(control: int, as_tap: bool) -> void:
	if control == Pad.MOVE:
		moved.emit(Vector2.ZERO)
	elif control == Pad.AIM:
		aimed.emit(Vector2.ZERO, 0.0, false)
	elif as_tap:
		card_selected.emit(control)


func _forget(finger: int) -> void:
	var control: int = (_fingers[finger] as Dictionary)["control"]
	_fingers.erase(finger)
	_control_finger.erase(control)
