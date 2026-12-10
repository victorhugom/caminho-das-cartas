class_name BossWarning
extends Node2D
## Aviso de chao de UM tentaculo (Sprint 10): o anel segmentado `chao_aviso.png` (5 quadros de 96x48, 10 FPS = 0,5 s)
## centrado na raiz do tentaculo. Quando termina chama `on_done` (e so entao o tentaculo existe: sem
## dano antes do aviso).
## O anel NAO e a hitbox: so diz "aqui vem algo". Libera-se sozinho; o grupo "boss_hostile" permite
## limpar tudo na derrota.

const SHEET := preload("res://assets/enemies/boss/chao_aviso.png")
const FRAMES := 5
const FPS := 10.0
const OFFSET := Vector2(0, -13)

var on_done := Callable()
var duration := 0.5
var _age := 0.0
var _sprite: Sprite2D


func _ready() -> void:
	add_to_group("boss_hostile")
	z_index = -1  # sobre o chao, sob jogador e inimigos
	_sprite = Sprite2D.new()
	_sprite.texture = SHEET
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.hframes = FRAMES
	_sprite.offset = OFFSET
	add_child(_sprite)


func _process(delta: float) -> void:
	_age += delta
	var t := clampf(_age / maxf(duration, 0.01), 0.0, 0.999)
	_sprite.frame = int(t * FRAMES)
	# o ultimo meio segundo pisca mais forte: reforco da urgencia sem mudar a arte
	_sprite.modulate = Color(1, 1, 1, 0.75 + 0.25 * sin(_age * 20.0))
	if _age >= duration:
		if on_done.is_valid():
			on_done.call()
		queue_free()
