## Twin-stick multitouch rules (RC3): pure router, no scene. Every finger belongs to ONE control until it lifts.
extends GdUnitTestSuite

const MOVE := TouchAimRouter.Pad.MOVE
const AIM := TouchAimRouter.Pad.AIM

var router: TouchAimRouter
var moves: Array[Vector2]
var aims: Array  # [direction, strength, active]
var selected: Array[int]
var released: Array


func before_test() -> void:
	router = TouchAimRouter.new()
	moves = []
	aims = []
	selected = []
	released = []
	router.moved.connect(func(v: Vector2) -> void: moves.append(v))
	router.aimed.connect(func(d: Vector2, s: float, a: bool) -> void: aims.append([d, s, a]))
	router.aim_released.connect(func(d: Vector2, st: float) -> void: released.append([d, st]))
	router.card_selected.connect(func(slot: int) -> void: selected.append(slot))


func test_the_move_stick_is_360_degrees_with_a_dead_zone() -> void:
	assert_bool(router.press(1, MOVE, Vector2(100, 100), 80.0)).is_true()
	router.drag(1, Vector2(105, 100))  # inside the dead zone
	assert_vector(moves[-1]).is_equal(Vector2.ZERO)
	for angle in [0.0, 45.0, 135.0, 225.0, 315.0]:
		router.drag(1, Vector2(100, 100) + Vector2.RIGHT.rotated(deg_to_rad(angle)) * 80.0)
		assert_vector(moves[-1]).is_equal_approx(Vector2.RIGHT.rotated(deg_to_rad(angle)), Vector2(0.01, 0.01))
	router.release(1)
	assert_vector(moves[-1]).is_equal(Vector2.ZERO)


func test_the_aim_stick_is_active_only_past_its_dead_zone_and_reports_the_direction() -> void:
	router.press(2, AIM, Vector2(500, 300), 80.0)
	assert_bool(aims[-1][2]).is_false()
	router.drag(2, Vector2(500, 300) + Vector2(10, 0))  # strength 0.125 < dead zone
	assert_bool(aims[-1][2]).is_false()
	router.drag(2, Vector2(500, 300) + Vector2(0, 70))
	assert_bool(aims[-1][2]).is_true()
	assert_vector(aims[-1][0]).is_equal_approx(Vector2.DOWN, Vector2(0.01, 0.01))
	assert_float(aims[-1][1]).is_equal_approx(0.875, 0.01)
	router.release(2)
	assert_bool(aims[-1][2]).is_false()


func test_a_card_tap_selects_and_nothing_else() -> void:
	router.press(3, 1, Vector2(300, 600), 1.0)
	router.drag(3, Vector2(305, 604))  # a tremor, still a tap
	router.release(3)
	assert_array(selected).is_equal([1])
	assert_int(moves.size()).is_equal(0)  # it never moved or aimed
	assert_int(aims.size()).is_equal(0)


func test_a_card_finger_that_travels_is_not_a_tap() -> void:
	router.press(3, 0, Vector2(300, 600), 1.0)
	router.drag(3, Vector2(300, 520))
	router.release(3)
	assert_array(selected).is_empty()


func test_a_cancelled_touch_selects_nothing_and_stops_the_sticks() -> void:
	router.press(1, MOVE, Vector2(100, 100), 80.0)
	router.press(2, AIM, Vector2(900, 300), 80.0)
	router.press(3, 2, Vector2(400, 600), 1.0)
	router.drag(2, Vector2(900, 300) + Vector2(80, 0))
	router.cancel_all()
	assert_array(selected).is_empty()
	assert_vector(moves[-1]).is_equal(Vector2.ZERO)
	assert_bool(aims[-1][2]).is_false()
	assert_int(router.active_fingers()).is_equal(0)


func test_fingers_are_independent_each_keeps_its_own_control() -> void:
	router.press(1, MOVE, Vector2(100, 400), 80.0)
	router.press(2, AIM, Vector2(900, 400), 80.0)
	router.drag(1, Vector2(100, 400) + Vector2(80, 0))
	router.drag(2, Vector2(900, 400) + Vector2(0, -80))
	assert_vector(moves[-1]).is_equal_approx(Vector2.RIGHT, Vector2(0.01, 0.01))
	assert_vector(aims[-1][0]).is_equal_approx(Vector2.UP, Vector2(0.01, 0.01))
	router.press(3, 0, Vector2(500, 600), 1.0)
	router.release(3)  # tapping a card with a THIRD finger does not disturb the other two
	assert_array(selected).is_equal([0])
	assert_bool(router.is_held(MOVE)).is_true()
	assert_bool(router.is_held(AIM)).is_true()
	router.release(1)
	assert_bool(router.is_held(AIM)).is_true()
	assert_bool(aims[-1][2]).is_true()  # lifting the left thumb never stops the right one


func test_a_control_never_takes_a_second_finger_and_a_finger_never_a_second_control() -> void:
	assert_bool(router.press(1, MOVE, Vector2.ZERO, 80.0)).is_true()
	assert_bool(router.press(2, MOVE, Vector2.ZERO, 80.0)).is_false()  # the stick is taken
	assert_bool(router.press(1, AIM, Vector2.ZERO, 80.0)).is_false()  # the finger is taken
	router.drag(2, Vector2(80, 0))  # a finger no control captured is ignored
	assert_vector(moves[-1]).is_equal(Vector2.ZERO)


func test_a_dragging_finger_keeps_its_control_far_outside_it() -> void:
	router.press(1, AIM, Vector2(900, 300), 80.0)
	router.drag(1, Vector2(100, 40))  # across the whole screen
	assert_bool(router.is_held(AIM)).is_true()
	assert_float(aims[-1][1]).is_equal(1.0)  # clamped


func test_letting_go_past_the_dead_zone_reports_the_release_with_the_final_direction() -> void:
	router.press(2, AIM, Vector2(500, 300), 80.0)
	router.drag(2, Vector2(500, 300) + Vector2(70, 0))
	router.drag(2, Vector2(500, 300) + Vector2(0, -70))  # the last direction is the one that counts
	router.release(2)
	assert_int(released.size()).is_equal(1)
	assert_vector(released[0][0]).is_equal_approx(Vector2.UP, Vector2(0.01, 0.01))


func test_letting_go_inside_the_dead_zone_or_cancelling_reports_no_release() -> void:
	router.press(2, AIM, Vector2(500, 300), 80.0)
	router.drag(2, Vector2(500, 300) + Vector2(70, 0))
	router.drag(2, Vector2(500, 300) + Vector2(5, 0))  # back to the centre: cancel zone
	router.release(2)
	router.press(3, AIM, Vector2(500, 300), 80.0)
	router.drag(3, Vector2(500, 300) + Vector2(70, 0))
	router.touch_cancelled(3)
	router.press(4, AIM, Vector2(500, 300), 80.0)
	router.drag(4, Vector2(500, 300) + Vector2(70, 0))
	router.cancel_all()
	assert_array(released).is_empty()
