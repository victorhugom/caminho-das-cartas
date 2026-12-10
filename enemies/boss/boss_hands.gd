class_name BossHands
extends Sprite2D
## Overlay das maos no inicio do `super_attack` (Sprint 10): `maos_overlay.png`, 10x3 celulas de 96x96, 30 quadros a
## 10 FPS (3 s, sem loop), mesmo offset e flip do sprite do chefe. Realca so a energia lateral; nao altera a anatomia.

const SHEET := preload("res://assets/enemies/boss/maos_overlay.png")
const FPS := 10.0
const TOTAL := 30

var _age := 0.0


func setup(like: Sprite2D) -> void:
	texture = SHEET
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hframes = 10
	vframes = 3
	centered = like.centered
	offset = like.offset
	flip_h = like.flip_h
	frame = 0


func _process(delta: float) -> void:
	_age += delta
	var index := int(_age * FPS)
	if index >= TOTAL:
		queue_free()
		return
	frame = index
