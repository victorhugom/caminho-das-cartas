class_name HealEffect
extends AbilityEffect
## The original "Vidinha" life card (CardDataHealth) under the mana economy: restores `amount` health, capped at the
## maximum. Refused (nothing spent) at full health, as the original card was not consumed when it could not heal.

@export var amount := 1


func can_use(player: Node, _target: Vector2, _direction: Vector2) -> bool:
	var health: Health = (player as Player).health
	return health.current_health < health.max_health


func execute(player: Node, _target: Vector2, _direction: Vector2) -> void:
	var p := player as Player
	var healed := mini(amount, p.health.max_health - p.health.current_health)
	p.health.increase_health(healed)
	RunTelemetry.healed(healed)


func describe() -> String:
	return "Cura %d HP" % amount
