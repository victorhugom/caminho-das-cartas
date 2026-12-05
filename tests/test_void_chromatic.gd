## M2 chromatic adaptation of the Void world (utils/void_chromatic.gd): only the listed scenes change,
## nothing is written to disk, every swapped texture / material / colour is restored,
## and the recolored atlases keep the originals' size.
extends GdUnitTestSuite

const TILESET := "res://assets/mainTileAsset.tres"
const LOBBY := "res://levels/lobby.tscn"
const DUNGEON := "res://levels/dungeons/dungeon_2.tscn"
const PLAYGROUND := "res://levels/_test/playgroundMapPres.tscn"
const ORIGINAL_MODULATE := Color(0.5, 0.4, 0.3, 1)

var _scene: Node2D
var _modulate: CanvasModulate
var _tile_set: TileSet
var _textures: Dictionary = {}  # source id -> Texture2D
var _bg_material: Material


func before_test() -> void:
	_tile_set = load(TILESET) as TileSet
	for i in _tile_set.get_source_count():
		var id := _tile_set.get_source_id(i)
		_textures[id] = (_tile_set.get_source(id) as TileSetAtlasSource).texture
	_bg_material = _bg_tile_data().material


func after_test() -> void:
	if is_instance_valid(_scene):
		_scene.free()  # NOW, not queued: the TileSet is shared, the next test must see the restored resources


func _make_scene(path: String) -> Node2D:
	_scene = Node2D.new()
	_scene.scene_file_path = path
	var layer := TileMapLayer.new()
	layer.tile_set = _tile_set
	_scene.add_child(layer)
	_modulate = CanvasModulate.new()
	_modulate.name = "CanvasModulate"
	_modulate.color = ORIGINAL_MODULATE
	_scene.add_child(_modulate)
	get_tree().root.add_child(_scene)
	return _scene


func _bg_tile_data() -> TileData:
	for i in _tile_set.get_source_count():
		var src := _tile_set.get_source(_tile_set.get_source_id(i)) as TileSetAtlasSource
		if src.has_tile(VoidChromatic.BG_TILE):
			return src.get_tile_data(VoidChromatic.BG_TILE, 0)
	return null


func _textures_changed() -> Array:
	var changed := []
	for id: int in _textures:
		if (_tile_set.get_source(id) as TileSetAtlasSource).texture != _textures[id]:
			changed.append(id)
	return changed


func test_only_the_six_void_scenes_are_listed_and_exist() -> void:
	assert_int(VoidChromatic.LEVELS.size()).is_equal(6)
	for path: String in VoidChromatic.LEVELS:
		assert_bool(ResourceLoader.exists(path)).is_true()
	assert_bool(VoidChromatic.LEVELS.has(PLAYGROUND)).is_false()


func test_a_scene_that_is_not_listed_is_left_alone() -> void:
	var scene := _make_scene(PLAYGROUND)
	assert_object(VoidChromatic.attach(scene)).is_null()
	assert_array(_textures_changed()).is_empty()
	assert_object(_modulate.color).is_equal(ORIGINAL_MODULATE)


func test_a_listed_scene_gets_recolored_atlases_and_its_own_modulate() -> void:
	var scene := _make_scene(LOBBY)
	var skin := VoidChromatic.attach(scene)
	assert_object(skin).is_not_null()
	assert_bool(skin.enabled).is_true()
	assert_int(_textures_changed().size()).is_equal(VoidChromatic.ATLASES.size())
	for id: int in _textures:
		var now := (_tile_set.get_source(id) as TileSetAtlasSource).texture
		if now != _textures[id]:
			assert_str(now.resource_path).starts_with(VoidChromatic.ATLAS_DIR)
			# same size as the original atlas: tile coordinates (and so the level design) stay valid
			assert_vector((_textures[id] as Texture2D).get_size()).is_equal(now.get_size())
	assert_object(_modulate.color).is_equal(VoidChromatic.LEVELS[LOBBY]["modulate"])


func test_disabling_restores_the_original_look_and_enabling_brings_it_back() -> void:
	var skin := VoidChromatic.attach(_make_scene(DUNGEON))
	skin.set_enabled(false)
	assert_array(_textures_changed()).is_empty()
	assert_object(_modulate.color).is_equal(ORIGINAL_MODULATE)
	assert_object(_bg_tile_data().material).is_same(_bg_material)
	skin.set_enabled(true)
	assert_int(_textures_changed().size()).is_equal(VoidChromatic.ATLASES.size())
	assert_object(_modulate.color).is_equal(VoidChromatic.LEVELS[DUNGEON]["modulate"])


func test_background_tint_uses_a_copy_and_leaves_the_shared_material_untouched() -> void:
	var original_tint: Variant = (_bg_material as ShaderMaterial).get_shader_parameter(VoidChromatic.BG_PARAM)
	VoidChromatic.attach(_make_scene(DUNGEON))
	var tinted := _bg_tile_data().material as ShaderMaterial
	assert_object(tinted).is_not_same(_bg_material)
	assert_object(tinted.get_shader_parameter(VoidChromatic.BG_PARAM)).is_equal(
		VoidChromatic.LEVELS[DUNGEON]["bg_tint"]
	)
	assert_object((_bg_material as ShaderMaterial).get_shader_parameter(VoidChromatic.BG_PARAM)).is_equal(original_tint)


func test_the_lobby_keeps_its_approved_background_unless_a_tint_is_configured() -> void:
	assert_bool(VoidChromatic.LEVELS[LOBBY].has("bg_tint")).is_false()
	VoidChromatic.attach(_make_scene(LOBBY))
	assert_object(_bg_tile_data().material).is_same(_bg_material)


func test_leaving_the_tree_restores_textures_material_and_colour() -> void:
	VoidChromatic.attach(_make_scene(DUNGEON))
	assert_int(_textures_changed().size()).is_equal(VoidChromatic.ATLASES.size())
	_scene.free()
	assert_array(_textures_changed()).is_empty()
	assert_object(_bg_tile_data().material).is_same(_bg_material)
