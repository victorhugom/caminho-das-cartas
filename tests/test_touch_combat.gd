## Twin-stick bridge on a REAL Player: tap = select the card, release of the aim stick = cast the SELECTED card.
## Simulated input, not a physical device.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const FIRE_RETRY := 0.05

var _holder: Node2D
var _previous_scene: Node
var _player: Player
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


func after_test() -> void:
	Globals.run = null
	get_tree().current_scene = _previous_scene
	_holder.free()


func test_dragging_the_aim_stick_never_fires_letting_go_fires_once_at_the_basic_cadence() -> void:
	_combat.set_aim(Vector2.RIGHT, 1.0, true)
	assert_bool(_combat.fire_tick(0.016)).is_false()  # held: nothing leaves
	assert_int(_player.shots_fired).is_equal(0)
	_combat.fire_released(Vector2.RIGHT)
	assert_int(_player.shots_fired).is_equal(1)
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.RIGHT, Vector2(0.01, 0.01))
	assert_bool(_combat.fire_tick(0.016)).is_false()  # ONE shot per release, never a stream
	assert_int(_player.shots_fired).is_equal(1)
	# one mana payment of the basic card grants 5 uses (the existing economy, untouched)
	assert_float(_player.mana.current).is_equal(2.0)


func test_a_release_during_the_cadence_waits_for_it_but_not_forever() -> void:
	_combat.fire_released(Vector2.RIGHT)
	assert_int(_player.shots_fired).is_equal(1)
	_combat.fire_released(Vector2.LEFT)  # the cadence is still cooling down
	assert_int(_player.shots_fired).is_equal(1)
	_player.fire_cooldown_timer = 0.0
	assert_bool(_combat.fire_tick(0.05)).is_true()  # delivered as soon as the cadence allows it
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.LEFT, Vector2(0.02, 0.02))
	_combat.fire_released(Vector2.UP)
	_combat.fire_tick(TouchCombat.FIRE_BUFFER + 0.1)  # the buffer ran out
	_player.fire_cooldown_timer = 0.0
	assert_bool(_combat.fire_tick(0.016)).is_false()
	assert_int(_player.shots_fired).is_equal(2)


func test_nothing_fires_inside_the_dead_zone_or_when_cancelled() -> void:
	_combat.set_aim(Vector2.RIGHT, 0.1, false)
	assert_bool(_combat.fire_tick()).is_false()
	_combat.set_aim(Vector2.RIGHT, 1.0, true)
	_combat.cancel()  # focus lost / system touch cancelled: the armed aim is dropped without a shot
	assert_bool(_combat.fire_tick()).is_false()
	assert_int(_player.shots_fired).is_equal(0)


func test_aiming_in_every_direction_shoots_that_way() -> void:
	for angle in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		var dir := Vector2.RIGHT.rotated(deg_to_rad(angle))
		_player.fire_cooldown_timer = 0.0
		_combat.set_aim(dir, 1.0, true)
		_combat.fire_released(dir)
		assert_vector(_player.last_shot_direction).is_equal_approx(dir, Vector2(0.02, 0.02))
	assert_int(_player.shots_fired).is_equal(6)


func test_the_shot_is_born_at_the_orbiting_card_of_the_player_never_at_the_interface() -> void:
	_combat.set_aim(Vector2.LEFT, 1.0, true)
	_combat.fire_released(Vector2.LEFT)
	var orbit := _player.card_aim.orbit_center()
	var born := _player.last_shot_origin
	assert_float(born.distance_to(orbit)).is_less(_player.card_aim.muzzle_distance() + 40.0)
	assert_float(born.distance_to(_player.global_position)).is_less(90.0)


func test_a_point_blank_wall_fizzles_once_and_is_not_retried() -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 4
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(200, 200)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = _player.card_aim.orbit_center() + Vector2(110, 0)  # flush against the player's right side
	_holder.add_child(wall)
	await await_idle_frame()
	var blocked := _player.shots_blocked
	_combat.fire_released(Vector2.RIGHT)
	assert_int(_player.shots_fired).is_equal(0)
	assert_int(_player.shots_blocked).is_equal(blocked + 1)
	_player.fire_cooldown_timer = 0.0
	_combat.fire_tick(0.05)
	assert_int(_player.shots_blocked).is_equal(blocked + 1)  # no retry storm
	assert_float(_player.mana.current).is_equal(3.0)  # nothing was spent
	_combat.fire_released(Vector2.LEFT)  # the open side still works
	assert_int(_player.shots_fired).is_equal(1)


func test_tapping_a_card_only_selects_it() -> void:
	var before := _player.touch_move
	assert_bool(_combat.select(2)).is_true()
	assert_int(_combat.selected_slot).is_equal(2)
	assert_int(_player.shots_fired).is_equal(0)
	assert_vector(_player.card_aim.aim_override).is_equal(Vector2.ZERO)
	assert_vector(_player.touch_move).is_equal(before)
	assert_float(_player.mana.current).is_equal(3.0)
	assert_bool(_combat.select(1)).is_true()  # re-selecting is free too
	assert_int(_player.shots_fired).is_equal(0)


func test_an_empty_slot_cannot_be_selected() -> void:
	_player.debug_deck([&"basic", &"", &""], [])
	assert_bool(_combat.select(2)).is_false()


func test_releasing_the_stick_casts_the_selected_card_along_the_aim() -> void:
	_combat.select(2)  # water: a shot card with a cost
	_combat.set_aim(Vector2.DOWN, 1.0, true)
	assert_int(_player.shots_fired).is_equal(0)  # dragging casts nothing
	_combat.fire_released(Vector2.DOWN)
	assert_str(String(_player.last_ability)).is_equal("water")
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.DOWN, Vector2(0.02, 0.02))
	assert_float(_player.mana.current).is_less(3.0)
	assert_bool(_player.cooldowns.is_ready(&"water")).is_false()
	var mana_after := _player.mana.current
	_combat.fire_released(Vector2.DOWN)  # the cooldown refuses it: nothing is spent twice
	_combat.fire_tick(FIRE_RETRY)
	assert_float(_player.mana.current).is_equal(mana_after)


func test_with_the_basic_card_selected_the_stick_casts_the_basic_shot() -> void:
	_combat.select(0)
	_combat.fire_released(Vector2.LEFT)
	assert_str(String(_combat.fire_id())).is_equal("basic")
	assert_int(_player.shots_fired).is_equal(1)
	assert_float(_player.mana.current).is_equal(2.0)  # the basic card's own economy


func test_without_mana_the_selected_card_is_refused_and_nothing_is_spent() -> void:
	_player.mana.current = 0.0
	_combat.select(2)
	_combat.fire_released(Vector2.RIGHT)
	_combat.fire_tick(TouchCombat.FIRE_BUFFER + 0.1)
	assert_int(_player.shots_fired).is_equal(0)
	assert_float(_player.mana.current).is_equal(0.0)


func test_shot_cards_have_no_action_button_it_is_only_for_hold_powers() -> void:
	for slot in 3:
		_combat.select(slot)
		assert_bool(_combat.action_available()).is_false()
		assert_bool(_combat.use_action()).is_false()
	assert_int(_player.shots_fired).is_equal(0)


func test_a_ground_point_card_is_cast_by_the_release_at_the_aimed_distance() -> void:
	_player.debug_set_mana_capacity(10.0, 0.0)
	_player.debug_set_mana(10.0)
	_combat.select(1)  # fire: the meteor
	_combat.set_aim(Vector2.RIGHT, 0.5, true)
	assert_float(_player.card_aim.aim_distance_override).is_greater(0.0)  # the stick strength is the distance
	_combat.fire_released(Vector2.RIGHT)
	assert_bool(_player.meteors_refused > 0 or _player.cooldowns.is_ready(&"fire") == false).is_true()
	assert_int(_player.mana_denied).is_equal(0)
	assert_bool(_player.card_aim.preview_active).is_false()  # no preview left open


func test_the_last_aim_lingers_then_the_orbit_goes_back_to_following_the_player() -> void:
	_combat.set_aim(Vector2.UP, 1.0, true)
	_combat.set_aim(Vector2.ZERO, 0.0, false)
	assert_vector(_player.card_aim.aim_override).is_equal(Vector2.UP)
	_combat.update(TouchCombat.AIM_LINGER * 0.5)
	assert_vector(_player.card_aim.aim_override).is_equal(Vector2.UP)
	_combat.update(TouchCombat.AIM_LINGER)
	assert_vector(_player.card_aim.aim_override).is_equal(Vector2.ZERO)


func test_cancel_stops_everything_without_a_shot() -> void:
	_combat.set_move(Vector2.RIGHT)
	_combat.set_aim(Vector2.RIGHT, 1.0, true)
	_combat.cancel()
	assert_bool(_combat.fire_tick()).is_false()
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	assert_vector(_player.card_aim.aim_override).is_equal(Vector2.ZERO)


func test_movement_is_independent_of_aim_and_selection() -> void:
	_combat.set_move(Vector2(0.6, -0.8))
	_combat.set_aim(Vector2.LEFT, 1.0, true)
	_combat.select(2)
	assert_vector(_player.touch_move).is_equal(Vector2(0.6, -0.8))
	_combat.set_aim(Vector2.ZERO, 0.0, false)
	assert_vector(_player.touch_move).is_equal(Vector2(0.6, -0.8))


func test_blocked_controls_neither_fire_nor_act() -> void:
	_player.is_dying = true
	_combat.set_aim(Vector2.RIGHT, 1.0, true)
	_combat.select(2)
	_combat.fire_released(Vector2.RIGHT)
	assert_bool(_combat.use_action()).is_false()
	assert_int(_player.shots_fired).is_equal(0)
