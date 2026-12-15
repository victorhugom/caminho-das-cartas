## Regression (RC4): the Ultimate's transformation and the way back, repeated. Before the fix `Globals.player` stayed
## on the (removed) monster after the return, so enemies chased an orphan node; and every return leaked the monster.
## Everything runs on the real Player and SausageMonster scenes; the end of each "transform" animation is called.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const CYCLES := 4

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _enemy: FakeEnemy


class FakeEnemy:
	extends Node
	var target_seen: Node
	var updates := 0

	func update_target() -> void:
		target_seen = Globals.player
		updates += 1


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
	_enemy = FakeEnemy.new()
	_enemy.add_to_group("enemies")
	_holder.add_child(_enemy)


func after_test() -> void:
	Globals.run = null
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_player) and _player.get_parent() == null:
		_player.free()
	_holder.free()


## one full trip: Maguinho -> monster -> Maguinho. Returns the monster that was used.
func _round_trip() -> SausageMonster:
	_player.run.ultimate.unlock()
	_player.run.ultimate.fill()
	assert_bool(_player.trigger_ultimate()).is_true()
	_player.ultimate_fx.attach()
	await await_idle_frame()
	await await_idle_frame()
	var monster := _player.ultimate_fx.transformation as SausageMonster
	assert_object(Globals.player).is_same(monster)  # while transformed the monster is the player
	assert_object(_enemy.target_seen).is_same(monster)
	assert_object(Hud.health_bar.health).is_same(monster.health)
	monster._on_animation_player_animation_finished(&"transform")  # the way back
	await await_idle_frame()
	await await_idle_frame()
	return monster


func test_the_maguinho_is_the_global_player_again_after_every_return() -> void:
	for i in CYCLES:
		await _round_trip()
		assert_object(Globals.player).is_same(_player)
		assert_bool(_player.is_inside_tree()).is_true()
		assert_bool(_player.is_transforming).is_false()
		assert_object(_enemy.target_seen).is_same(_player)  # the enemies chase the Maguinho, not an orphan


func test_hud_camera_and_collisions_follow_the_maguinho_after_every_return() -> void:
	var layer := _player.collision_layer
	var mask := _player.collision_mask
	var hurt_layer := _player.hurt_box.collision_layer
	for i in CYCLES:
		await _round_trip()
		assert_object(Hud.health_bar.health).is_same(_player.health)
		assert_object(get_viewport().get_camera_2d()).is_same(_player.follow_camera)
		assert_int(_player.collision_layer).is_equal(layer)
		assert_int(_player.collision_mask).is_equal(mask)
		assert_int(_player.hurt_box.collision_layer).is_equal(hurt_layer)
		assert_bool(_player.is_physics_processing()).is_true()


func test_each_return_releases_the_monster_and_nothing_accumulates() -> void:
	var monsters: Array[SausageMonster] = []
	for i in CYCLES:
		monsters.append(await _round_trip())
	await await_idle_frame()
	for monster in monsters:
		assert_bool(not is_instance_valid(monster) or monster.is_queued_for_deletion()).is_true()
	var alive := 0
	for node in _holder.get_children():
		if node is SausageMonster or node is Player:
			alive += 1
	assert_int(alive).is_equal(1)  # exactly one Maguinho in the scene, no monster left behind
	assert_int(get_tree().get_nodes_in_group("enemies").size()).is_equal(1)


func test_combat_and_controls_work_after_repeated_transformations() -> void:
	for i in CYCLES:
		await _round_trip()
	Input.action_release("ui_right")
	assert_vector(_player.touch_move).is_equal(Vector2.ZERO)
	_player.debug_set_mana_capacity(10, 0)
	_player.debug_set_mana(10)
	var shots := _player.shots_fired
	assert_bool(_player._cast(&"basic", true)).is_true()  # the shared combat pipeline still answers
	assert_int(_player.shots_fired).is_equal(shots + 1)
	assert_bool(_player.ability_hud.is_inside_tree()).is_true()
	assert_bool(_player.ritual.is_inside_tree()).is_true()
	_player.run.ultimate.unlock()
	_player.run.ultimate.fill()
	assert_bool(_player.trigger_ultimate()).is_true()  # and the next transformation is still possible
	_player.ultimate_fx.attach()
	await await_idle_frame()
	assert_bool(Globals.player is SausageMonster).is_true()
	(Globals.player as SausageMonster)._on_animation_player_animation_finished(&"transform")
	await await_idle_frame()
	await await_idle_frame()
	assert_object(Globals.player).is_same(_player)
