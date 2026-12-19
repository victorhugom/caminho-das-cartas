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
	assert_array(stage.regions.keys()).contains_exactly_in_any_order(WorldMap.REGIONS.keys())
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


# ---------- fase 3: the whole Void ----------


func test_the_whole_void_builds_and_every_bridge_walks_to_the_other_island() -> void:
	var started := Time.get_ticks_msec()
	var stage := _stage()
	print("[open-world] build of %d islands: %d ms" % [stage.regions.size(), Time.get_ticks_msec() - started])
	assert_int(stage.regions.size()).is_equal(WorldMap.REGIONS.size())
	for bridge_id: String in WorldMap.BRIDGES:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		for pair: Array in [[info["a"], info["b"]], [info["b"], info["a"]]]:
			var target := (stage.regions[pair[1]] as Region).island_rect().get_center()
			stage.player.global_position = target
			stage._process(0.016)
			assert_str(stage.current).is_equal(pair[1])
			assert_bool((stage.regions[pair[1]] as Region).active).is_true()


func test_far_islands_are_frozen_and_the_neighbours_stay_alive() -> void:
	var stage := _stage()
	var four := stage.regions["04_travessia"] as Region
	stage.player.global_position = four.island_rect().get_center()
	stage._process(0.016)
	var alive: Array[String] = []
	for id: String in stage.regions:
		if (stage.regions[id] as Region).active:
			alive.append(id)
	# 04 plus what its bridges reach (03, 05, d, s); 01, 02, 06 and x sleep
	assert_array(alive).contains_exactly_in_any_order(["04_travessia", "03_descoberta", "05_corrupcao", "d_desafio", "s_santuario"])
	assert_int((stage.regions["01_despertar"] as Region).enemies_root.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)


func test_enemies_can_walk_from_one_island_to_the_next_across_the_bridge() -> void:
	# its own World2D = its own navigation map: meshes left behind by other suites (orphans at the same coordinates) cannot interfere
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	NavigationServer2D.map_set_active(viewport.world_2d.navigation_map, true)
	_root.add_child(viewport)
	_extra.append(viewport)
	Globals.start_new_run()
	var stage := (load(WorldStage.SCENE) as PackedScene).instantiate() as WorldStage
	viewport.add_child(stage)
	for i in 6:  # the regions register their meshes with deferred calls, and the map syncs on physics frames
		await get_tree().process_frame
		await get_tree().physics_frame
	var map := stage.get_viewport().world_2d.navigation_map
	NavigationServer2D.map_force_update(map)
	for bridge_id: String in WorldMap.BRIDGES:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		var a := stage.regions[info["a"]] as Region
		var b := stage.regions[info["b"]] as Region
		var from := NavigationServer2D.map_get_closest_point(map, _inside_end(a, bridge_id))  # on the island's own mesh
		var to := NavigationServer2D.map_get_closest_point(map, _inside_end(b, bridge_id))
		var path := NavigationServer2D.map_get_path(map, from, to, true)
		assert_bool(path.size() > 1 and path[path.size() - 1].distance_to(to) < 40.0) \
			.override_failure_message("no walkable path %s -> %s over bridge %s" % [info["a"], info["b"], bridge_id]).is_true()


## Two tiles inside an island, at the foot of the given bridge: where an enemy of that island stands when it reaches the bridge.
func _inside_end(region: Region, bridge_id: String) -> Vector2:
	var bridge := region.bridges[bridge_id] as RegionBridge
	return (Vector2(bridge.head_tile - bridge.direction * 2) + Vector2(0.5, 0.5)) * RegionBridge.TILE


func test_the_gate_of_a_bridge_is_a_physical_wall_until_the_obligatory_card_is_taken() -> void:
	var stage := _stage()
	var bridge := (stage.regions["01_despertar"] as Region).bridges["01_02"] as RegionBridge
	assert_bool(bridge.locked).is_true()  # a new profile has no mana card yet: the main exit of 01 is closed
	assert_int(bridge.gate.collision_layer).is_equal(8)  # the "wall" layer: blocks player, enemies and shots like a wall
	# the boss gate of 05 has its own physical gate too (the keys decide whether it is closed)
	assert_object((stage.regions["05_corrupcao"] as Region).bridges.get("05_06")).is_not_null()


func test_coming_back_from_a_dungeon_puts_the_player_in_front_of_its_entrance() -> void:
	Globals.start_new_run()
	var probe := (load(WorldMap.REGIONS["04_travessia"]["scene"]) as PackedScene).instantiate() as Region
	_root.add_child(probe)
	_extra.append(probe)
	var entrance_name := str(probe.entrances[0].name)
	var expected := probe.entrances[0].return_point()
	probe.queue_free()
	_extra.erase(probe)
	await get_tree().process_frame
	Globals.start_new_run()
	var world := Globals.current_run().world
	world.current_region = "04_travessia"
	world.arrival = "entrance:%s" % entrance_name
	var stage := (load(WorldStage.SCENE) as PackedScene).instantiate() as WorldStage
	_root.add_child(stage)
	_extra.append(stage)
	assert_str(stage.current).is_equal("04_travessia")
	assert_vector(stage.player.global_position).is_equal_approx(expected, Vector2(1.0, 1.0))


func _with_mana_cards(count: int) -> void:
	var profile := PlayerProfile.create_new()
	for i in count:
		var id: StringName = UpgradeCatalog.DEMO_MANA[i]
		profile.find_single_use(id, "test:%s" % id)
		profile.consume(id)
	Globals.profile = profile


## The whole main route on foot inside ONE scene: with the obligatory cards and the five keys every main gate is open, and
## walking 01 -> 06 hands the player from island to island with the run state following (no scene is ever swapped).
func test_the_main_route_can_be_walked_from_01_to_06_in_one_scene() -> void:
	_with_mana_cards(4)
	var stage := _stage()
	var scene := get_tree().current_scene
	var inventory := stage.player.get_node("Inventory") as Inventory
	for i in Region.BOSS_GATE_KEYS:
		var key := InventoryItem.new()
		key.item_type = Enums.ITEM_TYPE.Key_Gold
		key.display_name = "Chave"
		key.item_id = "TEST_KEY_%d" % i
		inventory.add_item(key)
	for id: String in stage.regions:
		(stage.regions[id] as Region)._apply_locks()
	var visited: Array[String] = []
	for id: String in WorldMap.MAIN:
		var region := stage.regions[id] as Region
		var next := WorldMap.next_main(id)
		if next != "":
			var gate := region.bridges[WorldMap.BRIDGES.keys().filter(func(b: String) -> bool: return WorldMap.BRIDGES[b]["a"] == id and WorldMap.BRIDGES[b]["b"] == next)[0]] as RegionBridge
			assert_bool(gate.locked).override_failure_message("gate of %s should be open" % id).is_false()
		stage.player.global_position = region.island_rect().get_center()
		stage._process(0.016)
		visited.append(stage.current)
		assert_str(Globals.current_run().world.current_region).is_equal(id)
	assert_array(visited).is_equal(WorldMap.MAIN)
	assert_object(get_tree().current_scene).is_same(scene)


## Playtest: crossing a bridge dropped the held movement, because handing the Player to the next island (reparent) runs the
## children's `_exit_tree` (the touch controls release the stick). The stage marks that hand-over so those cleanups skip it.
func test_handing_the_player_to_the_next_island_is_marked_so_input_is_not_dropped() -> void:
	var stage := _stage()
	var seen: Array[bool] = []
	var probe := Node.new()
	stage.player.add_child(probe)
	probe.tree_exiting.connect(func() -> void: seen.append(Player.reparenting))
	stage.player.global_position = (stage.regions["02_primeiro_contato"] as Region).island_rect().get_center()
	stage._process(0.016)
	assert_str(stage.current).is_equal("02_primeiro_contato")
	assert_array(seen).is_equal([true])  # it did leave the tree for the hand-over, and the flag was up
	assert_bool(Player.reparenting).is_false()  # and it is down again afterwards (a real exit is never mistaken for one)


## Playtest RC13.1: the neighbour's population must not exist (or run) before the player arrives there, and it starts with
## only the first wave, never the whole standing share at once.
func test_a_neighbour_island_does_not_populate_until_the_player_arrives() -> void:
	var stage := _stage()
	var one := stage.regions["01_despertar"] as Region
	var two := stage.regions["02_primeiro_contato"] as Region
	assert_int(two.encounter.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(two.encounter.state).is_equal(WorldState.Encounter.READY)
	assert_bool(two.active).is_true()  # alive (so the crossing has no hitch) but it creates nobody
	stage.player.global_position = two.island_rect().get_center()
	stage._process(0.016)
	assert_str(stage.current).is_equal("02_primeiro_contato")
	assert_int(two.encounter.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_int(two.encounter.state).is_equal(WorldState.Encounter.ACTIVE)
	assert_int(one.encounter.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)  # island 01 stops spawning once left
	assert_int(two.encounter.standing_cap).is_equal(two.encounter.definition.first_wave)


## Enemies that follow the player over a bridge are on no island's arena: they must NOT be sent back to a spawn point.
func test_an_enemy_on_the_bridge_is_not_teleported_home() -> void:
	var stage := _stage()
	var one := stage.regions["01_despertar"] as Region
	var two := stage.regions["02_primeiro_contato"] as Region
	var bridge_point := (one.island_rect().get_center() + two.island_rect().get_center()) * 0.5  # in the gap between them
	assert_bool(one.encounter.arena_rect.has_point(bridge_point)).is_true()
	assert_bool(one.island_rect().has_point(bridge_point)).is_false()  # the island alone would have sent it back
