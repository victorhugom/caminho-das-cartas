## V22 Sprint 02: the debug-only Fire meteor arena (playtest.ps1 -Fire). Earth's arena: test_earth_playtest.
extends GdUnitTestSuite

var _root: Node2D


func before_test() -> void:
	_root = Node2D.new()
	get_tree().root.add_child(_root)
	_root.global_position = Vector2(8000, 8000)


func after_test() -> void:
	_root.queue_free()


func _arena() -> FirePlaytest.FireArena:
	var arena := FirePlaytest.FireArena.new()
	_root.add_child(arena)
	arena.build()
	return arena


func test_the_arena_builds_every_station() -> void:
	var arena := _arena()
	# 1 + 4 + 5 + 3 dummies on the stations, 1 behind the wall, 1 inside the closed room
	assert_int(arena.dummies_spawned).is_equal(15)
	assert_int(arena.movers_spawned).is_equal(2)
	assert_int(arena.get_children().filter(func(n): return n is StaticBody2D).size()).is_equal(5)  # 1 wall + 4 of the room
	assert_int(arena.get_children().filter(func(n): return n is EnemyEye and n.speed > 0).size()).is_equal(3)


func test_dummies_never_chase_or_shoot() -> void:
	var arena := _arena()
	for child in arena.get_children():
		if child is EnemyEye and child.speed == 0:
			assert_int(child.tracking_distance).is_equal(0)


func test_a_dead_dummy_and_a_dead_mover_come_back() -> void:
	var arena := _arena()
	var first := arena.get_children().filter(func(n): return n is EnemyEye)[0] as EnemyEye
	var mover_at: Vector2 = FirePlaytest.MOVERS[0][0]
	var mover := arena.get_children().filter(func(n): return n is EnemyEye and n.position == mover_at)[0] as EnemyEye
	first.free()
	mover.free()
	await get_tree().create_timer(EarthPlaytest.RESPAWN_SECONDS + 0.4).timeout
	assert_int(arena.dummies_spawned).is_equal(16)
	assert_int(arena.movers_spawned).is_equal(3)


func test_the_closed_room_cannot_be_targeted_from_outside() -> void:
	var arena := _arena()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var inside := arena.global_position + FirePlaytest.ROOM_DUMMY
	var outside_feet := arena.global_position + FirePlaytest.ROOM_CENTRE + Vector2(-200, 0)
	assert_bool(FireMeteor.target_ok(_root.get_world_2d(), outside_feet, inside)).is_false()
	assert_bool(FireMeteor.target_ok(_root.get_world_2d(), outside_feet, outside_feet + Vector2(60, 0))).is_true()


func test_the_arena_is_off_unless_asked_for() -> void:
	assert_bool(FirePlaytest.enabled()).is_false()
	assert_bool(EarthPlaytest.enabled()).is_false()
