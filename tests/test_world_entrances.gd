extends GdUnitTestSuite
## Sprint 09E: entradas exteriores funcionais das quatro dungeons (mesmo acesso das portas de levels/main.tscn, uma
## entrada por dungeon, chave inicial unica no mundo, retorno seguro diante da fachada).

const DUNGEONS: Array[String] = [
	"res://levels/dungeons/dungeon_1.tscn",
	"res://levels/dungeons/dungeon_2.tscn",
	"res://levels/dungeons/dungeon_3.tscn",
	"res://levels/dungeons/dungeon_4.tscn",
]

var _root: Node2D
var _previous_scene: Node
var _extra: Array[Node] = []


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null


func _region(id: String) -> Region:
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	Globals.start_new_run()
	add_child(region)
	_extra.append(region)
	return region


## Bloco de cada porta antiga em levels/main.tscn: alvo, requires_key e required_quantity lidos do texto.
func _legacy_doors() -> Dictionary:
	var out := {}
	var current := {}
	for line in FileAccess.get_file_as_string("res://levels/main.tscn").split("\n"):
		if line.begins_with("[node "):
			current = {}
		elif line.begins_with("target_scene_path = "):
			current = {"requires_key": false, "quantity": 1}
			out[line.get_slice('"', 1)] = current
		elif not current.is_empty() and line.begins_with("requires_key = "):
			current["requires_key"] = line.ends_with("true")
		elif not current.is_empty() and line.begins_with("required_quantity = "):
			current["quantity"] = int(line.get_slice("= ", 1))
	return out


func test_the_access_table_is_identical_to_the_legacy_key_doors() -> void:
	var legacy := _legacy_doors()
	for scene in DUNGEONS:
		assert_bool(legacy.has(scene)).is_true()
		assert_dict(DungeonIdentity.ACCESS[scene]).is_equal(legacy[scene])
	assert_int(DungeonIdentity.ACCESS[DUNGEONS[1]]["quantity"]).is_equal(2)  # a dungeon 2 continua pedindo duas chaves


func test_every_dungeon_has_exactly_one_entrance_with_the_matching_identity() -> void:
	var seen := {}
	for id: String in WorldMap.REGIONS:
		var layout := RegionLayout.load_file("res://world/layouts/%s.txt" % id)
		for ch: String in layout.entrance_dungeons:
			var scene: String = layout.entrance_dungeons[ch]
			assert_bool(seen.has(scene)).is_false()
			seen[scene] = id
			assert_str(layout.entrances[ch]).is_equal(DungeonIdentity.for_scene(scene))
	assert_array(seen.keys()).contains_exactly_in_any_order(DUNGEONS)
	# a ordem da progressao: dungeon n fica na regiao n+1 da rota
	assert_str(seen[DUNGEONS[0]]).is_equal("02_primeiro_contato")
	assert_str(seen[DUNGEONS[1]]).is_equal("03_descoberta")
	assert_str(seen[DUNGEONS[2]]).is_equal("04_travessia")
	assert_str(seen[DUNGEONS[3]]).is_equal("05_corrupcao")


func test_the_initial_gold_key_of_the_old_map_exists_once_in_the_world() -> void:
	var found: Array[String] = []
	for id: String in WorldMap.REGIONS:
		for item_id: String in RegionLayout.load_file("res://world/layouts/%s.txt" % id).keys.values():
			found.append(item_id)
	assert_array(found).contains_exactly(["maingoldkey1"])


func test_the_region_builds_the_real_door_with_the_legacy_requirements() -> void:
	var region := _region("03_descoberta")
	assert_int(region.entrances.size()).is_equal(1)
	var entrance: DungeonEntrance = region.entrances[0]
	assert_object(entrance.door).is_not_null()
	assert_str(entrance.door.target_scene_path).is_equal(DUNGEONS[1])
	assert_bool(entrance.door.requires_key).is_true()
	assert_int(entrance.door.required_quantity).is_equal(2)
	assert_bool(entrance.door.only_exit).is_false()


func test_the_return_point_is_clear_of_the_base_and_below_the_door() -> void:
	var region := _region("02_primeiro_contato")
	var entrance: DungeonEntrance = region.entrances[0]
	var point := entrance.return_point()
	assert_float(point.y).is_greater(entrance.door_front().y)
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = 8
	assert_array(region.get_world_2d().direct_space_state.intersect_point(query)).is_empty()


func test_leaving_the_dungeon_returns_the_player_in_front_of_the_same_entrance() -> void:
	Globals.start_new_run()
	var world := Globals.current_run().world
	world.arrival = "entrance:Entrance_castelinho"
	var region := (load(WorldMap.REGIONS["02_primeiro_contato"]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	var entrance: DungeonEntrance = region.entrances[0]
	assert_vector(region.player.global_position).is_equal_approx(entrance.return_point(), Vector2(0.5, 0.5))


func _base_polygons(entrance: DungeonEntrance) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for shape in entrance.body.get_children():
		out.append(entrance.body.global_transform * (shape as CollisionPolygon2D).polygon)
	return out


func _in_mesh(mesh: NavigationPolygon, point: Vector2) -> bool:
	var vertices := mesh.get_vertices()
	for i in mesh.get_polygon_count():
		var ring := PackedVector2Array()
		for index in mesh.get_polygon(i):
			ring.append(vertices[index])
		if Geometry2D.is_point_in_polygon(point, ring):
			return true
	return false


func test_the_baked_navigation_excludes_the_facade_base_and_keeps_the_floor_around_it() -> void:
	var region := _region("02_primeiro_contato")
	var entrance: DungeonEntrance = region.entrances[0]
	var mesh := (region.get_node("NavigationBaked") as NavigationRegion2D).navigation_polygon
	assert_bool(region.ground.navigation_enabled).is_false()  # a malha do TileMap (que cobria a base) esta desligada
	var polygons := _base_polygons(entrance)
	var rect := Rect2(polygons[0][0], Vector2.ZERO)
	for polygon in polygons:
		for point in polygon:
			rect = rect.expand(point)
		# o miolo de cada bloco de colisao NAO e navegavel
		var center := Vector2.ZERO
		for point in polygon:
			center += point / polygon.size()
		assert_bool(_in_mesh(mesh, center)).is_false()
	# o chao em volta continua navegavel: os dois lados, o sul (soleira) e o norte (atras da fachada)
	for point in [
		Vector2(rect.position.x - 48.0, rect.get_center().y),
		Vector2(rect.end.x + 48.0, rect.get_center().y),
		entrance.return_point(),
		Vector2(rect.get_center().x, rect.position.y - 48.0),
	]:
		assert_bool(_in_mesh(mesh, point)).is_true()
	# controle negativo: a navegacao ORIGINAL do TileMap cobria o chao sob a base (era o descompasso corrigido)
	var cell := region.ground.local_to_map(polygons[0][0] + Vector2(20.0, 20.0))
	var tile := region.ground.get_cell_tile_data(cell)
	assert_object(tile).is_not_null()
	assert_object(tile.get_navigation_polygon(0)).is_not_null()
