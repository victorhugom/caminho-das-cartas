class_name EnemyBuffSpec
extends RefCounted
## Sprint 09B: UM encantamento temporario (modificador reutilizavel). Nao altera atributos: quem o recebe so le os
## multiplicadores ativos (EnemyBuffs). Futuros apoios criam outro spec (id novo), sem tocar nos inimigos.

var id: StringName = &"xama_enchant"
var damage_multiplier := 1.25
var speed_multiplier := 1.2
var duration := 5.0
var color := Color(0.45, 1.0, 0.55)


static func make(
	spec_id: StringName, damage_bonus: float, speed_bonus: float, seconds: float, tint := Color(0.45, 1.0, 0.55)
) -> EnemyBuffSpec:
	var spec := EnemyBuffSpec.new()
	spec.id = spec_id
	spec.damage_multiplier = 1.0 + damage_bonus
	spec.speed_multiplier = 1.0 + speed_bonus
	spec.duration = seconds
	spec.color = tint
	return spec
