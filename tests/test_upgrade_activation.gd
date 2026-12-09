## M4.4 activation transaction of the upgrade cards: effects, order, idempotence, save-failure rollback, persistence
## across runs, no accumulation between scene loads.
extends GdUnitTestSuite

const DIR := "user://_test_upgrades"

var _store: ProfileStore


func before_test() -> void:
	_store = ProfileStore.new(DIR + "/profile.json")
	_store.legacy_dir = DIR + "/legacy"


func after_test() -> void:
	for sub in ["", "/legacy"]:
		if DirAccess.dir_exists_absolute(DIR + sub):
			for f in DirAccess.get_files_at(DIR + sub):
				DirAccess.remove_absolute(DIR + sub + "/" + f)
	DirAccess.remove_absolute(DIR + "/legacy")
	DirAccess.remove_absolute(DIR)


func _profile_with(found_ids: Array) -> PlayerProfile:
	var profile := PlayerProfile.create_new(7)
	for id: StringName in found_ids:
		profile.find_single_use(id, "spot_%s" % id)
	return profile


func _bound_run(hp := 9) -> Dictionary:
	var run := RunState.new_run([&"basic", &"", &""], [])
	run.init_stats(PlayerStats.base())
	var health := auto_free(Health.new()) as Health
	run.bind_health(health, PlayerBaseStats.max_health())
	health.current_health = hp
	run.health_current = hp
	return {"run": run, "health": health}


func _save() -> Callable:
	return func() -> Error: return _store.save(_profile)


var _profile: PlayerProfile

# ---- activation transaction -----------------------------------------------------------------------------------------


func test_vitality_adds_3_max_hp_and_heals_only_those_3() -> void:
	_profile = _profile_with([UpgradeCatalog.VITALITY])
	var parts := _bound_run(5)
	var run: RunState = parts["run"]
	run.cards.acquire(UpgradeCatalog.VITALITY)
	var result := UpgradeActivation.activate(UpgradeCatalog.VITALITY, run, _profile, _save())
	assert_int(result).is_equal(UpgradeActivation.Result.DONE)
	assert_int(run.health_max).is_equal(12)
	assert_int(run.health_current).is_equal(8)  # 5 + the 3 new points, not a full heal
	assert_int((parts["health"] as Health).max_health).is_equal(12)
	assert_int((parts["health"] as Health).current_health).is_equal(8)


func test_vitality_at_full_health_ends_full_at_the_new_maximum_and_never_above() -> void:
	_profile = _profile_with([UpgradeCatalog.VITALITY])
	var parts := _bound_run(9)
	var run: RunState = parts["run"]
	UpgradeActivation.activate(UpgradeCatalog.VITALITY, run, _profile, _save())
	assert_int(run.health_current).is_equal(12)
	assert_int(run.health_current).is_less_equal(run.health_max)


func test_arcane_expansion_adds_1_unit_of_capacity_that_starts_empty() -> void:
	_profile = _profile_with([UpgradeCatalog.ARCANE])
	var run: RunState = _bound_run()["run"]
	run.mana.current = 2.0
	assert_int(UpgradeActivation.activate(UpgradeCatalog.ARCANE, run, _profile, _save())).is_equal(
		UpgradeActivation.Result.DONE
	)
	assert_float(run.mana.maximum).is_equal(AbilityTuning.MAX_MANA + 1.0)
	assert_float(run.mana.current).is_equal(2.0)  # the new unit is filled by natural regeneration, not granted


func test_agility_changes_only_the_walk_multiplier() -> void:
	_profile = _profile_with([UpgradeCatalog.AGILITY])
	var run: RunState = _bound_run()["run"]
	UpgradeActivation.activate(UpgradeCatalog.AGILITY, run, _profile, _save())
	assert_float(run.speed_multiplier).is_equal_approx(1.05, 0.0001)
	assert_int(run.health_max).is_equal(9)
	assert_float(run.mana.maximum).is_equal(AbilityTuning.MAX_MANA)


func test_the_card_leaves_the_deck_and_is_consumed_exactly_once() -> void:
	_profile = _profile_with([UpgradeCatalog.ARCANE])
	var run: RunState = _bound_run()["run"]
	run.cards.acquire(UpgradeCatalog.ARCANE)
	var owned_before := run.cards.owned.size()
	UpgradeActivation.activate(UpgradeCatalog.ARCANE, run, _profile, _save())
	assert_int(run.cards.owned.size()).is_equal(owned_before - 1)
	assert_bool(_profile.is_consumed(UpgradeCatalog.ARCANE)).is_true()
	assert_bool(_profile.is_found(UpgradeCatalog.ARCANE)).is_false()
	# the second attempt (a double press, a reloaded scene): nothing changes
	var maximum := run.mana.maximum
	assert_int(UpgradeActivation.activate(UpgradeCatalog.ARCANE, run, _profile, _save())).is_equal(
		UpgradeActivation.Result.ALREADY_CONSUMED
	)
	assert_float(run.mana.maximum).is_equal(maximum)
	assert_int(_profile.consumed.size()).is_equal(1)


func test_applying_the_same_derived_stats_twice_grants_nothing_the_second_time() -> void:
	_profile = _profile_with([UpgradeCatalog.VITALITY, UpgradeCatalog.ARCANE])
	_profile.consume(UpgradeCatalog.VITALITY)
	_profile.consume(UpgradeCatalog.ARCANE)
	var parts := _bound_run(4)
	var run: RunState = parts["run"]
	run.mana.current = 10.0
	var stats := PlayerStats.derive(_profile)
	run.apply_profile_stats(stats)
	var hp := run.health_current
	var mp := run.mana.current
	run.apply_profile_stats(stats)
	run.apply_profile_stats(PlayerStats.derive(PlayerProfile.from_dict(_profile.to_dict())))
	assert_int(run.health_current).is_equal(hp)
	assert_float(run.mana.current).is_equal(mp)
	assert_int(run.health_max).is_equal(12)


func test_an_unknown_or_unfound_card_changes_nothing() -> void:
	_profile = PlayerProfile.create_new()
	var run: RunState = _bound_run()["run"]
	assert_int(UpgradeActivation.activate(&"nope", run, _profile, _save())).is_equal(UpgradeActivation.Result.UNKNOWN)
	assert_int(UpgradeActivation.activate(UpgradeCatalog.VITALITY, run, _profile, _save())).is_equal(
		UpgradeActivation.Result.NOT_FOUND
	)
	assert_int(run.health_max).is_equal(9)
	assert_bool(_profile.consumed.is_empty()).is_true()


func test_a_failed_save_consumes_nothing_and_grants_nothing() -> void:
	for step in ["write_tmp", "verify", "backup", "replace"]:
		_profile = _profile_with([UpgradeCatalog.VITALITY])
		_store.save(PlayerProfile.create_new())  # a saved file exists, so the backup step has something to copy
		_store.fail_step = step
		var parts := _bound_run(5)
		var run: RunState = parts["run"]
		run.cards.acquire(UpgradeCatalog.VITALITY)
		var before := _profile.to_dict()
		var result := UpgradeActivation.activate(UpgradeCatalog.VITALITY, run, _profile, _save())
		_store.fail_step = ""
		assert_int(result).is_equal(UpgradeActivation.Result.SAVE_FAILED)
		assert_dict(_profile.to_dict()).is_equal(before)
		assert_bool(_profile.is_found(UpgradeCatalog.VITALITY)).is_true()
		assert_int(run.health_max).is_equal(9)
		assert_int(run.health_current).is_equal(5)
		assert_bool(run.cards.owned.has(UpgradeCatalog.VITALITY)).is_true()
	# and after the failure the very same card can still be used
	var again := UpgradeActivation.activate(UpgradeCatalog.VITALITY, _bound_run(5)["run"], _profile, _save())
	assert_int(again).is_equal(UpgradeActivation.Result.DONE)


func test_the_profile_is_saved_before_the_benefit_is_applied() -> void:
	_profile = _profile_with([UpgradeCatalog.VITALITY])
	var run: RunState = _bound_run()["run"]
	var seen := {"max_at_save": -1, "consumed_at_save": false}
	var probe := func() -> Error:
		seen["max_at_save"] = run.health_max  # the attributes were NOT changed yet when the save ran
		seen["consumed_at_save"] = _profile.is_consumed(UpgradeCatalog.VITALITY)  # but the profile already records it
		return OK
	UpgradeActivation.activate(UpgradeCatalog.VITALITY, run, _profile, probe)
	assert_int(seen["max_at_save"]).is_equal(9)
	assert_bool(seen["consumed_at_save"]).is_true()
	assert_int(run.health_max).is_equal(12)


func test_the_benefit_survives_death_victory_and_a_restart_because_it_is_derived_from_the_saved_profile() -> void:
	_profile = _profile_with([UpgradeCatalog.VITALITY, UpgradeCatalog.ARCANE, UpgradeCatalog.AGILITY])
	var run: RunState = _bound_run()["run"]
	for id in UpgradeCatalog.ids():
		assert_int(UpgradeActivation.activate(id, run, _profile, _save())).is_equal(UpgradeActivation.Result.DONE)
	run.end()  # death or victory
	var reloaded := _store.load_profile()  # the game was closed and reopened
	var next := RunState.new_run([&"basic", &"", &""], [])
	next.init_stats(PlayerStats.derive(reloaded))
	var health := auto_free(Health.new()) as Health
	next.bind_health(health, PlayerBaseStats.max_health())
	assert_int(health.max_health).is_equal(12)
	assert_int(health.current_health).is_equal(12)
	assert_float(next.mana.maximum).is_equal(AbilityTuning.MAX_MANA + 1.0)
	assert_float(next.mana.current).is_equal(AbilityTuning.MAX_MANA + 1.0)
	assert_float(next.speed_multiplier).is_equal_approx(1.05, 0.0001)
	assert_bool(reloaded.is_found(UpgradeCatalog.VITALITY)).is_false()  # consumed once, for good


func test_the_attributes_survive_a_scene_change_without_accumulating() -> void:
	_profile = _profile_with([UpgradeCatalog.VITALITY, UpgradeCatalog.ARCANE])
	var run: RunState = _bound_run(9)["run"]
	UpgradeActivation.activate(UpgradeCatalog.VITALITY, run, _profile, _save())
	UpgradeActivation.activate(UpgradeCatalog.ARCANE, run, _profile, _save())
	for scene in 5:  # five scene loads: a new Player binds the same run each time
		var health := auto_free(Health.new()) as Health
		run.bind_health(health, PlayerBaseStats.max_health())
		assert_int(health.max_health).is_equal(12)
		assert_int(health.current_health).is_equal(12)
	assert_int(run.health_max).is_equal(12)
	assert_float(run.mana.maximum).is_equal(AbilityTuning.MAX_MANA + 1.0)
