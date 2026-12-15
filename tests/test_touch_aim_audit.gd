## V02 audit of the right stick on a REAL Player: the aim language (drag = direction, release = basic shot) must not
## depend on which card is selected. Simulated input, not a physical device.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const HAND: Array[StringName] = [&"basic", &"fire", &"water"]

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
	_player.debug_deck(HAND, [])
	_player.mana.set_base_regen(0.0)
	_player.mana.current = 6.0
	_combat = TouchCombat.new(_player)


func after_test() -> void:
	Globals.run = null
	get_tree().current_scene = _previous_scene
	_holder.free()


func test_the_stick_gives_the_same_aim_whatever_card_is_selected() -> void:
	for slot in 3:
		_combat.select(slot)
		_combat.set_aim(Vector2.UP, 0.8, true)
		assert_vector(_player.card_aim.aim_override).is_equal_approx(Vector2.UP, Vector2(0.001, 0.001))
		assert_vector(_combat.aim_direction).is_equal_approx(Vector2.UP, Vector2(0.001, 0.001))
		_combat.set_aim(Vector2.ZERO, 0.0, false)
		_combat.cancel()


func test_releasing_casts_exactly_the_selected_card_one_mechanism_for_all() -> void:
	var expected := {0: "basic", 1: "fire", 2: "water"}
	for slot in 3:
		_player.fire_cooldown_timer = 0.0
		_player.mana.current = 6.0
		_combat.select(slot)
		assert_str(String(_combat.selected_def().id)).is_equal(expected[slot])
		var before := _player.mana.current
		_combat.set_aim(Vector2.LEFT, 1.0, true)
		_combat.fire_released(Vector2.LEFT)
		assert_int(_combat.actions_used).is_equal(0)  # the action button was never involved
		if slot == 2:
			assert_str(String(_player.last_ability)).is_equal("water")  # the selected card, not the basic shot
			assert_float(_player.mana.current).is_less(before)
		_combat.cancel()


func test_choosing_a_card_while_aiming_keeps_the_aim_and_the_release_still_fires_once() -> void:
	_combat.select(0)
	_combat.set_aim(Vector2.RIGHT, 0.9, true)
	_combat.select(1)  # a second finger taps another card in the middle of the drag
	_combat.select(2)
	assert_bool(_combat.aim_active).is_true()
	assert_vector(_combat.aim_direction).is_equal_approx(Vector2.RIGHT, Vector2(0.001, 0.001))
	_combat.fire_released(Vector2.RIGHT)
	assert_int(_player.shots_fired).is_equal(1)
	assert_bool(_combat.fire_tick(0.016)).is_false()  # the last selected card (water) fired once, never a stream


func test_a_ground_point_card_reads_the_stored_stick_strength_when_it_is_selected_after_aiming() -> void:
	var fire_slot := 1
	assert_str(String(_player.loadout.ability_at(fire_slot))).is_equal("fire")
	_combat.select(2)  # water: no ground point
	_combat.set_aim(Vector2.RIGHT, 0.5, true)
	assert_float(_player.card_aim.aim_distance_override).is_equal(-1.0)
	_combat.set_aim(Vector2.ZERO, 0.0, false)
	_combat.select(fire_slot)  # the meteor: its distance comes from the strength the player already gave
	var def := _combat.selected_def()
	assert_bool(_combat.ground_point(def)).is_true()
	var expected := lerpf(def.target_range_min, def.target_range, 0.5)
	assert_float(_player.card_aim.aim_distance_override).is_equal_approx(expected, 0.01)
	_combat.select(2)  # and a plain shot gives it back
	assert_float(_player.card_aim.aim_distance_override).is_equal(-1.0)


func test_without_mana_the_release_is_refused_cleanly_and_nothing_stays_pending() -> void:
	_player.mana.current = 0.0
	_combat.select(1)
	_combat.fire_released(Vector2.RIGHT)
	_combat.fire_tick(TouchCombat.FIRE_BUFFER + 0.1)
	assert_int(_player.shots_fired).is_equal(0)
	assert_bool(_combat.fire_tick(0.016)).is_false()
	assert_float(_player.mana.current).is_equal(0.0)  # nothing was spent


func test_a_card_tap_with_a_second_finger_never_cancels_or_fires_the_aim() -> void:
	var router := TouchAimRouter.new()
	var released := []
	router.aim_released.connect(func(dir: Vector2, _s: float) -> void: released.append(dir))
	router.card_selected.connect(func(slot: int) -> void: _combat.select(slot))
	router.aimed.connect(func(dir: Vector2, s: float, active: bool) -> void: _combat.set_aim(dir, s, active))
	assert_bool(router.press(0, TouchAimRouter.Pad.AIM, Vector2(500, 300), 80.0)).is_true()
	router.drag(0, Vector2(560, 300))
	assert_bool(router.press(1, TouchAimRouter.Pad.CARD_1, Vector2(100, 300), 40.0)).is_true()
	router.release(1)  # the tap selects card 1
	assert_int(_combat.selected_slot).is_equal(1)
	assert_bool(_combat.aim_active).is_true()
	assert_int(released.size()).is_equal(0)  # the tap fired nothing
	router.release(0)
	assert_int(released.size()).is_equal(1)
	assert_vector(released[0]).is_equal_approx(Vector2.RIGHT, Vector2(0.01, 0.01))
