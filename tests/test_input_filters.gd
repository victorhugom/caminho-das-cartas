## Defect A (touching the virtual joystick attacked): unit tests of the filter that tells a touch-emulated
## mouse click from a real one. The behavioural regression test is the scenario
## tests/visual/scenarios/touch_attack_inputs.json.
extends GdUnitTestSuite


func _mouse(device: int, pressed := true) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.device = device
	return e


func test_mouse_emulated_from_touch_is_detected() -> void:
	assert_bool(Helper.is_touch_emulated_mouse(_mouse(InputEvent.DEVICE_ID_EMULATION))).is_true()


func test_real_mouse_click_is_not_filtered() -> void:
	assert_bool(Helper.is_touch_emulated_mouse(_mouse(0))).is_false()


func test_other_events_are_not_filtered() -> void:
	var action := InputEventAction.new()
	action.action = "ui_attack"
	action.pressed = true
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.device = InputEvent.DEVICE_ID_EMULATION
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	assert_bool(Helper.is_touch_emulated_mouse(action)).is_false()  # what the mobile AttackButton sends
	assert_bool(Helper.is_touch_emulated_mouse(touch)).is_false()
	assert_bool(Helper.is_touch_emulated_mouse(key)).is_false()


func test_ui_attack_is_still_bound_to_space_and_left_mouse() -> void:
	# The fix must not touch the Input Map: both bindings stay (desktop controls preserved).
	var kinds: Array[String] = []
	for e in InputMap.action_get_events("ui_attack"):
		kinds.append(e.get_class())
	assert_array(kinds).contains(["InputEventKey", "InputEventMouseButton"])


func test_emulation_setting_stays_enabled_for_touch_ui() -> void:
	# Buttons (landing, pause, death, deck builder, chat) only react to mouse events, so touch UI relies on this.
	assert_bool(bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true))).is_true()
