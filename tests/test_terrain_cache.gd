extends GdUnitTestSuite
## Consolidation V0.3: the replayed terrain is the SAME data the solver produced (so the cache can never change the map).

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
	TerrainCache.clear()


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null
	TerrainCache.clear()


func _build(id: String) -> Region:
	Globals.start_new_run()
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	return region


func _cells(layer: TileMapLayer) -> Dictionary:
	var out := {}
	for cell in layer.get_used_cells():
		out[cell] = [
			layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)
		]
	return out


func test_the_second_visit_replays_exactly_what_the_solver_painted() -> void:
	for id in ["03_descoberta", "05_corrupcao"]:  # 05 has wall blocks, 03 has none: both layers are covered
		TerrainCache.clear()
		var first := _build(id)
		assert_int(TerrainCache.misses).is_equal(1)
		assert_int(TerrainCache.hits).is_equal(0)
		var ground_first := _cells(first.ground)
		var walls_first := _cells(first.walls)
		assert_int(ground_first.size()).is_greater(100)
		var second := _build(id)
		assert_int(TerrainCache.hits).is_equal(1)
		assert_dict(_cells(second.ground)).is_equal(ground_first)
		assert_dict(_cells(second.walls)).is_equal(walls_first)


func test_different_regions_never_share_an_entry() -> void:
	_build("01_despertar")
	_build("02_primeiro_contato")
	assert_int(TerrainCache.size()).is_equal(2)
	assert_int(TerrainCache.hits).is_equal(0)
