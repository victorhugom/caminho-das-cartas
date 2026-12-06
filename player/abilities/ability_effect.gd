class_name AbilityEffect
extends RefCounted
## What a NON-shot card does when it is used (instant or targeted). The player controller knows nothing about
## concrete cards: it checks mana/cooldown, asks `can_use`, spends, then calls `execute`. A new support card is one
## subclass + one AbilityDef row, never an edit of Player (M3 revision, D-80).
##
## `target` is the world point the player confirmed (Vector2.ZERO for instant cards); `direction` is the aim.


## Extra conditions besides mana and cooldown (e.g. "not at full health"). Nothing is spent when false.
func can_use(_player: Node, _target: Vector2, _direction: Vector2) -> bool:
	return true


## Applies the effect. Only called after can_use() was true and the resources were spent.
func execute(_player: Node, _target: Vector2, _direction: Vector2) -> void:
	pass


## One short line for the deck tooltip ("Cura 3 HP"); empty = nothing to say.
func describe() -> String:
	return ""
