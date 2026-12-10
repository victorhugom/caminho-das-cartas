extends GdUnitTestSuite
## Sprint 09D: identidades arquitetonicas das dungeons (Castelinho, Alcapao Abissal, Fortaleza Arruinada V02):
## integridade dos assets (hash V02, tamanhos, alfa), mapeamento das cenas reais, entradas nas regioes (colisao manual,
## acesso ao sul), pele do interior sem vazar estado entre cenas.

const FORTRESS_V02_SHA256 := "8d5fc7ad73a96dc4f411c19b98fbb2d5526ad68655550611377e2a401fbc3a4e"
const BASE_ATLAS := "res://assets/world/void_c2/Tilesets.png"
const RECTS: Array[Rect2i] = [Rect2i(0, 256, 384, 256), Rect2i(416, 256, 96, 96)]  # DGwall e piso (README V01)
const REGION_OF := {
	"castelinho": "02_primeiro_contato",
	"alcapao": "04_travessia",
	"fortaleza": "05_corrupcao",
}

var _root: Node2D
var _previous_scene: Node
var _extra: Array[Node] = []
var _tile_set: TileSet
var _textures: Dictionary = {}


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null
	_tile_set = load("res://assets/mainTileAsset.tres") as TileSet
	for i in _tile_set.get_source_count():
		var id := _tile_set.get_source_id(i)
		_textures[id] = (_tile_set.get_source(id) as TileSetAtlasSource).texture


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()  # agora, nao na fila: o TileSet e compartilhado e o proximo teste precisa ve-lo restaurado
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null


func _textures_changed() -> Array:
	var changed := []
	for id: int in _textures:
		if (_tile_set.get_source(id) as TileSetAtlasSource).texture != _textures[id]:
			changed.append(id)
	return changed


## Fontes do TileSet cuja textura NAO e a original do projeto (assets/world/<arquivo>.png): independe do baseline de
## before_test, que um vazamento de outra suite poderia contaminar.
func _leaked_sources() -> Array:
	var leaked := []
	for id: int in _textures:
		var texture := (_tile_set.get_source(id) as TileSetAtlasSource).texture
		if texture == null or texture.resource_path.get_base_dir() != "res://assets/world":
			leaked.append(id)
	return leaked


func _scene_with_tiles(path: String) -> Node2D:
	var scene := Node2D.new()
	scene.scene_file_path = path
	var layer := TileMapLayer.new()
	layer.tile_set = _tile_set
	scene.add_child(layer)
	get_tree().root.add_child(scene)
	_extra.append(scene)
	return scene


func _region(id: String) -> Region:
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	Globals.start_new_run()
	add_child(region)
	_extra.append(region)
	return region


# ---------- dados e assets ----------


func test_the_identity_table_is_valid() -> void:
	assert_array(Array(DungeonIdentity.problems())).is_empty()
	assert_int(DungeonIdentity.ids().size()).is_equal(3)


func test_the_four_real_dungeons_are_all_mapped_and_none_was_dropped() -> void:
	assert_int(DungeonIdentity.SCENES.size()).is_equal(4)
	for n in range(1, 5):
		var path := "res://levels/dungeons/dungeon_%d.tscn" % n
		assert_bool(ResourceLoader.exists(path)).is_true()
		assert_bool(DungeonIdentity.has(DungeonIdentity.for_scene(path))).is_true()
	# o mapa de dungeons do level design vigente (chaves/portas) continua em levels/main.tscn, intocado
	assert_bool(VoidChromatic.LEVELS.has("res://levels/dungeons/dungeon_4.tscn")).is_true()


func test_each_identity_atlas_keeps_the_regional_atlas_size_alpha_and_everything_outside_the_two_rects() -> void:
	var base := Image.load_from_file(BASE_ATLAS)
	for id: String in DungeonIdentity.ids():
		var atlas := Image.load_from_file(DungeonIdentity.atlas_path(id))
		assert_vector(Vector2(atlas.get_size())).is_equal(Vector2(base.get_size()))
		assert_int(atlas.get_format()).is_equal(base.get_format())
		var data := atlas.get_data()
		var base_data := base.get_data()
		var stride := base.get_width() * 4
		var changed_outside := 0
		var changed_inside := 0
		var alpha_diff := 0
		for y in base.get_height():
			if data.slice(y * stride, (y + 1) * stride) == base_data.slice(y * stride, (y + 1) * stride):
				continue  # linha inteira igual (a maioria): nada a olhar
			for x in base.get_width():
				var i := y * stride + x * 4
				if data[i + 3] != base_data[i + 3]:
					alpha_diff += 1
				if data.slice(i, i + 4) != base_data.slice(i, i + 4):
					var inside := false
					for rect in RECTS:
						inside = inside or rect.has_point(Vector2i(x, y))
					if inside:
						changed_inside += 1
					else:
						changed_outside += 1
		assert_int(alpha_diff).is_equal(0)  # a mascara de formas (alfa) nunca muda
		assert_int(changed_outside).is_equal(0)  # terreno organico, vegetacao e o resto: pixel a pixel iguais
		assert_int(changed_inside).is_greater(500)  # DGwall + piso de fato mudaram


func test_entrance_pngs_are_native_rgba_256_by_288_and_the_fortress_is_the_approved_v02() -> void:
	for id: String in DungeonIdentity.ids():
		var image := Image.load_from_file(DungeonIdentity.entrance_path(id))
		assert_vector(Vector2(image.get_size())).is_equal(Vector2(256, 288))
		assert_int(image.get_format()).is_equal(Image.FORMAT_RGBA8)
	var bytes := FileAccess.get_file_as_bytes(DungeonIdentity.entrance_path("fortaleza"))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	assert_str(ctx.finish().hex_encode()).is_equal(FORTRESS_V02_SHA256)


func test_the_three_entrances_are_visually_distinct_assets() -> void:
	var hashes := {}
	for id: String in DungeonIdentity.ids():
		hashes[FileAccess.get_sha256(DungeonIdentity.entrance_path(id))] = id
		hashes["a" + FileAccess.get_sha256(DungeonIdentity.atlas_path(id))] = id
	assert_int(hashes.size()).is_equal(6)


# ---------- pele do interior sem vazamento ----------


func test_a_dungeon_scene_gets_its_own_identity_atlas_and_gives_the_original_back() -> void:
	var scene := _scene_with_tiles("res://levels/dungeons/dungeon_3.tscn")
	var skin := VoidChromatic.attach(scene)
	assert_str(skin.identity).is_equal("alcapao")
	var found := false
	for id: int in _textures:
		var texture := (_tile_set.get_source(id) as TileSetAtlasSource).texture
		if texture != _textures[id] and texture.resource_path == DungeonIdentity.atlas_path("alcapao"):
			found = true
	assert_bool(found).is_true()
	scene.free()
	assert_array(_leaked_sources()).is_empty()


func test_each_dungeon_scene_uses_the_atlas_of_its_identity() -> void:
	for scene_path: String in DungeonIdentity.SCENES:
		var scene := _scene_with_tiles(scene_path)
		var skin := VoidChromatic.attach(scene)
		assert_str(skin.identity).is_equal(DungeonIdentity.SCENES[scene_path])
		scene.free()
		assert_array(_leaked_sources()).is_empty()


func test_a_region_or_the_lobby_has_no_identity_atlas() -> void:
	var scene := _scene_with_tiles("res://levels/lobby.tscn")
	assert_str(VoidChromatic.attach(scene).identity).is_equal("")


func test_overlapping_skins_never_leak_a_swapped_texture_when_they_leave_in_any_order() -> void:
	var first := _scene_with_tiles("res://levels/dungeons/dungeon_1.tscn")
	VoidChromatic.attach(first)
	var second := _scene_with_tiles("res://levels/dungeons/dungeon_4.tscn")  # entra antes de a primeira sair
	VoidChromatic.attach(second)
	first.free()
	second.free()
	assert_array(_leaked_sources()).is_empty()
	var third := _scene_with_tiles("res://levels/dungeons/dungeon_2.tscn")
	VoidChromatic.attach(third)
	var fourth := _scene_with_tiles("res://levels/dungeons/dungeon_3.tscn")
	VoidChromatic.attach(fourth)
	fourth.free()
	third.free()
	assert_array(_leaked_sources()).is_empty()


# ---------- entradas nas regioes ----------


func test_layouts_declare_one_entrance_each_in_regions_02_04_05_and_stay_reachable() -> void:
	for identity: String in REGION_OF:
		var layout := RegionLayout.load_file("res://world/layouts/%s.txt" % REGION_OF[identity])
		assert_int(layout.entrances.size()).is_equal(1)
		assert_str(layout.entrances.values()[0]).is_equal(identity)
		assert_int(layout.cells_of(layout.entrances.keys()[0]).size()).is_equal(1)
		assert_array(Array(layout.problems())).is_empty()
		assert_str(DungeonIdentity.info(identity)["region"]).is_equal(REGION_OF[identity])
	assert_array(Array(WorldMap.problems())).is_empty()  # conectividade do mundo intacta


func test_the_entrance_does_not_cover_spawns_bridges_the_reward_or_the_start() -> void:
	for identity: String in REGION_OF:
		var region := _region(REGION_OF[identity])
		var entrance := region.entrances[0]
		var footprint := entrance.facade_rect().grow(-8.0)
		for cell: Vector2i in region.layout.cells_of("s"):
			assert_bool(footprint.has_point(region.cell_to_world(cell))).is_false()
		for cell: Vector2i in region.layout.cells_of("R"):
			assert_bool(footprint.has_point(region.cell_to_world(cell))).is_false()
		for bridge_id: String in region.bridges:
			assert_bool(footprint.has_point((region.bridges[bridge_id] as RegionBridge).axis_point(0.0))).is_false()
		assert_bool(footprint.has_point(region.cell_to_world(region.layout.cells_of("J")[0]))).is_false()


func test_entrance_is_a_nearest_filtered_native_sprite_with_hand_written_collision_on_the_wall_layer() -> void:
	var region := _region("05_corrupcao")
	assert_int(region.entrances.size()).is_equal(1)
	var entrance := region.entrances[0]
	assert_int(entrance.sprite.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_vector(entrance.sprite.scale).is_equal(Vector2.ONE)  # sem escala fracionaria
	assert_vector(entrance.sprite.texture.get_size()).is_equal(Vector2(256, 288))
	assert_int(entrance.body.collision_layer).is_equal(8)
	assert_int(entrance.body.get_child_count()).is_equal(DungeonIdentity.info("fortaleza")["collision"].size())
	assert_bool(entrance.y_sort_enabled).is_true()


func test_collision_blocks_the_base_and_leaves_the_south_door_free() -> void:
	for identity: String in REGION_OF:
		var region := _region(REGION_OF[identity])
		await get_tree().physics_frame
		await get_tree().physics_frame
		var entrance := region.entrances[0]
		var space := region.get_world_2d().direct_space_state
		var blocked := PhysicsPointQueryParameters2D.new()
		blocked.collision_mask = 8
		blocked.collide_with_bodies = true
		var base_y: float = DungeonIdentity.info(identity)["base_y"]
		var polygon: Array = DungeonIdentity.info(identity)["collision"][0]
		var inside := Vector2.ZERO
		for point in polygon:
			inside += point
		inside /= polygon.size()
		blocked.position = entrance.global_position + inside - Vector2(128, base_y)
		var hits := space.intersect_point(blocked, 8)
		var from_entrance := false
		for hit in hits:
			from_entrance = from_entrance or hit["collider"] == entrance.body
		assert_bool(from_entrance).is_true()
		var open := PhysicsPointQueryParameters2D.new()
		open.collision_mask = 8
		open.position = entrance.door_front()
		for hit in space.intersect_point(open, 8):
			assert_bool(hit["collider"] == entrance.body).is_false()  # o acesso ao sul nunca e bloqueado


func test_region_06_stays_reserved_for_the_final_encounter_without_entrance_or_encounter() -> void:
	var layout := RegionLayout.load_file("res://world/layouts/06_encontro.txt")
	assert_int(layout.entrances.size()).is_equal(0)
	assert_int(layout.cells_of("#").size()).is_equal(0)  # arena monumental sem obstaculos centrais
	assert_int(layout.cells_of("B").size()).is_equal(1)  # centro sugerido do chefe (Sprint 10)
	assert_int(layout.cells_of("U").size()).is_equal(1)  # marcador de purificacao (Sprint 10)
	assert_str(WorldMap.region("06_encontro")["encounter"]).is_equal("")
	assert_str(WorldMap.region("06_encontro")["profile"]).is_equal("06_encontro")
	assert_array(WorldMap.MAIN.slice(-1)).is_equal(["06_encontro"])
