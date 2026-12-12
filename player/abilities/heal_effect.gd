class_name HealEffect
extends AbilityEffect
## The original "Vidinha" life card (CardDataHealth) under the mana economy: restores `amount` health, capped at the
## maximum. Refused (nothing spent) at full health, as the original card was not consumed when it could not heal.

const AURA_FRAMES := preload("res://assets/vfx/cura_v01/cura_spriteframes.tres")
## centre of the body of the player (the same anchor as the other body effects: feet - 16 px)
const AURA_OFFSET := Vector2(0, -16)

@export var amount := 1


func can_use(player: Node, _target: Vector2, _direction: Vector2) -> bool:
	var health: Health = (player as Player).health
	return health.current_health < health.max_health


func execute(player: Node, _target: Vector2, _direction: Vector2) -> void:
	var p := player as Player
	var healed := mini(amount, p.health.max_health - p.health.current_health)
	p.health.increase_health(healed)
	RunTelemetry.healed(healed)
	_play_aura(p)


## Art V03 (cura, 40x40, 8 frames at 16 FPS = 0.5 s): the aura plays on the body of the caster in the SAME call that
## grants the life (never later, never twice: `can_use` already refused a full-health cast). Presentation only.
func _play_aura(p: Player) -> void:
	if not p.is_inside_tree() or p.get_tree().current_scene == null:
		return
	AnimFx.spawn(p.get_tree().current_scene, AURA_FRAMES, &"cura", p.global_position + AURA_OFFSET)


func describe() -> String:
	return "Cura %d HP" % amount
