## M3 close-out (D-90): drag and drop in the draw ritual, the same interaction as the deck screen. The rule behind it
## is unchanged (RunCardState.swap: a permutation of the visible cards); click-click stays as the alternative.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _ritual: TarotRitual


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
	_ritual = _player.ritual


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()
	Globals.run = null


func _open() -> void:
	_ritual.open()
	_ritual.busy = false
	_ritual._show_table(false)  # the table at once (the opening animation reveals it after 0.65 s)


func _mid(top_left: Vector2) -> Vector2:
	return top_left + TarotRitual.CARD_SIZE / 2.0


## A real press-move-release pointer sequence from the revealed card `option` to `to` (a point).
func _drag(option: int, to: Vector2) -> void:
	var from := _mid(_ritual.option_position(option))
	_ritual.on_pointer_pressed(from)
	_ritual.on_pointer_moved(from + Vector2(12, 12))
	_ritual.on_pointer_moved(to)
	_ritual.on_pointer_released(to)


func test_dragging_a_revealed_card_onto_an_equipped_card_swaps_them() -> void:
	_open()
	var incoming := _player.run_cards.option_ids()[0]
	var outgoing := _player.run_cards.equipped_ids()[1]
	_drag(0, _mid(_ritual.hand_position(1)))
	assert_int(_ritual.drags_done).is_equal(1)
	assert_str(String(_player.loadout.ability_at(1))).is_equal(String(incoming))
	assert_bool(_player.run_cards.option_ids().has(outgoing)).is_true()  # the equipped card took its place on the table


func test_dragging_onto_an_empty_slot_equips_the_card_and_consumes_the_option() -> void:
	_player.run_cards.reset_build([&"fire", &"", &""], [&"water", &"wind", &"earth"], 9)
	_open()
	var before := _player.run_cards.option_ids().duplicate()
	_drag(1, _mid(_ritual.hand_position(2)))
	assert_str(String(_player.loadout.ability_at(2))).is_equal(String(before[1]))
	assert_int(_player.run_cards.option_ids().size()).is_equal(before.size() - 1)
	assert_int(_player.run_cards.owned.size()).is_equal(4)  # nothing created or destroyed


func test_a_drop_on_nothing_cancels_the_transfer_and_changes_nothing() -> void:
	_open()
	var hand := _player.run_cards.equipped.duplicate()
	var options := _player.run_cards.draw.options.duplicate()
	_drag(2, Vector2(5, 5))
	assert_array(_player.run_cards.equipped).is_equal(hand)
	assert_array(_player.run_cards.draw.options).is_equal(options)
	assert_int(_ritual.cancels_done).is_equal(1)
	assert_int(_ritual.drag_option).is_equal(-1)
	assert_int(_ritual.swaps_done).is_equal(0)


func test_a_swap_that_would_leave_no_shot_card_in_hand_is_refused_and_the_card_returns() -> void:
	_player.run_cards.reset_build([&"fire", &"", &""], [&"life", &"life", &"life"], 9)
	_open()
	_drag(0, _mid(_ritual.hand_position(0)))  # Vidinha over the only shot card
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"fire", &"", &""])
	assert_int(_ritual.swaps_done).is_equal(0)
	assert_int(_ritual.cancels_done).is_equal(1)
	# the refused card glides back to its place. NOT await_millis(): its Timer is pausable and the open ritual pauses the
	# tree, so it never fires (the old suite-wide hang). The UI tween runs in real time: wait real frames.
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 500:
		await get_tree().process_frame
	_drag(0, _mid(_ritual.hand_position(1)))  # an empty slot is fine: the shot card stays
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"fire", &"life", &""])


func test_cooldowns_and_the_visible_set_survive_a_drag_swap() -> void:
	assert_bool(_player.cast_slot(0)).is_true()
	var remaining := _player.cooldowns.remaining(&"fire")
	_open()
	var visible_before := _player.run_cards.visible_units().duplicate()
	visible_before.sort()
	_drag(0, _mid(_ritual.hand_position(0)))
	var visible_after := _player.run_cards.visible_units().duplicate()
	visible_after.sort()
	assert_array(visible_after).is_equal(visible_before)  # a permutation: nothing new is revealed
	assert_float(_player.cooldowns.remaining(&"fire")).is_equal(remaining)
	assert_int(_player.run_cards.option_ids().size()).is_less_equal(3)  # the reserve stays hidden


func test_click_click_still_works_and_so_does_clicking_an_empty_slot() -> void:
	_player.run_cards.reset_build([&"fire", &"", &""], [&"water", &"wind", &"earth"], 9)
	_open()
	var first := _mid(_ritual.option_position(0))
	_ritual.on_pointer_pressed(first)  # a press and release without moving is a click: it selects the card
	_ritual.on_pointer_released(first)
	assert_int(_ritual.selected_option).is_equal(0)
	var slot := _mid(_ritual.hand_position(1))
	_ritual.on_pointer_pressed(slot)  # ... and a click on the (empty) slot equips it
	_ritual.on_pointer_released(slot)
	assert_int(_ritual.swaps_done).is_equal(1)
	assert_str(String(_player.loadout.ability_at(1))).is_not_equal("")


func test_pointer_input_is_ignored_while_the_ritual_animation_plays() -> void:
	_ritual.open()
	_ritual.busy = true
	_drag(0, _mid(_ritual.hand_position(0)))
	assert_int(_ritual.drags_done + _ritual.swaps_done + _ritual.cancels_done).is_equal(0)
