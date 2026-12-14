class_name RegionBridge
extends Node2D
## Uma ponta de ponte fisica de madeira (Sprint 09E): substitui o portal entre regioes. O chao andavel (3 tiles)
## e pintado pela Region na camada do terreno (colisao e navegacao vem dele); aqui ficam a arte (modulos de 5 tiles do
## pacote aprovado), o PORTAO fisico da cabeceira (fecha enquanto o encontro nao permite passar) e a COSTURA: um gatilho
## no meio do vao. Atravessar a costura troca para a regiao do outro lado, que poe o jogador na costura da MESMA ponte:
## as duas cenas desenham o mesmo trecho de ponte em volta do ponto, entao a travessia e continua (sem portal visivel).

signal crossed(bridge_id: String)

const TILE := 32
const WIDTH_TILES := 3
const LENGTH_TILES := 25  # chao + arte; a ponta fica alem do alcance da camera a partir da costura
const SEAM_TILES := 10  # distancia da cabeceira (borda da ilha) ate a costura
const MODULE_TILES := 5
const ARRIVAL_BACK := 2.0  # tiles em direcao a ilha, a partir da costura
const GATE_COLOR := Color(0.62, 0.3, 0.95, 0.42)
const GLOW_TEXTURE := preload("res://assets/environment/atmosphere/luz_radial_128.png")
const TEX_VERTICAL := preload("res://assets/world/bridges/ponte_vertical.png")
const TEX_HORIZONTAL := preload("res://assets/world/bridges/ponte_horizontal.png")

var bridge_id := ""
var from_region := ""
var direction := Vector2i.RIGHT  # da ilha para fora
var head_tile := Vector2i.ZERO  # primeiro tile do chao da ponte (a partir da ilha), no eixo central
var locked := false:
	set(value):
		locked = value
		_refresh()
var arm_seam := true  # a chegada fica 2 tiles antes da costura: so a pausa curta (_grace) evita o disparo imediato
var seam: Area2D
var gate: StaticBody2D
var _gate_shape: CollisionShape2D
var _gate_visual: Polygon2D
var _grace := 0.0


func setup(id: String, region_id: String, dir: Vector2i, head: Vector2i) -> void:
	bridge_id = id
	from_region = region_id
	direction = dir
	head_tile = head
	name = "Bridge_%s" % id


## Tiles de chao da ponte (3 de largura x LENGTH_TILES de comprimento), no sistema de tiles da regiao.
static func floor_tiles(dir: Vector2i, head: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var side := Vector2i(-dir.y, dir.x)  # perpendicular
	for along in LENGTH_TILES:
		for across in range(-1, WIDTH_TILES - 1):
			out.append(head + dir * along + side * across)
	return out


func is_horizontal() -> bool:
	return direction.x != 0


## Centro de um ponto do eixo da ponte a `tiles` tiles da cabeceira, em px do mundo.
func axis_point(tiles: float) -> Vector2:
	return (Vector2(head_tile) + Vector2(direction) * tiles + Vector2(0.5, 0.5)) * TILE


func seam_position() -> Vector2:
	return axis_point(SEAM_TILES + 0.5)


## Onde o jogador aparece ao chegar: ARRIVAL_BACK tiles para o lado da ilha, fora do gatilho. Voltar pela mesma
## ponte e entrar de novo na costura (travessia nos dois sentidos, sem precisao de "sair do gatilho" antes).
func arrival_position() -> Vector2:
	return axis_point(SEAM_TILES + 0.5 - ARRIVAL_BACK)


func _ready() -> void:
	z_index = -1  # sobre o chao (z -2), sob o jogador e os props
	_build_glow()
	y_sort_enabled = false
	_build_art()
	_build_gate()
	_build_seam()
	_refresh()


func _process(delta: float) -> void:
	_grace = maxf(_grace - delta, 0.0)


## Luz fria e discreta na cabeceira (Mapa Vazio V03: a ponte tem de ser lida dentro da nevoa). So visual.
func _build_glow() -> void:
	var glow := PointLight2D.new()
	glow.name = "HeadGlow"
	glow.texture = GLOW_TEXTURE
	glow.color = Color("#9fb8e8")
	glow.energy = 0.32
	glow.texture_scale = 1.8
	glow.shadow_enabled = false
	glow.position = axis_point(1.5)
	add_child(glow)


func _build_art() -> void:
	var tex := TEX_HORIZONTAL if is_horizontal() else TEX_VERTICAL
	var module := tex.get_size()
	var rect := floor_rect(direction, head_tile)
	for i in LENGTH_TILES / MODULE_TILES:
		var sprite := Sprite2D.new()
		sprite.name = "Span%d" % i
		sprite.texture = tex
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var pos := rect.position
		# o primeiro modulo parte da cabeceira (borda da ilha) e cresce para fora
		if direction.x > 0:
			pos.x += module.x * i
		elif direction.x < 0:
			pos.x = rect.end.x - module.x * (i + 1)
		elif direction.y > 0:
			pos.y += module.y * i
		else:
			pos.y = rect.end.y - module.y * (i + 1)
		sprite.position = pos
		add_child(sprite)


## Retangulo (px do mundo) do chao da ponte.
static func floor_rect(dir: Vector2i, head: Vector2i) -> Rect2:
	var rect := Rect2()
	var first := true
	for tile in floor_tiles(dir, head):
		var box := Rect2(Vector2(tile) * TILE, Vector2(TILE, TILE))
		rect = box if first else rect.merge(box)
		first = false
	return rect


func _build_gate() -> void:
	gate = StaticBody2D.new()
	gate.name = "Gate"
	gate.collision_layer = 8  # camada "wall": bloqueia jogador, inimigos e projeteis como as paredes
	gate.collision_mask = 0
	_gate_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var thick := TILE * 1.0
	rect.size = Vector2(thick, WIDTH_TILES * TILE) if is_horizontal() else Vector2(WIDTH_TILES * TILE, thick)
	_gate_shape.shape = rect
	gate.add_child(_gate_shape)
	gate.position = axis_point(0.0)
	add_child(gate)
	_gate_visual = Polygon2D.new()
	var half := rect.size / 2.0
	_gate_visual.polygon = PackedVector2Array(
		[Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
	)
	_gate_visual.color = GATE_COLOR
	gate.add_child(_gate_visual)


func _build_seam() -> void:
	seam = Area2D.new()
	seam.name = "Seam"
	seam.collision_layer = 0
	seam.collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(TILE, WIDTH_TILES * TILE) if is_horizontal() else Vector2(WIDTH_TILES * TILE, TILE)
	shape.shape = rect
	seam.add_child(shape)
	seam.position = seam_position()
	add_child(seam)
	seam.body_entered.connect(_on_seam_entered)
	seam.body_exited.connect(_on_seam_exited)


func _refresh() -> void:
	if _gate_shape == null:
		return
	_gate_shape.set_deferred("disabled", not locked)
	_gate_visual.visible = locked


## A chegada cai sobre a costura: ela fica desarmada ate o jogador sair.
func disarm_for_arrival() -> void:
	_grace = 0.5  # a costura continua armada: o jogador pode voltar pela mesma ponte logo apos chegar


func can_cross() -> bool:
	return arm_seam and not locked and _grace <= 0.0


func _on_seam_entered(body: Node2D) -> void:
	if body != Globals.player or not can_cross():
		return
	crossed.emit(bridge_id)
	_grace = 1.0  # um unico disparo por travessia
	WorldMap.cross.call_deferred(bridge_id, from_region, get_tree())  # fora do fluxo da fisica (troca de cena)


func _on_seam_exited(body: Node2D) -> void:
	if body == Globals.player:
		arm_seam = true
