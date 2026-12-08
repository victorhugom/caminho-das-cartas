## V22 Sprint 01-E: the debug-only Earth spikes arena (playtest.ps1 -Earth).
extends GdUnitTestSuite

var _root: Node2D


func before_test() -> void:
	_root = Node2D.new()
	get_tree().root.add_child(_root)


func after_test() -> void:
	_root.queue_free()


func _arena() -> EarthPlaytest.EarthArena:
	var arena := EarthPlaytest.EarthArena.new()
	_root.add_child(arena)
	arena.build()
	return arena


func test_the_arena_builds_every_station() -> void:
	var arena := _arena()
	# 1 + 4 + 5 + 2 dummies on the stations, 2 behind the walls
	assert_int(arena.dummies_spawned).is_equal(14)
	assert_int(arena.get_children().filter(func(n): return n is StaticBody2D).size()).is_equal(2)
	assert_int(arena.get_children().filter(func(n): return n is EnemyEye and n.speed > 0).size()).is_equal(3)


func test_dummies_never_chase_or_shoot() -> void:
	var arena := _arena()
	for child in arena.get_children():
		if child is EnemyEye and child.speed == 0:
			assert_int(child.tracking_distance).is_equal(0)


func test_a_dead_dummy_comes_back() -> void:
	var arena := _arena()
	var first := arena.get_children().filter(func(n): return n is EnemyEye)[0] as EnemyEye
	first.free()
	await get_tree().create_timer(EarthPlaytest.RESPAWN_SECONDS + 0.3).timeout
	assert_int(arena.dummies_spawned).is_equal(15)


func test_the_arena_is_off_unless_asked_for() -> void:
	assert_bool(EarthPlaytest.enabled()).is_false()
