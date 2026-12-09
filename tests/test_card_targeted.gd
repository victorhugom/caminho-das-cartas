## M3 revision (D-80): TARGETED abilities: the key opens a preparation, the left click confirms, the key / Esc / right
## button cancel. Resources are spent only on a valid confirmation (a test double stands in for a future card).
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
	def.mana_cost = 6.0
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


# ---- prepare, confirm, cancel ----


func _equip_blast() -> void:
	var ids: Array[StringName] = [&"fire", &"water", &"test_blast"]
	_equip(ids)
	_key(KEY_1)  # the previously selected shooting card


func test_a_targeted_ability_opens_a_preparation_that_spends_nothing() -> void:
	_equip_blast()
	_key(KEY_3)
	assert_str(_player.preparing_name).is_equal("test_blast")
	assert_bool(_player.card_aim.preview_active).is_true()
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_bool(_player.cooldowns.is_ready(&"test_blast")).is_true()
	assert_str(_player.orbit_card_name).is_equal("test_blast")
	assert_int(_blast.executed).is_equal(0)


func test_confirming_executes_spends_and_returns_to_the_previous_shooting_card() -> void:
	_equip_blast()
	_key(KEY_3)
	_click()
	assert_int(_blast.executed).is_equal(1)
	assert_float(_player.mana.maximum - _player.mana.current).is_equal_approx(6.0, 1e-4)
	assert_float(_player.cooldowns.remaining(&"test_blast")).is_equal_approx(2.0, 1e-4)
	assert_str(_player.preparing_name).is_equal("")
	assert_str(_player.selected_shot_name).is_equal("fire")
	assert_str(_player.orbit_card_name).is_equal("fire")
	# the targeted preview is gone; what shows now is the selected Fire card's own meteor ring (Fogo V04)
	assert_bool(_player.card_aim.preview_active).is_true()
	assert_int(_player.card_aim.preview_style).is_equal(CardAim.PreviewStyle.METEOR)


func test_the_confirming_click_does_not_also_fire_the_selected_card() -> void:
	_equip_blast()
	_key(KEY_3)
	_click()
	assert_int(_player.shots_fired).is_equal(0)
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_true()
	assert_bool(_player._attack_held).is_false()
	_click()  # the next click is a normal shot again
	assert_int(_player.shots_fired).is_equal(1)


func test_cancelling_by_the_key_escape_or_right_button_costs_nothing() -> void:
	_equip_blast()
	_key(KEY_3)
	_key(KEY_3)  # the same key again
	assert_str(_player.preparing_name).is_equal("")
	_key(KEY_3)
	_key(KEY_ESCAPE)
	assert_str(_player.preparing_name).is_equal("")
	_key(KEY_3)
	var dash := InputEventAction.new()
	dash.action = &"ui_dash"
	dash.pressed = true
	_player._input(dash)
	assert_str(_player.preparing_name).is_equal("")
	assert_bool(_player.is_dashing).is_false()  # the right button cancelled, it did not dash
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_bool(_player.cooldowns.is_ready(&"test_blast")).is_true()
	assert_int(_blast.executed).is_equal(0)
	assert_str(_player.orbit_card_name).is_equal("fire")
	assert_int(_player.preparations_cancelled).is_equal(3)


func test_an_invalid_target_keeps_the_preparation_and_spends_nothing() -> void:
	_equip_blast()
	_blast.allowed = false
	_key(KEY_3)
	_click()
	assert_int(_blast.executed).is_equal(0)
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_str(_player.preparing_name).is_equal("test_blast")
	_player._refresh_preparation()
	assert_bool(_player.card_aim.preview_valid).is_false()
	_blast.allowed = true
	_click()
	assert_int(_blast.executed).is_equal(1)


func test_a_targeted_ability_cannot_be_prepared_without_mana_or_during_its_cooldown() -> void:
	_equip_blast()
	_player.mana.current = 5.0
	_key(KEY_3)
	assert_str(_player.preparing_name).is_equal("")
	assert_int(_player.mana_denied).is_equal(1)
	_player.mana.current = _player.mana.maximum
	_key(KEY_3)
	_click()
	_key(KEY_3)  # cooling down
	assert_str(_player.preparing_name).is_equal("")


func test_selecting_another_card_while_preparing_cancels_the_preparation() -> void:
	_equip_blast()
	_key(KEY_3)
	_key(KEY_2)
	assert_str(_player.preparing_name).is_equal("")
	assert_str(_player.selected_shot_name).is_equal("water")


func test_a_card_swapped_out_during_preparation_cancels_it() -> void:
	_equip_blast()
	_key(KEY_3)
	var ids: Array[StringName] = [&"fire", &"water", &"wind"]
	_equip(ids)
	assert_str(_player.preparing_name).is_equal("")
