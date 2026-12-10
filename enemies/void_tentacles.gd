class_name VoidTentacles
extends Node2D

@onready var animation_player: AnimationPlayer = $AnimationPlayer

@export var loop:= false
## Sprint 10 (chefe com definicao): dano em PV (negativo = o da cena) e inicio SEGURO (a hitbox so liga
## quando a animacao a liga)
var damage_amount := -1.0
var safe_start := false

const CORAL_SHEET := preload("res://assets/enemies/boss/bossattack3_coral_energia.png")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if damage_amount >= 0.0 or safe_start:
		$Sprite2D.texture = CORAL_SHEET  # arte aprovada (mesma grade 19x1)
		var box := $Sprite2D/MeleeCollisionBox as MeleeCollisionBox
		if damage_amount >= 0.0:
			box.damage_amount = damage_amount
		if safe_start:
			box.monitoring = false
			box.monitorable = false
	# o golpe do tentaculo = a janela da hitbox (a animacao a liga): o som emerge junto com o dano, nunca antes do aviso
	($Sprite2D/MeleeCollisionBox as MeleeCollisionBox).swing_started.connect(
		func() -> void: GlobalAudio.cue(&"boss.slam", self, {"volume_db": -7.0, "pitch": 1.18})
	)
	animation_player.play("default")
	
func _on_animation_player_animation_finished(_anim_name: StringName) -> void:
	if loop:
		animation_player.play("default")
	else:
		queue_free()
