class_name RegionBridge
extends Node2D
## Uma ponta de ponte fisica de madeira (Sprint 09E): substitui o portal entre regioes. Pontes Suspensas V03: o tablado
## fica SUSPENSO sobre o Vazio: a Region nao pinta terreno sob ele. Aqui ficam a arte (BridgeAtlas), as paredes laterais
## (o jogador nao anda no Vazio ao lado das tabuas), o PORTAO fisico da cabeceira (fecha enquanto o encontro nao
## permite passar) e a COSTURA: um gatilho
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
const WALL_THICKNESS := 24  # px de parede alem da borda do tablado
const ARRIVAL_BACK := 2.0  # tiles em direcao a ilha, a partir da costura
const GATE_COLOR := Color(0.62, 0.3, 0.95, 0.42)
const GLOW_TEXTURE := preload("res://assets/environment/atmosphere/luz_radial_128.png")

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
## RC12: why the gate is closed ("" = no hint): shown while the player stands in front of a closed gate
var lock_hint := ""
var _hint_area: Area2D
var _hint_shown := false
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
	_build_walls()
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


## Arte: pontes suspensas V03 (BridgeAtlas). Blocos de 3x3 tiles: ancoragem em cada ponta, curva em cada esquina e
## retas no meio (a sobra de 1-2 tiles e recortada do mesmo modulo; as cordas nunca atravessam a passagem). Nada de
## terreno
## por baixo: o Vazio aparece entre as tabuas e ao redor (a Region nao pinta chao sob a ponte).
func _build_art() -> void:
	var steps_last := path.size() - 2
	for i in path.size() - 1:
		var a := path[i]
		var d := leg_dir(i)
		var steps := leg_steps(i)
		var start_idx := 3 if i == 0 else 2  # depois da ancoragem / do bloco da esquina (que cobre a-1 .. a+1)
		var end_idx := steps - 3 if i == steps_last else steps - 2
		if i == 0:
			_add_block(BridgeAtlas.anchor_for(-d), a, d, 0)
		if i == steps_last:
			_add_block(BridgeAtlas.anchor_for(d), a, d, steps - 2)
		var idx := start_idx
		while idx + 2 <= end_idx:
			_add_block(BridgeAtlas.straight_for(d), a, d, idx)
			idx += 3
		if idx <= end_idx:
			_add_remainder(a, d, idx, end_idx - idx + 1)
	for i in range(1, path.size() - 1):  # esquinas por ultimo: cobrem a sobra de uma ancoragem curta
		_add_corner(path[i], leg_dir(i - 1), leg_dir(i))


func leg_dir(i: int) -> Vector2i:
	return Vector2i(signi(path[i + 1].x - path[i].x), signi(path[i + 1].y - path[i].y))


func leg_steps(i: int) -> int:
	return maxi(absi(path[i + 1].x - path[i].x), absi(path[i + 1].y - path[i].y))


## Um modulo 3x3 cujos tiles ao longo do eixo sao a + d*idx .. a + d*(idx+2).
func _add_block(module: StringName, a: Vector2i, d: Vector2i, idx: int) -> void:
	var first := a + d * idx
	var last := a + d * (idx + 2)
	var min_tile := Vector2i(mini(first.x, last.x), mini(first.y, last.y))
	min_tile -= Vector2i(1, 0) if d.y != 0 else Vector2i(0, 1)  # 3 de largura: um tile para cada lado do eixo
	_add_sprite(module, Vector2(min_tile) * TILE, BridgeAtlas.rect_of(module))


func _add_corner(vertex: Vector2i, din: Vector2i, dout: Vector2i) -> void:
	var module := BridgeAtlas.curve_for(din, dout)
	_add_sprite(module, Vector2(vertex - Vector2i.ONE) * TILE, BridgeAtlas.rect_of(module))


## Sobra de 1 ou 2 tiles de reta: janelas do mesmo modulo (sem esticar pixel; evita cortar o poste central, que fica
## no meio do modulo): 1 tile = [0,32); 2 tiles = [56,96) + [0,24).
func _add_remainder(a: Vector2i, d: Vector2i, idx: int, count: int) -> void:
	var first := a + d * idx
	var last := a + d * (idx + count - 1)
	var min_tile := Vector2i(mini(first.x, last.x), mini(first.y, last.y))
	min_tile -= Vector2i(1, 0) if d.y != 0 else Vector2i(0, 1)
	var module := BridgeAtlas.straight_for(d)
	var base := BridgeAtlas.rect_of(module)
	var windows: Array = [Vector2(0.0, 32.0)] if count == 1 else [Vector2(56.0, 40.0), Vector2(0.0, 24.0)]
	var along := 0.0
	for window: Vector2 in windows:
		var rect := base
		var offset := Vector2.ZERO
		if d.x != 0:
			rect = Rect2(base.position + Vector2(window.x, 0.0), Vector2(window.y, base.size.y))
			offset.x = along
		else:
			rect = Rect2(base.position + Vector2(0.0, window.x), Vector2(base.size.x, window.y))
			offset.y = along
		_add_sprite(module, Vector2(min_tile) * TILE + offset, rect)
		along += window.y


func _add_sprite(module: StringName, position_px: Vector2, region: Rect2) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "%s_%d_%d_%d" % [module, int(position_px.x), int(position_px.y), get_child_count()]
	sprite.texture = BridgeAtlas.TEXTURE
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = position_px
	add_child(sprite)


## Retangulos (px do mundo) do tablado caminhavel: um por trecho reto, mais metade da esquina em cada vizinho.
func deck_rects() -> Array[Rect2]:
	var half := BridgeAtlas.DECK_HALF_WIDTH
	var rects: Array[Rect2] = []
	for i in path.size() - 1:
		var d := Vector2(leg_dir(i))
		var from := (Vector2(path[i]) + Vector2(0.5, 0.5)) * TILE - d * (TILE * 0.5 if i == 0 else half)
		var to := (Vector2(path[i + 1]) + Vector2(0.5, 0.5)) * TILE + d * (TILE * 0.5 if i == path.size() - 2 else half)
		var across := Vector2(absf(d.y), absf(d.x)) * half
		var corner_a := Vector2(minf(from.x, to.x), minf(from.y, to.y)) - across
		var corner_b := Vector2(maxf(from.x, to.x), maxf(from.y, to.y)) + across
		rects.append(Rect2(corner_a, corner_b - corner_a))
	return rects


## Paredes invisiveis ao longo do tablado (so a lateral: as pontas ficam abertas para a ilha). Camada "wall": bloqueiam
## jogador, inimigos e projeteis como o resto do mundo; sem elas o jogador andaria sobre o Vazio ao lado das tabuas.
func _build_walls() -> void:
	var half := BridgeAtlas.DECK_HALF_WIDTH
	var thick := float(WALL_THICKNESS)
	var decks := deck_rects()
	var body := StaticBody2D.new()
	body.name = "SideWalls"
	body.collision_layer = 8
	body.collision_mask = 0
	var last := path.size() - 2
	for i in path.size() - 1:
		var d := Vector2(leg_dir(i))
		var n := Vector2(-d.y, d.x)
		var pa := (Vector2(path[i]) + Vector2(0.5, 0.5)) * TILE
		var pb := (Vector2(path[i + 1]) + Vector2(0.5, 0.5)) * TILE
		var from := pa - d * (TILE * 0.5 if i == 0 else half + thick)
		var to := pb + d * (TILE * 0.5 if i == last else half + thick)
		for side in [-1.0, 1.0]:
			var near: Vector2 = n * (half * side)
			var far: Vector2 = n * ((half + thick) * side)
			var polys: Array[PackedVector2Array] = [PackedVector2Array([from + near, to + near, to + far, from + far])]
			for deck in decks:
				var cut := PackedVector2Array(
					[deck.position, Vector2(deck.end.x, deck.position.y), deck.end, Vector2(deck.position.x, deck.end.y)]
				)
				var rest: Array[PackedVector2Array] = []
				for poly in polys:
					rest.append_array(Geometry2D.clip_polygons(poly, cut))
				polys = rest
			for poly in polys:
				if poly.size() < 3 or absf(_area(poly)) < 16.0:
					continue
				var shape := CollisionPolygon2D.new()
				shape.polygon = poly
				body.add_child(shape)
	add_child(body)


static func _area(poly: PackedVector2Array) -> float:
	var total := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		total += p.x * q.y - q.x * p.y
	return total * 0.5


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
	_hint_area = Area2D.new()
	_hint_area.name = "LockHint"
	_hint_area.collision_layer = 0
	_hint_area.collision_mask = 1
	var hint_shape := CollisionShape2D.new()
	var hint_rect := RectangleShape2D.new()
	hint_rect.size = rect.size + Vector2(TILE * 3.0, TILE * 3.0)
	hint_shape.shape = hint_rect
	_hint_area.add_child(hint_shape)
	gate.add_child(_hint_area)
	_hint_area.body_entered.connect(_on_hint_entered)
	_hint_area.body_exited.connect(_on_hint_exited)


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
	if not locked and _hint_shown:
		_hint_shown = false
		InteractionCall.hide_interaction()


func _on_hint_entered(body: Node2D) -> void:
	if body == Globals.player and locked and lock_hint != "":
		_hint_shown = true
		InteractionCall.show_interaction(lock_hint)


func _on_hint_exited(body: Node2D) -> void:
	if body == Globals.player and _hint_shown:
		_hint_shown = false
		InteractionCall.hide_interaction()


## A chegada cai sobre a costura: ela fica desarmada ate o jogador sair.
func disarm_for_arrival() -> void:
	_grace = 0.5  # a costura continua armada: o jogador pode voltar pela mesma ponte logo apos chegar


## false = the seam does not change scene (a WorldStage walks the bridge across; the stage reads the position instead).
var seam_crosses := true


func can_cross() -> bool:
	return arm_seam and not locked and _grace <= 0.0


func _on_seam_entered(body: Node2D) -> void:
	if not seam_crosses or body != Globals.player or not can_cross():
		return
	crossed.emit(bridge_id)
	_grace = 1.0  # um unico disparo por travessia
	WorldMap.cross.call_deferred(bridge_id, from_region, get_tree())  # fora do fluxo da fisica (troca de cena)


func _on_seam_exited(body: Node2D) -> void:
	if body == Globals.player:
		arm_seam = true
