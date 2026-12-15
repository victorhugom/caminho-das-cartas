## Twin-stick controls of the Ultimate's monster form (RC3): transformation, control by touch, and the return of the
## Maguinho, on the real Player and SausageMonster scenes with SIMULATED fingers.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _monster: SausageMonster
var _touch_layer: MonsterTouchControls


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
	await _transform()


func after_test() -> void:
	TouchControls.force_enabled = false
	Input.action_release("ui_right")
	Globals.run = null
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_player) and _player.get_parent() == null:
		_player.free()
	if is_instance_valid(_monster) and _monster.get_parent() == null:
		_monster.free()
	_holder.free()


func _transform() -> void:
	_player.run.ultimate.unlock()
	_player.run.ultimate.fill()
	assert_bool(_player.trigger_ultimate()).is_true()
	_player.ultimate_fx.attach()  # the end of the "transform" animation, without waiting for it
	await await_idle_frame()
	await await_idle_frame()
	_monster = _player.ultimate_fx.transformation as SausageMonster
	_touch_layer = _monster.get_node_or_null("MonsterTouchControls") as MonsterTouchControls


func _touch(finger: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = pressed
	_touch_layer._input(e)


func _drag(finger: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = at
	_touch_layer._input(e)


func test_the_monster_has_touch_controls_while_the_maguinho_is_away() -> void:
	assert_object(_touch_layer).is_not_null()
	assert_bool(_player.is_inside_tree()).is_false()
	assert_object(Globals.player).is_same(_monster)


func test_the_left_stick_walks_the_monster() -> void:
	var start := (_touch_layer.layout["move_zone"] as Rect2).get_center()
	_touch(1, start, true)
	_drag(1, start + Vector2(TouchLayout.STICK_RADIUS, 0))
	assert_float(Input.get_action_strength("ui_right")).is_greater(0.9)
	_monster.handle_movement_input()
	assert_float(_monster.velocity.x).is_greater(0.0)
	_touch(1, start, false)
	assert_float(Input.get_action_strength("ui_right")).is_equal(0.0)


func test_the_right_stick_punches_toward_its_direction_while_held() -> void:
	var start := (_touch_layer.layout["aim_zone"] as Rect2).get_center()
	_touch(2, start, true)
	_drag(2, start + Vector2(-TouchLayout.AIM_RADIUS, 0))
	_touch_layer._physics_process(0.016)
	await await_idle_frame()
	assert_str(_monster.last_anim_direction).is_equal("left")
	assert_bool(_monster.is_atatcking).is_true()
	_touch(2, start, false)


func test_a_finger_on_the_special_button_is_not_a_stick() -> void:
	var rect := _touch_layer.layout["ultimate"] as Rect2
	_touch(3, rect.get_center(), true)
	assert_int(_touch_layer.router.active_fingers()).is_equal(0)
	_touch(3, rect.get_center(), false)


func test_the_maguinho_returns_with_working_controls_and_nothing_stuck() -> void:
	var start := (_touch_layer.layout["move_zone"] as Rect2).get_center()
	_touch(1, start, true)
	_drag(1, start + Vector2(TouchLayout.STICK_RADIUS, 0))
	_monster._on_animation_player_animation_finished(&"transform")  # the end of the way back
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(_player.is_inside_tree()).is_true()
	# (Globals.player is NOT asserted: it is not restored on the way back, a pre-existing defect, see the backlog)
	assert_float(Input.get_action_strength("ui_right")).is_equal(0.0)  # the monster's stick left nothing held
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	var controls := _player.ability_hud.touch_controls
	assert_int(controls.router.active_fingers()).is_equal(0)
	# the Maguinho's twin-stick works again
	controls.relayout()
	var aim := (controls.layout["aim_zone"] as Rect2).get_center()
	var press := InputEventScreenTouch.new()
	press.index = 4
	press.position = aim
	press.pressed = true
	controls._input(press)
	var drag := InputEventScreenDrag.new()
	drag.index = 4
	drag.position = aim + Vector2(TouchLayout.AIM_RADIUS, 0)
	controls._input(drag)
	assert_bool(controls.combat.aim_active).is_true()
