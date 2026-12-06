## M4.4: the base attributes are the single source of the starting max health (the legacy SavedGame no longer is).
extends GdUnitTestSuite


func after_test() -> void:
	PlayerBaseStats.max_health_override = -1
	Globals.run = null


func test_the_base_max_health_is_three_hearts() -> void:
	assert_int(PlayerBaseStats.max_health()).is_equal(9)
	assert_int(PlayerBaseStats.max_health()).is_equal(3 * 3)  # 1 heart = 3 PV
	assert_float(PlayerBaseStats.max_mana()).is_equal(AbilityTuning.MAX_MANA)


func test_the_scenario_hook_overrides_and_resets_the_base_max_health() -> void:
	PlayerBaseStats.max_health_override = 3
	assert_int(PlayerBaseStats.max_health()).is_equal(3)
	PlayerBaseStats.max_health_override = -1
	assert_int(PlayerBaseStats.max_health()).is_equal(9)


func test_a_new_run_binds_health_to_the_base_max() -> void:
	var run := RunState.new_run()
	var health: Health = auto_free(Health.new())
	run.bind_health(health, PlayerBaseStats.max_health())
	assert_int(health.max_health).is_equal(9)
	assert_int(health.current_health).is_equal(9)
