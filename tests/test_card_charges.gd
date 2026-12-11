## Android playtest V0.1, stage A: the universal charge system (one mana payment = N uses) on a real Player.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player


func before_test() -> void:
	Globals.run = RunState.new_run()
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = Vector2(400, 400)
	_holder.add_child(_player)
	_player.card_aim.aim_direction = Vector2.RIGHT
	_player.debug_deck([&"basic", &"fire", &"water"], [&"wind", &"earth", &"life"])
	_player.mana.set_base_regen(0.0)
	_player.mana.current = 3.0


func after_test() -> void:
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


func _tick(seconds: float) -> void:
	_player.cooldowns.tick(seconds)
	_player.fire_cooldown_timer = maxf(_player.fire_cooldown_timer - seconds, 0.0)


func _fire() -> bool:
	var ok := _player.cast_slot(0)
	_tick(0.5)
	return ok


func _charges() -> int:
	return _player.run_cards.charges.of(CardCharges.unit_of(_player.run_cards, &"basic"))


func test_the_basic_card_is_configured_for_five_shots_per_mana() -> void:
	var def := AbilityTuning.get_def(&"basic")
	assert_int(def.charges_per_activation).is_equal(5)
	assert_float(def.mana_cost).is_equal(1.0)
	assert_float(def.cooldown).is_equal(0.5)


func test_one_mana_pays_exactly_five_shots_and_the_sixth_pays_again() -> void:
	var expected := [[2.0, 4], [2.0, 3], [2.0, 2], [2.0, 1], [2.0, 0], [1.0, 4]]
	for row in expected:
		assert_bool(_fire()).is_true()
		assert_float(_player.mana.current).is_equal_approx(row[0], 1e-4)
		assert_int(_charges()).is_equal(row[1])
	assert_int(_player.shots_fired).is_equal(6)


func test_prepaid_charges_work_with_zero_mana() -> void:
	assert_bool(_fire()).is_true()
	_player.mana.current = 0.0
	for i in 4:
		assert_bool(_fire()).is_true()
	assert_int(_charges()).is_equal(0)
	assert_bool(_fire()).is_false()  # a new batch needs mana
	assert_int(_charges()).is_equal(0)


func test_an_invalid_attempt_spends_nothing() -> void:
	_player.mana.current = 0.0
	assert_bool(_player.cast_slot(0)).is_false()
	assert_float(_player.mana.current).is_equal(0.0)
	assert_int(_charges()).is_equal(0)
	_player.mana.current = 3.0
	assert_bool(_player.cast_slot(0)).is_true()
	var before := _charges()
	assert_bool(_player.cast_slot(0)).is_false()  # cooldown still running
	assert_int(_charges()).is_equal(before)
	assert_float(_player.mana.current).is_equal_approx(2.0, 1e-4)


func test_the_cooldown_stops_early_shots_from_burning_charges() -> void:
	assert_bool(_player.cast_slot(0)).is_true()
	for i in 10:
		assert_bool(_player.cast_slot(0)).is_false()
	assert_int(_charges()).is_equal(4)


func test_a_swapped_out_card_loses_its_charges_and_does_not_get_them_back() -> void:
	assert_bool(_fire()).is_true()
	var unit := CardCharges.unit_of(_player.run_cards, &"basic")
	assert_int(_player.run_cards.charges.of(unit)).is_equal(4)
	_player.run_cards.unequip(0)
	assert_int(_player.run_cards.charges.of(unit)).is_equal(0)
	_player.run_cards.equip(unit, 0)  # comes back to the hand: old charges must not reappear
	assert_int(_player.run_cards.charges.of(unit)).is_equal(0)


func test_replacing_a_unit_never_inherits_charges() -> void:
	assert_bool(_fire()).is_true()
	var unit := CardCharges.unit_of(_player.run_cards, &"basic")
	assert_int(_player.run_cards.replace_unit(unit, &"water")).is_equal(RunCardState.Result.OK)
	assert_int(_player.run_cards.charges.of(unit)).is_equal(0)


func test_charges_are_per_unit_not_per_shared_definition() -> void:
	var state := RunCardState.new_run([&"basic", &"basic", &"fire"], [])
	state.charges.grant(0, 5)
	assert_int(state.charges.of(0)).is_equal(5)
	assert_int(state.charges.of(1)).is_equal(0)
	assert_bool(state.charges.consume(0)).is_true()
	assert_int(state.charges.of(1)).is_equal(0)


func test_granting_replaces_the_batch_so_charges_never_accumulate() -> void:
	var state := RunCardState.new_run([&"basic", &"fire", &"water"], [])
	state.charges.grant(0, 5)
	state.charges.grant(0, 5)
	assert_int(state.charges.of(0)).is_equal(5)
	assert_bool(state.charges.consume(2)).is_false()


func test_a_reload_restores_paid_charges_but_cannot_duplicate_or_inflate_them() -> void:
	# Save V0.5: the paid, partly used batch survives save/load (details in tests/test_save_v05_charges.gd)
	var state := RunCardState.new_run([&"basic", &"fire", &"water"], [])
	state.charges.grant(0, 4)
	var loaded := RunCardState.from_dict(state.to_dict())
	assert_int(loaded.charges.of(0)).is_equal(4)
	state.charges.grant(0, 5)  # a whole unused batch is not a state a paid use can leave: it is never restored above it
	assert_int(RunCardState.from_dict(state.to_dict()).charges.of(0)).is_equal(4)


func test_removing_a_unit_shifts_the_charges_of_the_others() -> void:
	var state := RunCardState.new_run([&"fire", &"basic", &"water"], [])
	state.charges.grant(1, 4)
	state.remove_unit(0)
	assert_int(state.charges.of(0)).is_equal(4)
	assert_int(state.charges.of(1)).is_equal(0)


func test_a_card_with_one_charge_keeps_its_classic_behaviour() -> void:
	var fire := AbilityTuning.get_def(&"fire")
	assert_int(fire.charges_per_activation).is_equal(1)
	_player.mana.current = 10.0
	_player.mana.maximum = 10.0
	var before := _player.mana.current
	assert_bool(_player.cast_slot(1)).is_true()
	assert_float(before - _player.mana.current).is_equal_approx(fire.mana_cost, 1e-4)
	assert_int(_player.run_cards.charges.of(CardCharges.unit_of(_player.run_cards, &"fire"))).is_equal(0)


func test_the_basic_card_can_be_replaced_and_a_build_can_do_without_it() -> void:
	var unit := CardCharges.unit_of(_player.run_cards, &"basic")
	assert_int(_player.run_cards.replace_unit(unit, &"earth")).is_equal(RunCardState.Result.OK)
	assert_int(CardCharges.unit_of(_player.run_cards, &"basic")).is_equal(-1)
	assert_int(RunCardState.SHUFFLE_HP_COST).is_equal(1)
