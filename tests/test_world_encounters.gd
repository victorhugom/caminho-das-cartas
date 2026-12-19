# gdlint: disable=max-public-methods
extends GdUnitTestSuite
## Sprint 09C: encontros finitos, plantas, rota, portais e estado por run.

const DEFS: Array[String] = [
	"r01_despertar",
	"r02_primeiro_contato",
	"r03_descoberta",
	"r04_travessia",
	"r05_corrupcao",
	"rd_desafio",
]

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
			node.free()  # regioes (com o Player dentro) saem ANTES de a cena atual ser restaurada
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null
	Globals.profile = _saved_profile


func _def(budget: Dictionary, max_alive := 2, extra := {}) -> EncounterDefinition:
	var def := EncounterDefinition.new()
	def.id = &"t_enc"
	def.budget = budget
	def.max_alive = max_alive
	def.first_wave = 1
	for key: String in extra:
		if key == "intro_order":
			var typed: Array[String] = []
			typed.assign(extra[key])
			def.intro_order = typed
		else:
			def.set(key, extra[key])
	return def


# ---------- definicoes ----------


func test_every_shipped_encounter_is_valid_and_the_totals_match_the_distribution() -> void:
	var totals := {}
	for id: String in DEFS:
		var def := EncounterCatalog.get_def(StringName(id))
		assert_object(def).is_not_null()
		assert_array(Array(def.problems())).is_empty()
		totals[id] = def.total()
	assert_int(totals["r01_despertar"]).is_equal(3)
	assert_int(totals["r02_primeiro_contato"]).is_equal(8)
	assert_int(totals["r03_descoberta"]).is_equal(15)
	assert_int(totals["r04_travessia"]).is_equal(25)
	assert_int(totals["r05_corrupcao"]).is_equal(40)
	assert_int(totals["rd_desafio"]).is_equal(6)
	(
		assert_int(
			(
				totals["r01_despertar"]
				+ totals["r02_primeiro_contato"]
				+ totals["r03_descoberta"]
				+ totals["r04_travessia"]
				+ totals["r05_corrupcao"]
			)
		)
		. is_equal(91)
	)


func test_the_simultaneous_limits_are_1_3_5_8_12() -> void:
	var limits := [1, 3, 5, 8, 12]
	for i in limits.size():
		assert_int(EncounterCatalog.get_def(StringName(DEFS[i])).max_alive).is_equal(limits[i])


func test_the_distribution_per_variant_matches_the_registered_table() -> void:
	var table := {
		"r01_despertar": {"melee_t1": 3},
		"r02_primeiro_contato": {"melee_t1": 6, "eye_t1": 2},
		"r03_descoberta": {"melee_t1": 9, "melee_t2": 1, "eye_t1": 4, "eye_t2": 1},
		"r04_travessia": {"melee_t1": 8, "melee_t2": 6, "eye_t1": 5, "eye_t2": 4, "xama_t1": 2},
		"r05_corrupcao":
		{"melee_t1": 8, "melee_t2": 10, "melee_t3": 4, "eye_t1": 4, "eye_t2": 6, "eye_t3": 4, "xama_t1": 4},
	}
	for id: String in table:
		var def := EncounterCatalog.get_def(StringName(id))
		for enemy: String in table[id]:
			assert_int(def.count_of(enemy)).is_equal(table[id][enemy])
		assert_int(def.budget.size()).is_equal((table[id] as Dictionary).size())


func test_an_invalid_definition_is_reported() -> void:
	var def := _def({"nao_existe": 3}, 9)
	assert_array(Array(def.problems())).is_not_empty()
	assert_array(Array(_def({}).problems())).is_not_empty()
	assert_array(Array(_def({"melee_t1": 2}, 1, {"first_wave": 3}).problems())).is_not_empty()


# ---------- plano puro ----------


func test_the_plan_never_exceeds_the_budget_nor_the_simultaneous_limit() -> void:
	var plan := EncounterPlan.new(_def({"melee_t1": 5, "eye_t1": 3}, 3))
	var reserved := 0
	var peak := 0
	while not plan.is_complete():
		var id := plan.reserve()
		if id != "":
			plan.confirm(id)
			reserved += 1
		peak = maxi(peak, plan.alive)
		if id == "":
			var first := plan.alive_by_id.keys().filter(func(k: Variant) -> bool: return int(plan.alive_by_id[k]) > 0)
			plan.remove(String(first[0]), true)
	assert_int(reserved).is_equal(8)
	assert_int(plan.spawned).is_equal(8)
	assert_int(peak).is_less_equal(3)
	assert_int(plan.killed).is_equal(8)
	assert_int(plan.reserve().length()).is_equal(0)  # esgotado: nada mais, nunca


func test_completion_needs_budget_spent_nobody_alive_and_nothing_pending() -> void:
	var plan := EncounterPlan.new(_def({"melee_t1": 2}, 2))
	assert_bool(plan.is_complete()).is_false()
	var a := plan.reserve()
	assert_bool(plan.is_complete()).is_false()  # pendente
	var b := plan.reserve()
	plan.confirm(a)
	plan.confirm(b)
	assert_bool(plan.budget_spent()).is_true()
	assert_bool(plan.is_complete()).is_false()  # vivos
	plan.remove(a, true)
	assert_bool(plan.is_complete()).is_false()
	plan.remove(b, true)
	assert_bool(plan.is_complete()).is_true()


func test_the_introduction_order_and_the_late_xama_rule() -> void:
	var def := _def(
		{"melee_t1": 4, "eye_t1": 2, "xama_t1": 2},
		8,
		{
			"intro_order": ["melee_t1", "eye_t1", "xama_t1"],
			"intro_after": {"xama_t1": 4},
			"max_alive_per_id": {"xama_t1": 1}
		}
	)
	var plan := EncounterPlan.new(def)
	var order: Array[String] = []
	for i in 8:
		var id := plan.reserve()
		if id == "":
			break
		plan.confirm(id)
		order.append(id)
	assert_str(order[0]).is_equal("melee_t1")
	assert_str(order[1]).is_equal("eye_t1")
	var first_xama := order.find("xama_t1")
	assert_int(first_xama).is_greater_equal(4)  # so depois de 4 inimigos ja terem aparecido
	assert_int(order.count("xama_t1")).is_equal(1)  # teto por id: o segundo espera o primeiro morrer
	plan.remove("xama_t1", true)
	assert_str(plan.reserve()).is_equal("xama_t1")


func test_the_order_is_deterministic_for_the_same_seed() -> void:
	var def := _def({"melee_t1": 6, "eye_t1": 4, "melee_t2": 3}, 13, {"seed_value": 7})
	var one: Array[String] = []
	var two: Array[String] = []
	for target: Array[String] in [one, two]:
		var plan := EncounterPlan.new(def)
		for i in 13:
			var id := plan.reserve()
			if id != "":
				plan.confirm(id)
				target.append(id)
	assert_array(one).is_equal(two)
	assert_int(one.size()).is_equal(13)


func test_a_failed_reservation_returns_the_slot_without_spending_budget() -> void:
	var plan := EncounterPlan.new(_def({"melee_t1": 2}, 2))
	var id := plan.reserve()
	plan.release(id)
	assert_int(plan.pending).is_equal(0)
	assert_int(plan.left_to_reserve()).is_equal(2)


func test_only_support_alive_is_detected_only_after_the_budget_is_spent() -> void:
	var plan := EncounterPlan.new(_def({"melee_t1": 1, "xama_t1": 1}, 2))
	var a := plan.reserve()
	var b := plan.reserve()
	plan.confirm(a)
	plan.confirm(b)
	assert_bool(plan.only_support_alive(EncounterRewards.SUPPORT_IDS)).is_false()
	plan.remove("melee_t1", true)
	assert_bool(plan.only_support_alive(EncounterRewards.SUPPORT_IDS)).is_true()


# ---------- estado da run ----------


func test_world_state_belongs_to_the_run_and_a_new_run_starts_clean() -> void:
	var run_one := RunState.new_run()
	run_one.world.set_state(&"r01_despertar", WorldState.Encounter.CLEARED)
	assert_bool(run_one.world.claim("encounter:r01_despertar")).is_true()
	assert_bool(run_one.world.claim("encounter:r01_despertar")).is_false()  # uma vez so
	var run_two := RunState.new_run()
	assert_int(run_two.world.state_of(&"r01_despertar")).is_equal(WorldState.Encounter.READY)
	assert_bool(run_two.world.is_claimed("encounter:r01_despertar")).is_false()


# ---------- rota e plantas ----------


func test_the_route_table_is_consistent_and_has_no_shortcut() -> void:
	assert_array(Array(WorldMap.problems())).is_empty()
	for i in WorldMap.MAIN.size() - 1:
		assert_str(WorldMap.next_main(WorldMap.MAIN[i])).is_equal(WorldMap.MAIN[i + 1])
	# a unica ponte principal que sai de cada regiao liga com a regiao seguinte da rota canonica
	for bridge_id: String in WorldMap.BRIDGES:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		if bool(info["main"]):
			assert_str(info["b"]).is_equal(WorldMap.next_main(info["a"]))


func test_the_lobby_door_enters_the_continuous_map_or_region_01_on_the_old_route() -> void:
	var saved := MenuSettings.open_world
	MenuSettings.open_world = true
	if OS.get_environment(WorldMap.OPEN_WORLD_FLAG) == "":  # a forced environment decides: only the default is asserted then
		assert_str(WorldMap.redirect("res://levels/main.tscn")).is_equal(WorldMap.OPEN_WORLD_SCENE)
		assert_str(WorldMap.scene_for_region("04_travessia")).is_equal(WorldMap.OPEN_WORLD_SCENE)
		MenuSettings.open_world = false  # the option that brings the old route back
		assert_str(WorldMap.redirect("res://levels/main.tscn")).is_equal(WorldMap.REGIONS["01_despertar"]["scene"])
		assert_str(WorldMap.scene_for_region("04_travessia")).is_equal(WorldMap.REGIONS["04_travessia"]["scene"])
	MenuSettings.open_world = saved
	assert_str(WorldMap.redirect("res://levels/dungeons/dungeon_1.tscn")).is_equal(
		"res://levels/dungeons/dungeon_1.tscn"
	)


func test_the_continuous_map_option_is_saved_and_defaults_to_on() -> void:
	var saved := MenuSettings.open_world
	var path := "user://test_open_world_settings.cfg"
	MenuSettings.load_and_apply("user://does_not_exist_open_world.cfg")
	assert_bool(MenuSettings.open_world).is_true()  # no file = the default route is the continuous map
	MenuSettings.open_world = false
	assert_int(MenuSettings.save(path)).is_equal(OK)
	MenuSettings.open_world = true
	MenuSettings.load_and_apply(path)
	assert_bool(MenuSettings.open_world).is_false()
	DirAccess.remove_absolute(path)
	MenuSettings.open_world = saved


func test_every_layout_is_valid_and_every_marker_is_reachable_on_foot() -> void:
	for id: String in WorldMap.REGIONS:
		var layout := RegionLayout.load_file("res://world/layouts/%s.txt" % id)
		assert_object(layout).is_not_null()
		assert_array(Array(layout.problems())).is_empty()
		for bridge_id: String in WorldMap.bridges_of(id):  # as pontes vem da geometria global (world_bridges.json)
			assert_bool(WorldMap.bridge_geometry(bridge_id).is_empty()).is_false()


func test_every_encounter_region_has_spawns_a_trigger_and_a_reward_spot_and_no_spawn_in_the_safe_start() -> void:
	for id: String in WorldMap.REGIONS:
		var encounter_id: String = WorldMap.REGIONS[id]["encounter"]
		if encounter_id == "":
			continue
		var layout := RegionLayout.load_file("res://world/layouts/%s.txt" % id)
		var def := EncounterCatalog.get_def(StringName(encounter_id))
		assert_int(layout.cells_of("s").size()).is_greater_equal(3)
		assert_int(layout.cells_of("t").size()).is_greater(0)
		if def.reward != EncounterDefinition.Reward.NONE:
			assert_int(layout.cells_of("R").size()).is_greater(0)
		var start: Vector2i = layout.cells_of("J")[0]
		for spawn: Vector2i in layout.cells_of("s"):
			assert_float(Vector2(start).distance_to(Vector2(spawn))).is_greater(3.0)  # nunca nasce no inicio seguro


func test_every_bridge_of_the_table_has_a_dock_of_island_floor_behind_each_end() -> void:
	for bridge_id: String in WorldMap.BRIDGES:
		var geometry := WorldMap.bridge_geometry(bridge_id)
		var axis: Array[Vector2i] = geometry["path"]
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		for end in 2:
			var region_id: String = info["a"] if end == 0 else info["b"]
			var layout := RegionLayout.load_file("res://world/layouts/%s.txt" % region_id)
			var head: Vector2i = axis[0] if end == 0 else axis[axis.size() - 1]
			var toward: Vector2i = axis[1] if end == 0 else axis[axis.size() - 2]
			var back := Vector2i(signi(head.x - toward.x), signi(head.y - toward.y))  # para dentro da ilha
			var side := Vector2i(-back.y, back.x)
			for across in range(-1, 2):
				assert_str(layout.char_at(head + back + side * across)).is_not_equal(" ")  # chao da ilha atras da cabeceira
		assert_float(float(geometry["seam"])).is_greater(0.0)


# ---------- controlador (passos manuais de fisica: deterministico) ----------


func _rig(def: EncounterDefinition, world: WorldState) -> Array:
	var root := Node2D.new()
	add_child(root)
	var player := Node2D.new()
	player.global_position = Vector2(0, 0)
	root.add_child(player)
	var parent := Node2D.new()
	root.add_child(parent)
	var controller := EncounterController.new()
	root.add_child(controller)
	var points: Array[Vector2] = [Vector2(400, 0), Vector2(-400, 0), Vector2(0, 400), Vector2(0, -400)]
	assert_bool(controller.setup(def, world, points, player, parent)).is_true()
	return [controller, root, parent]


func _kill(enemy: Node) -> void:
	enemy.set(&"is_dying", true)
	enemy.get_parent().remove_child(enemy)
	enemy.queue_free()


func _step(controller: EncounterController, seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		controller._physics_process(0.1)
		elapsed += 0.1


func test_the_controller_spawns_progressively_then_clears_once_and_never_again() -> void:
	var world := WorldState.new()
	var extra := {"id": &"t_enc", "activation_delay": 0.2, "spawn_interval": 1.0, "telegraph_seconds": 0.3}
	var def := _def({"melee_t1": 4}, 2, extra)
	var rig := _rig(def, world)
	var controller: EncounterController = rig[0]
	var parent: Node2D = rig[2]
	var cleared_count := [0]
	controller.cleared.connect(func() -> void: cleared_count[0] += 1)
	assert_int(controller.state).is_equal(WorldState.Encounter.READY)
	assert_bool(controller.activate()).is_true()
	assert_bool(controller.activate()).is_false()  # so ativa uma vez
	var peak := 0
	var guard := 0
	while not controller.is_cleared() and guard < 400:
		_step(controller, 0.5)
		peak = maxi(peak, controller.plan.alive + controller.plan.pending)
		assert_int(controller.plan.spawned).is_less_equal(4)
		for enemy in controller.enemies.duplicate():
			_kill(enemy)
		guard += 1
	assert_bool(controller.is_cleared()).is_true()
	assert_int(peak).is_less_equal(2)
	assert_int(controller.plan.killed).is_equal(4)
	assert_int(cleared_count[0]).is_equal(1)
	assert_int(world.kills_by_id.get("melee_t1", 0)).is_equal(4)
	_step(controller, 5.0)  # depois de limpo nada reaparece
	(
		assert_int(parent.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size())
		. is_equal(0)
	)
	assert_int(cleared_count[0]).is_equal(1)
	# voltar a regiao na mesma run: continua limpa e NAO reativa
	var again := _rig(def, world)
	assert_bool((again[0] as EncounterController).is_cleared()).is_true()
	assert_bool((again[0] as EncounterController).activate()).is_false()


func test_a_reentry_of_a_half_done_encounter_restarts_it_from_the_full_budget() -> void:
	var world := WorldState.new()
	world.set_state(&"t_enc", WorldState.Encounter.ACTIVE)
	var def := _def({"melee_t1": 3}, 1, {"id": &"t_enc"})
	var rig := _rig(def, world)
	var controller: EncounterController = rig[0]
	assert_int(controller.state).is_equal(WorldState.Encounter.READY)
	assert_int(controller.plan.total()).is_equal(3)


func test_the_reward_is_delivered_once_per_run() -> void:
	var world := WorldState.new()
	var player := Node.new()
	add_child(player)
	var first := EncounterRewards.grant(player, EncounterDefinition.Reward.HEAL, "1", "k", world)
	var second := EncounterRewards.grant(player, EncounterDefinition.Reward.HEAL, "1", "k", world)
	assert_str(first).is_not_empty()
	assert_str(second).is_empty()
	assert_str(EncounterRewards.grant(player, EncounterDefinition.Reward.NONE, "", "z", world)).is_empty()


func test_no_spawn_point_is_used_on_top_of_the_player() -> void:
	var world := WorldState.new()
	var def := _def({"melee_t1": 3}, 3, {"id": &"t_enc", "min_spawn_distance": 200.0})
	var rig := _rig(def, world)
	var controller: EncounterController = rig[0]
	controller.player.global_position = Vector2(400, 0)  # em cima do ponto leste
	for i in 20:
		var point := controller._pick_spawn_point()
		assert_bool(point == Vector2.INF).is_false()
		assert_float(point.distance_to(controller.player.global_position)).is_greater_equal(200.0)


func test_an_enemy_that_leaves_the_scene_without_dying_does_not_pay_a_kill_but_does_not_block() -> void:
	var world := WorldState.new()
	var def := _def({"melee_t1": 1}, 1, {"id": &"t_enc", "activation_delay": 0.1, "telegraph_seconds": 0.2})
	var rig := _rig(def, world)
	var controller: EncounterController = rig[0]
	controller.activate()
	_step(controller, 1.0)
	assert_int(controller.enemies.size()).is_equal(1)
	var enemy: Node = controller.enemies[0]
	enemy.get_parent().remove_child(enemy)  # invalido: some sem morrer
	enemy.queue_free()
	_step(controller, 0.5)
	assert_int(controller.plan.lost).is_equal(1)
	assert_int(controller.plan.killed).is_equal(0)
	assert_bool(controller.is_cleared()).is_true()  # nao trava o encontro
	assert_int(world.total_kills()).is_equal(0)


# ---------- regiao real ----------


func _region(id: String) -> Region:
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	Globals.start_new_run()
	add_child(region)
	_extra.append(region)
	return region


func test_region_01_builds_terrain_player_and_starts_populated_with_the_exit_open() -> void:
	var region := _region("01_despertar")
	assert_int(region.ground.get_used_cells().size()).is_greater(100)
	assert_object(region.player).is_not_null()
	assert_bool(region.player.is_inside_tree()).is_true()
	var exit_portal: RegionBridge = region.bridges["01_02"]
	# RC2: nothing to CLEAR before moving on. RC12: the exit waits only for the obligatory mana card placed in the region
	assert_bool(exit_portal.locked).is_true()
	assert_bool(region._mandatory_pending()).is_true()
	assert_object(region.get_node_or_null("CombatTrigger")).is_null()  # no trigger to cross: the region is populated
	assert_bool(region.encounter.ambient).is_true()
	assert_int(region.encounter.state).is_equal(WorldState.Encounter.ACTIVE)
	assert_bool(region.encounter.is_cleared()).is_false()


func test_a_cleared_region_reentered_has_no_trigger_and_no_enemies() -> void:
	Globals.start_new_run()
	Globals.current_run().world.set_state(&"r02_primeiro_contato", WorldState.Encounter.CLEARED)
	var region := (load(WorldMap.REGIONS["02_primeiro_contato"]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	assert_object(region.get_node_or_null("CombatTrigger")).is_null()
	assert_int(region.enemies_root.get_child_count()).is_equal(0)
	assert_bool((region.bridges["02_03"] as RegionBridge).locked).is_false()
	# a recompensa pendente continua la, uma so, sem duplicar; RC12: mais a carta de vida (V1) posta na regiao desde o inicio
	assert_int(region.pedestals.size()).is_equal(2)


# ---------- RC2: populacao inicial + ondas, retomada, determinismo ----------


func _step_frames(region: Region, frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func test_an_ambient_region_has_its_standing_population_and_never_exceeds_cap_or_budget() -> void:
	var region := _region("02_primeiro_contato")
	await _step_frames(region, 10)
	var def := region.encounter.definition
	var standing := region.encounter.enemies.size()
	assert_int(standing).is_greater(0)  # enemies are there from the start, no trigger crossed
	assert_int(standing).is_less_equal(def.max_alive)
	assert_int(region.encounter.plan.spawned + region.encounter.plan.pending).is_less_equal(def.total())
	for i in 40:  # long play: waves arrive, the cap and the finite budget hold
		Engine.time_scale = 1.0
		await get_tree().create_timer(0.5).timeout
		assert_int(region.encounter.enemies.size()).is_less_equal(def.max_alive)
		assert_int(region.encounter.plan.spawned + region.encounter.plan.pending).is_less_equal(def.total())


func test_nothing_is_born_on_top_of_the_player() -> void:
	var region := _region("03_descoberta")
	var distances: Array[float] = []
	region.encounter.enemy_spawned.connect(
		func(enemy: Node, _id: String) -> void:
			distances.append((enemy as Node2D).global_position.distance_to(region.player.global_position))
	)
	for i in 60:
		await get_tree().create_timer(0.25).timeout
	assert_int(distances.size()).is_greater(1)  # the standing population and at least some waves
	for d in distances:
		assert_float(d).is_greater(EncounterController.PLAYER_CLEARANCE)  # measured at birth, not after they chase


func test_leaving_half_way_keeps_the_kills_and_never_refills_the_budget() -> void:
	Globals.start_new_run()
	var world := Globals.current_run().world
	var def := EncounterCatalog.get_def(&"r02_primeiro_contato")
	var plan := EncounterPlan.new(def)
	var before := plan.left_to_reserve()
	plan.apply_progress({"melee_t1": 3})
	assert_int(plan.killed).is_equal(3)
	assert_int(plan.left_to_reserve()).is_equal(before - 3)
	assert_int(int(plan.remaining["melee_t1"])).is_equal(int(def.budget["melee_t1"]) - 3)
	assert_object(world).is_not_null()


func test_the_same_seed_gives_the_same_queue_after_progress() -> void:
	var def := EncounterCatalog.get_def(&"r03_descoberta")
	var a := EncounterPlan.new(def)
	var b := EncounterPlan.new(def)
	a.apply_progress({"melee_t1": 1})
	b.apply_progress({"melee_t1": 1})
	var ids_a: Array[String] = []
	var ids_b: Array[String] = []
	for i in 4:
		ids_a.append(a.peek_next())
		ids_b.append(b.peek_next())
		a.reserve()
		b.reserve()
	assert_array(ids_a).is_equal(ids_b)
