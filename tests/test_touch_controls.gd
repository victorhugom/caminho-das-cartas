## Twin-stick controls (RC3) on a REAL Player + AbilityHud, with SIMULATED touches (ScreenTouch / ScreenDrag by finger
## index). Not a substitute for a test on a physical device.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _controls: TouchControls
var _hud: AbilityHud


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
	_hud = _player.ability_hud
	_controls = _hud.touch_controls
	_controls.relayout()
	_hud._layout(0.0)
	_hud._refresh()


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


func _move_start() -> Vector2:
	return (_controls.layout["move_zone"] as Rect2).get_center()


func _aim_start() -> Vector2:
	return (_controls.layout["aim_zone"] as Rect2).get_center() + Vector2(0, 60)


func _center(key: String) -> Vector2:
	return (_controls.layout[key] as Rect2).get_center()


func _card(slot: int) -> Vector2:
	return _hud.card_point(slot)


func test_the_touch_hud_uses_the_approved_fan_and_has_no_independent_basic_shot_button() -> void:
	assert_object(_controls).is_not_null()
	assert_bool(_hud.touch_layout).is_true()
	assert_object(_hud.fan).is_not_null()
	for key: String in TouchControls.BUTTONS:
		assert_str(TouchControls.BUTTONS[key]["action"]).is_not_equal("ui_attack")


func test_the_left_stick_moves_in_360_degrees() -> void:
	_touch(1, _move_start(), true)
	for angle in [0.0, 90.0, 180.0, 270.0, 45.0]:
		var dir := Vector2.RIGHT.rotated(deg_to_rad(angle))
		_drag(1, _move_start() + dir * TouchLayout.STICK_RADIUS)
		assert_vector(_player.touch_move).is_equal_approx(dir, Vector2(0.02, 0.02))
	_touch(1, _move_start(), false)
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)


func test_moving_aiming_and_firing_at_the_same_time() -> void:
	_touch(1, _move_start(), true)
	_drag(1, _move_start() + Vector2(TouchLayout.STICK_RADIUS, 0))
	_touch(2, _aim_start(), true)
	_drag(2, _aim_start() + Vector2(0, TouchLayout.AIM_RADIUS))
	_controls._physics_process(0.016)
	assert_int(_player.shots_fired).is_equal(0)  # dragging only aims
	assert_bool(_controls.combat.aim_active).is_true()
	assert_vector(_player.touch_move).is_equal_approx(Vector2.RIGHT, Vector2(0.02, 0.02))
	_touch(2, _aim_start() + Vector2(0, TouchLayout.AIM_RADIUS), false)  # the right thumb lets go: the shot leaves
	assert_int(_player.shots_fired).is_equal(1)
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.DOWN, Vector2(0.02, 0.02))
	assert_bool(_player.touch_move.length() > 0.9).is_true()  # the left thumb is untouched and still walking


func test_letting_go_or_touching_inside_the_dead_zone_fires_nothing() -> void:
	_touch(2, _aim_start(), true)
	_drag(2, _aim_start() + Vector2(TouchLayout.AIM_RADIUS, 0))
	assert_bool(_controls.combat.aim_active).is_true()
	_drag(2, _aim_start() + Vector2(4, 0))  # the thumb comes back to the centre
	assert_bool(_controls.combat.aim_active).is_false()
	_touch(2, _aim_start(), false)
	assert_int(_player.shots_fired).is_equal(0)
	_touch(3, _aim_start(), true)  # a tiny touch (inside the dead zone) is no shot either
	_drag(3, _aim_start() + Vector2(6, 0))
	_touch(3, _aim_start(), false)
	_controls._physics_process(0.016)
	assert_int(_player.shots_fired).is_equal(0)


func test_selecting_a_card_while_moving_and_aiming_changes_nothing_else() -> void:
	_touch(1, _move_start(), true)
	_drag(1, _move_start() + Vector2(TouchLayout.STICK_RADIUS, 0))
	_touch(2, _aim_start(), true)
	_drag(2, _aim_start() + Vector2(TouchLayout.AIM_RADIUS, 0))
	_controls._physics_process(0.016)
	var fired := _player.shots_fired
	var mana := _player.mana.current
	var aim := _player.card_aim.aim_override
	_touch(3, _card(2), true)  # a third finger taps the water card
	_touch(3, _card(2), false)
	assert_int(_controls.combat.selected_slot).is_equal(2)
	assert_int(_player.shots_fired).is_equal(fired)  # selecting never fires
	assert_float(_player.mana.current).is_equal(mana)
	assert_vector(_player.card_aim.aim_override).is_equal(aim)  # and never touches the aim
	assert_vector(_player.touch_move).is_equal_approx(Vector2.RIGHT, Vector2(0.02, 0.02))
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.MOVE)).is_true()
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.AIM)).is_true()
	_touch(2, _aim_start(), false)  # and the shot still leaves when the aim thumb lets go
	assert_int(_player.shots_fired).is_equal(fired + 1)


func test_tapping_a_card_alone_never_fires_moves_or_aims() -> void:
	for slot in 3:
		_touch(5, _card(slot), true)
		_touch(5, _card(slot), false)
	assert_int(_player.shots_fired).is_equal(0)
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	assert_vector(_player.card_aim.aim_override).is_equal(Vector2.ZERO)
	assert_float(_player.mana.current).is_equal(3.0)
	assert_int(_player.abilities_cast).is_equal(0)


func test_the_selected_card_is_highlighted() -> void:
	_touch(5, _card(2), true)
	_touch(5, _card(2), false)
	_controls._process(0.016)
	_hud._refresh()
	assert_bool(_hud.cards[2].selected).is_true()
	assert_bool(_hud.cards[1].selected).is_false()
	assert_int(_hud.fan.selected).is_equal(2)


func test_the_aim_release_casts_the_card_selected_by_a_tap_even_with_a_second_finger_on_the_hand() -> void:
	_touch(5, _card(2), true)
	_touch(5, _card(2), false)  # water selected
	_touch(2, _aim_start(), true)
	_drag(2, _aim_start() + Vector2(-TouchLayout.AIM_RADIUS, 0))
	_controls._physics_process(0.016)
	assert_int(_player.shots_fired).is_equal(0)  # still only aiming
	_touch(5, _card(1), true)  # another finger taps fire in the middle of the aim: it only selects
	_touch(5, _card(1), false)
	_touch(5, _card(2), true)
	_touch(5, _card(2), false)
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.AIM)).is_true()  # the aim finger was never disturbed
	_touch(2, _aim_start() + Vector2(-TouchLayout.AIM_RADIUS, 0), false)  # let go
	_controls._physics_process(0.016)
	assert_str(String(_player.last_ability)).is_equal("water")
	assert_int(_player.shots_fired).is_equal(1)
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.LEFT, Vector2(0.02, 0.02))


func test_there_is_no_separate_action_button_for_shot_cards() -> void:
	for slot in 3:
		_touch(5, _card(slot), true)
		_touch(5, _card(slot), false)
		assert_bool(_controls.button_visible("action")).is_false()
		_touch(3, _center("action"), true)  # nothing there: the touch is not captured by a hidden button
		assert_int(_player.shots_fired).is_equal(0)
		_touch(3, _center("action"), false)


func test_a_finger_belongs_to_one_control_only() -> void:
	_touch(1, _move_start(), true)
	_touch(2, _move_start() + Vector2(10, 10), true)  # the stick is taken: the second finger is not a second stick
	assert_int(_controls.router.active_fingers()).is_equal(1)
	_drag(2, _move_start() + Vector2(TouchLayout.STICK_RADIUS, 0))  # and it does not steer the first one
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	# a finger dragged from the left half into the aim zone stays the movement stick
	_drag(1, _aim_start())
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.AIM)).is_false()
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.MOVE)).is_true()


func test_a_button_finger_never_becomes_a_stick() -> void:
	_touch(4, _center("dodge"), true)
	_drag(4, _aim_start() + Vector2(0, 80))
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.AIM)).is_false()
	_controls._physics_process(0.016)
	assert_int(_player.shots_fired).is_equal(0)
	_touch(4, _center("dodge"), false)


func test_pause_or_focus_loss_drops_every_finger_without_a_shot() -> void:
	_touch(1, _move_start(), true)
	_drag(1, _move_start() + Vector2(TouchLayout.STICK_RADIUS, 0))
	_touch(2, _aim_start(), true)
	_drag(2, _aim_start() + Vector2(TouchLayout.AIM_RADIUS, 0))
	_controls.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)  # the aim was armed: losing focus must not release it
	_touch(2, _aim_start(), false)
	_controls._physics_process(0.016)
	assert_int(_player.shots_fired).is_equal(0)
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	assert_int(_controls.router.active_fingers()).is_equal(0)


func test_touches_are_ignored_while_the_game_is_paused() -> void:
	get_tree().paused = true
	_touch(2, _aim_start(), true)
	assert_int(_controls.router.active_fingers()).is_equal(0)
	assert_int(_player.shots_fired).is_equal(0)


func test_a_cancelled_system_touch_on_the_armed_aim_never_fires() -> void:
	_touch(2, _aim_start(), true)
	_drag(2, _aim_start() + Vector2(TouchLayout.AIM_RADIUS, 0))
	var c := InputEventScreenTouch.new()
	c.index = 2
	c.canceled = true
	_controls._input(c)
	_controls._physics_process(0.016)
	assert_int(_player.shots_fired).is_equal(0)
	assert_bool(_controls.combat.aim_active).is_false()


func test_a_cancelled_system_touch_never_fires_or_leaves_the_stick_running() -> void:
	_touch(1, _move_start(), true)
	_drag(1, _move_start() + Vector2(TouchLayout.STICK_RADIUS, 0))
	var e := InputEventScreenTouch.new()
	e.index = 1
	e.canceled = true
	_controls._input(e)
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	assert_int(_controls.router.active_fingers()).is_equal(0)


func test_the_ultimate_button_is_always_there_and_the_inventory_icon_is_the_android_button() -> void:
	assert_bool(_controls.button_visible("ultimate")).is_true()
	assert_bool(_controls.button_visible("interact")).is_false()
	assert_str(TouchControls.BUTTONS["inventory"]["action"]).is_equal("ui_draw_cards")
	assert_bool(_controls.layout.has("inventory")).is_true()
	assert_bool((_hud.get_node("Root/InventoryBadge") as Control).visible).is_false()


func test_the_ultimate_button_transforms_and_the_monster_has_its_own_touch_controls() -> void:
	_player.run.ultimate.unlock()
	_player.run.ultimate.fill()
	_touch(6, _center("ultimate"), true)
	_touch(6, _center("ultimate"), false)
	await await_idle_frame()  # the simulated key reaches the Player on the next frame
	assert_bool(_player.is_transforming).is_true()
	assert_int(_player.run.ultimate.activations).is_equal(1)
	# every finger is dropped while the Maguinho is replaced
	_controls.cancel_everything()
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	_player.ultimate_fx.transformation.free()  # the monster was never attached in this headless test


func test_the_four_way_facing_of_the_monster_follows_the_aim() -> void:
	assert_str(MonsterTouchControls._four_way(Vector2(1, 0.2))).is_equal("right")
	assert_str(MonsterTouchControls._four_way(Vector2(-1, 0.2))).is_equal("left")
	assert_str(MonsterTouchControls._four_way(Vector2(0.2, 1))).is_equal("down")
	assert_str(MonsterTouchControls._four_way(Vector2(0.2, -1))).is_equal("up")
