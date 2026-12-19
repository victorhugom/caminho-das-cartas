extends GdUnitTestSuite
## Open-world fase 1: Region = build() / enter() / set_active(). Standalone behaviour is unchanged (the other region suites
## prove it); here: the embedded mode (a stage owns player, camera, ambient) and freezing an island.

var _extra: Array[Node] = []
var _saved_profile: PlayerProfile


func before_test() -> void:
	_saved_profile = Globals.profile
	Globals.profile = PlayerProfile.create_new()
	Globals.player = null


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	Globals.player = null
	Globals.profile = _saved_profile


func _embedded(id: String) -> Region:
	Globals.start_new_run()
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	region.embedded = true
	region.player = auto_free(Node2D.new())  # the stage hands the player in BEFORE the node enters the tree
	add_child(region)
	_extra.append(region)
	return region


func test_embedded_builds_the_island_but_leaves_the_world_wide_things_to_the_stage() -> void:
	var region := _embedded("01_despertar")
	assert_bool(region.ground != null and region.enemies_root != null).is_true()  # the island exists
	assert_object(region.get_node_or_null("CanvasModulate")).is_null()  # the stage owns ambient
	assert_object(region.get_node_or_null("EnvironmentController")).is_null()  # Level._ready not run
	assert_object(region.player).is_not_null()  # the given player was kept, none created
	assert_int(Globals.current_run().world.visits.size()).is_equal(0)  # not announced until enter()


func test_enter_announces_the_island_in_the_run_state() -> void:
	var region := _embedded("01_despertar")
	region.enter()
	var world := Globals.current_run().world
	assert_str(world.current_region).is_equal("01_despertar")
	assert_int(int(world.visits["01_despertar"])).is_equal(1)


func test_build_is_idempotent() -> void:
	var region := _embedded("01_despertar")
	var children := region.get_child_count()
	region.build()
	assert_int(region.get_child_count()).is_equal(children)


func test_set_active_freezes_and_restores_the_islands_life() -> void:
	var region := _embedded("01_despertar")
	assert_bool(region.active).is_true()
	region.set_active(false)
	assert_bool(region.active).is_false()
	assert_int(region.enemies_root.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(region.encounter.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	var world := Globals.current_run().world
	var before := float(world.time_by_region.get(region.region_id, 0.0))
	region._process(1.0)
	assert_float(float(world.time_by_region.get(region.region_id, 0.0))).is_equal(before)  # no time counted while frozen
	region.set_active(true)
	assert_int(region.enemies_root.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_int(region.encounter.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
