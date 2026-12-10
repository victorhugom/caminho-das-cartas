extends GdUnitTestSuite
## Sprint 09E: pontes fisicas entre regioes (substituem os portais internos): geometria, continuidade na costura,
## portao fisico, travas por encontro e ausencia de atalho.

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


func _region(id: String, arrival := "") -> Region:
	Globals.start_new_run()
	Globals.current_run().world.arrival = arrival
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	return region


func test_the_bridge_table_keeps_the_topology_of_the_six_regions_and_branches() -> void:
	assert_array(Array(WorldMap.problems())).is_empty()
	var edges: Array[String] = []
	for bridge_id: String in WorldMap.BRIDGES:
		edges.append(bridge_id)
	assert_array(edges).contains_exactly_in_any_order(
		["01_02", "02_03", "03_04", "04_05", "05_06", "04_d", "04_s", "d_x"]
	)
	# X so se liga ao desafio; D e S saem da 04; a 06 so tem a ponte vinda da 05
	assert_array(WorldMap.bridges_of("x_segredo")).contains_exactly(["d_x"])
	assert_array(WorldMap.bridges_of("06_encontro")).contains_exactly(["05_06"])
	assert_str(WorldMap.across("04_d", "04_travessia")).is_equal("d_desafio")
	assert_str(WorldMap.across("04_d", "d_desafio")).is_equal("04_travessia")
	assert_str(WorldMap.across("04_d", "05_corrupcao")).is_empty()


func test_without_the_main_bridges_the_last_region_is_unreachable() -> void:
	for cut: String in WorldMap.BRIDGES:
		if not bool(WorldMap.BRIDGES[cut]["main"]):
			continue
		var seen := {"01_despertar": true}
		var queue: Array[String] = ["01_despertar"]
		while not queue.is_empty():
			var at: String = queue.pop_back()
			for bridge_id in WorldMap.bridges_of(at):
				var next := WorldMap.across(bridge_id, at)
				if bridge_id != cut and not seen.has(next):
					seen[next] = true
					queue.append(next)
		assert_bool(seen.has("06_encontro")).is_false()  # nao existe volta que contorne uma ponte obrigatoria


func test_the_two_ends_of_each_bridge_face_opposite_directions_and_share_the_seam_distance() -> void:
	var dirs := {}
	for id: String in WorldMap.REGIONS:
		var region := _region(id)
		for bridge_id: String in region.bridges:
			var bridge: RegionBridge = region.bridges[bridge_id]
			if not dirs.has(bridge_id):
				dirs[bridge_id] = []
			dirs[bridge_id].append(bridge.direction)
			# a costura fica a SEAM_TILES (+0,5) da cabeceira: igual nos dois lados
			var from_head := bridge.axis_point(0.0).distance_to(bridge.seam_position())
			assert_float(from_head).is_equal((RegionBridge.SEAM_TILES + 0.5) * RegionBridge.TILE)
		region.free()
		_extra.clear()
		Globals.player = null  # o Player morreu com a regiao
	for bridge_id: String in WorldMap.BRIDGES:
		assert_int(dirs[bridge_id].size()).is_equal(2)
		assert_vector(Vector2(dirs[bridge_id][0])).is_equal(-Vector2(dirs[bridge_id][1]))  # reta: sem curva na costura


func test_a_bridge_never_touches_the_island_floor_except_at_its_head_nor_another_bridge() -> void:
	for id: String in WorldMap.REGIONS:
		var region := _region(id)
		var taken := {}
		for cell in region.layout.floor_cells():
			for dy in region.layout.scale:
				for dx in region.layout.scale:
					taken[cell * region.layout.scale + Vector2i(dx, dy)] = "ilha"
		for bridge_id: String in region.bridges:
			var bridge: RegionBridge = region.bridges[bridge_id]
			for tile in RegionBridge.floor_tiles(bridge.direction, bridge.head_tile):
				assert_bool(taken.has(tile)).is_false()
				taken[tile] = bridge_id
			# a terceira fileira da cabecera tem chao de ilha atras dela (sem degrau solto no Vazio)
			var side := Vector2i(-bridge.direction.y, bridge.direction.x)
			for across in range(-1, 2):
				assert_bool(taken.get(bridge.head_tile - bridge.direction + side * across, "") == "ilha").is_true()
		region.free()
		_extra.clear()
		Globals.player = null  # o Player morreu com a regiao


func test_arriving_by_a_bridge_puts_the_player_on_the_same_bridge_just_before_its_seam() -> void:
	var region := _region("03_descoberta", "bridge:02_03")
	var bridge: RegionBridge = region.bridges["02_03"]
	assert_vector(region.player.global_position).is_equal_approx(bridge.arrival_position(), Vector2(0.5, 0.5))
	assert_float(region.player.global_position.distance_to(bridge.seam_position())).is_equal(2.0 * RegionBridge.TILE)
	assert_bool(bridge.can_cross()).is_false()  # nao volta sozinho para a regiao de onde veio
	bridge.arm_seam = true
	bridge._grace = 0.0
	assert_bool(bridge.can_cross()).is_true()


func test_the_main_bridge_is_gated_by_a_physical_wall_until_the_encounter_is_cleared() -> void:
	var region := _region("01_despertar")
	var bridge: RegionBridge = region.bridges["01_02"]
	assert_bool(bridge.locked).is_true()
	assert_bool(bridge.can_cross()).is_false()
	assert_int(bridge.gate.collision_layer).is_equal(8)
	assert_bool(bridge._gate_visual.visible).is_true()
	region.encounter.world.set_state(&"r01_despertar", WorldState.Encounter.CLEARED)
	region.encounter.state = WorldState.Encounter.CLEARED
	region._apply_locks()
	assert_bool(bridge.locked).is_false()
	assert_bool(bridge._gate_visual.visible).is_false()


func test_the_way_back_and_the_branches_only_close_during_combat() -> void:
	var region := _region("04_travessia")
	for bridge_id: String in ["03_04", "04_d", "04_s"]:
		assert_bool((region.bridges[bridge_id] as RegionBridge).locked).is_false()  # READY: livres
	assert_bool((region.bridges["04_05"] as RegionBridge).locked).is_true()  # a da rota so abre limpa
	region.encounter.state = WorldState.Encounter.ACTIVE
	region._apply_locks()
	for bridge_id: String in ["03_04", "04_d", "04_s", "04_05"]:
		assert_bool((region.bridges[bridge_id] as RegionBridge).locked).is_true()  # nao se foge nem se pula em combate
	region.encounter.state = WorldState.Encounter.CLEARED
	region._apply_locks()
	for bridge_id: String in ["03_04", "04_d", "04_s", "04_05"]:
		assert_bool((region.bridges[bridge_id] as RegionBridge).locked).is_false()


func test_the_bridge_floor_is_walkable_ground_and_the_navigation_covers_it() -> void:
	var region := _region("02_primeiro_contato")
	var bridge: RegionBridge = region.bridges["02_03"]
	for tiles in [1.0, 5.0, 9.0]:
		var cell := region.ground.local_to_map(region.ground.to_local(bridge.axis_point(tiles)))
		assert_bool(region.ground.get_cell_source_id(cell) != -1).is_true()
	assert_bool(bridge.get_node("Span0") is Sprite2D).is_true()
	assert_int(bridge.get_children().filter(func(n: Node) -> bool: return n is Sprite2D).size()).is_equal(5)
