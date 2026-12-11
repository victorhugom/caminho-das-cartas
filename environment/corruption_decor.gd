class_name CorruptionDecor
extends Node2D
## Apresentacao da corrupcao (Sprint 08): espalha sprites aprovados (Corrupcao V02) pelas celulas caminhaveis do mapa.
## SO VISUAL: sem colisao, sem area, sem efeito mecanico. Deterministico (mesma seed => mesmo desenho), com limite de
## instancias e sem tocar em nenhum .tscn: tudo e criado em memoria e some com a cena.
##
## Ordem de desenho (o mapa e y-sort): decoracao rasteira (fissuras, membranas, nodulos) fica num container de
## z_index -1 e as camadas de chao sobem para -2 (so em memoria); decoracao em pe (raizes, flores, plantas, arvores)
## entra no y-sort da raiz da cena, entao o jogador passa atras/na frente por Y como com qualquer prop.
## Legibilidade: fora de caminhos (Paths), de celulas ocupadas por camadas de obstaculos e de 72 px de qualquer
## prop/porta fixo do mapa (jogador e inimigos se movem: nao entram na conta, o desenho e estavel);
## arvores e arcos so se o perfil pedir, e sempre em baixa quantidade.

const DIR := "res://assets/environment/corruption/%s/%s"
const MAX_DECOR := 480
const CLEAR_RADIUS := 72.0
const MARGIN_CELLS := 1
## tipo -> {files, flat (true = rasteiro), frames (hframes de planta), weight, natural (vegetacao: sem corrupcao)}
const KINDS := {
	&"fissure": {"files": ["fissura_a.png", "fissura_b.png"], "flat": true, "weight": 3.0},
	&"membrane": {"files": ["membrana.png"], "flat": true, "weight": 1.2},
	&"nodules": {"files": ["nodulos.png"], "flat": true, "weight": 1.6},
	&"roots": {"files": ["raizes_baixas.png"], "flat": false, "weight": 1.6, "natural": true},
	&"flower": {"files": ["flor_corrompida.png"], "flat": false, "weight": 1.4},
	&"flower_tall": {"files": ["flor_grande.png"], "flat": false, "weight": 0.6},
	&"plant": {"files": ["planta_original_4frames.png"], "flat": false, "frames": 4, "weight": 1.4, "natural": true},
	&"tree": {"files": ["arvore_original.png"], "flat": false, "weight": 0.12, "natural": true},
	&"arch": {"files": ["arco_raizes.png"], "flat": false, "weight": 0.1},
}
## camadas de chao (viram z -2) / camadas que contam como "ocupado" ou "caminho"
const GROUND_LAYERS: Array[String] = ["BG", "Ground", "Grass", "Floor"]
## (GroundProps = tufos de grama e flores do chao: faz parte do chao, nao bloqueia)
const BLOCK_LAYERS: Array[String] = ["Paths", "Constructions", "Props", "Statues", "TreesAndRocks", "Wall", "Furniture"]

var count := 0
var _flat: Node2D
var _standing: Array[Node] = []
var _level: Node2D
var _seed := 1


## Desenha para `profile`. Chamar de novo reconstroi (troca de perfil).
func build(level: Node2D, profile: EnvironmentProfile, seed_value := 1) -> void:
	clear()
	_level = level
	_seed = seed_value
	if profile == null or profile.props.is_empty():
		return
	var natural_mode := profile.natural_density >= 0.0
	# legado (natural_density < 0): um saco so, tudo escala com a corrupcao. Novo: vegetacao natural independente.
	var corrupt_level := profile.decor_density * profile.corruption
	var natural_level := profile.natural_density if natural_mode else corrupt_level
	if (not natural_mode and corrupt_level <= 0.0) or (natural_mode and corrupt_level <= 0.0 and natural_level <= 0.0):
		return
	var ground := _ground_layer(level)
	if ground == null:
		return
	if _flat == null:
		_flat = Node2D.new()
		_flat.name = "FlatDecor"
		_flat.z_index = -1
		add_child(_flat)
		for layer_name in GROUND_LAYERS:
			var layer := level.get_node_or_null(layer_name) as CanvasItem
			if layer != null:
				layer.z_index = -2  # em memoria: o chao fica abaixo da decoracao rasteira
	var cells := _free_cells(level, ground)
	if not natural_mode:
		count = _scatter(ground, cells, _weighted_bag(profile.props), corrupt_level, profile.corruption_region, null)
		return
	var used := {}
	var natural: Array[StringName] = profile.props.filter(func(k: StringName) -> bool: return _is_natural(k))
	var corrupt: Array[StringName] = profile.props.filter(func(k: StringName) -> bool: return not _is_natural(k))
	var made := _scatter(ground, cells, _weighted_bag(natural), natural_level, profile.corruption_region, used)
	made += _scatter(ground, cells, _weighted_bag(corrupt), corrupt_level, profile.corruption_region, used)
	count = made


static func _is_natural(kind: StringName) -> bool:
	return KINDS.has(kind) and KINDS[kind].get("natural", false)


## Espalha `bag` sobre `cells` com `level` decoracoes por 100x100 px. `used` (ou null) evita duas na mesma celula.
func _scatter(
	ground: TileMapLayer, cells: Array[Vector2i], bag: Array[StringName], level: float, region: String, used: Variant
) -> int:
	var per_cell := level / 9.8  # 100x100 px ~ 9,8 celulas de 32 px
	var budget := mini(roundi(cells.size() * per_cell), MAX_DECOR)
	if bag.is_empty() or budget <= 0:
		return 0
	var step := maxf(1.0, float(cells.size()) / float(budget))
	var cursor := 0.0
	var made := 0
	while cursor < cells.size() and made < budget:
		var cell: Vector2i = cells[int(cursor)]
		var h := _hash(cell)
		var kind: StringName = bag[h % bag.size()]
		var taken: bool = used != null and (used as Dictionary).has(cell)
		if not taken and _place(ground, cell, h, kind, region):
			made += 1
			if used != null:
				(used as Dictionary)[cell] = true
		cursor += step * (0.7 + 0.6 * float((h >> 8) % 100) / 100.0)  # espacamento irregular, nunca em grade
	return made


func clear() -> void:
	for sprite in _standing:
		if is_instance_valid(sprite):
			sprite.get_parent().remove_child(sprite)  # sai da arvore ja (nao vira "ancora" na reconstrucao)
			sprite.queue_free()
	_standing.clear()
	if _flat != null:
		for child in _flat.get_children():
			_flat.remove_child(child)
			child.queue_free()
	count = 0


## Quantas decoracoes ha a ate `radius` px de `center` (sonda de teste/playtest).
func count_within(center: Vector2, radius: float) -> int:
	var total := 0
	for sprite: Node in _all():
		if (sprite as Node2D).global_position.distance_to(center) <= radius:
			total += 1
	return total


## Quantas decoracoes do tipo `natural` (true) ou corrompido (false) foram desenhadas.
func count_kind(natural: bool) -> int:
	var total := 0
	for sprite: Node in _all():
		if _is_natural(sprite.get_meta(&"decor_kind", &"")) == natural:
			total += 1
	return total


func fade_in(seconds: float) -> void:
	var tween := create_tween().set_parallel(true)
	for sprite: Node in _all():
		(sprite as CanvasItem).modulate.a = 0.0
		tween.tween_property(sprite, "modulate:a", 1.0, seconds)


func _all() -> Array[Node]:
	var out: Array[Node] = _standing.filter(func(n: Node) -> bool: return is_instance_valid(n))
	if _flat != null:
		out.append_array(_flat.get_children())
	return out


func _hash(cell: Vector2i) -> int:
	return absi(hash(Vector2i(cell.x * 73 + _seed, cell.y * 151 + _seed * 7)))


func _weighted_bag(props: Array[StringName]) -> Array[StringName]:
	var bag: Array[StringName] = []
	for kind in props:
		if KINDS.has(kind):
			for _i in maxi(1, roundi(float(KINDS[kind]["weight"]) * 10.0)):
				bag.append(kind)
	return bag


func _ground_layer(level: Node) -> TileMapLayer:
	for layer_name in GROUND_LAYERS:
		var layer := level.get_node_or_null(layer_name) as TileMapLayer
		if layer != null and layer_name != "BG" and not layer.get_used_cells().is_empty():
			return layer
	return null


## Celulas do chao livres: sem camada de obstaculo/caminho por cima e longe de qualquer ator ou prop do mapa.
func _free_cells(level: Node2D, ground: TileMapLayer) -> Array[Vector2i]:
	var blockers: Array[TileMapLayer] = []
	for layer_name in BLOCK_LAYERS:
		var layer := level.get_node_or_null(layer_name) as TileMapLayer
		if layer != null:
			blockers.append(layer)
	var anchors: Array[Vector2] = []
	for child in level.get_children():
		if child is Node2D and not (child is TileMapLayer) and not (child is CorruptionDecor):
			# so o que NAO se move: jogador e inimigos andam, e a decoracao nao pode mudar de lugar a cada reconstrucao
			if not (child is CharacterBody2D) and not (child is Sprite2D):
				_collect_anchors(child, anchors)
	var occupied := {}
	for layer in blockers:
		for cell in layer.get_used_cells():
			occupied[cell] = true
	var no_decor: Dictionary = level.get_meta("no_decor_cells", {})  # Sprint 09E: pontes (a regiao informa os tiles)
	var out: Array[Vector2i] = []
	for cell in ground.get_used_cells():
		var blocked := no_decor.has(cell)
		for dx in range(-MARGIN_CELLS, MARGIN_CELLS + 1):  # decoracao larga nao pode encostar em obstaculo
			for dy in range(-MARGIN_CELLS, MARGIN_CELLS + 1):
				if occupied.has(cell + Vector2i(dx, dy)):
					blocked = true
		if blocked:
			continue
		var pos := ground.to_global(ground.map_to_local(cell))
		for anchor in anchors:
			if anchor.distance_squared_to(pos) < CLEAR_RADIUS * CLEAR_RADIUS:
				blocked = true
				break
		if not blocked:
			out.append(cell)
	return out


func _collect_anchors(node: Node2D, into: Array[Vector2]) -> void:
	if node.get_child_count() > 0 and node.get_class() == "Node2D" and node.scene_file_path == "":
		for child in node.get_children():  # contentores (FurnitureContainer, PropsContainer...)
			if child is Node2D:
				into.append((child as Node2D).global_position)
	else:
		into.append(node.global_position)


func _place(ground: TileMapLayer, cell: Vector2i, h: int, kind: StringName, region: String) -> bool:
	var info: Dictionary = KINDS[kind]
	var files: Array = info["files"]
	var path := DIR % [region, files[(h >> 4) % files.size()]]
	var texture := load(path) as Texture2D
	if texture == null:
		return false
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.set_meta(&"decor_kind", kind)  # leitura por testes/sondas (natural x corrompido)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var jitter := Vector2(float((h >> 10) % 25) - 12.0, float((h >> 16) % 25) - 12.0)
	var pos := ground.to_global(ground.map_to_local(cell)) + jitter
	if info.has("frames"):
		sprite.hframes = info["frames"]
		sprite.frame = (h >> 20) % int(info["frames"])
	var size := texture.get_size()
	if info.has("frames"):
		size.x /= float(info["frames"])
	if info["flat"]:
		sprite.position = _flat.to_local(pos)
		_flat.add_child(sprite)
	else:
		sprite.offset = Vector2(0.0, -size.y / 2.0)  # ancora: base central, como no manifesto
		sprite.position = _level.to_local(pos)
		sprite.y_sort_enabled = true
		_level.add_child(sprite)
		_standing.append(sprite)
	sprite.flip_h = (h >> 3) % 2 == 0
	sprite.modulate = Color(1.0, 1.0, 1.0, 0.92)
	return true
