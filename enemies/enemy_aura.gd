class_name EnemyAura
extends Node
## Sprint 09B: aura dos tiers Medium/Advanced (pacote OMDC_Enemy_Tiers_V01, vfx/*_back.png e *_front.png: 12 quadros de
## 64x64 por camada, 10 FPS). Duas camadas irmas do corpo (y-sort): a de tras um pouco acima do corpo em Y, a da frente
## um pouco abaixo, para ordenar sem z_index (que poderia ir para tras do chao). Sem colisao, sem logica de dano.
## Desliga na morte (sinal health_empty). Basic nao tem aura (definicao sem texturas = nenhum no criado).

const FRAMES := 12
const CELL := 64
const FPS := 10.0
const SORT_BIAS := 0.1

static var _frames_cache := {}

var _layers: Array[AnimatedSprite2D] = []


## Cria a aura de `def` no inimigo (nada acontece sem texturas). Chamado por EnemyDefinition.apply.
static func attach(enemy: Node2D, def: EnemyDefinition) -> void:
	if def.aura_back == null and def.aura_front == null:
		return
	var aura := EnemyAura.new()
	aura.name = "Aura"
	enemy.add_child(aura)
	aura._build(enemy, def)


static func frames_for(texture: Texture2D) -> SpriteFrames:
	if not _frames_cache.has(texture):
		var frames := SpriteFrames.new()
		frames.set_animation_speed(&"default", FPS)
		frames.set_animation_loop(&"default", true)
		for i in FRAMES:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(i * CELL, 0, CELL, CELL)
			frames.add_frame(&"default", atlas)
		_frames_cache[texture] = frames
	return _frames_cache[texture]


func _build(enemy: Node2D, def: EnemyDefinition) -> void:
	_add_layer(enemy, def.aura_back, def, -SORT_BIAS)
	_add_layer(enemy, def.aura_front, def, SORT_BIAS)
	var health := enemy.get_node_or_null("Health") as Health
	if health != null:
		health.health_empty.connect(stop)


func _add_layer(enemy: Node2D, texture: Texture2D, def: EnemyDefinition, bias: float) -> void:
	if texture == null:
		return
	var layer := AnimatedSprite2D.new()
	layer.name = "Back" if bias < 0.0 else "Front"
	layer.sprite_frames = frames_for(texture)
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.offset = def.aura_offset
	layer.scale = Vector2(def.aura_scale, def.aura_scale)
	layer.position = Vector2(0.0, bias)
	layer.play(&"default")
	enemy.add_child(layer)
	_layers.append(layer)


## morte: some junto com o corpo (nada de brilho sobre o corpo caindo)
func stop() -> void:
	for layer in _layers:
		if is_instance_valid(layer):
			layer.stop()
			layer.visible = false


func _exit_tree() -> void:
	for layer in _layers:
		if is_instance_valid(layer):
			layer.queue_free()
