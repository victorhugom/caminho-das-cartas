## M3.2 on a real Player: keys 1/2/3, mana, individual cooldowns, the free basic attack, menus, kill reward.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const EYE_SCENE := "res://enemies/enemyEye.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player


func before_test() -> void:
	Globals.run = RunState.new_run()  # the legacy test hand: fire, water, wind  # every test starts a fresh run
	Globals.run.mana.set_capacity(10.0)  # these tests are about casting, not capacity: every card is affordable
	Globals.run.mana.current = 10.0
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = Vector2(400, 400)
	_holder.add_child(_player)
	_player.card_aim.aim_direction = Vector2.RIGHT


func after_test() -> void:
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


func _tick(seconds: float) -> void:
	_player.mana.tick(seconds)
	_player.cooldowns.tick(seconds)
	_player.fire_cooldown_timer = maxf(_player.fire_cooldown_timer - seconds, 0.0)


## Test isolation: a pool big enough that the economy (30 MP) is not what a cooldown test measures.
func _roomy_mana() -> void:
	_player.mana.maximum = 100.0  # beyond the cap on purpose: the casts of these tests cost 11 units together
	_player.mana.current = 100.0


func test_each_ability_spends_its_own_mana_and_starts_only_its_own_cooldown() -> void:
	_roomy_mana()  # the three casts cost 11 units: more than a full pool, and this test is about costs, not capacity
	_player.mana.maximum = 100.0
	_player.mana.current = 100.0
	var cases := {0: [&"fire", 4.0, 0.90], 1: [&"water", 2.0, 0.35], 2: [&"wind", 5.0, 0.75]}
	for slot: int in cases:
		var before := _player.mana.current
		assert_bool(_player.cast_slot(slot)).is_true()
		assert_float(before - _player.mana.current).is_equal_approx(cases[slot][1], 1e-4)
		assert_float(_player.cooldowns.remaining(cases[slot][0])).is_equal_approx(cases[slot][2], 1e-4)
	assert_int(_player.abilities_cast).is_equal(3)


func test_pressing_again_during_the_cooldown_does_nothing() -> void:
	assert_bool(_player.cast_slot(0)).is_true()
	var mana := _player.mana.current
	var shots := _player.shots_fired
	for i in 5:
		assert_bool(_player.cast_slot(0)).is_false()
	assert_float(_player.mana.current).is_equal(mana)
	assert_int(_player.shots_fired).is_equal(shots)
	assert_int(_player.mana_denied).is_equal(0)  # a cooldown refusal is not a mana refusal


func test_not_enough_mana_refuses_without_side_effects() -> void:
	_player.mana.current = 3.9
	assert_bool(_player.cast_slot(0)).is_false()  # fire costs 4: 3.9 units do not pay it
	assert_float(_player.mana.current).is_equal(3.9)
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_true()
	assert_int(_player.mana_denied).is_equal(1)
	assert_int(_player.shots_fired).is_equal(0)
	assert_str(String(_player.last_denied_id)).is_equal("fire")


func test_exactly_enough_mana_casts_and_leaves_zero() -> void:
	_player.mana.current = 4.0
	assert_bool(_player.cast_slot(0)).is_true()
	assert_float(_player.mana.current).is_equal(0.0)


func test_the_basic_card_costs_one_unit_and_is_the_cheapest_way_to_fight() -> void:
	_player.debug_deck([&"basic", &"fire", &"water"], [])
	_player.mana.current = 0.9
	assert_bool(_player.cast_slot(0)).is_false()  # 0.9 units do not pay the 1 unit of the basic card
	_player.mana.current = 1.0
	assert_bool(_player.cast_slot(0)).is_true()  # the basic card is a deck card in slot 1
	assert_float(_player.mana.current).is_equal(0.0)
	assert_float(_player.fire_cooldown_timer).is_equal(0.45)
	assert_float(_player.last_fire_cooldown).is_equal(0.45)


func test_the_basic_card_is_independent_of_other_cards_cooldowns() -> void:
	_player.debug_deck([&"basic", &"fire", &"water"], [])
	assert_bool(_player.cast_slot(1)).is_true()  # fire, 0.5 s
	assert_bool(_player.cast_slot(0)).is_true()  # the basic card is not blocked by it
	assert_bool(_player.cast_slot(0)).is_false()  # but it has its own 0.45 s cadence
	_tick(0.5)
	assert_bool(_player.cast_slot(0)).is_true()


func test_rapid_switching_between_abilities_is_limited_only_by_mana_and_each_cooldown() -> void:
	_roomy_mana()
	assert_bool(_player.cast_slot(0)).is_true()
	assert_bool(_player.cast_slot(1)).is_true()
	assert_bool(_player.cast_slot(2)).is_true()
	assert_bool(_player.cast_slot(0)).is_false()
	assert_bool(_player.cast_slot(1)).is_false()
	_tick(0.41)  # water (0.35) is back, fire (0.90) is not
	assert_bool(_player.cast_slot(1)).is_true()
	assert_bool(_player.cast_slot(0)).is_false()
	_tick(0.5)  # fire (0.90) is back at 0.91 s
	assert_bool(_player.cast_slot(0)).is_true()


func test_a_menu_pause_blocks_casts_and_does_not_start_cooldowns_or_spend_mana() -> void:
	get_tree().paused = true
	assert_bool(_player.cast_slot(0)).is_false()
	assert_bool(_player.try_fire()).is_false()
	get_tree().paused = false
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_true()


func test_a_dead_player_cannot_cast() -> void:
	_player.is_dying = true
	assert_bool(_player.cast_slot(0)).is_false()
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)


func test_empty_or_invalid_slots_do_nothing() -> void:
	_player.loadout.slots[1] = &""
	assert_bool(_player.cast_slot(1)).is_false()
	assert_bool(_player.cast_slot(7)).is_false()
	assert_bool(_player.cast_slot(-1)).is_false()
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)


func test_fire_meteor_carries_the_ability_damage() -> void:
	assert_bool(_player.cast_slot(0)).is_true()
	assert_float(_player.last_fire_meteor.damage).is_equal_approx(2.5, 1e-6)  # V22 Fogo V04: a meteor, no projectile
	assert_object(_player.last_fire_meteor.source).is_same(_player)
	assert_object(_player.shooter.last_projectile).is_null()
	_player.debug_deck([&"basic", &"fire", &"water"], [])
	assert_bool(_player.cast_slot(0)).is_true()
	assert_float(_player.shooter.last_projectile.effective_damage()).is_equal(1.0)


func _eye() -> EnemyEye:
	var eye := (load(EYE_SCENE) as PackedScene).instantiate() as EnemyEye
	eye.position = Vector2(2000, 2000)
	_holder.add_child(eye)
	return eye


func test_killing_a_common_enemy_pays_mana_once_and_the_boss_pays_none() -> void:
	var eye := _eye()
	_player.mana.current = 5.0
	eye.health.apply_damage(1.0, _player)
	eye.health.apply_damage(1.0, _player)
	assert_float(_player.mana.current).is_equal(5.0)  # still alive (3 HP)
	eye.health.apply_damage(1.0, _player)
	assert_float(_player.mana.current).is_equal(5.0 + AbilityTuning.MANA_PER_COMMON_KILL)
	eye.health.apply_damage(1.0, _player)  # corpse hit again: no second reward
	assert_float(_player.mana.current).is_equal(5.0 + AbilityTuning.MANA_PER_COMMON_KILL)
	_player.on_enemy_killed(auto_free(Node.new()))  # not an enemy: nothing
	assert_float(_player.mana.current).is_equal(5.0 + AbilityTuning.MANA_PER_COMMON_KILL)


func test_fractional_ability_damage_kills_an_eye_in_two_fire_hits() -> void:
	var eye := _eye()  # 3 HP: 2.5 + 2.5 = 5 >= 3 -> dead on the second hit, alive after the first (0.5 left of carry)
	eye.health.apply_damage(2.5, _player)
	assert_int(eye.health.current_health).is_equal(1)
	_player.mana.current = 0.0
	eye.health.apply_damage(2.5, _player)
	assert_int(eye.health.current_health).is_less_equal(0)
	assert_float(_player.mana.current).is_equal(AbilityTuning.MANA_PER_COMMON_KILL)  # exactly one reward
