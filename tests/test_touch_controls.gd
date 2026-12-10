## Android playtest V0.1, stages B + C: the on-screen controls on a REAL Player + AbilityHud, with SIMULATED touches.
## (ScreenTouch / ScreenDrag by finger index). Not a substitute for a test on a physical device.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _controls: TouchControls


func before_test() -> void:
	TouchControls.force_enabled = true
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
	_controls = _player.ability_hud.touch_controls
	_controls.relayout()


func after_test() -> void:
	TouchControls.force_enabled = false
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


func _touch(finger: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = pressed
	_controls._input(e)


func _drag(finger: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = at
	_controls._input(e)


func _card_center(i: int) -> Vector2:
	return (_controls.layout["cards"][i] as Rect2).get_center()


func _tick(seconds: float) -> void:
	_player.cooldowns.tick(seconds)
	_player.fire_cooldown_timer = maxf(_player.fire_cooldown_timer - seconds, 0.0)


func test_the_touch_hud_exists_and_there_is_no_independent_basic_shot_button() -> void:
	assert_object(_controls).is_not_null()
	assert_bool(_player.ability_hud.touch_layout).is_true()
	for key: String in TouchControls.BUTTONS:
		assert_str(TouchControls.BUTTONS[key]["action"]).is_not_equal("ui_attack")


func test_a_card_is_an_aim_control_press_drag_release_fires_once() -> void:
	_touch(5, _card_center(0), true)
	assert_int(_player.ability_hud.touch_aim_slot).is_equal(0)
	_drag(5, _card_center(0) + Vector2(0, TouchLayout.AIM_RADIUS))
	_tick(2.0)
	_player._update_firing(2.0)
	assert_int(_player.shots_fired).is_equal(0)  # held: nothing fires
	_touch(5, _card_center(0) + Vector2(0, TouchLayout.AIM_RADIUS), false)
	assert_int(_player.shots_fired).is_equal(1)
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.DOWN, Vector2(0.01, 0.01))
	assert_int(_player.ability_hud.touch_aim_slot).is_equal(-1)


func test_releasing_on_the_card_centre_cancels() -> void:
	_touch(5, _card_center(0), true)
	_drag(5, _card_center(0) + Vector2(60, 0))
	_drag(5, _card_center(0))
	_touch(5, _card_center(0), false)
	assert_int(_player.shots_fired).is_equal(0)
	assert_float(_player.mana.current).is_equal(3.0)


func test_the_stick_moves_the_character_while_a_card_aims() -> void:
	var zone := _controls.layout["stick_zone"] as Rect2
	var start := zone.get_center()
	_touch(1, start, true)
	_drag(1, start + Vector2(TouchLayout.STICK_RADIUS, 0))
	assert_vector(_player.touch_move).is_equal_approx(Vector2.RIGHT, Vector2(0.01, 0.01))
	_touch(2, _card_center(2), true)
	_drag(2, _card_center(2) + Vector2(-TouchLayout.AIM_RADIUS, 0))
	_touch(2, _card_center(2) + Vector2(-TouchLayout.AIM_RADIUS, 0), false)
	assert_str(String(_player.selected_shot)).is_equal("water")
	assert_bool(_player.touch_move.length() > 0.9).is_true()
	_touch(1, start, false)
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)


func test_pause_or_focus_loss_drops_every_finger_without_a_shot() -> void:
	_touch(1, (_controls.layout["stick_zone"] as Rect2).get_center(), true)
	_touch(2, _card_center(0), true)
	_drag(2, _card_center(0) + Vector2(TouchLayout.AIM_RADIUS, 0))
	_controls.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_touch(2, _card_center(0) + Vector2(TouchLayout.AIM_RADIUS, 0), false)
	assert_int(_player.shots_fired).is_equal(0)
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	assert_int(_controls.router.active_fingers()).is_equal(0)


func test_touches_are_ignored_while_the_game_is_paused() -> void:
	get_tree().paused = true
	_touch(2, _card_center(0), true)
	assert_int(_controls.router.active_fingers()).is_equal(0)
	assert_int(_player.shots_fired).is_equal(0)


func test_a_cancelled_system_touch_never_fires() -> void:
	_touch(2, _card_center(0), true)
	_drag(2, _card_center(0) + Vector2(TouchLayout.AIM_RADIUS, 0))
	var e := InputEventScreenTouch.new()
	e.index = 2
	e.canceled = true
	_controls._input(e)
	assert_int(_player.shots_fired).is_equal(0)
	assert_int(_controls.router.active_fingers()).is_equal(0)


func test_the_card_shows_its_charge_lights() -> void:
	_touch(5, _card_center(0), true)
	_drag(5, _card_center(0) + Vector2(TouchLayout.AIM_RADIUS, 0))
	_touch(5, _card_center(0) + Vector2(TouchLayout.AIM_RADIUS, 0), false)
	_player.ability_hud._refresh()
	var card := _player.ability_hud.cards[0]
	assert_int(card.charges_total).is_equal(5)
	assert_int(card.charges_left).is_equal(4)


func test_the_interact_and_ultimate_buttons_are_contextual() -> void:
	assert_bool(_controls.button_visible("interact")).is_false()
	assert_bool(_controls.button_visible("ultimate")).is_false()


func test_the_inventory_icon_is_the_android_button_and_the_old_labelled_buttons_are_gone() -> void:
	assert_bool(TouchControls.BUTTONS.has("inventory")).is_true()
	assert_str(TouchControls.BUTTONS["inventory"]["action"]).is_equal("ui_draw_cards")
	assert_bool(TouchControls.BUTTONS.has("pause")).is_false()
	assert_bool(TouchControls.BUTTONS.has("table")).is_false()
	assert_bool(_controls.layout.has("inventory")).is_true()
	# the desktop text box/keycap is not built on touch (the icon button is the shortcut)
	_player.ability_hud._refresh()
	assert_object(_player.ability_hud.get_node_or_null("Root/InventoryBadge")).is_not_null()
	assert_bool((_player.ability_hud.get_node("Root/InventoryBadge") as Control).visible).is_false()
