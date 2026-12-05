## M2 chromatic proof of concept (tools/m2_chromatic/chromatic_poc.gd): reversibility and inertness.
## Version A must change nothing; C/D swap the tileset textures in memory only; leaving the tree restores everything.
extends GdUnitTestSuite

const POC := "res://tools/m2_chromatic/chromatic_poc.gd"
const TILESET := "res://assets/mainTileAsset.tres"

var _scene: Node2D
var _layer: TileMapLayer
var _modulate: CanvasModulate
var _poc: Node
var _tile_set: TileSet
var _original: Dictionary = {}  # source id -> Texture2D
var _original_color := Color(0.974651, 0.859708, 0.807518, 1)


func before_test() -> void:
	_tile_set = load(TILESET) as TileSet
	for i in _tile_set.get_source_count():
		var id := _tile_set.get_source_id(i)
		_original[id] = (_tile_set.get_source(id) as TileSetAtlasSource).texture
	_scene = Node2D.new()
	_layer = TileMapLayer.new()
	_layer.tile_set = _tile_set
	_scene.add_child(_layer)
	_modulate = CanvasModulate.new()
	_modulate.name = "CanvasModulate"
	_modulate.color = _original_color
	_scene.add_child(_modulate)
	get_tree().root.add_child(_scene)
	_poc = (load(POC) as GDScript).new()
	_scene.add_child(_poc)
	await get_tree().process_frame


func after_test() -> void:
	# freed NOW (not queued): the TileSet is a shared resource, the next test must see the restored textures
	_scene.free()


func _textures_are_original() -> bool:
	return _changed_sources().is_empty()


func _changed_sources() -> Array:
	var changed := []
	for id: int in _original:
		var now := (_tile_set.get_source(id) as TileSetAtlasSource).texture
		if now != _original[id]:
			changed.append("%d: %s vs %s" % [id, now, _original[id]])
	return changed


func test_version_a_changes_nothing() -> void:
	assert_str(_poc.get("version")).is_equal("A")
	assert_bool(_textures_are_original()).is_true()
	assert_object(_modulate.color).is_equal(_original_color)
	_poc.call("apply_version", "A")
	assert_bool(_textures_are_original()).is_true()
	assert_object(_modulate.color).is_equal(_original_color)


func test_version_b_only_changes_the_modulate() -> void:
	_poc.call("apply_version", "B")
	assert_bool(_textures_are_original()).is_true()
	assert_object(_modulate.color).is_not_equal(_original_color)


func test_version_c_only_swaps_the_textures() -> void:
	_poc.call("apply_version", "C")
	assert_bool(_textures_are_original()).is_false()
	assert_object(_modulate.color).is_equal(_original_color)


func test_recolored_atlases_keep_size_and_alpha() -> void:
	_poc.call("apply_version", "C")
	for id: int in _original:
		var now := (_tile_set.get_source(id) as TileSetAtlasSource).texture
		if now == _original[id]:
			continue
		var a: Image = (_original[id] as Texture2D).get_image()
		var b: Image = now.get_image()
		assert_vector(Vector2(b.get_size())).is_equal(Vector2(a.get_size()))
		for p: Vector2i in [
			Vector2i(0, 0), Vector2i(a.get_width() / 2, a.get_height() / 2), Vector2i(a.get_width() - 1, 5)
		]:
			assert_float(b.get_pixelv(p).a).is_equal(a.get_pixelv(p).a)


func test_version_d_swaps_textures_and_modulate_and_a_restores_both() -> void:
	_poc.call("apply_version", "D")
	assert_bool(_textures_are_original()).is_false()
	assert_object(_modulate.color).is_not_equal(_original_color)
	_poc.call("apply_version", "A")
	assert_array(_changed_sources()).is_empty()
	assert_object(_modulate.color).is_equal(_original_color)


func test_leaving_the_tree_restores_everything() -> void:
	_poc.call("apply_version", "D")
	_scene.remove_child(_poc)
	assert_bool(_textures_are_original()).is_true()
	assert_object(_modulate.color).is_equal(_original_color)
	_poc.free()
