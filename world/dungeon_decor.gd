class_name DungeonDecor
extends Node2D
## Decoracao dos interiores das dungeons (Sprint 09E): coloca os props de assets/dungeons/<identidade>/props/ (pacote
## V02, importados na 09D). Escolhe celulas pelas PLANTAS reais do TileMap (nunca coordenadas soltas), de forma
## deterministica, e so onde nao atrapalha o combate:
##  * "canto" (parede em duas faces) -> props altos e solidos (urna, caixa, obelisco, estatua);
##  * "borda" (parede em uma face)   -> marcas de chao sem colisao (entulho, fissura, velas);
##  * so em SALAS (corredores de 1 tile e o meio das salas ficam livres), longe de portas, chaves, NPCs, inimigos
##    e outros props, com distancia minima entre props (pouca decoracao: a leitura de inimigos e projeteis vem antes).
## Colisao dos solidos = retangulo pequeno na base, escrito a mao (camada "wall"), nunca derivado do alfa.
## As duas dungeons do Castelinho recebem composicoes DIFERENTES (RECIPES) com a mesma arte.

const KIND_CORNER := "corner"
const KIND_EDGE := "edge"
const MIN_SPACING := 120.0  # px entre props
const ANCHOR_CLEAR := 56.0  # px de portas, chaves, NPCs, inimigos e interativos
const ROOM_RADIUS := 2  # tiles: sala = >= ROOM_FREE livres no quadrado (2*raio+1)^2
const ROOM_FREE := 11
const SOLID_KINDS: Array[String] = ["urna", "caixa", "obelisco", "estatua"]

## cena da dungeon -> lista de [prop, quantidade, tipo de celula]
const RECIPES := {
	# 1: castelo em ordem (guarnicao): urnas e caixotes arrumados, poucas marcas de ruina
	"res://levels/dungeons/dungeon_1.tscn":
	[["urna", 3, "corner"], ["caixa", 2, "corner"], ["velas", 2, "edge"], ["entulho", 1, "edge"]],
	# 2: o mesmo castelo ja em ruina/ritual: obeliscos, rachaduras e entulho, quase nenhum caixote
	"res://levels/dungeons/dungeon_2.tscn":
	[
		["obelisco", 2, "corner"],
		["urna", 1, "corner"],
		["fissura", 3, "edge"],
		["entulho", 3, "edge"],
		["velas", 2, "edge"]
	],
	# 3: alcapao: umido e raizado, uma estatua e muitas fissuras
	"res://levels/dungeons/dungeon_3.tscn":
	[
		["estatua", 1, "corner"],
		["urna", 2, "corner"],
		["fissura", 4, "edge"],
		["entulho", 2, "edge"],
		["velas", 2, "edge"]
	],
	# 4: fortaleza: deposito militar, caixotes e urnas, uma estatua
	"res://levels/dungeons/dungeon_4.tscn":
	[["caixa", 3, "corner"], ["urna", 3, "corner"], ["estatua", 1, "corner"], ["entulho", 2, "edge"]],
}

var level: Node2D
var identity := ""
var placed: Array[Dictionary] = []  # {prop, cell, position, solid}


static func attach(target: Node2D) -> DungeonDecor:
	if not RECIPES.has(target.scene_file_path):
		return null
	var node := DungeonDecor.new()
	node.name = "DungeonDecor"
	target.add_child(node)
	return node


func _ready() -> void:
	level = get_parent() as Node2D
	identity = DungeonIdentity.for_scene(level.scene_file_path)
	if identity == "":
		return
	y_sort_enabled = true
	for entry in plan(level):
		_spawn(entry)


## Plano deterministico: [{prop, cell, position, kind}] a partir das camadas Floor/Wall da cena.
static func plan(target: Node2D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var floor_layer := target.get_node_or_null("Floor") as TileMapLayer
	var wall_layer := target.get_node_or_null("Wall") as TileMapLayer
	if floor_layer == null:
		return out
	var free := {}
	for cell in floor_layer.get_used_cells():
		free[cell] = true
	if wall_layer != null:
		for cell in wall_layer.get_used_cells():
			free.erase(cell)
	var anchors := _anchors(target)
	var recipe: Array = RECIPES.get(target.scene_file_path, [])
	var chosen: Array[Vector2] = []
	for step: Array in recipe:
		var prop: String = step[0]
		var kind: String = step[2]
		var left: int = step[1]
		var candidates: Array[Vector2i] = []
		var fits: Array[String] = [kind]
		if SOLID_KINDS.has(prop):
			fits.append(KIND_EDGE)  # sem canto livre, o solido encosta na parede (base pequena, circulacao intacta)
		for cell: Vector2i in free:
			if fits.has(_kind_of(free, cell)) and _is_room(free, cell):
				candidates.append(cell)
		candidates.sort_custom(
			func(a: Vector2i, b: Vector2i) -> bool:
				var ka := _kind_of(free, a) == kind
				var kb := _kind_of(free, b) == kind
				if ka != kb:
					return ka  # a celula do tipo pedido vem antes do plano B
				return _rank(a, target, prop) < _rank(b, target, prop)
		)
		for cell in candidates:
			if left <= 0:
				break
			var at := _base_position(floor_layer, cell, _kind_of(free, cell))
			if _too_close(at, anchors, ANCHOR_CLEAR) or _too_close(at, chosen, MIN_SPACING):
				continue
			chosen.append(at)
			out.append({"prop": prop, "cell": cell, "position": at, "kind": _kind_of(free, cell)})
			left -= 1
	return out


static func _rank(cell: Vector2i, target: Node2D, prop: String) -> int:
	return hash([cell, target.scene_file_path, prop])


static func _base_position(layer: TileMapLayer, cell: Vector2i, kind: String) -> Vector2:
	var center := layer.to_global(layer.map_to_local(cell))
	return center + Vector2(0, 12 if kind == KIND_CORNER else 0)  # canto: a base encosta na parede; borda: no centro


static func _too_close(at: Vector2, points: Array, limit: float) -> bool:
	for point: Vector2 in points:
		if point.distance_to(at) < limit:
			return true
	return false


static func _anchors(target: Node2D) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for child in target.get_children():
		if child is TileMapLayer or child is CanvasModulate or child is DungeonDecor:
			continue
		if child is Node2D:
			_collect(child as Node2D, out)
	return out


static func _collect(node: Node2D, into: Array[Vector2]) -> void:
	if node.get_child_count() > 0 and node.get_class() == "Node2D" and node.scene_file_path == "":
		for child in node.get_children():  # contentores (FurnitureContainer, props...)
			if child is Node2D:
				into.append((child as Node2D).global_position)
	else:
		into.append(node.global_position)


static func _kind_of(free: Dictionary, cell: Vector2i) -> String:
	var blocked_n := not free.has(cell + Vector2i.UP)
	var blocked_s := not free.has(cell + Vector2i.DOWN)
	var blocked_w := not free.has(cell + Vector2i.LEFT)
	var blocked_e := not free.has(cell + Vector2i.RIGHT)
	var count := int(blocked_n) + int(blocked_s) + int(blocked_w) + int(blocked_e)
	# canto: a face norte (parede visivel) mais um lado; borda: so a face norte
	if blocked_n and (blocked_w != blocked_e) and count == 2:
		return KIND_CORNER
	if blocked_n and count == 1:
		return KIND_EDGE
	return ""


static func _is_room(free: Dictionary, cell: Vector2i) -> bool:
	var n := 0
	for dx in range(-ROOM_RADIUS, ROOM_RADIUS + 1):
		for dy in range(-ROOM_RADIUS, ROOM_RADIUS + 1):
			if free.has(cell + Vector2i(dx, dy)):
				n += 1
	return n >= ROOM_FREE


func _spawn(entry: Dictionary) -> void:
	var prop: String = entry["prop"]
	var texture := load("%s%s/props/%s.png" % [DungeonIdentity.DIR, identity, prop]) as Texture2D
	if texture == null:
		push_error("DungeonDecor: prop '%s' ausente em '%s'" % [prop, identity])
		return
	var holder := Node2D.new()
	holder.name = "%s_%d_%d" % [prop, entry["cell"].x, entry["cell"].y]
	holder.position = entry["position"]
	add_child(holder)
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ground_mark := not SOLID_KINDS.has(prop)
	# solidos e altos: base do sprite na posicao; marcas de chao: centradas e sempre sob os atores
	sprite.position = Vector2(-texture.get_width() / 2.0, -texture.get_height() / (2.0 if ground_mark else 1.0))
	if ground_mark:
		sprite.z_index = -1
	holder.add_child(sprite)
	var solid := SOLID_KINDS.has(prop)
	if solid:
		var body := StaticBody2D.new()
		body.name = "Base"
		body.collision_layer = 8
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(texture.get_width() * 0.7, 10.0)
		shape.shape = rect
		shape.position = Vector2(0, -5.0)
		body.add_child(shape)
		holder.add_child(body)
	placed.append({"prop": prop, "cell": entry["cell"], "position": holder.position, "solid": solid})
