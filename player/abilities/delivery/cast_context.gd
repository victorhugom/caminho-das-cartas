class_name CastContext
extends RefCounted
## Everything a DeliveryModule needs to carry out one cast (Sprint 03): built by Player._cast, read by the module.

var player: Node2D  # the caster; `feet` is its ground position
var def: AbilityDef
var aim: CardAim
var shot: CardAim.AimShot  # the solved muzzle shot (origin, direction, ok)
var point := Vector2.ZERO  # the aimed ground point (cursor clamped to the card's range)
var mask := 256  # physics layers of what the cast may hurt (the caster's projectile mask)
var shooter: Shooter
var follow_up := Callable()  # resolves the origin of the follow-up projectiles of a volley
var feet := Vector2.ZERO


func parent() -> Node:
	return player.get_tree().current_scene
