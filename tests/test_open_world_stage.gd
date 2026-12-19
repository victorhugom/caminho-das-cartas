extends GdUnitTestSuite
## Open-world fase 2 (prototype 01 + 02): atmosphere by position, island activation, and the stage walking across a bridge
## with no scene change.

var _saved_profile: PlayerProfile
var _extra: Array[Node] = []
var _root: Node2D
var _previous_scene: Node


func before_test() -> void:
	_saved_profile = Globals.profile
	Globals.profile = PlayerProfile.create_new()
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root  # the Player reads the current scene when it enters the tree
	Globals.player = null


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null
	Globals.profile = _saved_profile


# ---------- AtmosphereField (pure) ----------

const RECTS := {"A": Rect2(0, 0, 100, 100), "B": Rect2(300, 0, 100, 100)}


func test_atmosphere_on_an_island_is_that_islands_profile() -> void:
	var s := AtmosphereField.sample(Vector2(50, 50), RECTS)
	assert_str(s["a"]).is_equal("A")
	assert_str(s["b"]).is_equal("A")
	assert_float(s["t"]).is_equal(0.0)
	assert_str(AtmosphereField.sample(Vector2(350, 50), RECTS)["a"]).is_equal("B")


func test_atmosphere_on_the_bridge_goes_monotonically_from_a_to_b() -> void:
	var last := -1.0
	for x in range(110, 300, 10):
		var s := AtmosphereField.sample(Vector2(x, 50), RECTS)
		assert_str(s["a"]).is_equal("A")
		assert_str(s["b"]).is_equal("B")
		assert_bool(s["t"] >= last).is_true()
		last = s["t"]
	assert_float(AtmosphereField.sample(Vector2(200, 50), RECTS)["t"]).is_equal_approx(0.5, 0.001)  # half way = half blend
	assert_float(AtmosphereField.sample(Vector2(101, 50), RECTS)["t"]).is_less(0.01)  # at A's edge the blend is still A
	assert_float(AtmosphereField.sample(Vector2(299, 50), RECTS)["t"]).is_greater(0.99)  # at B's edge it is already B


func test_atmosphere_pair_does_not_flip_with_the_nearest_island() -> void:
	# crossing the middle: the pair stays (A, B); only t moves (no jump of colour)
	var before := AtmosphereField.sample(Vector2(199, 50), RECTS)
	var after := AtmosphereField.sample(Vector2(201, 50), RECTS)
	assert_str(before["a"] + before["b"]).is_equal(after["a"] + after["b"])
	assert_float(absf(after["t"] - before["t"])).is_less(0.05)


# ---------- IslandActivator (pure) ----------


func test_active_set_is_the_current_island_and_its_bridge_neighbours() -> void:
	var graph := {"1": ["2"], "2": ["1", "3"], "3": ["2"]}
	var neighbours := func(id: String) -> Array: return graph[id]
	assert_array(IslandActivator.active_set("1", neighbours)).contains_exactly_in_any_order(["1", "2"])
	assert_array(IslandActivator.active_set("2", neighbours)).contains_exactly_in_any_order(["1", "2", "3"])
	assert_array(IslandActivator.active_set("", neighbours)).is_empty()


func test_owner_changes_only_when_clearly_closer_to_another_island() -> void:
	# just past the middle but within the margin: stays A; clearly nearer B: B
	assert_str(IslandActivator.owner_of(Vector2(205, 50), "A", RECTS, 24.0)).is_equal("A")
	assert_str(IslandActivator.owner_of(Vector2(260, 50), "A", RECTS, 24.0)).is_equal("B")
	assert_str(IslandActivator.owner_of(Vector2(50, 50), "", RECTS)).is_equal("A")


# ---------- the stage ----------


func _stage() -> WorldStage:
	Globals.start_new_run()
	var stage := (load(WorldStage.SCENE) as PackedScene).instantiate() as WorldStage
	_root.add_child(stage)
	_extra.append(stage)
	return stage


func test_stage_builds_both_islands_with_their_own_palette_and_one_player() -> void:
	var stage := _stage()
	assert_array(stage.regions.keys()).contains_exactly_in_any_order(WorldStage.ISLANDS)
	assert_str(stage.current).is_equal("01_despertar")
	assert_object(stage.player.get_parent()).is_same(stage.regions["01_despertar"])
	var ts1 := (stage.regions["01_despertar"] as Region).ground.tile_set
	var ts2 := (stage.regions["02_primeiro_contato"] as Region).ground.tile_set
	assert_bool(ts1 != ts2).is_true()  # one TileSet copy per island (the recolor swaps textures of the resource)
	assert_bool(ts1 != Region.TILESET).is_true()  # the shared original stays untouched
	var tex1 := (ts1.get_source(ts1.get_source_id(0)) as TileSetAtlasSource).texture
	var tex2 := (ts2.get_source(ts2.get_source_id(0)) as TileSetAtlasSource).texture
	assert_bool(tex1.resource_path != tex2.resource_path).is_true()


func test_walking_across_the_bridge_changes_island_without_changing_scene() -> void:
	var stage := _stage()
	var scene_before := get_tree().current_scene
	var far := (stage.regions["02_primeiro_contato"] as Region).island_rect().get_center()
	stage.player.global_position = far
	stage._process(0.016)
	assert_str(stage.current).is_equal("02_primeiro_contato")
	assert_str(Globals.current_run().world.current_region).is_equal("02_primeiro_contato")
	assert_object(stage.player.get_parent()).is_same(stage.regions["02_primeiro_contato"])
	assert_bool(is_instance_valid(stage.player) and stage.player.is_inside_tree()).is_true()
	assert_object(get_tree().current_scene).is_same(scene_before)  # nothing swapped the scene


func test_the_seam_of_an_embedded_bridge_does_not_change_scene() -> void:
	var stage := _stage()
	for region: Region in stage.regions.values():
		for bridge: RegionBridge in region.bridges.values():
			assert_bool(bridge.seam_crosses).is_false()
	var standalone := (load(WorldMap.REGIONS["01_despertar"]["scene"]) as PackedScene).instantiate() as Region
	_root.add_child(standalone)
	_extra.append(standalone)
	for bridge: RegionBridge in standalone.bridges.values():
		assert_bool(bridge.seam_crosses).is_true()  # the standalone region still crosses by scene


func test_atmosphere_is_driven_by_the_players_position() -> void:
	var stage := _stage()
	assert_object(stage.environment).is_not_null()
	var a := stage._profiles["01_despertar"] as EnvironmentProfile
	var b := stage._profiles["02_primeiro_contato"] as EnvironmentProfile
	var r1 := (stage.regions["01_despertar"] as Region).island_rect()
	var r2 := (stage.regions["02_primeiro_contato"] as Region).island_rect()
	stage.player.global_position = r1.get_center()
	stage._process(0.016)
	assert_float(stage.environment.live.fog_strength).is_equal_approx(a.fog_strength, 0.0001)
	stage.player.global_position = r2.get_center()
	stage._process(0.016)
	assert_float(stage.environment.live.fog_strength).is_equal_approx(b.fog_strength, 0.0001)


func test_both_islands_are_alive_while_they_are_neighbours() -> void:
	var stage := _stage()
	assert_bool((stage.regions["01_despertar"] as Region).active).is_true()
	assert_bool((stage.regions["02_primeiro_contato"] as Region).active).is_true()  # across the bridge: already running
