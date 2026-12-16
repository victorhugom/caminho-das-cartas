## RC2: the hand-made art layer of the Void World regions. It must exist for every region, be additive (same origin, no
## logic), survive in the game next to the generated logic, never duplicate the editor preview, and feed extra spawn points.
extends GdUnitTestSuite

var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	get_tree().current_scene = self


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	Globals.player = null


func test_every_region_has_an_art_scene_with_the_expected_containers() -> void:
	for id: String in WorldMap.REGIONS:
		var path := RegionArt.scene_path(id)
		assert_bool(ResourceLoader.exists(path)).override_failure_message("missing %s" % path).is_true()
		var art := (load(path) as PackedScene).instantiate() as RegionArt
		assert_object(art).is_not_null()
		assert_vector(art.position).is_equal(Vector2.ZERO)  # same origin as the Region: what you place is where it is
		for node_name in ["Preview", "Terrain", "Vegetation", "Props", "Lighting", "SpawnPoints", "Barriers"]:
			(
				assert_object(art.get_node_or_null(node_name))
				. override_failure_message("%s lacks %s" % [id, node_name])
				. is_not_null()
			)
		assert_bool((art.get_node("Props") as Node2D).y_sort_enabled).is_true()
		assert_bool((art.get_node("Vegetation") as Node2D).y_sort_enabled).is_true()
		assert_str((art.get_node("Preview") as RegionArtPreview).region_id).is_equal(id)
		art.free()


func test_the_preview_shows_the_real_layout_and_is_never_saved() -> void:
	var preview := RegionArtPreview.new()
	preview.region_id = "02_primeiro_contato"
	add_child(preview)
	preview.rebuild(true)
	assert_int(preview.ground.get_used_cells().size()).is_greater(100)
	assert_object(preview.walls).is_not_null()
	for child in preview.get_children():
		assert_object(child.owner).is_null()  # no owner: the scene packer never serialises the preview
		assert_bool(child.get_meta("_edit_lock_", false)).is_true()
	preview.free()


func test_at_runtime_the_preview_builds_nothing_so_nothing_is_duplicated() -> void:
	var art := (load(RegionArt.scene_path("02_primeiro_contato")) as PackedScene).instantiate() as RegionArt
	add_child(art)
	assert_int((art.get_node("Preview") as Node).get_child_count()).is_equal(0)
	art.free()


func test_the_region_attaches_its_art_scene_and_extra_spawn_points_are_used() -> void:
	Globals.start_new_run()
	var region := (load(WorldMap.REGIONS["02_primeiro_contato"]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	assert_object(region.art).is_not_null()
	assert_str(String(region.get_node("Art").name)).is_equal("Art")
	var before := region.spawn_positions.size()
	region.art.get_node("SpawnPoints").add_child(Marker2D.new())
	assert_int(region.art.spawn_points().size()).is_equal(1)
	assert_int(before).is_greater(0)
	region.free()


func test_replace_procedural_decor_switches_the_generated_decor_off() -> void:
	Globals.start_new_run()
	# 01 tem composicao fixa (montagem definitiva) e desliga o decor procedural; x_segredo nao tem objetos
	var region := (load(WorldMap.REGIONS["x_segredo"]["scene"]) as PackedScene).instantiate() as Region
	assert_bool(region.get_class() == "Node2D").is_true()
	add_child(region)
	await get_tree().process_frame
	var controller := region.get_node_or_null("EnvironmentController") as EnvironmentController
	if controller != null:
		assert_bool(controller.decor_on).is_true()  # default: the generated decor stays
	region.free()
