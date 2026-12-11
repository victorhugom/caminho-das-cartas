## Save V0.5 - cargas pagas (limitacao conhecida da V0.1: eram perdidas ao salvar/carregar). Regras: o estado guarda
## SLOT + carta + restantes; o carregamento so aceita o que as regras poderiam ter produzido. Mana nao faz parte deste
## estado, entao salvar/carregar nunca devolve mana.
extends GdUnitTestSuite

# basic = 5 cargas por pagamento (cards/defs/basic.tres): sobra no maximo 4 depois do uso que as comprou


func _state() -> RunCardState:
	return RunCardState.new_run([&"basic", &"fire", &"water"], [])


func _roundtrip(state: RunCardState) -> RunCardState:
	return RunCardState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))


func test_paid_charges_survive_save_and_load() -> void:
	var state := _state()
	state.charges.grant(0, 4)
	assert_int(_roundtrip(state).charges.of(0)).is_equal(4)


func test_the_saved_charges_belong_to_the_card_and_slot_not_to_another_card() -> void:
	var state := _state()
	state.charges.grant(0, 3)
	var data := state.to_dict()
	data["owned"] = ["fire", "basic", "water"]  # a manipulated file swaps the cards: the entry no longer matches
	assert_int(RunCardState.from_dict(data).charges.of(0)).is_equal(0)
	assert_int(RunCardState.from_dict(data).charges.of(1)).is_equal(0)


func test_swapping_slots_after_a_reload_cannot_move_charges() -> void:
	var state := _state()
	state.charges.grant(0, 4)
	var loaded := _roundtrip(state)
	loaded.unequip(0)  # the unit leaves the hand: its charges are gone for good
	assert_int(loaded.charges.of(0)).is_equal(0)
	loaded.equip(0, 0)
	assert_int(loaded.charges.of(0)).is_equal(0)


func test_inflated_or_invalid_entries_are_clamped_or_ignored() -> void:
	var state := _state()
	state.charges.grant(0, 4)
	var data := state.to_dict()
	data["charges"] = [
		{"slot": 0, "card": "basic", "left": 99},
		{"slot": 0, "card": "basic", "left": 2},  # duplicate slot: ignored
		{"slot": 1, "card": "fire", "left": 3},  # fire has 1 charge per payment: nothing can be left over
		{"slot": 7, "card": "basic", "left": 3},
		{"slot": -1, "card": "basic", "left": 3},
		{"slot": 2, "card": "water", "left": -5},
		"garbage",
		{"slot": "x"},
	]
	var loaded := RunCardState.from_dict(data)
	assert_int(loaded.charges.of(0)).is_equal(4)
	assert_int(loaded.charges.of(1)).is_equal(0)
	assert_int(loaded.charges.of(2)).is_equal(0)


func test_a_card_that_left_the_hand_is_not_saved_with_charges() -> void:
	var state := _state()
	state.charges.grant(0, 4)
	state.unequip(0)
	assert_array(state.to_dict()["charges"]).is_empty()


func test_a_version_1_run_without_charges_loads_empty() -> void:
	var data := _state().to_dict()
	data["version"] = 1
	data.erase("charges")
	var loaded := RunCardState.from_dict(data)
	for unit in loaded.owned.size():
		assert_int(loaded.charges.of(unit)).is_equal(0)


func test_loading_does_not_refund_mana_and_the_next_use_still_pays() -> void:
	var state := _state()
	var mana := ManaPool.new()
	var def := AbilityTuning.get_def(&"basic")
	var before := mana.current
	var paid := CardCharges.pay(state, mana, def)  # buys a batch and uses one
	assert_float(paid).is_greater(-0.001)
	var after_first := mana.current
	var loaded := _roundtrip(state)
	assert_float(mana.current).is_equal(after_first)  # saving/loading never touches mana
	assert_float(after_first).is_less_equal(before)
	var left := loaded.charges.of(0)
	assert_int(left).is_equal(maxi(def.charges_per_activation - 1, 0))
	for i in left:
		assert_float(CardCharges.pay(loaded, mana, def)).is_equal(0.0)  # prepaid: free
	assert_float(mana.current).is_equal(after_first)
	CardCharges.pay(loaded, mana, def)  # the batch is over: a new payment
	if def.mana_cost > 0.0:
		assert_float(mana.current).is_less(after_first)  # the new batch is paid with mana again
	else:
		assert_float(mana.current).is_equal(after_first)
