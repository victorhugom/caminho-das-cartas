## Mana economy V01 (Sprint 05, D-115): the pool rules, generic and parametrized over capacities and rates. Pure
## logic, no scenes: whole-unit costs, continuous regeneration, the hard cap, capacity that grows empty, modifiers.
extends GdUnitTestSuite

const CAPACITIES := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
const RATES := [0.25, 0.5, 1.0, 2.0]


func test_a_new_pool_matches_the_approved_rules() -> void:
	var pool := ManaPool.new()
	assert_float(pool.maximum).is_equal(3.0)
	assert_float(pool.current).is_equal(3.0)
	assert_float(pool.hard_cap).is_equal(10.0)
	assert_float(pool.regen_rate()).is_equal(0.5)  # 1 unit every 2 seconds


func test_regeneration_never_exceeds_the_unlocked_capacity_whatever_the_capacity_or_rate() -> void:
	for capacity: int in CAPACITIES:
		for rate: float in RATES:
			var pool := ManaPool.new(float(capacity), rate)
			pool.current = 0.0
			var seconds := float(capacity) / rate
			for i in int(seconds * 10.0) + 20:
				pool.tick(0.1)
				assert_float(pool.current).is_less_equal(pool.maximum)
			assert_float(pool.current).override_failure_message("capacity %d rate %s" % [capacity, rate]).is_equal(
				float(capacity)
			)


func test_regeneration_is_continuous_and_exactly_rate_times_time() -> void:
	for rate: float in RATES:
		var pool := ManaPool.new(10.0, rate)
		pool.current = 0.0
		pool.tick(3.0)
		assert_float(pool.current).is_equal_approx(minf(3.0 * rate, 10.0), 1e-6)


func test_a_cost_needs_the_whole_balance_all_or_nothing() -> void:
	for cost in range(1, 11):
		var pool := ManaPool.new(10.0, 0.5)
		pool.current = float(cost) - 0.01
		assert_bool(pool.can_spend(float(cost))).is_false()
		assert_bool(pool.spend(float(cost))).is_false()
		assert_float(pool.current).is_equal_approx(float(cost) - 0.01, 1e-6)  # a refusal consumes nothing
		pool.current = float(cost)
		assert_bool(pool.spend(float(cost))).is_true()
		assert_float(pool.current).is_equal(0.0)


func test_whole_units_floor_the_balance() -> void:
	var pool := ManaPool.new()
	for value in [0.0, 0.99, 1.0, 2.5, 3.0]:
		pool.current = value
		assert_int(pool.whole_units()).is_equal(int(floorf(value)))


func test_capacity_grows_up_to_ten_and_the_new_unit_starts_empty() -> void:
	var pool := ManaPool.new()
	var seen: Array[float] = []
	pool.capacity_changed.connect(func(now: float, _old: float) -> void: seen.append(now))
	for expected in range(4, 11):
		assert_float(pool.expand_capacity(1.0)).is_equal(1.0)
		assert_float(pool.maximum).is_equal(float(expected))
		assert_float(pool.current).is_equal(3.0)  # nothing was added to the balance
	assert_float(pool.expand_capacity(1.0)).is_equal(0.0)  # the hard cap
	assert_float(pool.maximum).is_equal(10.0)
	assert_array(seen).has_size(7)
	pool.tick(14.0 + 1e-3)  # 7 units at 0.5/s
	assert_float(pool.current).is_equal(10.0)


func test_lowering_the_capacity_clamps_the_balance_and_set_capacity_rounds_and_clamps() -> void:
	var pool := ManaPool.new()
	pool.set_capacity(10.0)
	pool.current = 9.0
	pool.set_capacity(4.0)
	assert_float(pool.current).is_equal(4.0)
	pool.set_capacity(99.0)
	assert_float(pool.maximum).is_equal(10.0)
	pool.set_capacity(-5.0)
	assert_float(pool.maximum).is_equal(0.0)
	assert_float(pool.current).is_equal(0.0)


func test_regeneration_modifiers_combine_and_expire_on_the_game_clock() -> void:
	var pool := ManaPool.new(10.0, 0.5)
	pool.current = 0.0
	var rates: Array[float] = []
	pool.regen_changed.connect(func(rate: float) -> void: rates.append(rate))
	pool.scale_regen(2.0)  # permanent upgrade: x2
	assert_float(pool.regen_rate()).is_equal(1.0)
	pool.add_modifier(&"potion", 3.0, 2.0)  # temporary x3 for 2 s
	assert_float(pool.regen_rate()).is_equal(3.0)
	pool.tick(1.0)
	assert_float(pool.current).is_equal_approx(3.0, 1e-6)
	pool.tick(1.5)  # 1 s at x3 then the modifier ends and 0.5 s at x2... (expires after 2 s in total)
	assert_array(pool.modifier_ids()).is_empty()
	assert_float(pool.regen_rate()).is_equal(1.0)
	assert_float(rates[rates.size() - 1]).is_equal(1.0)
	pool.add_modifier(&"slow", 0.0)  # until cleared: stops regeneration
	assert_float(pool.regen_rate()).is_equal(0.0)
	pool.clear_modifiers()
	assert_float(pool.regen_rate()).is_equal(1.0)


func test_changing_the_base_rate_applies_at_once() -> void:
	var pool := ManaPool.new()
	pool.current = 0.0
	pool.set_base_regen(2.0)
	pool.tick(1.0)
	assert_float(pool.current).is_equal(2.0)
	pool.set_base_regen(-1.0)  # never negative
	assert_float(pool.regen_rate()).is_equal(0.0)


func test_instant_recovery_is_capped_and_reports_what_it_gave() -> void:
	var pool := ManaPool.new(5.0, 0.5)
	pool.current = 1.0
	assert_float(pool.restore(2.0)).is_equal(2.0)
	assert_float(pool.restore(99.0)).is_equal(2.0)  # only what fits
	assert_float(pool.current).is_equal(5.0)
	assert_float(pool.restore(1.0)).is_equal(0.0)


func test_spend_and_gain_signals_carry_the_real_amounts() -> void:
	var pool := ManaPool.new()
	var got: Array[float] = []
	var paid: Array[float] = []
	pool.gained.connect(func(amount: float, _source: StringName) -> void: got.append(amount))
	pool.spent.connect(func(amount: float) -> void: paid.append(amount))
	pool.spend(2.0)
	pool.tick(1.0)
	assert_array(paid).is_equal([2.0])
	assert_float(got[0]).is_equal_approx(0.5, 1e-6)


func test_the_hud_row_shows_exactly_the_unlocked_units_and_fills_them_in_order() -> void:
	for capacity: int in CAPACITIES:
		assert_int(ManaOrbs.orb_count(float(capacity))).is_equal(capacity)  # no locked slots, no placeholders
	for value in [0.0, 0.4, 1.0, 1.5, 2.9, 3.0]:
		var filled := 0.0
		for i in 3:
			filled += ManaOrbs.orb_fraction(value, i)
		assert_float(filled).is_equal_approx(value, 1e-6)  # the spheres add up to the true balance
	assert_float(ManaOrbs.orb_fraction(1.5, 0)).is_equal(1.0)
	assert_float(ManaOrbs.orb_fraction(1.5, 1)).is_equal(0.5)
	assert_float(ManaOrbs.orb_fraction(1.5, 2)).is_equal(0.0)


func test_the_hud_adds_a_sphere_when_the_capacity_grows_and_not_when_it_is_first_built() -> void:
	var pool := ManaPool.new()
	var orbs := ManaOrbs.new()
	add_child(orbs)
	orbs.bind(pool)
	assert_int(orbs.count).is_equal(3)
	assert_int(orbs.materialized).is_equal(0)
	pool.expand_capacity(1.0)
	orbs._process(0.01)
	assert_int(orbs.count).is_equal(4)
	assert_int(orbs.materialized).is_equal(1)
	assert_float(orbs.appear_of(3)).is_less(1.0)  # the new sphere grows in
	orbs._process(1.0)
	assert_float(orbs.appear_of(3)).is_equal(1.0)
	pool.set_capacity(10.0)
	orbs._process(0.01)
	assert_int(orbs.count).is_equal(10)
	assert_float(orbs.custom_minimum_size.x).is_less(300.0)  # ten spheres stay compact (native pixels)
	orbs.free()
