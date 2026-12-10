## Android playtest V0.1, stage C: the main menu by touch. A finger reaches the menu as an EMULATED mouse (Godot's
## input_devices/pointing/emulate_mouse_from_touch), so these tests feed such events. SIMULATED, not a device test.
extends GdUnitTestSuite

const MENU_SCENE := "res://gui/menu/main_menu.tscn"

var _menu: MainMenu


func before_test() -> void:
	TouchControls.force_enabled = false


func after_test() -> void:
	TouchControls.force_enabled = false
	if is_instance_valid(_menu):
		_menu.queue_free()


func _open() -> MainMenu:
	_menu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	_menu.skip_audio = true
	add_child(_menu)
	return _menu


func _tap() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(300, 300)
	return e


func test_a_tap_on_the_splash_reveals_the_menu() -> void:
	var menu := _open()
	assert_int(menu.phase).is_equal(MainMenu.Phase.SPLASH)
	menu._input(_tap())
	assert_int(menu.phase).is_equal(MainMenu.Phase.MENU)


func test_menu_buttons_are_finger_sized_on_a_phone() -> void:
	TouchControls.force_enabled = true
	var menu := _open()
	menu.reveal_menu()
	menu.size = Vector2(1440, 648)  # a 20:9 phone viewport (units)
	menu._layout()
	# one unit is 1080 / 648 = 1.667 px on a 1080-px-tall phone; 400 dpi -> 8 mm = 126 px
	var height_px := menu.buttons[0].custom_minimum_size.y * (1080.0 / 648.0)
	assert_float(height_px).is_greater_equal(75.0)
	assert_float(menu.buttons[0].custom_minimum_size.x).is_greater_equal(300.0)


func test_the_mobile_default_is_reduced_graphics_and_desktop_keeps_full_effects() -> void:
	assert_bool(MenuSettings.default_reduce_motion()).is_equal(MenuSettings.is_mobile())
	assert_bool(MenuSettings.is_mobile()).is_equal(OS.has_feature("mobile"))


func test_desktop_window_settings_never_touch_a_mobile_window() -> void:
	# the guard is the first statement of apply(): on a mobile OS it returns before any window call
	var src := FileAccess.get_file_as_string("res://gui/menu/menu_settings.gd")
	var apply_start := src.find("static func apply()")
	var guard := src.find("is_mobile()", apply_start)
	var first_window_call := src.find("DisplayServer.window_set_mode", apply_start)
	assert_int(guard).is_greater(apply_start)
	assert_int(guard).is_less(first_window_call)


func test_the_splash_text_follows_the_input_device() -> void:
	assert_str(MainMenu.splash_prompt()).contains("Enter")  # PC: unchanged
	TouchControls.force_enabled = true
	assert_str(MainMenu.splash_prompt()).is_equal("Toque na tela para iniciar")
	assert_str(MainMenu.splash_prompt()).not_contains("Enter")
	var menu := _open()
	assert_str(menu.prompt.text).is_equal("Toque na tela para iniciar")
	menu.reveal_menu()
	assert_bool(menu.help_label.visible).is_false()  # no "Enter Confirmar / Esc Voltar" legend on a phone


func test_the_pc_menu_keeps_its_keyboard_legend() -> void:
	var menu := _open()
	menu.reveal_menu()
	assert_bool(menu.help_label.visible).is_true()
