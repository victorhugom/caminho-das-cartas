## D-112 (V22 Fogo V04) on a real Player: mana and cooldown at the click, refusals that cost nothing, the range limits,
## the aim preview, and the other cards left alone.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const FEET := Vector2(6000, 6000)

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _last_wall := Vector2.ZERO


func before_test() -> void:
	Globals.run = RunState.new_run()  # the legacy test hand: fire, water, wind
	Globals.run.mana.set_capacity(10.0)  # gameplay test, not an economy one: every card is affordable
	Globals.run.mana.current = 10.0
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = FEET
	_holder.add_child(_player)
	_player.card_aim.aim_override = Vector2.RIGHT  # forced: the facing hint would turn it down
	# the cursor is pinned too: other suites leave scripted/real mouse state behind and the aim point follows the cursor
	CardAim.deterministic_input = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	# the cursor is pinned AFTER the camera settled: the view->world conversion uses the canvas transform of the moment,
	# and a transform still moving left the aim point short of 192 px (the root of the old "flaky" meteor tests)
	var aim := _player.card_aim
	aim.set_mouse_view_position(aim.get_viewport().get_canvas_transform() * (aim.orbit_center() + Vector2.RIGHT * 192.0))
	await get_tree().process_frame


func after_test() -> void:
	CardAim.deterministic_input = false
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


func _tick(seconds: float) -> void:
	_player.mana.tick(seconds)
	_player.cooldowns.tick(seconds)


func _wall(at: Vector2, size := Vector2(8, 300)) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 8
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	_holder.add_child(body)
	body.global_position = at
	_last_wall = at


## Waits until the last wall is really in the physics space (a fixed frame count is flaky on a loaded machine).
func _physics() -> void:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = _last_wall
	query.collision_mask = FireMeteor.WALL_LAYERS
	for i in 60:
		await get_tree().physics_frame
		if i >= 1 and not _holder.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty():
			return


func test_a_cast_spends_its_4_mana_and_starts_the_090_s_cooldown_and_fires_no_projectile() -> void:
	assert_bool(_player.cast_slot(0)).is_true()
	assert_float(_player.mana.maximum - _player.mana.current).is_equal_approx(4.0, 1e-4)
	assert_float(_player.cooldowns.remaining(&"fire")).is_equal_approx(0.90, 1e-4)
	assert_int(_player.abilities_cast).is_equal(1)
	assert_object(_player.last_fire_meteor).is_not_null()
	assert_object(_player.shooter.last_projectile).is_null()


func test_the_point_is_confirmed_at_the_click_and_stays_fixed() -> void:
	var point := _player.card_aim.target_point()
	assert_bool(_player.cast_slot(0)).is_true()
	var meteor := _player.last_fire_meteor
	assert_vector(meteor.impact_point).is_equal(point)
	assert_vector(meteor.global_position).is_equal(point)
	_player.global_position += Vector2(0, 50)  # the caster moves away: the point does not follow
	_player.card_aim.aim_override = Vector2.UP
	await get_tree().process_frame
	assert_vector(meteor.global_position).is_equal(point)


func test_pressing_again_during_the_cooldown_does_nothing() -> void:
	assert_bool(_player.cast_slot(0)).is_true()
	var mana := _player.mana.current
	for i in 5:
		assert_bool(_player.cast_slot(0)).is_false()
	assert_float(_player.mana.current).is_equal(mana)
	assert_int(_player.abilities_cast).is_equal(1)
	_tick(0.91)
	assert_bool(_player.cast_slot(0)).is_true()


func test_without_mana_nothing_is_cast_and_nothing_starts() -> void:
	_player.mana.current = 3.0
	assert_bool(_player.cast_slot(0)).is_false()
	assert_float(_player.mana.current).is_equal(3.0)
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_true()
	assert_object(_player.last_fire_meteor).is_null()


func test_a_point_behind_a_wall_is_refused_with_no_mana_no_cooldown_and_no_cast() -> void:
	_wall(FEET + Vector2(100, 0))  # between the caster and the point 192 px away
	await _physics()
	assert_bool(_player.cast_slot(0)).is_false()
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_bool(_player.cooldowns.is_ready(&"fire")).is_true()
	assert_int(_player.abilities_cast).is_equal(0)
	assert_int(_player.meteors_refused).is_equal(1)
	assert_object(_player.last_fire_meteor).is_null()
	assert_int(_holder.get_children().filter(func(n): return n is FireMeteor).size()).is_equal(0)


func test_a_point_inside_a_wall_is_refused_too() -> void:
	var point := _player.card_aim.target_point()
	_wall(point, Vector2(80, 80))
	await _physics()
	assert_bool(_player.cast_slot(0)).is_false()
	assert_float(_player.mana.current).is_equal(_player.mana.maximum)
	assert_int(_player.meteors_refused).is_equal(1)


func test_the_target_never_goes_beyond_192_px_nor_closer_than_48_px() -> void:
	var aim := _player.card_aim
	assert_float(aim.target_point().distance_to(aim.orbit_center())).is_equal_approx(192.0, 1e-3)  # no cursor: max range
	CardAim.deterministic_input = true  # the cursor is the scripted one, not the real mouse
	var center := aim.orbit_center()
	for case in [[400.0, 192.0], [120.0, 120.0], [10.0, 48.0]]:
		aim.set_mouse_view_position(aim.get_viewport().get_canvas_transform() * (center + Vector2.RIGHT * case[0]))
		assert_float(aim.target_point().distance_to(center)).is_equal_approx(case[1], 0.6)
	CardAim.deterministic_input = false


func test_the_aim_shows_the_meteor_ring_only_while_fire_is_selected() -> void:
	_player.select_shot(&"fire")
	assert_bool(_player.card_aim.preview_active).is_true()
	assert_int(_player.card_aim.preview_style).is_equal(CardAim.PreviewStyle.METEOR)
	assert_float(_player.card_aim.preview_radius).is_equal(32.0)
	assert_float(_player.card_aim.preview_range_min).is_equal(48.0)
	assert_float(_player.card_aim.preview_range).is_equal(192.0)
	_player.select_shot(&"water")
	assert_bool(_player.card_aim.preview_active).is_false()
	_player.select_shot(&"basic")
	assert_bool(_player.card_aim.preview_active).is_false()


func test_the_ring_turns_red_when_the_click_would_be_refused() -> void:
	_player.select_shot(&"fire")
	_player._sync_shot_preview()
	assert_bool(_player.card_aim.preview_valid).is_true()
	_wall(FEET + Vector2(100, 0))
	await _physics()
	_player._sync_shot_preview()
	assert_bool(_player.card_aim.preview_valid).is_false()


func test_the_other_cards_are_left_alone() -> void:
	# water and wind still fire their projectile with their own numbers; Earth still raises its spikes
	_player.mana.maximum = 100.0
	_player.mana.current = 100.0
	assert_bool(_player.cast_slot(1)).is_true()
	assert_float(_player.shooter.last_projectile.effective_damage()).is_equal_approx(1.5, 1e-6)
	assert_float(100.0 - _player.mana.current).is_equal_approx(2.0, 1e-4)
	assert_object(_player.last_fire_meteor).is_null()
	assert_bool(_player.cast_slot(2)).is_true()
	assert_float(_player.shooter.last_projectile.effective_damage()).is_equal_approx(2.0, 1e-6)
	_player.debug_deck([&"basic", &"earth", &"water"], [])
	assert_bool(_player.cast_slot(1)).is_true()
	assert_object(_player.last_earth_spikes).is_not_null()
	assert_float(_player.cooldowns.remaining(&"earth")).is_equal_approx(1.10, 1e-4)
