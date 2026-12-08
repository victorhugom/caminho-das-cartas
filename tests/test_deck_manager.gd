## M3 final refinement (D-84): the deck screen (fan + 3 slots) and the deck rules behind it.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const LOBBY := "res://levels/lobby.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _screen: DeckManager


func before_test() -> void:
	Globals.run = null
	Globals.profile_store = ProfileStore.new("user://_test_deck_manager/profile.json")  # a journey may be saved
	Globals.playtest_reserve = true
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = LOBBY
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = Vector2(400, 400)
	_holder.add_child(_player)
	_screen = _player.deck_manager


func after_test() -> void:
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()
	Globals.run = null
	Globals.profile = null
	for file_name in DirAccess.get_files_at("user://_test_deck_manager"):
		DirAccess.remove_absolute("user://_test_deck_manager/" + file_name)
	DirAccess.remove_absolute("user://_test_deck_manager")
	Globals.profile_store = ProfileStore.new()


func _deck(equipped: Array[StringName], reserve: Array[StringName]) -> void:
	_player.run_cards.reset_build(equipped, reserve, 5)
	_screen.open()
	_screen._place_all(false)  # skip the opening flight: the cards rest at their homes


func _unit(id: StringName) -> int:
	for unit in _player.run_cards.owned.size():
		if _player.run_cards.owned[unit] == id and not _player.run_cards.equipped.has(unit):
			return unit
	return -1


func _center(unit: int) -> Vector2:
	var w := _screen.widget_of(unit)
	return w.get_transform() * (w.size / 2.0)


func test_a_production_run_starts_with_only_the_basic_card_and_empty_slots() -> void:
	Globals.profile = PlayerProfile.create_new()
	Globals.playtest_reserve = false
	Globals.start_new_run()
	var cards := Globals.run.cards
	assert_array(cards.owned).is_equal([&"basic"])
	assert_array(cards.equipped_ids()).is_equal([&"basic", &"", &""])
	assert_int(cards.capacity).is_equal(12)


func test_the_playtest_deck_keeps_the_existing_cards_available() -> void:
	Globals.start_new_run()
	var owned: Array = Globals.run.cards.owned
	for id: StringName in [&"basic", &"fire", &"water", &"wind", &"earth", &"life"]:
		assert_bool(owned.has(id)).is_true()


func test_the_screen_shows_one_widget_per_real_card_unit_and_the_capacity() -> void:
	_deck([&"basic", &"fire", &"water"], [&"wind", &"earth", &"life", &"fire", &"water"])
	assert_int(_screen._widgets.size()).is_equal(8)  # nothing duplicated for display
	assert_str(_screen.capacity_label.text).is_equal("Deck 8/12")


func test_the_screen_works_with_one_to_twelve_cards_and_empty_slots() -> void:
	for count in [1, 2, 5, 9, 12]:
		var reserve: Array[StringName] = []
		for i in count - 1:
			reserve.append(AbilityTuning.CARD_IDS[i % 5])
		_screen.close(false)
		_deck([&"basic", &"", &""], reserve)
		assert_int(_screen._widgets.size()).is_equal(count)
		assert_str(_screen.capacity_label.text).is_equal("Deck %d/12" % count)
		var viewport := get_viewport().get_visible_rect()
		for unit: int in _screen._widgets:
			var rect := Rect2(_screen.home_of(unit)["pos"], CardView.SIZE)
			assert_bool(viewport.grow(2.0).encloses(rect)).is_true()


func test_the_fan_adapts_spacing_and_tilt_to_the_card_count() -> void:
	var few := FanLayout.compute(3, 800.0, 84.0)
	var many := FanLayout.compute(12, 800.0, 84.0)
	assert_float(float(few[1]["x"]) - float(few[0]["x"])).is_greater(float(many[1]["x"]) - float(many[0]["x"]))
	assert_float(float(many[1]["x"]) - float(many[0]["x"])).is_less(84.0)  # 12 cards overlap partially
	assert_float(FanLayout.span(12, 800.0, 84.0)).is_less_equal(800.0 + 0.01)
	assert_float(float(many[0]["rot"])).is_less(float(few[0]["rot"]))  # more cards, wider fan (negative left tilt)
	assert_float(float(FanLayout.compute(1, 800.0, 84.0)[0]["rot"])).is_equal(0.0)


func test_dragging_a_card_from_the_fan_to_a_slot_equips_it() -> void:
	_deck([&"basic", &"fire", &"water"], [&"wind", &"earth"])
	var wind := _unit(&"wind")
	_screen.on_pointer_pressed(_center(wind))
	_screen.on_pointer_moved(_center(wind) + Vector2(40, 40))
	assert_int(_screen.dragging_unit).is_equal(wind)
	var slot_center := _screen.slot_panel(2).get_rect().get_center()
	_screen.on_pointer_moved(slot_center)
	_screen.on_pointer_released(slot_center)
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"basic", &"fire", &"wind"])
	assert_array(_player.run_cards.owned).contains([&"water"])  # the replaced card is back in the reserve, not lost
	assert_int(_screen.equips_done).is_equal(1)


func test_dragging_between_slots_swaps_and_back_to_the_fan_returns() -> void:
	_deck([&"basic", &"fire", &"water"], [&"wind"])
	_screen.drop(_player.run_cards.equipped[1], 2)
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"basic", &"water", &"fire"])
	_screen.drop(_player.run_cards.equipped[2], DeckManager.TARGET_RESERVE)
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"basic", &"water", &""])
	assert_int(_player.run_cards.reserve_units().size()).is_equal(2)
	assert_int(_player.run_cards.owned.size()).is_equal(4)  # same units: no card created or lost


func test_an_invalid_transfer_is_cancelled_and_changes_nothing() -> void:
	_deck([&"basic", &"fire", &"water"], [&"wind"])
	var before := _player.run_cards.equipped.duplicate()
	var wind := _unit(&"wind")
	_screen.on_pointer_pressed(_center(wind))
	_screen.on_pointer_moved(_center(wind) + Vector2(30, 0))
	var nowhere := Vector2(5, get_viewport().get_visible_rect().size.y - 60.0)
	_screen.on_pointer_released(nowhere)
	assert_array(_player.run_cards.equipped).is_equal(before)
	assert_int(_screen.cancels_done).is_equal(1)
	assert_int(_screen.dragging_unit).is_equal(-1)


func test_the_basic_card_is_an_ordinary_card_it_can_leave_the_hand_and_be_replaced() -> void:
	_deck([&"basic", &"fire", &"water"], [&"wind"])
	var basic := _player.run_cards.equipped[0]
	assert_int(_screen.drop(basic, DeckManager.TARGET_RESERVE)).is_equal(RunCardState.Result.OK)  # back to the reserve
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"", &"fire", &"water"])  # an empty slot, freely used
	assert_int(_screen.drop(_unit(&"wind"), 0)).is_equal(RunCardState.Result.OK)
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"wind", &"fire", &"water"])
	assert_int(_screen.drop(basic, 2)).is_equal(RunCardState.Result.OK)  # replaces water, which returns to the reserve
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"wind", &"fire", &"basic"])
	assert_int(_player.run_cards.owned.size()).is_equal(4)  # same units: nothing created or lost


func test_a_journey_cannot_start_without_a_shot_card_but_no_card_is_mandatory() -> void:
	_deck([&"basic", &"fire", &"life"], [&"wind"])
	_screen.drop(_unit(&"wind"), 1)  # fire leaves; wind is a shot too
	_screen.drop(_player.run_cards.equipped[0], DeckManager.TARGET_RESERVE)  # the basic card leaves as well
	assert_bool(_player.run_cards.hand_has_shot()).is_true()  # wind: any shot card will do
	_screen.drop(_player.run_cards.equipped[1], DeckManager.TARGET_RESERVE)  # wind leaves: only Vidinha is left
	assert_bool(_player.run_cards.hand_has_shot()).is_false()
	_screen._on_confirm_pressed()
	assert_bool(_player.run.build_confirmed).is_false()
	assert_int(_screen.denials_done).is_equal(1)
	assert_bool(_screen._confirm.disabled).is_true()
	_screen.drop(_unit(&"fire"), 0)
	_screen._on_confirm_pressed()
	assert_bool(_player.run.build_confirmed).is_true()


func test_click_to_equip_is_an_alternative_to_dragging() -> void:
	_deck([&"basic", &"", &""], [&"fire", &"wind"])
	_screen.click_unit(_unit(&"fire"))
	assert_int(_screen.selected_unit).is_equal(_unit(&"fire"))
	_screen.click_slot(1)
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"basic", &"fire", &""])
	assert_int(_screen.selected_unit).is_equal(-1)
	_screen.click_slot(1)  # an occupied slot selects its card ...
	_screen.click_reserve()  # ... and the fan area returns it
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"basic", &"", &""])


func test_hovering_a_card_lifts_scales_straightens_and_fronts_it_with_a_tooltip() -> void:
	_deck([&"basic", &"", &""], [&"fire", &"water", &"wind", &"earth"])
	_screen.on_pointer_moved(_center(_unit(&"water")))
	var unit := _screen.hover_unit
	assert_int(unit).is_greater_equal(0)
	var hover := _screen.home_of(unit)
	_screen.hover_unit = -1
	var rest := _screen.home_of(unit)
	assert_float(hover["pos"].y).is_less(rest["pos"].y)  # raised
	assert_float(float(hover["scale"])).is_greater(float(rest["scale"]))
	assert_float(absf(hover["rot"])).is_less(absf(rest["rot"]))  # less tilt
	assert_int(hover["z"]).is_greater(rest["z"])  # in front of the others
	assert_bool(_screen.tooltip.visible).is_true()


func test_the_tooltip_shows_name_rules_damage_mana_and_cooldown() -> void:
	var fire := DeckManager.tooltip_text(&"fire")
	for part in ["Fogo", "Dano 2.5", "Mana 12", "0.9", "Meteoro"]:
		assert_str(fire).contains(part)
	var life := DeckManager.tooltip_text(&"life")
	for part in ["Vidinha", "Cura 3 HP", "Mana 25", "8"]:
		assert_str(life).contains(part)
	assert_str(DeckManager.tooltip_text(&"earth")).contains("Dano 3")


func test_the_deck_cannot_exceed_twelve_and_the_indicator_says_so() -> void:
	var reserve: Array[StringName] = []
	for i in 11:
		reserve.append(&"fire")
	_deck([&"basic", &"", &""], reserve)
	assert_str(_screen.capacity_label.text).is_equal("Deck 12/12")
	assert_int(_player.run_cards.acquire(&"fire")).is_equal(RunCardState.Result.FULL)


func test_the_in_run_rules_are_untouched_the_tarot_swap_still_only_offers_three_options() -> void:
	_deck([&"basic", &"fire", &"water"], [&"wind", &"earth", &"life", &"fire", &"water"])
	_screen.close(false)
	var cards := _player.run_cards
	cards.open_draw()
	assert_int(cards.draw.options.size()).is_equal(3)
	assert_int(cards.swap(0, 0)).is_equal(RunCardState.Result.OK)  # the basic card can be swapped away
	assert_int(cards.swap(0, 1)).is_equal(RunCardState.Result.OK)


func test_closing_with_escape_does_not_confirm_and_confirming_keeps_empty_slots() -> void:
	Globals.profile = PlayerProfile.create_new()
	Globals.playtest_reserve = false
	Globals.start_new_run()
	_player.debug_reset_run(5)
	_player.run.build_confirmed = false
	_player.run_cards.reset_build([&"basic", &"", &""], [], 5)
	_screen.open()
	_screen.close(false)
	assert_bool(_player.run.build_confirmed).is_false()
	_screen.open()
	_screen._on_confirm_pressed()
	assert_bool(_player.run.build_confirmed).is_true()
	assert_array(_player.run_cards.equipped_ids()).is_equal([&"basic", &"", &""])
