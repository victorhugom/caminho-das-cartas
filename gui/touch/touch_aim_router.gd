class_name TouchAimRouter
extends RefCounted
## Android playtest V0.1, stage B: pure multitouch rules (no scene, no OS input) shared by every touch control.
##
## Each finger (touch index) is CAPTURED by the control it first pressed and keeps that control until it lifts or the
## touch is cancelled, wherever it travels. Controls: the movement stick (MOVE) and one aim control per hand card
## (CARD_0..CARD_2). A card control follows "press = prepare, drag = aim, release outside the neutral zone = fire,
## release inside it = cancel". Nothing ever fires while a finger is merely held, and losing the touch / the focus /
## opening a menu cancels every preparation without a shot. The router only DECIDES: it returns events that the
## presentation and the Player (shared gameplay) consume, so combat logic is never duplicated for Android.

signal prepared(control: int)
signal aimed(control: int, direction: Vector2, strength: float)
signal fired(control: int, direction: Vector2)
signal cancelled(control: int)
signal moved(vector: Vector2)

enum Pad { MOVE = -1, CARD_0 = 0, CARD_1 = 1, CARD_2 = 2 }

## fraction of the control radius (0..1) inside which a release cancels instead of firing
const NEUTRAL_ZONE := 0.25
## movement stick dead zone (fraction of the radius)
const STICK_DEAD_ZONE := 0.12

var neutral_zone := NEUTRAL_ZONE
var dead_zone := STICK_DEAD_ZONE
var enabled := true
## drag strength (0..1) the last finger had when it lifted (read right after `fired`)
var last_release_strength := 0.0

## touch index -> {"control", "origin", "radius", "dir", "strength"}
var _fingers := {}
var _control_finger := {}  # control -> touch index (one finger per control)


## A finger went down on `control`, whose touch origin is `origin` and drag radius `radius` (px). Returns true when
## the finger was captured (false: disabled, finger already used, or the control already has a finger).
func press(finger: int, control: int, origin: Vector2, radius: float) -> bool:
	if not enabled or _fingers.has(finger) or _control_finger.has(control) or radius <= 0.0:
		return false
	_fingers[finger] = {"control": control, "origin": origin, "radius": radius, "dir": Vector2.ZERO, "strength": 0.0}
	_control_finger[control] = finger
	if control == Pad.MOVE:
		moved.emit(Vector2.ZERO)
	else:
		prepared.emit(control)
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
		if strength > dead_zone:
			# rescale so the stick ramps from 0 right after the dead zone to 1 at the rim: no jump at the edge
			vector = offset.normalized() * ((strength - dead_zone) / (1.0 - dead_zone))
		f["dir"] = vector
		f["strength"] = strength
		moved.emit(vector)
		return
	if offset.length() > 0.001:
		f["dir"] = offset.normalized()
	f["strength"] = strength
	aimed.emit(control, f["dir"], strength)


## The finger lifted. A card fires only when released outside the neutral zone with a real direction.
func release(finger: int) -> void:
	if not _fingers.has(finger):
		return
	var f: Dictionary = _fingers[finger]
	var control: int = f["control"]
	last_release_strength = float(f["strength"])
	_forget(finger)
	if control == Pad.MOVE:
		moved.emit(Vector2.ZERO)
	elif float(f["strength"]) > neutral_zone and (f["dir"] as Vector2) != Vector2.ZERO:
		fired.emit(control, f["dir"])
	else:
		cancelled.emit(control)


## The OS took the touch away (call, gesture, notification shade): same as lifting WITHOUT ever firing.
func touch_cancelled(finger: int) -> void:
	if not _fingers.has(finger):
		return
	var control: int = (_fingers[finger] as Dictionary)["control"]
	_forget(finger)
	if control == Pad.MOVE:
		moved.emit(Vector2.ZERO)
	else:
		cancelled.emit(control)


## Focus lost, pause, menu opened, scene change: every finger is dropped, no shot leaves, the stick stops.
func cancel_all() -> void:
	for finger: int in _fingers.keys():
		touch_cancelled(finger)


func is_preparing(control: int) -> bool:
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


## Whether a release of this card right now would fire (used by the presentation to colour the preview).
func would_fire(control: int) -> bool:
	if not _control_finger.has(control):
		return false
	var f: Dictionary = _fingers[_control_finger[control]]
	return float(f["strength"]) > neutral_zone and (f["dir"] as Vector2) != Vector2.ZERO


func _forget(finger: int) -> void:
	var control: int = (_fingers[finger] as Dictionary)["control"]
	_fingers.erase(finger)
	_control_finger.erase(control)
