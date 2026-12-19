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
const NAV_SNAP := 0.25  # px: vertices recortados que caem no mesmo ponto sao o mesmo vertice (arestas compartilhadas)
const NAV_MIN_AREA := 1.5  # px2: lascas menores que isso nao sao caminhaveis
const ENEMY_BODY_MASK := 6159  # collision_mask do corpo dos inimigos (enemies/*.tscn): o que um inimigo nao atravessa
const NAV_BODY_MARGIN := 14.0  # px que a malha recua dos obstaculos: meia-largura do corpo do inimigo (9, capsula deitada) + 5 de folga (o agente corta cantos a ate 5 px)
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
var art: RegionArt  # RC2: the hand-made art layer (null when the region has no art scene)
var composition: RegionComposition  # montagem definitiva: objetos fixos por coordenada global (null = sem dado)
var encounter: EncounterController
var boss_encounter: BossEncounter  # Sprint 10: so a regiao com "boss" no WorldMap
var bridges: Dictionary = {}  # id da ponte -> RegionBridge (Sprint 09E: substituem os portais entre regioes)
var _bridge_plan: Dictionary = {}  # id -> {dir: Vector2i, head: Vector2i}
var pedestals: Array[RegionPedestal] = []
## RC12: ids of the capacity cards of this region that sit on the obligatory route (layout `upgrade ... mandatory`): the
## main exit stays closed until each is acquired, so no legitimate route skips a mana card.
var mandatory_upgrades: Array[String] = []
var _reward_pedestal: RegionPedestal  # RC12: the card/upgrade reward of the encounter, placed from the start (sealed)
var entrances: Array[DungeonEntrance] = []
var player: Node2D
var spawn_positions: Array[Vector2] = []
var arena_rect := Rect2()


## Open-world fase 1: the old `_ready` is split into build() / enter() / the standalone tail, with the SAME order and
## behaviour when the region runs alone (the scene as before). `embedded = true` (set by a WorldStage BEFORE adding the node,
## together with `player`) means the stage owns what is global to the world: the player, the camera/ambient (Level._ready) and the
## CanvasModulate; the region then only builds its own island and does not announce itself until `enter()`.
var embedded := false
var _ambient_pending := false  # embedded: the standing population waits for the player to arrive
var active := true  # set_active(): an inactive island is drawn but frozen (no AI, no encounter, no prop animation)
var _built := false


func _ready() -> void:
	if not _load_data():
		return
	if not embedded:
		enter()
		var modulate_node := CanvasModulate.new()
		modulate_node.name = "CanvasModulate"
		add_child(modulate_node)
	build()
	if embedded:
		return
	super._ready()  # camera, cromatico e perfil ambiental (a cena esta no EnvironmentRegistry)
	if composition != null or (art != null and art.replace_procedural_decor):
		var controller := get_node_or_null("EnvironmentController") as EnvironmentController
		if controller != null:
			controller.decor_on = false  # the composition of this region is hand-made: no generated vegetation/ruins


## The region's data (WorldMap entry + layout) and the run's world state. False = the region cannot be built.
func _load_data() -> bool:
	info = WorldMap.region(region_id)
	layout = RegionLayout.load_file("res://world/layouts/%s.txt" % region_id)
	if info.is_empty() or layout == null:
		push_error("Region '%s': sem entrada no WorldMap ou sem planta" % region_id)
		return false
	y_sort_enabled = true
	world = Globals.current_run().world
	return true


## "The player is here now": run state, audio and telemetry. Standalone = at load; in a WorldStage = when the player steps onto
## this island.
func enter() -> void:
	world.current_region = region_id
	world.visits[region_id] = int(world.visits.get(region_id, 0)) + 1
	_audio_enter()
	RunTelemetry.region(region_id, world_run_mana())


## Everything this island is made of (terrain, art, bridges, entrances, navigation, keys, pedestals, encounter, boss, locks).
## Needs `world` and `info`/`layout` (see _load_data). Idempotent: a second call does nothing.
func build() -> void:
	if _built:
		return
	_built = true
	_plan_bridges()
	_build_terrain()
	_attach_art()
	_retint_embedded_layers()
	_attach_composition()
	enemies_root = Node2D.new()
	enemies_root.name = "Enemies"
	enemies_root.y_sort_enabled = true
	add_child(enemies_root)
	_collect_points()
	if art != null:
		spawn_positions.append_array(art.spawn_points())  # extra places authored in the editor
	_build_bridges()
	if not embedded:
		_place_player()
	_build_entrances()
	_bake_navigation()
	_build_keys()
	_build_pedestals()
	_build_encounter()
	_build_boss()
	_apply_locks()


## Place of the island in the world (px): its layout rectangle (origin/size are in the global master grid).
func island_rect() -> Rect2:
	var side := float(layout.scale * TILE)
	return Rect2(Vector2(layout.origin) * side, Vector2(layout.width, layout.height) * side)


## Embedded: puts the stage's player where it appears when the run starts here (the layout's arrival cell), or in front of
## the dungeon entrance it came back from. Standalone does this inside build().
func place_player_embedded() -> void:
	_place_player()
	var back := _entrance_for_arrival()
	if back != null and player != null:
		player.global_position = back.return_point()


var _island_tiles: TileSet


## Several islands share ONE TileSet resource, and the per-region recolor swaps ITS textures (VoidChromatic): two islands
## with different palettes need two TileSets. Each embedded island gets its own copy with the atlas of its profile.
func _island_tile_set() -> TileSet:
	if _island_tiles != null:
		return _island_tiles
	_island_tiles = TILESET.duplicate(true) as TileSet
	var profile := EnvironmentRegistry.load_profile(str(info.get("profile", "")))
	var dir := profile.atlas_dir if profile != null else ""
	if dir == "":
		return _island_tiles
	for i in _island_tiles.get_source_count():
		var src := _island_tiles.get_source(_island_tiles.get_source_id(i)) as TileSetAtlasSource
		if src == null or src.texture == null:
			continue
		var file := src.texture.resource_path.get_file()
		if file in VoidChromatic.ATLASES:
			var tex := load(dir.path_join(file)) as Texture2D
			if tex != null:
				src.texture = tex
	return _island_tiles


## The hand-made art scene has its own TileMapLayers pointing at the shared TileSet: in a stage they follow the island's copy.
func _retint_embedded_layers() -> void:
	if not embedded:
		return
	for layer: Node in find_children("*", "TileMapLayer", true, false):
		if (layer as TileMapLayer).tile_set == TILESET:
			(layer as TileMapLayer).tile_set = _island_tile_set()


## Freezes/unfreezes the island's life (a far island stays drawn but costs nothing): enemies, encounter, boss and the prop
## animators. Terrain, art and the state in RunState.world are untouched, so nothing is lost by switching.
##
## `owner` (open world): only the island the player stands on runs its encounter (standing population and waves). A neighbour
## stays alive so what it already spawned keeps chasing across the bridge, but it creates nobody new until the player arrives.
func set_active(on: bool, owner := on) -> void:
	active = on
	var mode := Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for node: Node in [enemies_root, boss_encounter]:
		if node != null and is_instance_valid(node):
			node.process_mode = mode
	if encounter != null and is_instance_valid(encounter):
		encounter.process_mode = Node.PROCESS_MODE_INHERIT if (on and owner) else Node.PROCESS_MODE_DISABLED
		if on and owner and _ambient_pending:
			_ambient_pending = false
			encounter.start_ambient()  # the player just arrived: the island populates now, not when it was built
	if composition != null and composition.animator != null:
		composition.animator.process_mode = mode


func _process(delta: float) -> void:
	if world != null and active and not get_tree().paused:
		world.add_time(region_id, delta)
		if (bridges.has(BOSS_GATE_BRIDGE) or not mandatory_upgrades.is_empty()) and Engine.get_process_frames() % 20 == 0:
			_apply_locks()  # the keys/cards can change while the player is here (pickups): the gates follow them


# ---------- camada artistica (RC2) ----------


## The hand-made art scene of this region (levels/world/art/art_<id>.tscn), if any: added at the same origin, purely
## additive (see RegionArt). Missing scene = the region is exactly as before.
func _attach_art() -> void:
	var path := RegionArt.scene_path(region_id)
	if not ResourceLoader.exists(path):
		return
	art = (load(path) as PackedScene).instantiate() as RegionArt
	if art == null:
		return
	art.name = "Art"
	add_child(art)


## Objetos fixos da montagem definitiva (world/layouts/world_art.json): so existe se a regiao tem dado.
func _attach_composition() -> void:
	var spec := RegionComposition.data_for(region_id)
	if spec.get("objects", []).is_empty():
		return
	composition = RegionComposition.new()
	composition.build(region_id, spec)
	add_child(composition)


# ---------- terreno ----------


func cell_to_world(cell: Vector2i) -> Vector2:
	## centro da celula do mapa mestre (cada celula = `scale` x `scale` tiles)
	var side := float(layout.scale * TILE)
	return (Vector2(cell) + Vector2(0.5, 0.5)) * side


func _build_terrain() -> void:
	ground = _new_layer("Ground", -2)
	walls = _new_layer("Walls", 0)
	walls.y_sort_enabled = true  # RC2: like the dungeons' Wall layer, tiles sort by their feet so the player passes BEHIND them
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
	var island := Rect2i(floor_tiles[0], Vector2i.ONE)
	for tile in floor_tiles:
		island = island.expand(tile).expand(tile + Vector2i.ONE)
	var no_decor := {}
	var stubs: Array[Vector2i] = []
	for plan: Dictionary in _bridge_plan.values():
		var bridge_tiles := RegionBridge.tiles_of_path(plan["path"])  # NAO entram no terreno: a ponte e suspensa
		var head: Vector2i = plan["path"][0]
		var side := Vector2i(-plan["dir"].y, plan["dir"].x)
		for across in range(-1, 2):  # fileira da cabeceira: so molda a borda da ilha (apagada logo depois)
			stubs.append(head + side * across)
		for tile in bridge_tiles:  # a decoracao do ambiente nao pousa sobre a ponte nem na borda dela
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					no_decor[tile + Vector2i(dx, dy)] = true
	set_meta("no_decor_cells", no_decor)
	var cache_key := TerrainCache.key_for(region_id, [floor_tiles, trail_tiles, wall_tiles, stubs])
	if not TerrainCache.apply(cache_key, ground, walls):  # the solver is ~280 ms per region: later visits replay its result
		# a ponte e suspensa: nenhum terreno sob ela. A fileira da cabecalheira entra no solver so para a borda da ilha
		# ficar ABERTA para o tablado (sem friso/colisao de borda na entrada) e sai em seguida.
		var shaped := floor_tiles.duplicate()
		shaped.append_array(stubs)
		ground.set_cells_terrain_connect(shaped, GROUND_TERRAIN_SET, GROUND_TERRAIN, true)
		for tile in stubs:
			ground.erase_cell(tile)
		if not trail_tiles.is_empty():
			ground.set_cells_terrain_connect(trail_tiles, GROUND_TERRAIN_SET, TRAIL_TERRAIN, true)
		if not wall_tiles.is_empty():
			walls.set_cells_terrain_connect(wall_tiles, WALL_TERRAIN_SET, WALL_TERRAIN, true)
		TerrainCache.store(cache_key, ground, walls)
	arena_rect = Rect2(Vector2(island.position) * TILE, Vector2(island.size) * TILE)  # so a ilha (as pontes ficam fora)


func _new_layer(layer_name: String, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = _island_tile_set() if embedded else TILESET
	layer.z_index = z
	add_child(layer)
	return layer


func _collect_points() -> void:
	spawn_positions.clear()
	for cell: Vector2i in layout.cells_of("s"):
		spawn_positions.append(cell_to_world(cell))
	# RC2: the populated region needs more places than the few `s` marks: every walkable plain cell that is not next to
	# a marker of something that matters (arrival, bridge heads, entrances, pedestals, keys) is a candidate. The
	# encounter still filters by wall, navigation and distance to the player, so this only widens the choice.
	var start_cells: Array = layout.cells_of("J")
	var reach: Dictionary = layout.reachable_from(start_cells[0]) if not start_cells.is_empty() else {}
	var special: Array[Vector2i] = []
	for cell: Vector2i in layout.floor_cells():
		var ch := layout.char_at(cell)
		if ch != "." and ch != "," and ch != "s":
			special.append(cell)
	for cell: Vector2i in reach:
		var ch := layout.char_at(cell)
		if (ch != "." and ch != ",") or (cell.x + cell.y) % 2 != 0:
			continue
		var near_special := false
		for other in special:
			if absi(other.x - cell.x) <= 1 and absi(other.y - cell.y) <= 1:
				near_special = true
				break
		if not near_special:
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
	var bridge: RegionBridge = bridges.get(world.arrival.trim_prefix("bridge:")) as RegionBridge
	if world.arrival.begins_with("bridge:") and bridge != null:
		start = bridge.arrival_position()  # chega na MESMA ponte, logo antes da costura (continuidade visual)
		bridge.disarm_for_arrival()
	player.global_position = start
	set_meta(&"arrival_point", start)  # the generated decor keeps clear of where the player appears (stable across rebuilds)


# ---------- pontes ----------

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]


## Onde cada ponte sai da ilha: a celula marcada no layout e o lado do Vazio (primeira direcao sem piso).
func _plan_bridges() -> void:
	_bridge_plan.clear()
	for bridge_id: String in WorldMap.bridges_of(region_id):  # montagem definitiva: a ponte vem da geometria global
		var geometry := WorldMap.bridge_geometry(bridge_id)
		if geometry.is_empty():
			continue
		var axis: Array[Vector2i] = geometry["path"]
		var seam := float(geometry["seam"])
		if WorldMap.BRIDGES[bridge_id]["b"] == region_id:
			axis = axis.duplicate()
			axis.reverse()
			seam = RegionBridge.arc_length(axis) - seam
		_bridge_plan[bridge_id] = {
			"dir": Vector2i(signi(axis[1].x - axis[0].x), signi(axis[1].y - axis[0].y)),
			"head": axis[0],
			"path": axis,
			"seam": seam
		}
	for ch: String in layout.bridges:
		if _bridge_plan.has(layout.bridges[ch]):
			continue  # ja veio da geometria global
		var cells: Array = layout.cells_of(ch)
		if cells.is_empty():
			continue
		var cell: Vector2i = cells[0]
		var dir := Vector2i.ZERO
		for candidate in DIRECTIONS:
			if layout.char_at(cell + candidate) == " ":
				dir = candidate
				break
		if dir == Vector2i.ZERO:
			push_error("Region '%s': ponte '%s' sem lado voltado ao Vazio" % [region_id, layout.bridges[ch]])
			continue
		var s := layout.scale
		var center := cell * s + Vector2i(s / 2, s / 2)  # tile central da faixa
		var head := center
		if dir.x > 0:
			head.x = (cell.x + 1) * s
		elif dir.x < 0:
			head.x = cell.x * s - 1
		elif dir.y > 0:
			head.y = (cell.y + 1) * s
		else:
			head.y = cell.y * s - 1
		_bridge_plan[layout.bridges[ch]] = {
			"dir": dir,
			"head": head,
			"path": [head, head + dir * (RegionBridge.LENGTH_TILES - 1)] as Array[Vector2i],
			"seam": float(RegionBridge.SEAM_TILES) + 0.5
		}


func _build_bridges() -> void:
	for bridge_id: String in _bridge_plan:
		var plan: Dictionary = _bridge_plan[bridge_id]
		var node := RegionBridge.new()
		node.setup(bridge_id, region_id, plan["dir"], plan["head"], plan["path"], float(plan["seam"]))
		node.seam_crosses = not embedded  # in a WorldStage the bridge is walked, not a scene change
		add_child(node)
		bridges[bridge_id] = node


## Entradas de dungeon (Sprint 09D): fachada + colisao da base na celula marcada (`entrance <char> <identidade>`).
## Marco visual/fisico: nao liga cenas (a conectividade e a do WorldMap e das portas de levels/main.tscn).
func _build_entrances() -> void:
	for ch: String in layout.entrances:
		for cell: Vector2i in layout.cells_of(ch):
			var node := DungeonEntrance.new()
			node.setup(layout.entrances[ch])
			node.dungeon_scene = str(layout.entrance_dungeons.get(ch, ""))
			node.facade_hidden = layout.entrance_hidden.has(ch)
			node.position = cell_to_world(cell)
			add_child(node)
			entrances.append(node)
	# volta de uma dungeon: cai diante da fachada por onde entrou (Sprint 09E)
	var back := _entrance_for_arrival()
	if back != null and player != null:
		player.global_position = back.return_point()


## Navegacao local (Sprint 09E): a navegacao dos inimigos vem do TileMap e ignorava a base fisica da fachada (o inimigo
## empurrava a parede). Nas regioes com entrada, a malha e remontada dos MESMOS tiles do chao (um quadrado de 32 px por
## tile, vertices compartilhados: a mesma granularidade da malha do TileMap, que os agentes ja percorrem bem) MENOS os
## tiles tocados pelas bases, crescidas pela margem do corpo. A IA nao muda; as demais regioes seguem com o TileMap.
func _bake_navigation() -> void:
	var blocked := _nav_blockers()
	if blocked.is_empty():
		return
	ground.navigation_enabled = false
	var polygon := NavigationPolygon.new()
	var vertices := PackedVector2Array()
	var rings: Array[PackedInt32Array] = []
	var corner_index := {}
	var index := _blocker_index(blocked)
	for cell in ground.get_used_cells():
		var origin := ground.map_to_local(cell) - Vector2.ONE * TILE / 2.0
		var quad := PackedVector2Array(
			[origin, origin + Vector2(TILE, 0), origin + Vector2(TILE, TILE), origin + Vector2(0, TILE)]
		)
		for piece: PackedVector2Array in _nav_pieces(quad, _blockers_near(index, cell, blocked)):
			var ring := PackedInt32Array()
			for corner in piece:
				var key := Vector2(snappedf(corner.x, NAV_SNAP), snappedf(corner.y, NAV_SNAP))
				if not corner_index.has(key):
					corner_index[key] = vertices.size()
					vertices.append(key)
				ring.append(corner_index[key])
			rings.append(ring)
	polygon.vertices = vertices
	for ring in rings:
		polygon.add_polygon(ring)
	var nav_region := NavigationRegion2D.new()
	nav_region.name = "NavigationBaked"
	nav_region.navigation_polygon = polygon
	add_child(nav_region)


## Indice espacial (celula de 32 px -> poligonos cujo retangulo envolvente a toca): cada tile so testa os vizinhos, nao todos.
func _blocker_index(blocked: Array[PackedVector2Array]) -> Dictionary:
	var index := {}
	for k in blocked.size():
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for point in blocked[k]:
			low = low.min(point)
			high = high.max(point)
		for cx in range(floori(low.x / TILE), floori(high.x / TILE) + 1):
			for cy in range(floori(low.y / TILE), floori(high.y / TILE) + 1):
				var key := Vector2i(cx, cy)
				if not index.has(key):
					index[key] = []
				index[key].append(k)
	return index


func _blockers_near(index: Dictionary, cell: Vector2i, blocked: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var ids: Array = index.get(cell, [])
	for k: int in ids:
		out.append(blocked[k])
	return out


## Partes CONVEXAS do tile (quadrado de 32 px) que sobram depois de descontar os poligonos bloqueados: o tile livre volta
## inteiro (vertices compartilhados com os vizinhos, como antes); so a area realmente bloqueada sai, nao o tile todo
## (RC11: tirar o tile inteiro fechava passagens estreitas ao lado de props junto da borda da ilha).
func _nav_pieces(quad: PackedVector2Array, blocked: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var touching: Array[PackedVector2Array] = []
	for poly in blocked:
		if not Geometry2D.intersect_polygons(quad, poly).is_empty():
			touching.append(poly)
	if touching.is_empty():
		return [quad]
	var parts: Array[PackedVector2Array] = [quad]
	for poly in touching:
		var next: Array[PackedVector2Array] = []
		for part in parts:
			next.append_array(Geometry2D.clip_polygons(part, poly))
		parts = next
	var out: Array[PackedVector2Array] = []
	var outer_cw := Geometry2D.is_polygon_clockwise(quad)
	for part in parts:
		if Geometry2D.is_polygon_clockwise(part) != outer_cw or part.size() < 3:
			continue  # furo (o bloqueio cai dentro do tile): descartado, o tile perde so esse pedaco de qualquer forma
		for convex in Geometry2D.decompose_polygon_in_convex(part):
			if _polygon_area(convex) >= NAV_MIN_AREA:
				out.append(convex)
	return out


static func _polygon_area(points: PackedVector2Array) -> float:
	var sum := 0.0
	for i in points.size():
		sum += points[i].cross(points[(i + 1) % points.size()])
	return absf(sum) * 0.5


## Poligonos (globais, ja crescidos pela margem do corpo) que a malha NAO pode cobrir: bases das fachadas de dungeon e
## TODO corpo estatico fixo da composicao/arte da regiao (arvores, braseiros, pedras, estatua, barreiras). RC11: a malha vinha
## so do chao e ignorava esses corpos; o caminho pedido atravessava o prop, o inimigo encostava de frente e ficava preso
## (medido: 30 de 44 casos presos antes da correcao, tools/diag/run_enemy_stuck.ps1). Colisao e visual nao mudam.
func _nav_blockers() -> Array[PackedVector2Array]:
	var blocked: Array[PackedVector2Array] = []
	for entrance in entrances:
		for shape: Node in entrance.body.get_children():
			var poly := shape as CollisionPolygon2D
			if poly != null:
				blocked.append_array(
					Geometry2D.offset_polygon(entrance.body.global_transform * poly.polygon, NAV_BODY_MARGIN)
				)
	for layer: TileMapLayer in [ground, walls]:
		blocked.append_array(_tile_blockers(layer))
	for root: Node in [composition, art]:
		if root == null:
			continue
		for node: Node in root.find_children("*", "StaticBody2D", true, false):
			var body := node as StaticBody2D
			if body.collision_layer == 0:
				continue
			for child: Node in body.get_children():
				var shape_node := child as CollisionShape2D
				if shape_node == null or shape_node.disabled or shape_node.shape == null:
					continue
				var points := _shape_outline(shape_node.shape)
				if points.is_empty():
					continue
				blocked.append_array(
					Geometry2D.offset_polygon(shape_node.global_transform * points, NAV_BODY_MARGIN)
				)
	return blocked


## Colisoes de TILE (rebordo da ilha, paredes): a malha cobria todo tile do chao, inclusive os que tem colisao fisica; o
## inimigo recebia um caminho por cima de uma parede e ficava encostado nela (medido no diagnostico RC11).
func _tile_blockers(layer: TileMapLayer) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if layer == null or layer.tile_set == null or layer.tile_set.get_physics_layers_count() == 0:
		return out
	for cell in layer.get_used_cells():
		var data := layer.get_cell_tile_data(cell)
		if data == null:
			continue
		var center := layer.to_global(layer.map_to_local(cell))
		for physics_layer in layer.tile_set.get_physics_layers_count():
			if layer.tile_set.get_physics_layer_collision_layer(physics_layer) & ENEMY_BODY_MASK == 0:
				continue  # camada de tile que o corpo do inimigo atravessa
			for i in data.get_collision_polygons_count(physics_layer):
				var points := data.get_collision_polygon_points(physics_layer, i)
				if points.size() < 3:
					continue
				var shifted := PackedVector2Array()
				for point in points:
					shifted.append(center + point)
				out.append_array(Geometry2D.offset_polygon(shifted, NAV_BODY_MARGIN))
	return out


## Contorno local (sentido horario) de um shape de colisao simples; vazio = formato nao suportado (ignorado).
static func _shape_outline(shape: Shape2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	if shape is RectangleShape2D:
		var h := (shape as RectangleShape2D).size * 0.5
		out.append_array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	elif shape is CircleShape2D:
		var r := (shape as CircleShape2D).radius
		for i in 12:
			out.append(Vector2.from_angle(TAU * float(i) / 12.0) * r)
	elif shape is ConvexPolygonShape2D:
		out = (shape as ConvexPolygonShape2D).points
	return out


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


## Ponte da rota principal rumo a PROXIMA regiao so abre com o encontro limpo (portao fisico na cabeceira); as demais
## (volta, opcionais, secreta) so fecham enquanto ha combate. Nenhuma ponte pula um encontro obrigatorio.
## RC2 (semi-open world): a bridge is closed only where it is a STRATEGIC gate. Fighting never locks anything for an
## ambient encounter. The one strategic gate left is the way to the boss region: it opens with the keys of all four
## dungeons (1 starting key + 1 per dungeon). Old, trigger-based encounters keep their original rule.
const BOSS_GATE_BRIDGE := "05_06"
const BOSS_GATE_KEYS := 5


func _apply_locks() -> void:
	var state := _state()
	var legacy := encounter != null and not encounter.definition.ambient
	for bridge_id: String in bridges:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		var node: RegionBridge = bridges[bridge_id]
		if legacy:
			if bool(info["main"]) and info["a"] == region_id:
				node.locked = state != WorldState.Encounter.CLEARED
			else:
				node.locked = state == WorldState.Encounter.ACTIVE and encounter.definition.locks_exits
		else:
			# RC12: the obligatory capacity card of this region is on the route: the main exit opens once it is taken
			var waits_for_card: bool = bool(info["main"]) and info["a"] == region_id and _mandatory_pending()
			if bridge_id == BOSS_GATE_BRIDGE and info["a"] == region_id:
				# only from the side BEFORE the boss: the boss owns the other side
				node.locked = waits_for_card or gold_keys() < BOSS_GATE_KEYS
				node.lock_hint = (
					"Há uma carta nesta região que você precisa encontrar"
					if waits_for_card
					else "A porta do encontro final pede as 5 chaves"
				)
			elif waits_for_card:
				node.locked = true
				node.lock_hint = "Há uma carta nesta região que você precisa encontrar"
			elif bool(info["main"]) and info["a"] == region_id:
				node.locked = false


func _mandatory_pending() -> bool:
	for id in mandatory_upgrades:
		if not RegionPedestal.owns(RegionPedestal.Kind.UPGRADE, id):
			return true
	return false


func gold_keys() -> int:
	var who := Globals.player as Node2D
	if who == null or not is_instance_valid(who):
		return 0
	var inventory := who.get_node_or_null("Inventory") as Inventory
	return inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size() if inventory != null else 0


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
		if RegionPedestal.owns(RegionPedestal.Kind.CARD, card_id):
			continue  # RC12: a card the profile already unlocked never comes back as a discovery (it stays in the collection)
		var text := "Pegar carta"  # the identity is revealed on collection (the choice shows the back of each card)
		_add_pedestal(RegionPedestal.Kind.CARD, card_id, "card:%s:%s" % [region_id, card_id], group, text, cells[0])
	for ch: String in layout.heals:
		var cells: Array = layout.cells_of(ch)
		if not cells.is_empty():
			var key := "heal:%s" % region_id
			_add_pedestal(RegionPedestal.Kind.HEAL, str(layout.heals[ch]), key, "", "Recuperar", cells[0])
	for ch: String in layout.upgrades:
		var cells: Array = layout.cells_of(ch)
		if cells.is_empty():
			continue
		var spec: Dictionary = layout.upgrades[ch]
		var upgrade_id: String = spec["id"]
		if bool(spec["mandatory"]):
			mandatory_upgrades.append(upgrade_id)
		if RegionPedestal.owns(RegionPedestal.Kind.UPGRADE, upgrade_id):
			continue  # acquired: not created at all (no frame of reappearance)
		var upgrade := _add_pedestal(
			RegionPedestal.Kind.UPGRADE, upgrade_id, upgrade_spot(region_id, upgrade_id), "", "Pegar carta", cells[0],
			bool(spec["sealed"])
		)
		upgrade.name = "Upgrade_%s" % upgrade_id


## Stable identity of the world spot of a capacity card (NOT derived from its position): moving the card keeps it.
static func upgrade_spot(for_region: String, upgrade_id: String) -> String:
	return "upgrade:%s:%s" % [for_region, upgrade_id]


func _add_pedestal(
	kind: RegionPedestal.Kind,
	value: String,
	key: String,
	group: String,
	text: String,
	cell: Vector2i,
	sealed := false,
	for_encounter: EncounterController = null
) -> RegionPedestal:
	var node := RegionPedestal.new()
	node.setup(kind, value, key, group, text, world)
	node.sealed = sealed
	node.encounter = for_encounter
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
	if _reward_is_card():
		_place_reward_card()  # RC12: card/upgrade reward = part of the region from the start (sealed until the clear)
	elif encounter.is_cleared():
		_spawn_reward_pedestal()  # voltou a regiao ja limpa: nada reaparece; a recompensa pendente continua la
	elif def.ambient:
		if embedded:
			_ambient_pending = true  # open world: starts when the stage hands the island to the player (set_active)
			encounter.standing_cap = def.first_wave  # the rest comes in waves, never all at once
		else:
			encounter.start_ambient()  # RC2: povoada desde a chegada, sem gatilho a atravessar
	else:
		_build_trigger()


## Sprint 11: a trilha e o ambiente do Vazio continuam entre regioes (play() e idempotente); cues
## narrativos uma vez por run.
func world_run_mana() -> ManaPool:
	var run := Globals.current_run()
	return run.mana if run != null else null


func _audio_enter() -> void:
	GlobalAudio.play()
	if region_id == "01_despertar":
		GlobalAudio.cue_once("awakening", &"story.awakening")
	elif region_id == "x_segredo":
		GlobalAudio.cue_once("secret", &"story.secret")


func _build_boss() -> void:
	if not bool(info.get("boss", false)):
		return
	boss_encounter = BossEncounter.new()
	add_child(boss_encounter)
	boss_encounter.setup(self)


func _build_trigger() -> void:
	var cells: Array = layout.cells_of("t")
	if cells.is_empty() or encounter.definition.activation != EncounterDefinition.Activation.ENTER:
		return
	if encounter.is_cleared():
		return
	var rect := Rect2()
	var first := true
	for cell: Vector2i in cells:
		var box := Rect2(
			cell_to_world(cell) - Vector2.ONE * layout.scale * TILE / 2.0, Vector2.ONE * layout.scale * TILE
		)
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
	if _reward_pedestal != null and is_instance_valid(_reward_pedestal):
		_reward_pedestal.unseal()  # the fight only OPENS the access to the card that was already there
	elif not _reward_is_card():
		_spawn_reward_pedestal()
	encounter_cleared.emit(region_id)


## true when the encounter pays a CARD or an UPGRADE: those are placed in the world from the start (RC12), never created
## when the wave ends. Resource rewards (mana orb, healing) keep appearing on the clear.
func _reward_is_card() -> bool:
	var reward := encounter.definition.reward
	return reward == EncounterDefinition.Reward.CARD or reward == EncounterDefinition.Reward.UPGRADE


func _place_reward_card() -> void:
	var cells: Array = layout.cells_of("R")
	if cells.is_empty() or not encounter.reward_available_or_pending():
		return
	if RegionPedestal.owns(RegionPedestal.Kind.REWARD, "", encounter.definition):
		return  # already owned: no card is shown and the encounter closes normally (nothing waits for the reward)
	_reward_pedestal = _add_pedestal(
		RegionPedestal.Kind.REWARD, "", "encounter:%s" % encounter.definition.id, "", "Pegar carta", cells[0],
		not encounter.is_cleared(), encounter
	)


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
