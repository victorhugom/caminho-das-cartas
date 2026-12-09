## M3.1/M3.2 logic: mana, individual cooldowns, loadout, the tuning table, fractional damage and kill reward.
extends GdUnitTestSuite


class KillWatcher:
	extends Node
	var kills := 0

	func on_enemy_killed(_enemy: Node) -> void:
		kills += 1


func test_tuning_table_matches_the_spec() -> void:
	var table := {
		&"basic": [1.0, 1.0, 0.45],
		&"fire": [2.5, 4.0, 0.90],
		&"water": [1.5, 2.0, 0.35],
		&"wind": [2.0, 5.0, 0.75],
	}
	for id: StringName in table:
		var def := AbilityTuning.get_def(id)
		assert_object(def).is_not_null()
		assert_float(def.damage_mult).is_equal(table[id][0])
		assert_float(def.mana_cost).is_equal(table[id][1])
		assert_float(def.cooldown).is_equal(table[id][2])
		if def.get_module() is ProjectileDelivery:  # Fire is a meteor: it carries no projectile
			assert_object(def.projectile_config).is_not_null()
	assert_float(AbilityTuning.MANA_START_CAPACITY).is_equal(3.0)
	assert_float(AbilityTuning.MANA_MAX_CAPACITY).is_equal(10.0)
	assert_float(AbilityTuning.MANA_REGEN_PER_SECOND).is_equal(0.5)
	assert_float(AbilityTuning.MANA_PER_COMMON_KILL).is_equal(0.0)  # no mandatory mana farming
	assert_object(AbilityTuning.get_def(&"nope")).is_null()


func test_the_basic_attack_costs_one_unit_and_keeps_the_m1_numbers() -> void:
	var basic := AbilityTuning.get_def(AbilityTuning.BASIC)
	assert_float(basic.mana_cost).is_equal(1.0)
	assert_float(basic.cooldown).is_equal(0.45)
	assert_float(basic.damage_per_projectile()).is_equal(1.0)
	assert_int(basic.projectiles).is_equal(1)
	assert_int(basic.projectile_config.damage).is_equal(1)


func test_a_cast_total_is_split_across_its_projectiles() -> void:
	var def := AbilityDef.new()
	def.damage_mult = 2.5
	def.projectiles = 5
	assert_float(def.damage_per_projectile()).is_equal_approx(0.5, 1e-6)


func test_mana_starts_full_and_spends_all_or_nothing() -> void:
	var mana := ManaPool.new()
	assert_float(mana.current).is_equal(AbilityTuning.MAX_MANA)
	assert_bool(mana.spend(2.0)).is_true()
	assert_float(mana.current).is_equal(AbilityTuning.MAX_MANA - 2.0)
	mana.current = 2.0
	assert_bool(mana.spend(3.0)).is_false()
	assert_float(mana.current).is_equal(2.0)  # untouched when it was refused
	assert_bool(mana.spend(2.0)).is_true()
	assert_float(mana.current).is_equal(0.0)


func test_mana_regenerates_half_a_unit_per_second_and_caps() -> void:
	var mana := ManaPool.new()
	mana.current = 0.0
	for i in 120:
		mana.tick(1.0 / 60.0)
	assert_float(mana.current).is_equal_approx(1.0, 1e-3)
	mana.current = AbilityTuning.MAX_MANA - 1.0
	mana.tick(5.0)
	assert_float(mana.current).is_equal(AbilityTuning.MAX_MANA)


func test_regeneration_follows_the_game_clock() -> void:
	# physics delta already carries Engine.time_scale: at 20% a second of real time gives 1/5 of the mana
	var normal := ManaPool.new()
	var slowed := ManaPool.new()
	normal.current = 0.0
	slowed.current = 0.0
	normal.tick(1.0)
	slowed.tick(1.0 * 0.2)
	assert_float(slowed.current).is_equal_approx(normal.current * 0.2, 1e-6)


func test_a_reward_is_capped_at_the_unlocked_capacity() -> void:
	var mana := ManaPool.new()
	mana.current = AbilityTuning.MAX_MANA - 2.0
	mana.add(5.0, &"orb")
	assert_float(mana.current).is_equal(AbilityTuning.MAX_MANA)


func test_cooldowns_are_individual_and_tick_down() -> void:
	var cd := AbilityCooldowns.new()
	cd.start(&"fire", 0.55)
	assert_bool(cd.is_ready(&"fire")).is_false()
	assert_bool(cd.is_ready(&"water")).is_true()  # another ability is not affected
	cd.tick(0.30)
	assert_float(cd.remaining(&"fire")).is_equal_approx(0.25, 1e-6)
	assert_float(cd.fraction(&"fire")).is_equal_approx(0.25 / 0.55, 1e-6)
	cd.tick(1.0)
	assert_bool(cd.is_ready(&"fire")).is_true()
	assert_float(cd.fraction(&"fire")).is_equal(0.0)


func test_cooldown_belongs_to_the_ability_not_to_the_slot() -> void:
	# swapping what sits in a slot neither resets nor shares the cooldown: it is keyed by ability id
	var cd := AbilityCooldowns.new()
	var loadout := AbilityLoadout.new()
	cd.start(&"fire", 0.55)
	loadout.slots[0] = &"wind"  # swap fire out
	assert_bool(cd.is_ready(loadout.ability_at(0))).is_true()
	loadout.slots[0] = &"fire"  # and back in: still cooling
	assert_bool(cd.is_ready(loadout.ability_at(0))).is_false()


func test_the_default_loadout_has_three_slots() -> void:
	var loadout := AbilityLoadout.new()
	assert_array(loadout.slots).is_equal([&"fire", &"water", &"wind"])
	assert_str(String(loadout.ability_at(3))).is_empty()
	assert_str(String(loadout.ability_at(-1))).is_empty()


func _health(max_hp: int) -> Health:
	var health := Health.new()
	health.max_health = max_hp
	health.current_health = max_hp
	auto_free(health)
	return health


func test_whole_damage_behaves_like_before() -> void:
	var health := _health(3)
	health.apply_damage(1.0)
	assert_int(health.current_health).is_equal(2)


func test_fractional_damage_is_carried_between_hits() -> void:
	var health := _health(10)
	health.apply_damage(2.5)
	assert_int(health.current_health).is_equal(8)
	health.apply_damage(2.5)
	assert_int(health.current_health).is_equal(5)  # two 2.5 hits = 5 whole points
	health.apply_damage(1.5)
	health.apply_damage(1.5)
	assert_int(health.current_health).is_equal(2)


func test_the_killing_blow_rewards_the_source_once() -> void:
	var health := _health(3)
	var owner_node := Node.new()
	auto_free(owner_node)
	owner_node.add_child(health)
	var watcher := KillWatcher.new()
	auto_free(watcher)
	health.apply_damage(2.0, watcher)
	assert_int(watcher.kills).is_equal(0)
	health.apply_damage(2.0, watcher)
	assert_int(watcher.kills).is_equal(1)
	health.apply_damage(2.0, watcher)  # already dead: no second reward
	assert_int(watcher.kills).is_equal(1)
