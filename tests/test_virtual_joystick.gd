## Virtual joystick (mobile controls) tests.
##
## IMPORTANT - what these tests are and are NOT:
##   * They are SIMULATED: InputEventScreenTouch / InputEventScreenDrag are delivered by calling the
##     joystick's _input() directly, which exercises the real joystick logic (hit-testing, deadzone,
##     clamping, multi-touch, release, Input Map actions) without the OS touch pipeline.
##   * They do NOT prove behaviour on a physical Android/iOS device (OS touch delivery, multi-touch
##     hardware, DPI/safe areas, performance). See docs/ai-dev-environment/joystick-validation.md.
##   * Windowed end-to-end input (through the engine pipeline) is covered by the visual scenarios.
extends GdUnitTestSuite

const JOYSTICK_SCENE := "res://addons/virtual_joystick/virtual_joystick_scene.tscn"
const HUD_SCENE := "res://gui/HUD.tscn"
const ACTIONS: PackedStringArray = ["ui_left", "ui_right", "ui_up", "ui_down"]

var _host: Control
var _joy: CardGameVirtualJoystick


func before_test() -> void:
	# The joystick scene anchors to the bottom-left of its parent: give it a parent with a real size.
	_host = auto_free(Control.new())
	_host.size = Vector2(1280, 720)
	add_child(_host)
	_joy = (load(JOYSTICK_SCENE) as PackedScene).instantiate() as CardGameVirtualJoystick
	_host.add_child(_joy)
	await await_idle_frame()


func after_test() -> void:
	for action in ACTIONS:
		Input.action_release(action)


# ---- helpers -------------------------------------------------------------------------------------


func _base_center() -> Vector2:
	return _joy._base.global_position + _joy._base.size / 2.0


func _touch(index: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	return e


func _drag(index: int, pos: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	return e


# ---- class rename / compatibility with Godot 4.7 -----------------------------------------------


func test_joystick_scene_root_uses_the_renamed_class() -> void:
	assert_bool(_joy is CardGameVirtualJoystick).is_true()
	assert_object(_joy).is_instanceof(Control)


func test_class_no_longer_hides_the_native_class() -> void:
	var registered := ProjectSettings.get_global_class_list().filter(
		func(c: Dictionary) -> bool: return c["path"] == "res://addons/virtual_joystick/virtual_joystick.gd"
	)
	assert_int(registered.size()).is_equal(1)
	assert_str(registered[0]["class"]).is_equal("CardGameVirtualJoystick")
	assert_bool(ClassDB.class_exists("CardGameVirtualJoystick")).is_false()  # must not be a native class


func test_hud_resolves_its_joystick_with_the_correct_type() -> void:
	var hud := auto_free((load(HUD_SCENE) as PackedScene).instantiate()) as Control
	add_child(hud)
	await await_idle_frame()
	assert_object(hud.virtual_joystick).is_not_null()
	assert_bool(hud.virtual_joystick is CardGameVirtualJoystick).is_true()


# ---- configuration is preserved ------------------------------------------------------------------


func test_default_configuration_is_unchanged() -> void:
	assert_float(_joy.deadzone_size).is_equal(10.0)
	assert_float(_joy.clampzone_size).is_equal(75.0)
	assert_int(_joy.joystick_mode).is_equal(CardGameVirtualJoystick.Joystick_mode.FIXED)
	assert_int(_joy.visibility_mode).is_equal(CardGameVirtualJoystick.Visibility_mode.ALWAYS)
	assert_bool(_joy.use_input_actions).is_true()
	assert_str(_joy.action_left).is_equal("ui_left")
	assert_str(_joy.action_right).is_equal("ui_right")
	assert_str(_joy.action_up).is_equal("ui_up")
	assert_str(_joy.action_down).is_equal("ui_down")


# ---- movement, touch and release (simulated) ---------------------------------------------------------


func test_touch_inside_base_presses_and_release_resets() -> void:
	var c := _base_center()
	_joy._input(_touch(0, c + Vector2(40, 0), true))
	assert_bool(_joy.is_pressed).is_true()
	assert_float(_joy.output.x).is_between(0.3, 0.6)  # (40-10)/(75-10) = 0.4615
	assert_float(_joy.output.y).is_equal_approx(0.0, 0.001)
	assert_bool(Input.is_action_pressed("ui_right")).is_true()

	_joy._input(_touch(0, c + Vector2(40, 0), false))
	assert_bool(_joy.is_pressed).is_false()
	assert_vector(_joy.output).is_equal(Vector2.ZERO)
	for action in ACTIONS:
		(
			assert_bool(Input.is_action_pressed(action))
			. override_failure_message("%s still pressed after release" % action)
			. is_false()
		)
	assert_vector(_joy._tip.position).is_equal(_joy._tip_default_position)
	assert_int(_joy._touch_index).is_equal(-1)


func test_drag_changes_direction_and_swaps_actions() -> void:
	var c := _base_center()
	_joy._input(_touch(0, c + Vector2(40, 0), true))
	assert_bool(Input.is_action_pressed("ui_right")).is_true()
	_joy._input(_drag(0, c + Vector2(-60, 0)))
	assert_float(_joy.output.x).is_less(0.0)
	assert_bool(Input.is_action_pressed("ui_left")).is_true()
	assert_bool(Input.is_action_pressed("ui_right")).is_false()
	_joy._input(_drag(0, c + Vector2(0, -50)))
	assert_bool(Input.is_action_pressed("ui_up")).is_true()
	assert_bool(Input.is_action_pressed("ui_left")).is_false()


func test_output_is_clamped_to_unit_length() -> void:
	var c := _base_center()
	_joy._input(_touch(0, c + Vector2(30, 0), true))
	_joy._input(_drag(0, c + Vector2(900, 0)))
	assert_float(_joy.output.length()).is_less_equal(1.0001)
	assert_float(_joy.output.x).is_greater(0.99)


func test_deadzone_produces_no_output() -> void:
	var c := _base_center()
	_joy._input(_touch(0, c + Vector2(5, 0), true))  # inside base, inside the 10px deadzone
	assert_bool(_joy.is_pressed).is_false()
	assert_vector(_joy.output).is_equal(Vector2.ZERO)
	assert_bool(Input.is_action_pressed("ui_right")).is_false()


func test_touch_outside_base_is_ignored_in_fixed_mode() -> void:
	var far := _base_center() + Vector2(500, 0)  # outside the joystick area and the base
	_joy._input(_touch(0, far, true))
	assert_bool(_joy.is_pressed).is_false()
	assert_int(_joy._touch_index).is_equal(-1)


func test_second_finger_is_ignored_while_first_is_active() -> void:
	var c := _base_center()
	_joy._input(_touch(0, c + Vector2(40, 0), true))
	var before := _joy.output
	_joy._input(_touch(1, c + Vector2(-40, 0), true))  # second finger must not steal the joystick
	_joy._input(_drag(1, c + Vector2(0, 60)))
	assert_vector(_joy.output).is_equal(before)
	_joy._input(_touch(1, c, false))  # releasing the OTHER finger must not reset the joystick
	assert_bool(_joy.is_pressed).is_true()
	assert_int(_joy._touch_index).is_equal(0)
	_joy._input(_touch(0, c, false))
	assert_bool(_joy.is_pressed).is_false()


func test_dynamic_mode_moves_the_base_to_the_touch_and_back() -> void:
	_joy.joystick_mode = CardGameVirtualJoystick.Joystick_mode.DYNAMIC
	var start_pos: Vector2 = _joy._base.position
	var touch_pos := _joy.global_position + Vector2(40, 40)  # inside the joystick area, away from the base
	_joy._input(_touch(0, touch_pos, true))
	assert_int(_joy._touch_index).is_equal(0)
	assert_vector(_joy._base.position).is_not_equal(start_pos)
	_joy._input(_touch(0, touch_pos, false))
	assert_vector(_joy._base.position).is_equal(start_pos)


func test_use_input_actions_false_does_not_touch_the_input_map() -> void:
	_joy.use_input_actions = false
	var c := _base_center()
	_joy._input(_touch(0, c + Vector2(50, 0), true))
	assert_bool(_joy.is_pressed).is_true()
	assert_bool(Input.is_action_pressed("ui_right")).is_false()


func test_hud_follows_joystick_state() -> void:
	# Characterisation of existing behaviour: Hud._process rotates the HUD by the joystick angle.
	var hud := auto_free((load(HUD_SCENE) as PackedScene).instantiate()) as Control
	add_child(hud)
	await await_idle_frame()
	var joy: CardGameVirtualJoystick = hud.virtual_joystick
	joy.is_pressed = true
	joy.output = Vector2(0, 1)
	hud._process(0.0)
	assert_float(hud.rotation).is_equal_approx(PI / 2.0, 0.0001)
