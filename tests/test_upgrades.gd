## M4.4 permanent upgrade cards: the catalog, the derived attributes (no accumulation, base-independent), the hold
## timing and the pickup rules. The activation transaction is in test_upgrade_activation.gd.
extends GdUnitTestSuite


func _profile_with(found_ids: Array) -> PlayerProfile:
	var profile := PlayerProfile.create_new(7)
	for id: StringName in found_ids:
		profile.find_single_use(id, "spot_%s" % id)
	return profile


# ---- catalog -------------------------------------------------------------------------------------------------------


func test_the_cards_have_stable_ids_and_are_registered_as_single_use() -> void:
	# RC12: one id per ACQUISITION of the demo: 6 life + 4 mana cards, plus the Agility experiment
	assert_array(UpgradeCatalog.ids()).is_equal(
		[
			&"upg_vitality_1",
			&"upg_vitality_2",
			&"upg_vitality_3",
			&"upg_vitality_4",
			&"upg_vitality_5",
			&"upg_vitality_6",
			&"upg_arcane_1",
			&"upg_arcane_2",
			&"upg_arcane_3",
			&"upg_arcane_4",
			&"upg_agility_1",
		]
	)
	for id in UpgradeCatalog.ids():
		assert_bool(ProfileCatalog.is_single_use(String(id))).is_true()
		var def := AbilityTuning.get_def(id)
		assert_object(def).is_not_null()
		assert_int(def.kind).is_equal(AbilityDef.Kind.UNLOCK)
		assert_bool(AbilityTuning.is_card(id)).is_true()
	# every single-use id of the profile is the Salsicha or an upgrade of the catalog: the two lists never drift apart
	for key in ProfileCatalog.SINGLE_USE_IDS:
		assert_bool(key == &"unlock_monster" or UpgradeCatalog.has(key)).is_true()


func test_every_upgrade_has_its_v03_face_and_none_is_marked_as_a_placeholder() -> void:
	# art V03 (2026-12-12): the stand-in icons of Expansão Arcana and Agilidade were replaced by the delivered faces
	for id in UpgradeCatalog.ids():
		assert_bool(UpgradeCatalog.is_placeholder_art(id)).is_false()
		var face := AbilityTuning.get_def(id).face_art
		assert_object(face).is_not_null()
		assert_vector(face.get_size()).is_equal(Vector2(76, 76))
		assert_str(AbilityTuning.get_def(id).description).not_contains("provisória")
	assert_str(AbilityTuning.get_def(UpgradeCatalog.VITALITY).face_art.resource_path).contains("vitalidade")
	assert_str(AbilityTuning.get_def(UpgradeCatalog.ARCANE).face_art.resource_path).contains("expansao_arcana")
	assert_str(AbilityTuning.get_def(UpgradeCatalog.AGILITY).face_art.resource_path).contains("agilidade")
	assert_str(AbilityTuning.get_def(UpgradeCatalog.VITALITY).card_icon.resource_path).contains("hpicon")


# ---- derived attributes ----------------------------------------------------------------------------------------------


func test_a_profile_without_upgrades_derives_the_base_attributes() -> void:
	var stats := PlayerStats.derive(PlayerProfile.create_new())
	assert_int(stats.max_health).is_equal(PlayerBaseStats.max_health())
	assert_float(stats.max_mana).is_equal(PlayerBaseStats.max_mana())
	assert_float(stats.speed_multiplier).is_equal(1.0)


func test_each_consumed_upgrade_adds_its_own_bonus_once() -> void:
	var profile := _profile_with(UpgradeCatalog.ids())
	for id in UpgradeCatalog.ids():
		profile.consume(id)
	var stats := PlayerStats.derive(profile)
	assert_int(stats.max_health).is_equal(PlayerBaseStats.max_health() + 6)  # RC12: six life cards, +1 sphere each
	assert_int(stats.max_health).is_equal(12)
	assert_float(stats.max_mana).is_equal(PlayerBaseStats.max_mana() + 4.0)  # RC12: four capacity cards, +1 each
	assert_float(stats.max_mana).is_equal(7.0)
	assert_float(stats.speed_multiplier).is_equal_approx(1.05, 0.0001)


func test_deriving_twice_gives_the_same_numbers_nothing_accumulates() -> void:
	var profile := _profile_with([UpgradeCatalog.VITALITY])
	profile.consume(UpgradeCatalog.VITALITY)
	var first := PlayerStats.derive(profile)
	var second := PlayerStats.derive(PlayerProfile.from_dict(profile.to_dict()))  # a reload
	assert_int(second.max_health).is_equal(first.max_health)
	assert_float(PlayerStats.derive(profile).max_mana).is_equal(first.max_mana)


func test_arcane_expansion_is_independent_of_the_base_mana() -> void:
	var profile := _profile_with([UpgradeCatalog.ARCANE])
	profile.consume(UpgradeCatalog.ARCANE)
	assert_float(PlayerStats.derive(profile, 9, 3.0).max_mana).is_equal(4.0)  # the 3-unit base: 4
	assert_float(PlayerStats.derive(profile, 9, 8.0).max_mana).is_equal(9.0)


func test_a_duplicated_or_unknown_id_in_the_file_is_not_counted_twice() -> void:
	var profile := PlayerProfile.create_new()
	profile.consumed.append("upg_vitality_1")
	profile.consumed.append("upg_vitality_1")
	profile.consumed.append("not_a_card")
	assert_int(PlayerStats.derive(profile).max_health).is_equal(PlayerBaseStats.max_health() + 1)


# ---- the hold -------------------------------------------------------------------------------------------------------


func test_holding_the_key_for_half_a_second_completes_it_and_releasing_early_cancels() -> void:
	var activator := auto_free(UpgradeActivator.new()) as UpgradeActivator
	var done: Array = []
	var cancelled: Array = []
	activator.completed.connect(func(slot: int, card: StringName) -> void: done.append([slot, card]))
	activator.cancelled.connect(func(slot: int) -> void: cancelled.append(slot))
	assert_bool(activator.begin(1, UpgradeCatalog.ARCANE)).is_true()
	assert_bool(activator.begin(2, UpgradeCatalog.VITALITY)).is_false()  # one hold at a time
	activator.tick(0.3, false)
	assert_float(activator.progress()).is_equal_approx(0.6, 0.001)
	activator.release(1)  # let go before 0.5 s
	assert_array(cancelled).is_equal([1])
	assert_array(done).is_empty()
	assert_float(activator.progress()).is_equal(0.0)
	activator.begin(1, UpgradeCatalog.ARCANE)
	activator.tick(0.3, false)
	activator.tick(0.3, false)
	assert_array(done).is_equal([[1, UpgradeCatalog.ARCANE]])
	assert_bool(activator.is_holding).is_false()


func test_releasing_another_key_or_blocked_controls_behave_correctly() -> void:
	var activator := auto_free(UpgradeActivator.new()) as UpgradeActivator
	var done: Array = []
	var cancelled: Array = []
	activator.completed.connect(func(slot: int, card: StringName) -> void: done.append(card))
	activator.cancelled.connect(func(slot: int) -> void: cancelled.append(slot))
	activator.begin(0, UpgradeCatalog.VITALITY)
	activator.release(2)  # another key: the hold goes on
	assert_bool(activator.is_holding).is_true()
	activator.tick(0.2, true)  # a menu / dialog opened: cancelled, nothing consumed
	assert_array(cancelled).is_equal([0])
	assert_array(done).is_empty()


# ---- pickups --------------------------------------------------------------------------------------------------------


func _upgrade_item(id: StringName) -> InventoryItem:
	var item := InventoryItem.new()
	item.item_type = Enums.ITEM_TYPE.Card
	item.single_use_id = id
	item.display_name = "x"
	return item


func test_an_upgrade_pickup_is_found_once_and_never_again() -> void:
	var profile := PlayerProfile.create_new()
	var run := RunState.new_run([&"basic", &"", &""], [])
	var item := _upgrade_item(UpgradeCatalog.VITALITY)
	assert_int(PickupResolver.classify(item, "S1", run, profile)).is_equal(PickupResolver.Outcome.UPGRADE_FOUND)
	assert_bool(PickupResolver.is_one_time_spot(item)).is_true()
	profile.find_single_use(UpgradeCatalog.VITALITY, "S1")
	# the card is never given twice: the spot pays the alternative reward (mana orb) instead (full mana: it waits)
	assert_int(PickupResolver.classify(item, "S1", run, profile)).is_equal(PickupResolver.Outcome.MANA_ORB_FULL)
	run.mana.current = 1.0
	assert_int(PickupResolver.classify(item, "S1", run, profile)).is_equal(PickupResolver.Outcome.MANA_ORB)
	profile.consume(UpgradeCatalog.VITALITY)  # used: any other spot of the same card pays the orb too, never the card
	assert_int(PickupResolver.classify(item, "OTHER", run, profile)).is_equal(PickupResolver.Outcome.MANA_ORB)


func test_a_power_upgrade_with_a_full_deck_stays_in_the_world_but_a_capacity_card_never_needs_room() -> void:
	var run := RunState.new_run([&"basic", &"", &""], [])
	while not run.cards.is_full():
		run.cards.acquire(&"wind")
	var agility := _upgrade_item(UpgradeCatalog.AGILITY)
	assert_int(PickupResolver.classify(agility, "S2", run, PlayerProfile.create_new())).is_equal(
		PickupResolver.Outcome.NO_ROOM
	)
	# RC12: mana and life cards are applied on collection (no slot), so a full deck cannot refuse them
	for id in UpgradeCatalog.DEMO_MANA + UpgradeCatalog.DEMO_LIFE:
		assert_int(PickupResolver.classify(_upgrade_item(id), "S2", run, PlayerProfile.create_new())).is_equal(
			PickupResolver.Outcome.UPGRADE_FOUND
		)


func test_an_unknown_upgrade_id_is_a_configuration_error() -> void:
	var run := RunState.new_run([&"basic", &"", &""], [])
	assert_int(PickupResolver.classify(_upgrade_item(&"upg_nope"), "S3", run, PlayerProfile.create_new())).is_equal(
		PickupResolver.Outcome.CONFIG_ERROR
	)
