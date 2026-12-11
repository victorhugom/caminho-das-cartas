extends GdUnitTestSuite
## Stabilisation V0.4: layers painted over each other must not stack navigation polygons (572 edge errors in the lobby).

const TILE_SET := preload("res://assets/mainTileAsset.tres")


func _layer(cells: Array[Vector2i]) -> TileMapLayer:
	var layer: TileMapLayer = auto_free(TileMapLayer.new())
	layer.tile_set = TILE_SET
	for cell in cells:
		layer.set_cell(cell, 0, Vector2i(1, 1))  # a tile that carries a navigation polygon (mainTileAsset 1:1)
	return layer


func test_covered_cells_are_removed_from_the_lower_layer_and_the_rest_stays_walkable() -> void:
	var lower := _layer([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)])
	var upper := _layer([Vector2i(1, 0), Vector2i(2, 0)])
	add_child(lower)
	add_child(upper)
	var region := TileNav.dedupe(lower, upper)
	assert_object(region).is_not_null()
	assert_bool(lower.navigation_enabled).is_false()
	assert_bool(upper.navigation_enabled).is_true()
	# 4 lower cells - 2 covered = 2 quads, vertices shared between neighbours only when they touch
	assert_int(region.navigation_polygon.get_polygon_count()).is_equal(2)
	assert_int(region.navigation_polygon.vertices.size()).is_equal(8)  # (0,0) and (3,0) are not adjacent


func test_adjacent_cells_share_vertices() -> void:
	var lower := _layer([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(5, 5)])
	var upper := _layer([Vector2i(5, 5)])
	add_child(lower)
	add_child(upper)
	var region := TileNav.dedupe(lower, upper)
	assert_int(region.navigation_polygon.get_polygon_count()).is_equal(3)
	assert_int(region.navigation_polygon.vertices.size()).is_equal(8)  # 3 touching quads = 2*4 + 0 extra shared


func test_nothing_to_do_without_overlap() -> void:
	var lower := _layer([Vector2i(0, 0)])
	var upper := _layer([Vector2i(9, 9)])
	add_child(lower)
	add_child(upper)
	assert_object(TileNav.dedupe(lower, upper)).is_null()
	assert_bool(lower.navigation_enabled).is_true()


func test_lobby_floor_over_grass_leaves_no_duplicate_polygons() -> void:
	# not added to the tree: no _ready (player, audio); the layers and their cells are all that is needed
	var lobby := (load("res://levels/lobby.tscn") as PackedScene).instantiate()
	var grass := lobby.get_node("Grass") as TileMapLayer
	var floor_layer := lobby.get_node("Floor") as TileMapLayer
	var expected := 0
	for cell in grass.get_used_cells():
		if floor_layer.get_cell_source_id(cell) == -1:
			expected += 1
	var overlap := grass.get_used_cells().size() - expected
	assert_int(overlap).is_greater(0)  # the lobby really does stack layers
	var baked := TileNav.dedupe(grass, floor_layer)
	assert_int(baked.navigation_polygon.get_polygon_count()).is_equal(expected)
	assert_bool(grass.navigation_enabled).is_false()
	lobby.free()
