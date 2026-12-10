class_name Region
extends Level
## Uma regiao do Mundo do Vazio (Sprint 09C). A cena so tem este script e o `region_id`; TUDO o mais vem de dados:
## planta (world/layouts/<id>.txt), WorldMap (rota/portais), EncounterDefinition (encounters/defs) e EnvironmentRegistry
## (perfil ambiental). Pinta o terreno com o TileSet existente (bordas organicas de ilha pelo terreno), poe jogador,
## portais, gatilho, encontro e recompensas. O estado persiste em RunState.world (voltar nao reinicia nem duplica).

signal encounter_cleared(region_id: String)

const TILE := 32
const TILESET := preload("res://assets/mainTileAsset.tres")
const PLAYER_SCENE := preload("res://player/player.tscn")
const KEY_SCENE := preload("res://inventory/pickable_items/pickableGoldKey.tscn")
const GROUND_TERRAIN_SET := 0
const GROUND_TERRAIN := 0  # redgrass (recolorido por regiao pelo EnvironmentController)
const TRAIL_TERRAIN := 1  # dirt
const WALL_TERRAIN_SET := 1
const WALL_TERRAIN := 0  # DGwall

@export var region_id := ""

var info: Dictionary = {}
var layout: RegionLayout
var world: WorldState
var ground: TileMapLayer
var walls: TileMapLayer
var enemies_root: Node2D
var encounter: EncounterController
var portals: Dictionary = {}  # id -> RegionPortal
var pedestals: Array[RegionPedestal] = []
var entrances: Array[DungeonEntrance] = []
var player: Node2D
var spawn_positions: Array[Vector2] = []
var arena_rect := Rect2()


func _ready() -> void:
	info = WorldMap.region(region_id)
	layout = RegionLayout.load_file("res://world/layouts/%s.txt" % region_id)
	if info.is_empty() or layout == null:
		push_error("Region '%s': sem entrada no WorldMap ou sem planta" % region_id)
		return
	y_sort_enabled = true
	world = Globals.current_run().world
	world.current_region = region_id
	world.visits[region_id] = int(world.visits.get(region_id, 0)) + 1
	var modulate_node := CanvasModulate.new()
	modulate_node.name = "CanvasModulate"
	add_child(modulate_node)
	_build_terrain()
	enemies_root = Node2D.new()
	enemies_root.name = "Enemies"
	enemies_root.y_sort_enabled = true
	add_child(enemies_root)
	_collect_points()
	_place_player()
	_build_portals()
	_build_entrances()
	_build_keys()
	_build_pedestals()
	_build_encounter()
	_apply_locks()
	super._ready()  # camera, cromatico e perfil ambiental (a cena esta no EnvironmentRegistry)


func _process(delta: float) -> void:
	if world != null and not get_tree().paused:
		world.add_time(region_id, delta)


# ---------- terreno ----------


func cell_to_world(cell: Vector2i) -> Vector2:
	## centro da celula do mapa mestre (cada celula = `scale` x `scale` tiles)
	var side := float(layout.scale * TILE)
	return (Vector2(cell) + Vector2(0.5, 0.5)) * side


func _build_terrain() -> void:
	ground = _new_layer("Ground", -2)
	walls = _new_layer("Walls", 0)
	var floor_tiles: Array[Vector2i] = []
	var trail_tiles: Array[Vector2i] = []
	var wall_tiles: Array[Vector2i] = []
	for cell in layout.floor_cells():
		var ch := layout.char_at(cell)
		for dy in layout.scale:
			for dx in layout.scale:
				var tile := Vector2i(cell.x * layout.scale + dx, cell.y * layout.scale + dy)
				floor_tiles.append(tile)
				if ch == ",":
					trail_tiles.append(tile)
				elif ch == "#":
					wall_tiles.append(tile)
	ground.set_cells_terrain_connect(floor_tiles, GROUND_TERRAIN_SET, GROUND_TERRAIN, true)
	if not trail_tiles.is_empty():
		ground.set_cells_terrain_connect(trail_tiles, GROUND_TERRAIN_SET, TRAIL_TERRAIN, true)
	if not wall_tiles.is_empty():
		walls.set_cells_terrain_connect(wall_tiles, WALL_TERRAIN_SET, WALL_TERRAIN, true)
	var used := ground.get_used_rect()
	arena_rect = Rect2(Vector2(used.position) * TILE, Vector2(used.size) * TILE)


func _new_layer(layer_name: String, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = TILESET
	layer.z_index = z
	add_child(layer)
	return layer


func _collect_points() -> void:
	spawn_positions.clear()
	for cell: Vector2i in layout.cells_of("s"):
		spawn_positions.append(cell_to_world(cell))


# ---------- jogador ----------


func _place_player() -> void:
	player = Globals.player as Node2D
	if not is_instance_valid(player):
		player = PLAYER_SCENE.instantiate() as Node2D
		add_child(player)
	elif player.get_parent() == null:
		add_child(player)  # veio de outra regiao/porta: so o no foi tirado da arvore
	var start := Vector2.ZERO
	var arrival_cells: Array = layout.cells_of("J")
	if not arrival_cells.is_empty():
		start = cell_to_world(arrival_cells[0])
	var portal: RegionPortal = portals.get(world.arrival) as RegionPortal
	if world.arrival != "" and portal != null:
		start = portal.arrival_position()
	player.global_position = start


# ---------- portais ----------


func _build_portals() -> void:
	var center := arena_rect.get_center()
	for ch: String in layout.portals:
		var cells: Array = layout.cells_of(ch)
		if cells.is_empty():
			continue
		var portal_id: String = layout.portals[ch]
		var node := RegionPortal.new()
		var at := cell_to_world(cells[0])
		var to: String = WorldMap.PORTALS.get(portal_id, {}).get("to", "")
		node.setup(portal_id, to, center - at)
		node.position = at
		add_child(node)
		portals[portal_id] = node
	# o jogador ja foi posto antes dos portais existirem: reposiciona pela chegada pareada
	if world.arrival != "" and portals.has(world.arrival):
		player.global_position = (portals[world.arrival] as RegionPortal).arrival_position()


## Entradas de dungeon (Sprint 09D): fachada + colisao da base na celula marcada (`entrance <char> <identidade>`).
## Marco visual/fisico: nao liga cenas (a conectividade e a do WorldMap e das portas de levels/main.tscn).
func _build_entrances() -> void:
	for ch: String in layout.entrances:
		for cell: Vector2i in layout.cells_of(ch):
			var node := DungeonEntrance.new()
			node.setup(layout.entrances[ch])
			node.dungeon_scene = str(layout.entrance_dungeons.get(ch, ""))
			node.position = cell_to_world(cell)
			add_child(node)
			entrances.append(node)
	# volta de uma dungeon: cai diante da fachada por onde entrou (Sprint 09E)
	var back := _entrance_for_arrival()
	if back != null:
		player.global_position = back.return_point()


## Entrada citada em `world.arrival` ("entrance:<no>"), ou null.
func _entrance_for_arrival() -> DungeonEntrance:
	if not world.arrival.begins_with("entrance:"):
		return null
	var wanted := world.arrival.trim_prefix("entrance:")
	for node in entrances:
		if node.name == wanted:
			return node
	return null


## Chaves douradas do mundo (diretiva `key`): a mesma PickableGoldKey das cenas antigas; "ja pega" vive na run.
func _build_keys() -> void:
	for ch: String in layout.keys:
		for cell: Vector2i in layout.cells_of(ch):
			var node := KEY_SCENE.instantiate() as PickableGoldKey
			node.name = "GoldKey_%s" % layout.keys[ch]
			node.item_id = layout.keys[ch]
			node.position = cell_to_world(cell)
			add_child(node)


## Saidas principais so abrem quando o encontro da regiao termina; as opcionais so fecham enquanto ha combate.
func _apply_locks() -> void:
	var state := _state()
	for portal_id: String in portals:
		var node: RegionPortal = portals[portal_id]
		if node.destination == "":
			continue
		var is_main: bool = bool(WorldMap.PORTALS[portal_id].get("main", false))
		if is_main:
			node.locked = encounter != null and state != WorldState.Encounter.CLEARED
		else:
			node.locked = state == WorldState.Encounter.ACTIVE and encounter != null and encounter.definition.locks_exits


func _state() -> WorldState.Encounter:
	if encounter == null:
		return WorldState.Encounter.CLEARED
	return encounter.state


# ---------- pedestais ----------


func _build_pedestals() -> void:
	var group := "choice:%s" % region_id
	for ch: String in layout.cards:
		var cells: Array = layout.cells_of(ch)
		if cells.is_empty():
			continue
		var card_id: String = layout.cards[ch]
		var def := CardCatalog.card(StringName(card_id)) if CardCatalog.has(StringName(card_id)) else null
		var text := "Pegar %s" % (def.display_name if def != null else card_id)
		_add_pedestal(RegionPedestal.Kind.CARD, card_id, "card:%s:%s" % [region_id, card_id], group, text, cells[0])
	for ch: String in layout.heals:
		var cells: Array = layout.cells_of(ch)
		if not cells.is_empty():
			var key := "heal:%s" % region_id
			_add_pedestal(RegionPedestal.Kind.HEAL, str(layout.heals[ch]), key, "", "Recuperar", cells[0])


func _add_pedestal(
	kind: RegionPedestal.Kind, value: String, key: String, group: String, text: String, cell: Vector2i
) -> RegionPedestal:
	var node := RegionPedestal.new()
	node.setup(kind, value, key, group, text, world)
	node.position = cell_to_world(cell)
	add_child(node)
	pedestals.append(node)
	node.claimed.connect(_on_pedestal_claimed)
	return node


func _on_pedestal_claimed(taken: RegionPedestal) -> void:
	if taken.group_key == "":
		return
	for other in pedestals:
		if is_instance_valid(other) and other != taken and other.group_key == taken.group_key:
			other.queue_free()  # escolheu uma: as outras opcoes somem (nao ha segunda escolha)


# ---------- encontro ----------


func _build_encounter() -> void:
	var encounter_id: String = info.get("encounter", "")
	if encounter_id == "":
		return
	var def := EncounterCatalog.get_def(StringName(encounter_id))
	encounter = EncounterController.new()
	encounter.name = "Encounter"
	add_child(encounter)
	if not encounter.setup(def, world, spawn_positions, player, enemies_root):
		encounter.queue_free()
		encounter = null
		push_error("Region '%s': encontro '%s' ausente ou invalido" % [region_id, encounter_id])
		return
	encounter.arena_rect = arena_rect
	encounter.state_changed.connect(func(_s: int) -> void: _apply_locks())
	encounter.cleared.connect(_on_cleared)
	_build_trigger()
	if encounter.is_cleared():
		_spawn_reward_pedestal()  # voltou a regiao ja limpa: nada reaparece; a recompensa pendente continua la


func _build_trigger() -> void:
	var cells: Array = layout.cells_of("t")
	if cells.is_empty() or encounter.definition.activation != EncounterDefinition.Activation.ENTER:
		return
	if encounter.is_cleared():
		return
	var rect := Rect2()
	var first := true
	for cell: Vector2i in cells:
		var box := Rect2(cell_to_world(cell) - Vector2.ONE * layout.scale * TILE / 2.0, Vector2.ONE * layout.scale * TILE)
		rect = box if first else rect.merge(box)
		first = false
	var area := Area2D.new()
	area.name = "CombatTrigger"
	area.collision_layer = 0
	area.collision_mask = 1
	var shape := CollisionShape2D.new()
	var box_shape := RectangleShape2D.new()
	box_shape.size = rect.size
	shape.shape = box_shape
	area.add_child(shape)
	area.position = rect.get_center()
	add_child(area)
	area.body_entered.connect(
		func(body: Node2D) -> void:
			if body == player and encounter != null and encounter.activate():
				area.queue_free()
	)


func _on_cleared() -> void:
	_apply_locks()
	_spawn_reward_pedestal()
	encounter_cleared.emit(region_id)


func _spawn_reward_pedestal() -> void:
	if not encounter.reward_available():
		return
	var cells: Array = layout.cells_of("R")
	if cells.is_empty():
		return
	var text := "Recompensa"
	var node := _add_pedestal(
		RegionPedestal.Kind.REWARD, "", "encounter:%s" % encounter.definition.id, "", text, cells[0]
	)
	node.encounter = encounter
