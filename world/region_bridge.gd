class_name RegionBridge
extends Node2D
## Uma ponta de ponte fisica de madeira (Sprint 09E): substitui o portal entre regioes. O chao andavel (3 tiles)
## e pintado pela Region na camada do terreno (colisao e navegacao vem dele); aqui ficam a arte (modulos de 5 tiles do
## pacote aprovado), o PORTAO fisico da cabeceira (fecha enquanto o encontro nao permite passar) e a COSTURA: um gatilho
## no meio do vao. Atravessar a costura troca para a regiao do outro lado, que poe o jogador na costura da MESMA ponte:
## as duas cenas desenham o mesmo trecho de ponte em volta do ponto, entao a travessia e continua (sem portal visivel).

## Montagem definitiva (REFERENCIA.png): a ponte pode ser um CAMINHO de segmentos retos (em L). `path` = tiles centrais
## (globais) da cabecalheira desta regiao ate a outra ponta; as duas regioes desenham a ponte INTEIRA nas mesmas
## posicoes
## globais, e a costura fica num trecho reto no mesmo ponto das duas cenas (`seam_arc` = tiles ate ela, a partir desta
## cabeceira). Sem `path` a ponte e a reta antiga (LENGTH_TILES, costura a SEAM_TILES).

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
var direction := Vector2i.RIGHT  # da ilha para fora (primeiro trecho)
var head_tile := Vector2i.ZERO  # primeiro tile do chao da ponte (a partir da ilha), no eixo central
var path: Array[Vector2i] = []  # vertices do eixo em tiles; [cabeceira, ..., outra ponta]
var seam_arc := float(SEAM_TILES) + 0.5  # tiles de eixo ate a costura, a partir da cabeceira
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


func setup(
	id: String, region_id: String, dir: Vector2i, head: Vector2i, axis_path: Array[Vector2i] = [], seam := -1.0
) -> void:
	bridge_id = id
	from_region = region_id
	direction = dir
	head_tile = head
	path = axis_path if not axis_path.is_empty() else [head, head + dir * (LENGTH_TILES - 1)]
	seam_arc = seam if seam >= 0.0 else float(SEAM_TILES) + 0.5
	name = "Bridge_%s" % id


## Tiles de chao de um caminho (3 de largura em cada trecho reto; a esquina e um quadrado 3x3 compartilhado).
static func tiles_of_path(axis_path: Array[Vector2i]) -> Array[Vector2i]:
	var seen := {}
	var out: Array[Vector2i] = []
	for i in axis_path.size() - 1:
		var a := axis_path[i]
		var b := axis_path[i + 1]
		var dir := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		var side := Vector2i(-dir.y, dir.x)
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for along in steps + 1:
			for across in range(-1, WIDTH_TILES - 1):
				var tile := a + dir * along + side * across
				if not seen.has(tile):
					seen[tile] = true
					out.append(tile)
	return out


## Comprimento do eixo em tiles (soma dos trechos).
static func arc_length(axis_path: Array[Vector2i]) -> float:
	var total := 0.0
	for i in axis_path.size() - 1:
		total += float(maxi(absi(axis_path[i + 1].x - axis_path[i].x), absi(axis_path[i + 1].y - axis_path[i].y)))
	return total


func path_length() -> float:
	return arc_length(path)


## Direcao do trecho que contem o ponto a `tiles` da cabeceira.
func direction_at(tiles: float) -> Vector2i:
	var left := tiles
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var length := float(maxi(absi(b.x - a.x), absi(b.y - a.y)))
		if left <= length or i == path.size() - 2:
			return Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		left -= length
	return direction


## Tiles de chao da ponte (3 de largura x LENGTH_TILES de comprimento), no sistema de tiles da regiao.
static func floor_tiles(dir: Vector2i, head: Vector2i) -> Array[Vector2i]:
	return tiles_of_path([head, head + dir * (LENGTH_TILES - 1)])


func is_horizontal() -> bool:
	return direction.x != 0


## Centro de um ponto do eixo da ponte a `tiles` tiles da cabeceira, em px do mundo.
func axis_point(tiles: float) -> Vector2:
	var left := tiles
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var length := float(maxi(absi(b.x - a.x), absi(b.y - a.y)))
		var dir := Vector2(signi(b.x - a.x), signi(b.y - a.y))
		if left <= length or i == path.size() - 2:
			return (Vector2(a) + dir * left + Vector2(0.5, 0.5)) * TILE
		left -= length
	return (Vector2(head_tile) + Vector2(0.5, 0.5)) * TILE


func seam_position() -> Vector2:
	return axis_point(seam_arc)


## Onde o jogador aparece ao chegar: ARRIVAL_BACK tiles para o lado da ilha, fora do gatilho. Voltar pela mesma
## ponte e entrar de novo na costura (travessia nos dois sentidos, sem precisao de "sair do gatilho" antes).
func arrival_position() -> Vector2:
	return axis_point(seam_arc - ARRIVAL_BACK)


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
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var dir := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		var first := a if i == 0 else a + dir * 2  # depois do quadrado da esquina (a esquina ocupa a-1 .. a+1)
		var last := b if i == path.size() - 2 else b - dir * 2
		_add_leg_art(first, last, dir)
	for i in range(1, path.size() - 1):
		_add_corner_art(path[i])


## Um trecho reto: modulos de 5 tiles a partir de `first`, o ultimo recortado (sem esticar pixel).
func _add_leg_art(first: Vector2i, last: Vector2i, dir: Vector2i) -> void:
	var span := last - first
	if span.x * dir.x + span.y * dir.y < 0:
		return  # trecho curto demais: a esquina cobre tudo
	var rows := maxi(absi(span.x), absi(span.y)) + 1
	var horizontal := dir.x != 0
	var tex := TEX_HORIZONTAL if horizontal else TEX_VERTICAL
	var module := tex.get_size()
	var module_rows := MODULE_TILES
	var k := 0
	var done := 0
	while done < rows:
		var take := mini(module_rows, rows - done)
		var sprite := Sprite2D.new()
		sprite.name = "Span%d_%d_%d" % [first.x, first.y, k]
		sprite.texture = tex
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var length_px := take * TILE
		if horizontal:
			var band_top := float((first.y - 1) * TILE)
			var start_x := float(first.x * TILE) if dir.x > 0 else float((first.x + 1) * TILE)
			var x := start_x + float(done * TILE) * float(dir.x)
			if dir.x < 0:
				x -= length_px
			var from_x := 0.0 if dir.x > 0 else module.x - length_px
			sprite.region_enabled = true
			sprite.region_rect = Rect2(from_x, 0.0, length_px, module.y)
			sprite.position = Vector2(x, band_top)
		else:
			var band_left := float((first.x - 1) * TILE)
			var start_y := float(first.y * TILE) if dir.y > 0 else float((first.y + 1) * TILE)
			var y := start_y + float(done * TILE) * float(dir.y)
			if dir.y < 0:
				y -= length_px
			var from_y := 0.0 if dir.y > 0 else module.y - length_px
			sprite.region_enabled = true
			sprite.region_rect = Rect2(0.0, from_y, module.x, length_px)
			sprite.position = Vector2(band_left, y)
		add_child(sprite)
		done += take
		k += 1


## O quadrado 3x3 da esquina e so tabuas (sem postes atravessando a passagem).
func _add_corner_art(corner: Vector2i) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Corner_%d_%d" % [corner.x, corner.y]
	sprite.texture = _corner_texture()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(corner - Vector2i.ONE) * TILE
	add_child(sprite)


static var _corner: Texture2D


## 96x96 so de tabuas, feito das proprias tabuas da ponte vertical (as colunas dos postes sao trocadas pelas
## colunas de tabua mais proximas). Nenhum pixel novo: so reuso do atlas aprovado.
static func _corner_texture() -> Texture2D:
	if _corner != null:
		return _corner
	var src := TEX_VERTICAL.get_image()
	if src.is_compressed():
		src.decompress()
	var out := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var sx := x
			if x < 28:
				sx = x + 28
			elif x >= 68:
				sx = x - 28
			out.set_pixel(x, y, src.get_pixel(sx, y + 24))
	_corner = ImageTexture.create_from_image(out)
	return _corner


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
	var seam_dir := direction_at(seam_arc)
	rect.size = Vector2(TILE, WIDTH_TILES * TILE) if seam_dir.x != 0 else Vector2(WIDTH_TILES * TILE, TILE)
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
