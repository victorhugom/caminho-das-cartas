## M3 revision (D-80): the original cards under the mana economy. What keys 1/2/3 do depends on the card type:
## shots are SELECTED (left button fires), instant abilities act at once, targeted abilities open a preparation.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _blast: RecordingEffect


## Test double of a future directional card: registered from outside, the Player is not edited for it.
class RecordingEffect:
	extends AbilityEffect
	var executed := 0
	var allowed := true
	var last_target := Vector2.ZERO

	func can_use(_player: Node, _target: Vector2, _direction: Vector2) -> bool:
		return allowed

	func execute(_player: Node, target: Vector2, _direction: Vector2) -> void:
		executed += 1
		last_target = target


func before_test() -> void:
	Globals.run = RunState.new_run()  # the legacy test hand: fire, water, wind
	Globals.run.mana.set_capacity(10.0)  # gameplay test, not an economy one: every card is affordable
	Globals.run.mana.current = 10.0
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_blast = RecordingEffect.new()
	var def := AbilityDef.new()
	def.id = &"test_blast"
	def.display_name = "Teste"
	def.kind = AbilityDef.Kind.TARGETED
	def.mana_cost = 10.0
	def.cooldown = 2.0
	def.effect = _blast
	def.card_art = AbilityTuning.get_def(&"wind").card_art
	AbilityTuning.register(def)
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = Vector2(400, 400)
	_holder.add_child(_player)
	_player.card_aim.aim_direction = Vector2.RIGHT


func after_test() -> void:
	AbilityTuning.unregister(&"test_blast")
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


func _equip(ids: Array[StringName]) -> void:
	_player.run_cards.reset_build(ids, [], 7)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_player._input(event)


func _click() -> void:
	var event := InputEventAction.new()
	event.action = &"ui_attack"
	event.pressed = true
	_player._unhandled_input(event)
	_player._attack_held = false


func _tick(seconds: float) -> void:
	_player.mana.tick(seconds)
	_player.cooldowns.tick(seconds)
	_player.fire_cooldown_timer = maxf(_player.fire_cooldown_timer - seconds, 0.0)


# ---- shooting cards: select, then fire ------------------------------------------------------------------------------


func test_the_key_of_a_shooting_card_only_selects_it() -> void:
	_key(KEY_1)
	assert_str(_player.selected_shot_name).is_equal("fire")
	assert_int(_player.shots_fired).is_equal(0)
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_true()
	assert_int(_player.abilities_cast).is_equal(0)


func test_the_left_button_fires_the_selected_card_and_spends_its_own_mana_and_cooldown() -> void:
	_key(KEY_2)
	_click()
	assert_int(_player.shots_fired).is_equal(1)
	var water_cost := AbilityTuning.get_def(&"water").mana_cost
	assert_float(_player.mana.maximum - _player.mana.current).is_equal_approx(water_cost, 1e-4)
	assert_float(_player.cooldowns.remaining(&"water")).is_equal_approx(0.35, 1e-4)
	assert_float(_player.shooter.last_projectile.effective_damage()).is_equal_approx(1.5, 1e-6)


func test_every_shot_of_a_held_button_pays_mana_at_the_cards_cadence() -> void:
	_key(KEY_1)
	_click()
	_tick(0.91)  # Fogo V04: 0.90 s of cooldown
	assert_bool(_player._cast(_player.selected_shot, true)).is_true()
	var regenerated := 0.91 * AbilityTuning.MANA_REGEN_PER_SECOND
	# two Fogo casts of 4 units
	assert_float(_player.mana.maximum - _player.mana.current + regenerated).is_equal_approx(8.0, 1e-3)
	assert_bool(_player._cast(_player.selected_shot, true)).is_false()  # cooling down: silent, no denial counted
	assert_int(_player.mana_denied).is_equal(0)


func test_switching_between_shooting_cards_changes_what_the_button_fires() -> void:
	_key(KEY_1)
	_key(KEY_3)
	assert_str(_player.selected_shot_name).is_equal("wind")
	_click()
	assert_float(_player.shooter.last_projectile.effective_damage()).is_equal_approx(2.0, 1e-6)
	_key(KEY_2)
	_tick(0.0)
	assert_str(_player.selected_shot_name).is_equal("water")
	assert_int(_player.shot_selections).is_equal(3)


func test_cooldowns_are_kept_when_cards_are_swapped_in_and_out_of_selection() -> void:
	_key(KEY_1)
	_click()
	_key(KEY_2)
	_key(KEY_1)
	assert_float(_player.cooldowns.remaining(&"fire")).is_greater(0.4)
	_click()  # still cooling down: nothing leaves
	assert_int(_player.shots_fired).is_equal(1)


func test_a_selected_card_without_mana_does_not_fire_until_the_mana_regenerates() -> void:
	_key(KEY_1)
	_player.mana.current = 3.0
	_click()
	assert_int(_player.shots_fired).is_equal(0)
	assert_int(_player.mana_denied).is_equal(1)
	_player.mana.tick(2.5)  # +0.5 per second: no permanent block, any card becomes affordable again
	_click()
	assert_int(_player.shots_fired).is_equal(1)


func test_the_orbit_card_shows_the_original_art_of_the_active_card() -> void:
	for pair: Array in [[KEY_1, &"fire"], [KEY_2, &"water"], [KEY_3, &"wind"]]:
		_key(pair[0])
		await await_millis(300)  # the swap animation changes the art halfway
		var def := AbilityTuning.get_def(pair[1])
		assert_str(_player.orbit_card_name).is_equal(String(pair[1]))
		assert_object(_player.card_aim.orbit_art()).is_same(def.card_art)
		assert_str(def.card_art.resource_path).starts_with("res://assets/cards/")


func test_every_card_uses_art_that_already_existed_in_the_project() -> void:
	for id in AbilityTuning.CARD_IDS + [AbilityTuning.BASIC]:
		var def := AbilityTuning.get_def(id)
		assert_str(def.card_art.resource_path).starts_with("res://assets/cards/")
		assert_str(def.card_icon.resource_path).starts_with("res://assets/cards/")


func test_the_selected_shot_survives_a_scene_change_because_it_lives_in_the_run() -> void:
	_key(KEY_2)
	var second := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_holder.add_child(second)
	assert_str(second.selected_shot_name).is_equal("water")
	assert_str(second.orbit_card_name).is_equal("water")


func test_a_selected_card_that_leaves_the_hand_falls_back_to_the_first_shot_card_of_the_hand() -> void:
	_key(KEY_1)
	var ids: Array[StringName] = [&"water", &"wind", &"earth"]
	_equip(ids)
	assert_str(_player.selected_shot_name).is_equal("water")


# ---- instant abilities ----------------------------------------------------------------------------------------------


func test_an_instant_ability_acts_on_its_key_with_mana_cooldown_and_its_own_condition() -> void:
	var ids: Array[StringName] = [&"fire", &"water", &"life"]
	_equip(ids)
	_key(KEY_3)  # full health: the heal is refused and nothing is spent
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_int(_player.effects_refused).is_equal(1)
	_player.health.current_health = _player.health.max_health - 4
	_key(KEY_3)
	assert_int(_player.health.current_health).is_equal(_player.health.max_health - 1)
	assert_float(_player.mana.maximum - _player.mana.current).is_equal_approx(6.0, 1e-4)
	assert_float(_player.cooldowns.remaining(&"life")).is_equal_approx(8.0, 1e-4)
	_key(KEY_3)  # cooling down
	assert_int(_player.health.current_health).is_equal(_player.health.max_health - 1)
	assert_int(_player.instants_used).is_equal(1)
	assert_int(_player.shots_fired).is_equal(0)


func test_an_instant_ability_does_not_change_the_selected_shot() -> void:
	var ids: Array[StringName] = [&"fire", &"water", &"life"]
	_equip(ids)
	_key(KEY_2)
	_player.health.current_health = 1
	_key(KEY_3)
	assert_str(_player.selected_shot_name).is_equal("water")


func test_an_instant_ability_without_mana_is_refused_with_feedback() -> void:
	var ids: Array[StringName] = [&"fire", &"water", &"life"]
	_equip(ids)
	_player.health.current_health = 1
	_player.mana.current = 5.0
	_key(KEY_3)
	assert_int(_player.health.current_health).is_equal(1)
	assert_int(_player.mana_denied).is_equal(1)
	assert_str(String(_player.last_denied_id)).is_equal("life")


# ---- no conflicts ----


func test_keys_do_nothing_during_a_menu_a_dialog_or_pause() -> void:
	var dialog := Node.new()
	dialog.add_to_group("dialog")
	_holder.add_child(dialog)
	_key(KEY_2)
	assert_str(_player.selected_shot_name).is_equal("fire")  # the first shot card of the hand, unchanged
	dialog.free()
	get_tree().paused = true
	_key(KEY_2)
	assert_str(_player.selected_shot_name).is_equal("fire")
	get_tree().paused = false
	_key(KEY_2)
	assert_str(_player.selected_shot_name).is_equal("water")


func test_the_dash_still_works_when_nothing_is_being_prepared() -> void:
	var dash := InputEventAction.new()
	dash.action = &"ui_dash"
	dash.pressed = true
	_player._input(dash)
	assert_bool(_player.is_dashing).is_true()


func test_vidinha_heals_three_hp_and_never_above_the_maximum() -> void:
	var ids: Array[StringName] = [&"fire", &"water", &"life"]
	_equip(ids)
	var max_hp := _player.health.max_health
	_player.health.current_health = max_hp - 5
	_key(KEY_3)
	assert_int(_player.health.current_health).is_equal(max_hp - 2)  # exactly +3
	_player.cooldowns.tick(8.0)
	_player.mana.current = _player.mana.maximum
	_key(KEY_3)  # only 2 missing: the heal stops at the maximum
	assert_int(_player.health.current_health).is_equal(max_hp)
	assert_int(AbilityTuning.get_def(&"life").mana_cost as int).is_equal(6)
