## M3.3/M3.4 on a real Player: the draw menu, its slow motion and its anti-abuse rules.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player


func before_test() -> void:
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_RESERVE, 4242)
	Globals.run.mana.set_capacity(10.0)  # gameplay test, not an economy one: every card is affordable
	Globals.run.mana.current = 10.0
	Globals.run.build_confirmed = true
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


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()
	Globals.run = null


func test_the_ritual_timings_are_the_specified_ones() -> void:
	assert_float(AbilityTuning.RITUAL_SHUFFLE).is_equal(0.30)
	assert_float(AbilityTuning.RITUAL_DEAL).is_equal(0.35)
	assert_float(AbilityTuning.RITUAL_REVEAL).is_equal(0.15)
	(
		assert_float(AbilityTuning.RITUAL_SHUFFLE + AbilityTuning.RITUAL_DEAL + AbilityTuning.RITUAL_REVEAL)
		. is_equal_approx(0.8, 1e-6)
	)
	assert_float(AbilityTuning.RITUAL_SLOW_MOTION).is_equal(0.2)


func test_the_player_shares_the_run_state_and_mirrors_the_hand() -> void:
	assert_object(_player.run_cards).is_same(Globals.run.cards)
	assert_array(_player.loadout.slots).is_equal([&"fire", &"water", &"wind"])


func test_opening_really_pauses_the_game_and_closing_resumes_it() -> void:
	_player.ritual.open()
	assert_bool(_player.is_menu_open()).is_true()
	assert_bool(get_tree().paused).is_true()  # Sprint 10: the card inventory is the pause menu
	assert_float(Engine.time_scale).is_equal(1.0)  # no slow motion any more: the world is stopped, not slowed
	assert_int(_player.ritual.process_mode).is_equal(Node.PROCESS_MODE_ALWAYS)
	_player.ritual.close()
	assert_bool(_player.is_menu_open()).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)


func test_tab_and_esc_close_the_menu_and_the_pause_state_is_restored() -> void:
	_player.ritual.open()
	for action in ["ui_draw_cards", "ui_pause"]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = true
		_player.ritual._input(ev)
		assert_bool(_player.is_menu_open()).is_false()
		assert_bool(get_tree().paused).is_false()
		_player.ritual.open()
	_player.ritual.close()
	get_tree().paused = true  # an outer pause must survive opening and closing
	_player.ritual.open()
	_player.ritual.close()
	assert_bool(get_tree().paused).is_true()
	get_tree().paused = false


func test_the_pause_options_are_inside_the_menu_and_the_mana_has_no_number() -> void:
	_player.ritual.open()
	var row := _player.ritual.get_node("Root/PauseOptions") as Control
	assert_bool(row.visible).is_true()
	assert_int(row.get_child_count()).is_equal(4)  # Tela cheia, Áudio, Reiniciar, Voltar ao Lobby
	assert_bool("mana_label" in _player.ability_hud).is_false()
	_player.ritual.close()


func test_the_slow_motion_is_configurable_and_can_be_off() -> void:
	assert_float(_player.ritual.slow_motion).is_equal(1.0)  # off by default (real pause)
	_player.ritual.slow_motion = 1.0
	_player.ritual.open()
	assert_float(Engine.time_scale).is_equal(1.0)
	_player.ritual.close()
	_player.ritual.slow_motion = 0.5
	_player.ritual.open()
	assert_float(Engine.time_scale).is_equal(0.5)
	_player.ritual.close()
	assert_float(Engine.time_scale).is_equal(1.0)


func test_freeing_the_player_with_the_menu_open_never_leaves_the_game_paused() -> void:
	_player.ritual.open()
	assert_bool(get_tree().paused).is_true()
	_player.free()
	assert_float(Engine.time_scale).is_equal(1.0)
	assert_bool(get_tree().paused).is_false()


func test_dying_closes_the_menu() -> void:
	_player.ritual.open()
	_player._on_health_empty()
	assert_bool(_player.is_menu_open()).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)


func test_while_the_menu_is_open_nothing_can_be_fired_or_cast() -> void:
	_player.ritual.open()
	var mana := _player.mana.current
	assert_bool(_player.try_fire()).is_false()
	for slot in 3:
		assert_bool(_player.cast_slot(slot)).is_false()
	assert_int(_player.shots_fired).is_equal(0)
	assert_float(_player.mana.current).is_equal(mana)
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_true()
	_player.ritual.close()
	assert_bool(_player.cast_slot(0)).is_true()  # and everything works again afterwards


func test_opening_and_closing_does_not_touch_mana_or_cooldowns() -> void:
	assert_bool(_player.cast_slot(0)).is_true()
	var mana := _player.mana.current
	var remaining := _player.cooldowns.remaining(&"fire")
	for i in 5:
		_player.ritual.open()
		_player.ritual.close()
	assert_float(_player.mana.current).is_equal(mana)  # no free regeneration, no reset
	assert_float(_player.cooldowns.remaining(&"fire")).is_equal(remaining)


func test_the_first_open_is_the_free_draw_and_reopening_never_rerolls() -> void:
	var hp := _player.health.current_health
	_player.ritual.open()
	var options := _player.run_cards.draw.options.duplicate()
	assert_int(options.size()).is_equal(3)
	assert_int(_player.ritual.plays).is_equal(1)
	_player.ritual.close()
	for i in 10:
		_player.ritual.open()
		_player.ritual.close()
	assert_array(_player.run_cards.draw.options).is_equal(options)
	assert_int(_player.ritual.plays).is_equal(1)  # the ritual animation never replays for free
	assert_int(_player.health.current_health).is_equal(hp)


func test_a_paid_shuffle_costs_one_hp_and_plays_the_ritual_again() -> void:
	_player.ritual.open()
	_player.ritual.busy = false
	var hp := _player.health.current_health
	_player.ritual._on_shuffle_pressed()
	assert_int(_player.health.current_health).is_equal(hp - 1)
	assert_int(_player.run_cards.draw.shuffles).is_equal(1)
	assert_int(_player.ritual.plays).is_equal(2)


func test_shuffle_is_blocked_at_one_hp_and_changes_nothing() -> void:
	_player.ritual.open()
	_player.ritual.busy = false
	_player.health.current_health = 1
	var options := _player.run_cards.draw.options.duplicate()
	_player.ritual._on_shuffle_pressed()
	assert_int(_player.health.current_health).is_equal(1)
	assert_array(_player.run_cards.draw.options).is_equal(options)
	assert_int(_player.run_cards.draw.shuffles).is_equal(0)
	assert_str(_player.ritual.last_message).is_equal("blocked")


func test_swapping_keeps_cooldowns_and_the_hand_follows_into_the_loadout() -> void:
	assert_bool(_player.cast_slot(0)).is_true()  # fire cooling
	var remaining := _player.cooldowns.remaining(&"fire")
	_player.ritual.open()
	_player.ritual.busy = false
	var incoming := _player.run_cards.option_ids()[0]
	_player.ritual._on_option_clicked(0)
	_player.ritual._on_slot_clicked(0)  # replaces the fire in hand 1
	assert_str(String(_player.loadout.ability_at(0))).is_equal(String(incoming))
	assert_float(_player.cooldowns.remaining(&"fire")).is_equal(remaining)  # fire went to the table, not reset
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_false()
	assert_int(_player.ritual.swaps_done).is_equal(1)


func test_a_swap_does_not_destroy_cards() -> void:
	_player.ritual.open()
	_player.ritual.busy = false
	var size := _player.run_cards.owned.size()
	_player.ritual._on_option_clicked(1)
	_player.ritual._on_slot_clicked(2)
	assert_int(_player.run_cards.owned.size()).is_equal(size)
	_player.cast_slot(0)
	_player.cast_slot(1)
	assert_int(_player.run_cards.owned.size()).is_equal(size)  # using abilities never consumes a card


func test_a_full_inventory_asks_replace_or_refuse() -> void:
	var rc := _player.run_cards
	while not rc.is_full():
		rc.acquire(&"fire")
	var before := rc.owned.duplicate()
	_player.acquire_card(&"wind")
	assert_str(String(_player.pending_card)).is_equal("wind")
	assert_bool(_player.ritual.is_open).is_true()
	assert_int(_player.ritual.mode).is_equal(TarotRitual.Mode.REPLACE)
	_player.ritual._on_refuse_pressed()  # refuse: nothing changes
	assert_array(rc.owned).is_equal(before)
	assert_str(String(_player.pending_card)).is_empty()
	_player.acquire_card(&"wind")
	_player.ritual._on_replace_clicked(5)  # replace unit 5
	assert_str(String(rc.owned[5])).is_equal("wind")
	assert_int(rc.owned.size()).is_equal(12)
	assert_bool(_player.ritual.is_open).is_false()


func test_a_card_found_with_room_goes_to_the_reserve_silently() -> void:
	_player.acquire_card(&"water")
	assert_int(_player.run_cards.owned.size()).is_equal(7)
	assert_bool(_player.ritual.is_open).is_false()


func test_unmapped_legacy_cards_are_ignored() -> void:
	_player.acquire_card(&"")
	_player.acquire_card(&"transform")  # the Transform card belongs to M5: still unmapped
	assert_int(_player.run_cards.owned.size()).is_equal(6)
