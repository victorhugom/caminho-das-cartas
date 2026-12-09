## M3 close-out (D-88/D-89): no dead ends without a mandatory card, and the four card categories.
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


func after_test() -> void:
	AbilityTuning.unregister(&"test_unlock")
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


func test_there_are_four_card_categories_and_unlock_is_reserved_for_m5() -> void:
	assert_array(AbilityDef.Kind.keys()).is_equal(["SHOT", "INSTANT", "TARGETED", "UNLOCK"])
	var def := AbilityDef.new()
	def.kind = AbilityDef.Kind.UNLOCK
	assert_bool(def.is_shot()).is_false()
	assert_bool(def.needs_aim()).is_false()
	assert_str(CardView.kind_caption(def)).contains("desbloqueio")


func test_an_unlock_card_only_starts_a_hold_and_spends_nothing() -> void:
	var def := AbilityDef.new()
	def.id = &"test_unlock"
	def.display_name = "Teste"
	def.kind = AbilityDef.Kind.UNLOCK
	def.mana_cost = 10.0
	def.card_art = AbilityTuning.get_def(&"wind").card_art
	AbilityTuning.register(def)
	_player.debug_deck([&"fire", &"test_unlock", &""], [])
	assert_bool(_player.press_slot(1)).is_true()  # M4.4: the key starts the 0.5 s hold; nothing happens until it ends
	assert_bool(_player.upgrade_activator.is_holding).is_true()
	_player.upgrade_activator.release(1)  # letting go cancels: no card was used
	assert_bool(_player.upgrade_activator.is_holding).is_false()
	assert_float(_player.mana.current).is_equal(AbilityTuning.MAX_MANA)
	assert_int(_player.abilities_cast).is_equal(0)
	assert_str(_player.selected_shot_name).is_equal("fire")  # the selected shot is untouched


func test_the_hand_always_keeps_a_shot_card_during_the_journey() -> void:
	var cards := _player.run_cards
	cards.reset_build([&"fire", &"", &""], [&"life", &"life", &"life"], 3)
	cards.open_draw()
	assert_int(cards.swap(0, 0)).is_equal(RunCardState.Result.NO_SHOT)
	assert_array(cards.equipped_ids()).is_equal([&"fire", &"", &""])  # nothing changed
	assert_int(cards.replace_unit(0, &"life")).is_equal(RunCardState.Result.NO_SHOT)
	assert_str(String(cards.owned[0])).is_equal("fire")
	assert_int(cards.swap(0, 1)).is_equal(RunCardState.Result.OK)


func test_no_particular_card_is_mandatory_any_shot_card_satisfies_the_rule() -> void:
	var cards := _player.run_cards
	cards.reset_build([&"basic", &"", &""], [&"earth", &"water", &"wind"], 3)
	cards.equip(cards.owned.find(&"earth"), 1)
	assert_int(cards.unequip(0)).is_equal(RunCardState.Result.OK)  # the basic card leaves the hand
	assert_bool(cards.hand_has_shot()).is_true()  # earth is enough
	assert_array(cards.equipped_ids()).is_equal([&"", &"earth", &""])


func test_the_selected_shot_falls_back_to_another_shot_card_never_to_an_outside_attack() -> void:
	_player.debug_deck([&"fire", &"water", &""], [&"basic"])
	_player.press_slot(1)
	assert_str(_player.selected_shot_name).is_equal("water")
	_player.debug_deck([&"fire", &"", &""], [&"water"])
	assert_str(_player.selected_shot_name).is_equal("fire")  # water left the hand: the first shot card is selected
	_player.debug_deck([&"life", &"", &""], [&"fire"])
	assert_str(_player.selected_shot_name).is_equal("")  # no shot card: nothing to fire, no hidden basic attack
	assert_bool(_player.try_fire()).is_false()


func test_mana_can_never_block_the_game_every_card_is_affordable_and_regenerates() -> void:
	var ids := AbilityTuning.CARD_IDS.duplicate()
	ids.append(AbilityTuning.BASIC)
	var pool := ManaPool.new()
	pool.set_capacity(AbilityTuning.MANA_MAX_CAPACITY)  # a card may cost more than the starting 3: never more than 10
	for id: StringName in ids:
		var def := AbilityTuning.get_def(id)
		assert_float(def.mana_cost).is_less_equal(AbilityTuning.MANA_MAX_CAPACITY)
		pool.current = 0.0
		var seconds := def.mana_cost / AbilityTuning.MANA_REGEN_PER_SECOND
		pool.tick(seconds + 0.01)
		assert_bool(pool.can_spend(def.mana_cost)).is_true()
	assert_float(AbilityTuning.MANA_REGEN_PER_SECOND).is_greater(0.0)
