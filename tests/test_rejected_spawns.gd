extends GdUnitTestSuite
## RC11.2: tres pontos de spawn passaram a ser rejeitados pelo controlador depois que a malha ganhou margem de 14 px
## (01 (1200,2032), 04 (1136,1456), 06 (1808,400); ver docs/demo-1.0/playtest-fixes-rc11/navegacao-evidencia.md). Um ponto
## rejeitado nunca reserva vaga: nada fica "pendente" nem "vivo" sem existir, o encontro usa outro ponto valido, termina e
## libera. Regioes reais; passos manuais do controlador (deterministico).

const CASES := [
	{"region": "01_despertar", "def": &"r01_despertar", "point": Vector2(1200, 2032)},
	{"region": "04_travessia", "def": &"r04_travessia", "point": Vector2(1136, 1456)},
	{"region": "06_encontro", "def": &"r06_prova", "point": Vector2(1808, 400)},
]

var _previous_scene: Node
var _root: Node2D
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


func _region(id: String) -> Region:
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	for i in 12:  # the navigation map syncs
		await get_tree().physics_frame
	return region


func _controller_for(region: Region, def_id: StringName) -> EncounterController:
	if region.encounter != null:
		return region.encounter
	var controller := EncounterController.new()  # region 06: the same construction BossEncounter.start_trial uses
	region.add_child(controller)
	assert_bool(controller.setup(EncounterCatalog.get_def(def_id), region.world, region.spawn_positions, Globals.player, region.enemies_root)).is_true()
	controller.arena_rect = region.arena_rect
	controller.activate()
	return controller


func _kill(enemy: Node) -> void:
	enemy.set(&"is_dying", true)
	enemy.get_parent().remove_child(enemy)
	enemy.queue_free()


func test_the_three_points_are_in_the_pool_but_rejected_and_never_reserve_a_slot() -> void:
	for c: Dictionary in CASES:
		var region := await _region(c["region"])
		var point: Vector2 = c["point"]
		assert_bool(region.spawn_positions.has(point)).is_true()
		var probe := EncounterController.new()
		region.add_child(probe)
		var only: Array[Vector2] = [point]
		assert_bool(probe.setup(EncounterCatalog.get_def(c["def"]), region.world, only, Globals.player, region.enemies_root)).is_true()
		assert_bool(probe._is_clear(point)).is_false()  # rejected: not in a wall, but too far from the (eroded) mesh
		assert_vector(probe._pick_spawn_point()).is_equal(Vector2.INF)
		assert_bool(probe._reserve_one()).is_false()
		# nothing was spent: no pending, no alive, the whole budget is still there
		assert_int(probe.plan.pending).is_equal(0)
		assert_int(probe.plan.alive).is_equal(0)
		assert_int(probe.plan.spawned).is_equal(0)
		assert_int(probe.plan.left_to_reserve()).is_equal(probe.plan.total())
		assert_int(probe._reservations.size()).is_equal(0)
		probe.queue_free()


func test_each_encounter_still_spawns_from_valid_points_finishes_and_releases_with_the_real_pool() -> void:
	for c: Dictionary in CASES:
		var region := await _region(c["region"])
		var controller := _controller_for(region, c["def"])
		var spawned_at: Array[Vector2] = []
		controller.enemy_spawned.connect(func(e: Node, _id: String) -> void: spawned_at.append((e as Node2D).global_position))
		var guard := 0
		while not controller.is_cleared() and guard < 600:
			for i in 5:
				controller._physics_process(0.1)
			# the books must always add up: nobody counted alive/pending without existing
			assert_int(controller.plan.alive).is_equal(controller.enemies.size())
			assert_int(controller.plan.pending).is_equal(controller._reservations.size())
			assert_int(controller.plan.spawned).is_less_equal(controller.plan.total())
			for enemy in controller.enemies.duplicate():
				_kill(enemy)
			await get_tree().process_frame  # lets queue_free / tree_exiting settle
			guard += 1
		assert_bool(controller.is_cleared()).is_true()
		assert_int(controller.plan.alive).is_equal(0)
		assert_int(controller.plan.pending).is_equal(0)
		assert_int(controller.plan.killed).is_equal(controller.plan.total())
		assert_int(controller._reservations.size()).is_equal(0)
		assert_bool(spawned_at.is_empty()).is_false()
		for p in spawned_at:
			assert_float(p.distance_to(c["point"])).is_greater(8.0)  # nobody was born on a rejected point
		if c["region"] != "06_encontro":  # the exits of the route are not locked by a cleared encounter
			for bridge_id: String in region.bridges:
				var info: Dictionary = WorldMap.BRIDGES[bridge_id]
				var waits_for_card: bool = bool(info["main"]) and region._mandatory_pending()  # RC12: the route card
				if info["a"] == c["region"] and bridge_id != Region.BOSS_GATE_BRIDGE and not waits_for_card:
					assert_bool((region.bridges[bridge_id] as RegionBridge).locked).is_false()
