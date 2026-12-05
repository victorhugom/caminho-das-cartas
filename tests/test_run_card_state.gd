## M3.3 rules of the deck/inventory/draw, with no scene: capacity, free first draw, paid shuffle, the swap rule and
## the bound of 6 cards seen between shuffles (property test with random sequences).
extends GdUnitTestSuite

const R := RunCardState.Result


func _state(seed_value := 1234) -> RunCardState:
	return RunCardState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.STARTING_RESERVE, seed_value)


func _fill(state: RunCardState) -> void:
	while not state.is_full():
		state.acquire(&"fire")


func test_a_new_run_has_three_equipped_and_a_reserve_within_capacity() -> void:
	var s := _state()
	assert_array(s.equipped_ids()).is_equal([&"fire", &"water", &"wind"])
	assert_int(s.owned.size()).is_equal(6)
	assert_int(s.reserve_units().size()).is_equal(3)
	assert_int(s.capacity).is_equal(12)
	assert_int(s.free_spaces()).is_equal(6)


func test_capacity_counts_the_equipped_cards_and_the_13th_is_refused() -> void:
	var s := _state()
	_fill(s)
	assert_int(s.owned.size()).is_equal(12)
	assert_int(s.reserve_units().size()).is_equal(9)  # nine reserve spaces once the three hand cards are inside
	assert_int(s.acquire(&"water")).is_equal(R.FULL)
	assert_int(s.owned.size()).is_equal(12)


func test_replace_when_full_loses_the_old_card_and_the_new_one_takes_its_role() -> void:
	var s := _state()
	_fill(s)
	var hand_unit := s.equipped[0]
	assert_int(s.replace_unit(hand_unit, &"wind")).is_equal(R.OK)
	assert_str(String(s.equipped_ids()[0])).is_equal("wind")
	assert_int(s.owned.size()).is_equal(12)
	assert_int(s.replace_unit(99, &"wind")).is_equal(R.BAD_UNIT)
	assert_int(s.replace_unit(0, &"earth")).is_equal(R.BAD_CARD)


func test_unknown_cards_are_rejected() -> void:
	var s := _state()
	assert_int(s.acquire(&"basic")).is_equal(R.BAD_CARD)  # the basic attack is not a card
	assert_int(s.acquire(&"nope")).is_equal(R.BAD_CARD)


func test_first_draw_is_free_and_gives_three_options_from_the_reserve() -> void:
	var s := _state()
	var res := s.open_draw()
	assert_int(res["result"]).is_equal(R.OK)
	assert_bool(res["created"]).is_true()
	assert_int(res["cost"]).is_equal(0)
	assert_int(s.draw.options.size()).is_equal(3)
	for unit in s.draw.options:
		assert_bool(s.equipped.has(unit)).is_false()  # never a card already in hand


func test_reopening_the_menu_never_renews_the_options() -> void:
	var s := _state()
	s.open_draw()
	var before := s.draw.options.duplicate()
	var id := s.draw.draw_id
	for i in 20:
		var res := s.open_draw()
		assert_bool(res["created"]).is_false()
		assert_int(res["cost"]).is_equal(0)
	assert_array(s.draw.options).is_equal(before)
	assert_int(s.draw.draw_id).is_equal(id)


func test_shuffle_costs_one_hp_and_changes_the_options_id() -> void:
	var s := _state()
	s.open_draw()
	var res := s.shuffle(5)
	assert_int(res["result"]).is_equal(R.OK)
	assert_int(res["cost"]).is_equal(1)
	assert_int(s.draw.draw_id).is_equal(2)
	assert_int(s.draw.shuffles).is_equal(1)


func test_shuffle_is_blocked_at_one_hp_without_cost_or_change() -> void:
	var s := _state()
	s.open_draw()
	var before := s.draw.options.duplicate()
	for hp in [1, 0]:
		var res := s.shuffle(hp)
		assert_int(res["result"]).is_equal(R.LOW_HP)
		assert_int(res["cost"]).is_equal(0)
	assert_array(s.draw.options).is_equal(before)
	assert_int(s.draw.shuffles).is_equal(0)
	assert_int(s.shuffle(2)["result"]).is_equal(R.OK)  # 2 HP is enough: it leaves 1


func test_shuffle_before_the_free_draw_is_refused_not_a_second_free_draw() -> void:
	var s := _state()
	assert_int(s.shuffle(9)["result"]).is_equal(R.NO_DRAW)


func test_after_the_free_draw_a_fresh_state_cannot_get_another_free_one() -> void:
	var s := _state()
	s.open_draw()
	s.draw.drawn = false  # the options were thrown away: the only way back is paying
	var res := s.open_draw()
	assert_int(res["result"]).is_equal(R.NEEDS_PAYMENT)
	assert_int(res["cost"]).is_equal(1)


func test_swap_is_a_permutation_the_hand_card_takes_the_options_place() -> void:
	var s := _state()
	s.open_draw()
	var option_unit := s.draw.options[1]
	var hand_unit := s.equipped[2]
	assert_int(s.swap(1, 2)).is_equal(R.OK)
	assert_int(s.equipped[2]).is_equal(option_unit)
	assert_int(s.draw.options[1]).is_equal(hand_unit)
	assert_int(s.owned.size()).is_equal(6)  # nothing created, nothing lost


func test_swap_back_restores_the_original_state() -> void:
	var s := _state()
	s.open_draw()
	var equipped := s.equipped.duplicate()
	var options := s.draw.options.duplicate()
	s.swap(0, 0)
	s.swap(0, 0)
	assert_array(s.equipped).is_equal(equipped)
	assert_array(s.draw.options).is_equal(options)


func test_swap_validates_its_arguments() -> void:
	var s := _state()
	assert_int(s.swap(0, 0)).is_equal(R.NO_DRAW)
	s.open_draw()
	assert_int(s.swap(0, 3)).is_equal(R.BAD_SLOT)
	assert_int(s.swap(0, -1)).is_equal(R.BAD_SLOT)
	assert_int(s.swap(3, 0)).is_equal(R.BAD_OPTION)
	assert_int(s.swap(-1, 0)).is_equal(R.BAD_OPTION)


func test_swapping_into_an_empty_hand_position_consumes_the_option() -> void:
	var s := RunCardState.new_run([&"fire", &"water"], [&"wind", &"fire", &"water"], 7)
	assert_int(s.equipped[2]).is_equal(-1)
	s.open_draw()
	assert_int(s.draw.options.size()).is_equal(3)
	assert_int(s.swap(0, 2)).is_equal(R.OK)
	assert_int(s.draw.options.size()).is_equal(2)
	assert_bool(s.equipped[2] >= 0).is_true()


func test_acquired_cards_enter_the_reserve_but_not_the_table() -> void:
	var s := _state()
	s.open_draw()
	var before := s.draw.options.duplicate()
	assert_int(s.acquire(&"wind")).is_equal(R.OK)
	assert_array(s.draw.options).is_equal(before)  # not visible until a paid shuffle


func test_property_between_shuffles_at_most_six_cards_are_ever_seen() -> void:
	# any sequence of swaps and reopenings: the units seen are always the same 6 (3 hand + 3 table)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for trial in 40:
		var s := RunCardState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.STARTING_RESERVE, trial + 1)
		for i in 6:
			s.acquire(AbilityTuning.CARD_IDS[rng.randi_range(0, 2)])
		s.open_draw()
		var seen := {}
		for unit in s.visible_units():
			seen[unit] = true
		for step in 60:
			match rng.randi_range(0, 2):
				0:
					s.swap(rng.randi_range(0, 2), rng.randi_range(0, 2))
				1:
					s.open_draw()
				2:
					s.swap(rng.randi_range(-1, 4), rng.randi_range(-1, 4))  # invalid ones included
			for unit in s.visible_units():
				seen[unit] = true
		assert_int(seen.size()).is_less_equal(6)
		assert_int(s.owned.size()).is_equal(12)  # conservation


func test_property_conservation_every_unit_is_in_exactly_one_place() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var s := _state()
	_fill(s)
	s.open_draw()
	for step in 100:
		if rng.randi_range(0, 4) == 0:
			s.shuffle(5)
		else:
			s.swap(rng.randi_range(0, 2), rng.randi_range(0, 2))
		var places := {}
		for unit in s.equipped:
			places[unit] = places.get(unit, 0) + 1
		for unit in s.draw.options:
			places[unit] = places.get(unit, 0) + 1
		for unit: int in places:
			assert_int(places[unit]).is_equal(1)  # never equipped twice, never also on the table


func test_a_paid_shuffle_may_show_other_cards_and_never_the_hand() -> void:
	var s := _state()
	_fill(s)
	s.open_draw()
	for i in 30:
		s.shuffle(9)
		assert_int(s.draw.options.size()).is_equal(3)
		for unit in s.draw.options:
			assert_bool(s.equipped.has(unit)).is_false()


func test_the_draw_is_a_pure_function_of_the_persisted_seed() -> void:
	var a := _state(555)
	var b := _state(555)
	a.open_draw()
	b.open_draw()
	assert_array(a.draw.options).is_equal(b.draw.options)
	a.shuffle(9)
	b.shuffle(9)
	assert_array(a.draw.options).is_equal(b.draw.options)


func test_save_and_load_keep_the_draw_so_a_reload_cannot_reroll() -> void:
	var s := _state(321)
	s.open_draw()
	s.swap(0, 1)
	var json := JSON.stringify(s.to_dict())
	var loaded := RunCardState.from_dict(JSON.parse_string(json))
	assert_array(loaded.owned).is_equal(s.owned)
	assert_array(loaded.equipped).is_equal(s.equipped)
	assert_array(loaded.draw.options).is_equal(s.draw.options)
	assert_int(loaded.draw.draw_id).is_equal(s.draw.draw_id)
	assert_bool(loaded.draw.free_used).is_true()
	assert_bool(loaded.open_draw()["created"]).is_false()
	assert_int(loaded.open_draw()["cost"]).is_equal(0)


func test_loading_corrupt_data_never_exceeds_capacity_or_references_missing_units() -> void:
	var data := {
		"capacity": 4,
		"owned": ["fire", "fire", "water", "wind", "fire", "bogus"],
		"equipped": [0, 9, 2],
		"draw": {"drawn": true, "options": [1, 7, 0, 3]}
	}
	var s := RunCardState.from_dict(data)
	assert_int(s.owned.size()).is_equal(4)
	assert_int(s.equipped[1]).is_equal(-1)
	for unit in s.draw.options:
		assert_bool(unit >= 0 and unit < 4 and not s.equipped.has(unit)).is_true()


func test_duplicate_cards_share_one_cooldown_so_they_give_no_extra_fire_rate() -> void:
	var s := RunCardState.new_run([&"fire", &"fire", &"fire"], [], 1)
	var cd := AbilityCooldowns.new()
	cd.start(s.equipped_ids()[0], 0.55)
	for id in s.equipped_ids():
		assert_bool(cd.is_ready(id)).is_false()  # all three copies are the same ability: one cooldown
