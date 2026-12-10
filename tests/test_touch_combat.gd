## Android playtest V0.1, stage B: the touch router driving the REAL Player through TouchCombat. The touches here are
## SIMULATED (router calls); they do not replace a test on a physical device.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const O := Vector2(500, 300)

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _router: TouchAimRouter
var _combat: TouchCombat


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
	_player.debug_deck([&"basic", &"fire", &"water"], [])
	_player.mana.set_base_regen(0.0)
	_player.mana.current = 3.0
	_combat = TouchCombat.new(_player)
	_router = TouchAimRouter.new()
	_router.prepared.connect(func(c: int) -> void: _combat.begin(c))
	_router.aimed.connect(func(c: int, d: Vector2, s: float) -> void: _combat.aim(c, d, s))
	_router.fired.connect(func(c: int, d: Vector2) -> void: _combat.release_fire(c, d, 1.0))
	_router.cancelled.connect(func(c: int) -> void: _combat.release_neutral(c))
	_router.moved.connect(func(v: Vector2) -> void: _combat.set_move(v))


func after_test() -> void:
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


func _tick(seconds: float) -> void:
	_player.cooldowns.tick(seconds)
	_player.fire_cooldown_timer = maxf(_player.fire_cooldown_timer - seconds, 0.0)


func _flick(finger: int, pad: int, dir: Vector2) -> void:
	_router.press(finger, pad, O, 80.0)
	_router.drag(finger, O + dir * 70.0)
	_router.release(finger)


func test_pressing_and_dragging_never_fires_and_release_fires_exactly_once() -> void:
	_router.press(1, 0, O, 80.0)
	_router.drag(1, O + Vector2(0, 70))
	for i in 30:
		_tick(0.1)
		_player._update_firing(0.1)  # frames pass while the finger is held
	assert_int(_player.shots_fired).is_equal(0)
	assert_vector(_player.card_aim.aim_override).is_equal_approx(Vector2.DOWN, Vector2(0.001, 0.001))
	_router.release(1)
	assert_int(_player.shots_fired).is_equal(1)
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.DOWN, Vector2(0.01, 0.01))
	assert_vector(_player.card_aim.aim_override).is_equal(Vector2.ZERO)


func test_returning_to_the_neutral_zone_cancels_without_spending() -> void:
	var mana := _player.mana.current
	_router.press(1, 0, O, 80.0)
	_router.drag(1, O + Vector2(70, 0))
	_router.drag(1, O + Vector2(4, 0))
	_router.release(1)
	assert_int(_player.shots_fired).is_equal(0)
	assert_float(_player.mana.current).is_equal(mana)
	assert_int(CardCharges.unit_of(_player.run_cards, &"basic")).is_greater_equal(0)
	assert_int(_player.run_cards.charges.of(0)).is_equal(0)


func test_prepaid_charges_fire_by_touch_with_zero_mana() -> void:
	_flick(1, 0, Vector2.RIGHT)
	_tick(0.5)
	_player.mana.current = 0.0
	for i in 4:
		_flick(1, 0, Vector2.RIGHT)
		_tick(0.5)
	assert_int(_player.shots_fired).is_equal(5)
	_flick(1, 0, Vector2.RIGHT)  # a sixth needs a new payment and there is no mana
	assert_int(_player.shots_fired).is_equal(5)


func test_the_cooldown_blocks_a_second_flick_without_spending_a_charge() -> void:
	_flick(1, 0, Vector2.RIGHT)
	var left := _player.run_cards.charges.of(0)
	_flick(1, 0, Vector2.RIGHT)  # no time passed
	assert_int(_player.shots_fired).is_equal(1)
	assert_int(_player.run_cards.charges.of(0)).is_equal(left)


func test_movement_and_aiming_work_at_the_same_time() -> void:
	_router.press(0, TouchAimRouter.Pad.MOVE, Vector2(100, 500), 90.0)
	_router.drag(0, Vector2(100, 500) + Vector2(90, 0))
	assert_vector(_player.touch_move).is_equal_approx(Vector2.RIGHT, Vector2(0.001, 0.001))
	_player.handle_movement_input()
	assert_vector(_player.move_direction_vector).is_equal_approx(Vector2.RIGHT, Vector2(0.001, 0.001))
	_flick(1, 0, Vector2.UP)
	assert_int(_player.shots_fired).is_equal(1)
	assert_vector(_player.touch_move).is_equal_approx(Vector2.RIGHT, Vector2(0.001, 0.001))  # stick untouched
	_router.release(0)
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)


func test_an_open_menu_or_pause_never_fires_and_cancel_all_drops_the_preparation() -> void:
	_router.press(1, 0, O, 80.0)
	_router.drag(1, O + Vector2(70, 0))
	get_tree().paused = true
	_router.release(1)
	assert_int(_player.shots_fired).is_equal(0)
	get_tree().paused = false
	_router.press(2, 0, O, 80.0)
	_router.drag(2, O + Vector2(70, 0))
	_router.cancel_all()
	assert_int(_player.shots_fired).is_equal(0)
	assert_bool(_combat.is_preparing()).is_false()


func test_a_targeted_or_ground_card_is_placed_by_the_drag_distance() -> void:
	var fire := AbilityTuning.get_def(&"fire")
	assert_bool(fire.get_module().ground_point()).is_true()
	_router.press(1, 1, O, 80.0)
	_router.drag(1, O + Vector2(40, 0))  # half way
	var half := _player.card_aim.target_point().distance_to(_player.card_aim.orbit_center())
	_router.drag(1, O + Vector2(80, 0))
	var full := _player.card_aim.target_point().distance_to(_player.card_aim.orbit_center())
	assert_float(full).is_greater(half)
	_router.release(1)
	assert_float(_player.card_aim.aim_distance_override).is_equal(-1.0)


func test_each_card_is_its_own_control_and_there_is_no_basic_shot_button() -> void:
	_flick(1, 2, Vector2.LEFT)  # card 3 = water
	assert_str(String(_player.selected_shot)).is_equal("water")
	_tick(1.0)
	_flick(2, 0, Vector2.LEFT)  # card 1 = basic
	assert_str(String(_player.selected_shot)).is_equal("basic")


func test_touch_never_moves_the_mouse_aim() -> void:
	var event := InputEventMouseMotion.new()
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.position = Vector2(900, 100)
	_player.card_aim._input(event)
	assert_bool(_player.card_aim.mouse_active).is_false()
