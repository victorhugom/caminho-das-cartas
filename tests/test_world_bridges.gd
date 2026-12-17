extends GdUnitTestSuite
## Sprint 09E: pontes fisicas entre regioes (substituem os portais internos): geometria, continuidade na costura,
## portao fisico, travas por encontro e ausencia de atalho.

var _root: Node2D
var _previous_scene: Node
var _extra: Array[Node] = []


var _saved_profile: PlayerProfile


func before_test() -> void:
	_saved_profile = Globals.profile
	Globals.profile = PlayerProfile.create_new()  # RC12: the exits depend on the obligatory cards the profile holds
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
	Globals.profile = _saved_profile


## RC12: the profile of the player acquired the first `count` demo mana cards (the obligatory route cards of the regions)
func _with_mana_cards(count: int) -> void:
	var profile := PlayerProfile.create_new()
	for i in count:
		var id: StringName = UpgradeCatalog.DEMO_MANA[i]
		profile.find_single_use(id, "test:%s" % id)
		profile.consume(id)
	Globals.profile = profile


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


func test_the_two_ends_of_each_bridge_draw_the_same_path_and_share_one_global_seam() -> void:
	var seams := {}
	for id: String in WorldMap.REGIONS:
		var region := _region(id)
		for bridge_id: String in region.bridges:
			var bridge: RegionBridge = region.bridges[bridge_id]
			if not seams.has(bridge_id):
				seams[bridge_id] = []
			seams[bridge_id].append(bridge.seam_position())
			# a costura esta num trecho RETO: nenhuma esquina a menos de 2 tiles dela (troca de cena sem curva)
			var straight := false
			for t in [-2.0, 2.0]:
				straight = straight or bridge.direction_at(bridge.seam_arc + t) != bridge.direction_at(bridge.seam_arc)
			assert_bool(straight).is_false()
		region.free()
		_extra.clear()
		Globals.player = null  # o Player morreu com a regiao
	for bridge_id: String in WorldMap.BRIDGES:
		assert_int(seams[bridge_id].size()).is_equal(2)
		assert_vector(seams[bridge_id][0]).is_equal_approx(seams[bridge_id][1], Vector2(0.01, 0.01))  # o MESMO ponto global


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
			for tile in RegionBridge.tiles_of_path(bridge.path):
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


func test_route_bridges_are_open_from_the_start_and_fighting_never_closes_them() -> void:
	# RC2 (semi-open world): no bridge waits for an encounter to be cleared, and a fight in progress closes nothing.
	# RC12: the only other rule is the obligatory capacity card of the region (tested below): a profile that has all four
	_with_mana_cards(4)
	var region := _region("01_despertar")
	var bridge: RegionBridge = region.bridges["01_02"]
	assert_bool(region.encounter.definition.ambient).is_true()
	assert_bool(bridge.locked).is_false()
	assert_bool(bridge._gate_visual.visible).is_false()
	region.encounter.state = WorldState.Encounter.ACTIVE
	region._apply_locks()
	assert_bool(bridge.locked).is_false()
	var way := _region("04_travessia")
	for bridge_id: String in ["03_04", "04_d", "04_s", "04_05"]:
		assert_bool((way.bridges[bridge_id] as RegionBridge).locked).is_false()


## RC12: the main exit of a region with an obligatory mana card stays closed until that card is acquired
func test_the_main_exit_waits_for_the_obligatory_mana_card_of_the_region() -> void:
	var expected := {
		"01_despertar": ["01_02", 1],
		"03_descoberta": ["03_04", 2],
		"04_travessia": ["04_05", 3],
		"05_corrupcao": ["05_06", 4],
	}
	for region_id: String in expected:
		var bridge_id: String = expected[region_id][0]
		var needed: int = expected[region_id][1]
		_with_mana_cards(needed - 1)
		var closed := _region(region_id)
		assert_bool((closed.bridges[bridge_id] as RegionBridge).locked).is_true()
		assert_str((closed.bridges[bridge_id] as RegionBridge).lock_hint).is_not_empty()
		_with_mana_cards(needed)
		var open := _region(region_id)
		if bridge_id != Region.BOSS_GATE_BRIDGE:  # the boss gate also wants its keys
			assert_bool((open.bridges[bridge_id] as RegionBridge).locked).is_false()
		else:
			assert_bool(open._mandatory_pending()).is_false()


func test_the_way_to_the_boss_is_the_only_gate_and_opens_with_the_five_keys() -> void:
	_with_mana_cards(4)
	var region := _region("05_corrupcao")
	var gate: RegionBridge = region.bridges["05_06"]
	assert_int(region.gold_keys()).is_equal(0)
	assert_bool(gate.locked).is_true()
	assert_int(gate.gate.collision_layer).is_equal(8)
	var inventory := region.player.get_node("Inventory") as Inventory
	for i in Region.BOSS_GATE_KEYS:
		var key := InventoryItem.new()
		key.item_type = Enums.ITEM_TYPE.Key_Gold
		key.display_name = "Chave"
		key.item_id = "TEST_KEY_%d" % i
		inventory.add_item(key)
	region._apply_locks()
	assert_int(region.gold_keys()).is_equal(Region.BOSS_GATE_KEYS)
	assert_bool(gate.locked).is_false()


func test_the_bridge_is_suspended_no_terrain_under_it_and_it_draws_atlas_modules() -> void:
	var region := _region("02_primeiro_contato")
	var bridge: RegionBridge = region.bridges["02_03"]
	for tile in RegionBridge.tiles_of_path(bridge.path):
		assert_int(region.ground.get_cell_source_id(tile)).is_equal(-1)  # o Vazio aparece sob o tablado
	var sprites := bridge.get_children().filter(func(n: Node) -> bool: return n is Sprite2D)
	assert_bool(sprites.is_empty()).is_false()
	for sprite: Sprite2D in sprites:
		assert_object(sprite.texture).is_same(BridgeAtlas.TEXTURE)
