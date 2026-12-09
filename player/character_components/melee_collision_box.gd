class_name MeleeCollisionBox extends Area2D

@export var damage: int = 1 
## Sprint 09A: dano em PV de uma variante (fracionario, acumulado por Health.apply_damage). Negativo = usa `damage`.
@export var damage_amount := -1.0


## Sprint 09B: encantamento temporario (EnemyBuffs). O dano base nunca muda; so este multiplicador (1.0 = sem efeito).
var damage_multiplier := 1.0


func effective_damage() -> float:
	return (damage_amount if damage_amount >= 0.0 else float(damage)) * damage_multiplier


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
