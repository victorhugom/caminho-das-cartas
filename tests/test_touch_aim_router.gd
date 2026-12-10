## Android playtest V0.1, stage B: multitouch rules (pure logic, no device). Touch input here is SIMULATED.
extends GdUnitTestSuite

var _router: TouchAimRouter
var _fired: Array = []
var _cancelled: Array = []
var _moves: Array = []


func before_test() -> void:
	_router = TouchAimRouter.new()
	_fired.clear()
	_cancelled.clear()
	_moves.clear()
	_router.fired.connect(func(c: int, d: Vector2) -> void: _fired.append([c, d]))
	_router.cancelled.connect(func(c: int) -> void: _cancelled.append(c))
	_router.moved.connect(func(v: Vector2) -> void: _moves.append(v))


func test_a_card_fires_only_on_release_outside_the_neutral_zone() -> void:
	assert_bool(_router.press(0, 1, Vector2(500, 300), 80.0)).is_true()
	_router.drag(0, Vector2(500, 300) + Vector2(60, 0))
	assert_int(_fired.size()).is_equal(0)  # holding never fires
	_router.release(0)
	assert_int(_fired.size()).is_equal(1)
	assert_int(_fired[0][0]).is_equal(1)
	assert_vector(_fired[0][1]).is_equal_approx(Vector2.RIGHT, Vector2(0.001, 0.001))


func test_releasing_in_the_neutral_zone_cancels() -> void:
	_router.press(0, 0, Vector2.ZERO, 80.0)
	_router.drag(0, Vector2(60, 0))
	_router.drag(0, Vector2(5, 0))  # came back to the centre
	_router.release(0)
	assert_int(_fired.size()).is_equal(0)
	assert_array(_cancelled).contains_exactly([0])


func test_a_tap_without_dragging_cancels_and_aims_every_direction() -> void:
	_router.press(0, 2, Vector2.ZERO, 80.0)
	_router.release(0)
	assert_int(_fired.size()).is_equal(0)
	for deg in range(0, 360, 15):
		var v := Vector2.from_angle(deg_to_rad(deg)) * 70.0
		_router.press(0, 2, Vector2.ZERO, 80.0)
		_router.drag(0, v)
		_router.release(0)
	assert_int(_fired.size()).is_equal(24)
	for i in 24:
		assert_float(rad_to_deg(wrapf((_fired[i][1] as Vector2).angle(), 0.0, TAU))).is_equal_approx(i * 15.0, 0.01)


func test_movement_and_a_card_work_at_the_same_time_with_their_own_fingers() -> void:
	assert_bool(_router.press(0, TouchAimRouter.Pad.MOVE, Vector2(100, 500), 90.0)).is_true()
	assert_bool(_router.press(1, 1, Vector2(900, 500), 80.0)).is_true()
	_router.drag(0, Vector2(100, 500) + Vector2(0, -90))
	_router.drag(1, Vector2(900, 500) + Vector2(-70, 0))
	assert_vector(_moves.back()).is_equal_approx(Vector2.UP, Vector2(0.001, 0.001))
	_router.release(1)
	assert_vector(_fired[0][1]).is_equal_approx(Vector2.LEFT, Vector2(0.001, 0.001))
	assert_bool(_router.is_preparing(TouchAimRouter.Pad.MOVE)).is_true()  # the stick finger is untouched


func test_a_finger_stays_captured_by_its_control_wherever_it_goes() -> void:
	_router.press(3, 1, Vector2(900, 500), 80.0)
	_router.drag(3, Vector2(10, 10))  # far away, even over another control
	assert_bool(_router.press(4, 1, Vector2(10, 10), 80.0)).is_false()  # card 1 already has its finger
	assert_int(_router.finger_of(1)).is_equal(3)


func test_stray_fingers_produce_no_events() -> void:
	_router.drag(9, Vector2(5, 5))
	_router.release(9)
	_router.touch_cancelled(9)
	assert_int(_fired.size() + _cancelled.size()).is_equal(0)
	assert_int(_router.active_fingers()).is_equal(0)


func test_a_cancelled_touch_never_fires() -> void:
	_router.press(0, 0, Vector2.ZERO, 80.0)
	_router.drag(0, Vector2(80, 0))
	_router.touch_cancelled(0)
	assert_int(_fired.size()).is_equal(0)
	assert_array(_cancelled).contains_exactly([0])
	assert_int(_router.active_fingers()).is_equal(0)


func test_losing_focus_or_opening_a_menu_cancels_everything_and_stops_the_stick() -> void:
	_router.press(0, TouchAimRouter.Pad.MOVE, Vector2.ZERO, 90.0)
	_router.press(1, 0, Vector2.ZERO, 80.0)
	_router.press(2, 2, Vector2.ZERO, 80.0)
	_router.drag(0, Vector2(90, 0))
	_router.drag(1, Vector2(80, 0))
	_router.cancel_all()
	assert_int(_fired.size()).is_equal(0)
	assert_int(_cancelled.size()).is_equal(2)
	assert_vector(_moves.back()).is_equal(Vector2.ZERO)
	assert_int(_router.active_fingers()).is_equal(0)


func test_a_disabled_router_ignores_new_touches() -> void:
	_router.enabled = false
	assert_bool(_router.press(0, 0, Vector2.ZERO, 80.0)).is_false()
	assert_int(_router.active_fingers()).is_equal(0)


func test_the_stick_has_a_dead_zone_and_ramps_without_a_jump() -> void:
	_router.press(0, TouchAimRouter.Pad.MOVE, Vector2.ZERO, 100.0)
	_router.drag(0, Vector2(8, 0))  # inside the dead zone
	assert_vector(_moves.back()).is_equal(Vector2.ZERO)
	_router.drag(0, Vector2(12.5, 0))  # just past it: almost zero, not a jump
	assert_float((_moves.back() as Vector2).length()).is_less(0.02)
	_router.drag(0, Vector2(100, 0))
	assert_float((_moves.back() as Vector2).length()).is_equal_approx(1.0, 0.001)
	_router.release(0)
	assert_vector(_moves.back()).is_equal(Vector2.ZERO)


func test_the_same_finger_cannot_hold_two_controls() -> void:
	assert_bool(_router.press(0, 0, Vector2.ZERO, 80.0)).is_true()
	assert_bool(_router.press(0, 1, Vector2.ZERO, 80.0)).is_false()
	assert_int(_router.active_fingers()).is_equal(1)
