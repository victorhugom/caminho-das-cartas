class_name PlayerUltimate
extends Node
## A Ultimate do Maguinho como componente (Sprint 12A, mesma abordagem de PlayerAudio): gatilho (Q), instanciar a forma
## monstruosa e anexa-la ao fim da animacao "transform". O ESTADO continua onde estava: `Player.is_transforming` (sondas e
## cenarios o leem) e `RunState.ultimate` (carga por abates). Comportamento identico ao de `player.gd`.

const SAUSAGE_MONSTER := preload("res://player/sausage_monster.tscn")

var player: Player
var transformation: Node2D
## segundos da forma monstruosa (0 = ate a vida acabar, como antes da Sprint 10)
var transform_duration := 0.0


## Q: independente da mao e da mana. So age se desbloqueada e carregada; gasta a carga inteira.
func trigger() -> bool:
	if player.is_transforming or not player.run.ultimate.consume():
		return false
	transform_duration = AbilityTuning.ULTIMATE_DURATION
	GlobalAudio.cue(&"monster.ultimate_start")
	RunTelemetry.count(&"ultimates")
	begin()
	return true


## Instancia a forma e toca a animacao; a forma entra em cena quando ela termina (`attach`).
func begin() -> void:
	if player.is_transforming:
		return
	player.is_transforming = true
	Globals.player = player
	transformation = SAUSAGE_MONSTER.instantiate()
	transformation.duration = transform_duration
	transform_duration = 0.0
	transformation.position = player.global_position
	player.animation_player.play("transform")
	player.last_anim_direction = "down"


## fim da animacao "transform" do Maguinho
func attach() -> void:
	player.is_transforming = false
	SausageMonster.attach_to_scene(player.get_tree().current_scene, transformation)
