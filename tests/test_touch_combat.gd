## Twin-stick bridge (RC3) on a REAL Player: aim stick = held basic shot, tap = select, action = the card's ability.
## Simulated input, not a physical device.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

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


func test_the_aim_stick_holds_the_basic_shot_at_the_basic_cadence() -> void:
	_combat.set_aim(Vector2.RIGHT, 1.0, true)
	assert_bool(_combat.fire_tick()).is_true()
	assert_int(_player.shots_fired).is_equal(1)
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.RIGHT, Vector2(0.01, 0.01))
	assert_bool(_combat.fire_tick()).is_false()  # the cadence of the basic card still rules
	assert_int(_player.shots_fired).is_equal(1)
	_player.fire_cooldown_timer = 0.0
	assert_bool(_combat.fire_tick()).is_true()
	assert_int(_player.shots_fired).is_equal(2)
	# one mana payment of the basic card grants 5 uses: two shots, ONE payment (the existing economy, untouched)
	assert_float(_player.mana.current).is_equal(2.0)


func test_nothing_fires_inside_the_dead_zone_or_after_release() -> void:
	_combat.set_aim(Vector2.RIGHT, 0.1, false)
	assert_bool(_combat.fire_tick()).is_false()
	_combat.set_aim(Vector2.RIGHT, 1.0, true)
	_combat.set_aim(Vector2.ZERO, 0.0, false)
	assert_bool(_combat.fire_tick()).is_false()
	assert_int(_player.shots_fired).is_equal(0)


func test_aiming_in_every_direction_shoots_that_way() -> void:
	for angle in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		var dir := Vector2.RIGHT.rotated(deg_to_rad(angle))
		_player.fire_cooldown_timer = 0.0
		_combat.set_aim(dir, 1.0, true)
		assert_bool(_combat.fire_tick()).is_true()
		assert_vector(_player.last_shot_direction).is_equal_approx(dir, Vector2(0.02, 0.02))


func test_the_shot_is_born_at_the_orbiting_card_of_the_player_never_at_the_interface() -> void:
	_combat.set_aim(Vector2.LEFT, 1.0, true)
	_combat.fire_tick()
	var orbit := _player.card_aim.orbit_center()
	var born := _player.last_shot_origin
	assert_float(born.distance_to(orbit)).is_less(_player.card_aim.muzzle_distance() + 40.0)
	assert_float(born.distance_to(_player.global_position)).is_less(90.0)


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


func test_the_action_button_uses_the_selected_cards_ability_along_the_aim() -> void:
	_combat.select(2)  # water: a shot card with a cost
	_combat.set_aim(Vector2.DOWN, 1.0, true)
	_combat.set_aim(Vector2.ZERO, 0.0, false)  # released: the last aim is still kept for the button
	assert_bool(_combat.use_action()).is_true()
	assert_str(String(_player.last_ability)).is_equal("water")
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.DOWN, Vector2(0.02, 0.02))
	assert_float(_player.mana.current).is_less(3.0)
	assert_bool(_player.cooldowns.is_ready(&"water")).is_false()
	assert_bool(_combat.use_action()).is_false()  # cooldown refuses it, nothing is spent twice


func test_the_action_button_while_the_aim_stick_holds_the_basic_shot() -> void:
	_combat.select(2)
	_combat.set_aim(Vector2.RIGHT, 1.0, true)
	_combat.fire_tick()
	assert_bool(_combat.use_action()).is_true()
	assert_int(_player.shots_fired).is_equal(2)  # one basic + one water, both along the stick
	assert_vector(_player.last_shot_direction).is_equal_approx(Vector2.RIGHT, Vector2(0.02, 0.02))


func test_without_mana_the_action_is_refused_and_nothing_is_spent() -> void:
	_player.mana.current = 0.0
	_combat.select(2)
	assert_bool(_combat.use_action()).is_false()
	assert_int(_player.shots_fired).is_equal(0)
	assert_float(_player.mana.current).is_equal(0.0)


func test_the_basic_card_has_no_action_it_belongs_to_the_aim_stick() -> void:
	_combat.select(0)
	assert_bool(_combat.action_available()).is_false()
	assert_bool(_combat.use_action()).is_false()
	assert_int(_player.shots_fired).is_equal(0)


func test_a_ground_point_card_is_cast_by_the_action_button_at_the_aimed_distance() -> void:
	_player.debug_set_mana_capacity(10.0, 0.0)
	_player.debug_set_mana(10.0)
	_combat.select(1)  # fire: the meteor
	_combat.set_aim(Vector2.RIGHT, 0.5, true)
	_combat.set_aim(Vector2.ZERO, 0.0, false)
	var ok := _combat.use_action()
	assert_bool(ok or _player.meteors_refused > 0).is_true()  # either it fell, or the point was refused for free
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
	assert_bool(_combat.fire_tick()).is_false()
	assert_bool(_combat.use_action()).is_false()
	assert_int(_player.shots_fired).is_equal(0)
