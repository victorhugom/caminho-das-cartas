## Combat 2.0 / M1: the reusable CardAim component (aim direction, muzzle, camera/zoom/resolution, walls) and the
## vector API of Shooter. Mouse input is fed through set_mouse_view_position (deterministic mode), the same path the
## scenario driver's "mouse_move" uses; the real OS mouse is covered by the manual validation checklist.
extends GdUnitTestSuite

const ANGLES: Array[float] = [0.0, 22.5, 45.0, 67.0, 90.0, 135.0, 157.0, 180.0, 200.0, 270.0, 290.0, 315.0]
const FAR := Vector2(20000, 20000)  # away from anything else in the test tree

var _root: Node2D


func before_test() -> void:
	CardAim.deterministic_input = true
	_root = Node2D.new()
	add_child(_root)


func after_test() -> void:
	CardAim.deterministic_input = false
	_root.queue_free()


func _aim(pos := FAR, parent: Node = null) -> CardAim:
	var a := CardAim.new()
	a.position = pos
	(parent if parent else _root).add_child(a)
	return a


func _wall(center: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 8  # layer 4 "wall"
	body.position = center
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	_root.add_child(body)
	return body


# ---- direction ---------------------------------------------------------------------------------------------------


func test_every_angle_points_the_card_and_the_muzzle_exactly() -> void:
	var aim := _aim()
	for deg in ANGLES:
		aim.aim_override = Vector2.from_angle(deg_to_rad(deg))
		await get_tree().process_frame
		var want := Vector2.from_angle(deg_to_rad(deg))
		assert_vector(aim.aim_direction).override_failure_message("direction @%s" % deg).is_equal_approx(
			want, Vector2(0.0001, 0.0001)
		)
		var muzzle := aim.get_node("Pivot/Muzzle") as Marker2D
		assert_vector(muzzle.global_position).override_failure_message("muzzle node @%s" % deg).is_equal_approx(
			aim.get_muzzle_position(), Vector2(0.001, 0.001)
		)
		assert_vector(aim.get_muzzle_position()).override_failure_message("muzzle @%s" % deg).is_equal_approx(
			FAR + want * aim.muzzle_distance(want), Vector2(0.001, 0.001)
		)
		assert_float(angle_difference(deg_to_rad(deg), (aim.get_node("Pivot") as Node2D).rotation)).is_equal_approx(
			0.0, 0.0001
		)
		var card := aim.get_node("Pivot/OrbitCard") as Node2D
		assert_float(card.global_rotation).override_failure_message("card upright @%s" % deg).is_equal_approx(
			0.0, 0.0001
		)


func test_before_the_mouse_is_used_the_hint_is_the_aim_then_the_mouse_takes_over() -> void:
	var aim := _aim()
	aim.set_hint(Vector2.LEFT)
	assert_vector(aim.current_direction()).is_equal(Vector2.LEFT)
	aim.set_mouse_view_position(Vector2(100, 0))  # no viewport camera in this test: view == world for the root canvas
	assert_bool(aim.mouse_active).is_true()


func test_cursor_over_the_pivot_keeps_the_last_direction_without_jitter() -> void:
	var aim := _aim(Vector2.ZERO)
	aim.set_mouse_view_position(Vector2(50, 0))
	await get_tree().process_frame
	assert_vector(aim.aim_direction).is_equal_approx(Vector2.RIGHT, Vector2(0.0001, 0.0001))
	aim.set_mouse_view_position(Vector2(2, 1))  # inside min_aim_distance
	await get_tree().process_frame
	assert_vector(aim.aim_direction).is_equal_approx(Vector2.RIGHT, Vector2(0.0001, 0.0001))


func test_sources_are_independent() -> void:
	var aim := _aim()
	aim.aim_source = CardAim.AimSource.MOVE_DIRECTION
	aim.set_hint(Vector2(0, -1))
	aim.set_mouse_view_position(Vector2(999, 999))
	assert_vector(aim.current_direction()).is_equal(Vector2.UP)  # the mouse is ignored when aiming by movement
	aim.aim_source = CardAim.AimSource.STICK
	aim.set_stick(Vector2(1, 1))
	assert_vector(aim.current_direction()).is_equal_approx(Vector2(1, 1).normalized(), Vector2(0.0001, 0.0001))
	aim.aim_override = Vector2.LEFT
	assert_vector(aim.current_direction()).is_equal(Vector2.LEFT)  # a forced direction beats every source


# ---- camera, zoom, resolution ------------------------------------------------------------------------------------


func _viewport(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_root.add_child(vp)
	return vp


func test_mouse_aim_is_correct_for_any_resolution_zoom_and_camera_position() -> void:
	var sizes: Array[Vector2i] = [Vector2i(640, 360), Vector2i(1280, 720), Vector2i(1920, 1080)]
	var zooms: Array[float] = [1.0, 2.0, 3.0]
	var cam_positions: Array[Vector2] = [Vector2.ZERO, Vector2(500, -300)]
	for size in sizes:
		var vp := _viewport(size)
		var cam := Camera2D.new()
		vp.add_child(cam)
		var aim := _aim(Vector2(40, 25), vp)
		for z in zooms:
			for cp in cam_positions:
				cam.zoom = Vector2(z, z)
				cam.global_position = cp
				cam.make_current()
				await get_tree().process_frame
				await get_tree().process_frame
				# pick world points around the character and find the screen pixel that shows each one
				for target: Vector2 in [
					Vector2(40, 25) + Vector2(60, 0),
					Vector2(40, 25) + Vector2(-35, 50),
					Vector2(40, 25) + Vector2(10, -80)
				]:
					var screen := vp.get_canvas_transform() * target
					aim.set_mouse_view_position(screen)
					var want := (target - aim.global_position).normalized()
					(
						assert_vector(aim.current_direction())
						. override_failure_message("size %s zoom %s cam %s target %s" % [size, z, cp, target])
						. is_equal_approx(want, Vector2(0.0001, 0.0001))
					)
					# and the formula the real game relies on: screen = centre + (world - camera) * zoom
					var expected_screen := Vector2(size) / 2.0 + (target - cp) * z
					assert_vector(screen).is_equal_approx(expected_screen, Vector2(0.01, 0.01))
		vp.queue_free()


func test_aim_follows_a_moving_camera_with_the_mouse_standing_still() -> void:
	var vp := _viewport(Vector2i(640, 360))
	var cam := Camera2D.new()
	vp.add_child(cam)
	cam.make_current()
	var aim := _aim(Vector2.ZERO, vp)
	aim.set_mouse_view_position(Vector2(320 + 100, 180))  # 100 px right of the screen centre
	await get_tree().process_frame
	await get_tree().process_frame
	assert_vector(aim.current_direction()).is_equal_approx(Vector2.RIGHT, Vector2(0.0001, 0.0001))
	cam.global_position = Vector2(100, -100)  # camera moves: the same pixel now shows another world point
	await get_tree().process_frame
	await get_tree().process_frame
	var world_under_cursor := Vector2(100, -100) + Vector2(100, 0)  # zoom 1
	assert_vector(aim.current_direction()).is_equal_approx(
		(world_under_cursor - aim.global_position).normalized(), Vector2(0.0001, 0.0001)
	)


func test_shot_uses_the_cursor_as_rendered_not_a_half_updated_frame() -> void:
	# A physics tick can move the character after the last rendered frame while the smoothed camera has not caught up.
	# The shot must go from the card you SEE to the cursor you see, and match what the card showed.
	var vp := _viewport(Vector2i(640, 360))
	var cam := Camera2D.new()
	vp.add_child(cam)
	cam.make_current()
	var aim := _aim(Vector2.ZERO, vp)
	aim.set_mouse_view_position(Vector2(320 + 100, 180 - 100))  # up-right of the screen centre, zoom 1
	await get_tree().process_frame
	await get_tree().process_frame
	var shown := aim.aim_direction
	assert_vector(shown).is_equal_approx(Vector2(1, -1).normalized(), Vector2(0.0001, 0.0001))
	aim.global_position += Vector2(40, 0)  # a physics step moved the character; no frame rendered yet
	var live := aim.current_direction()
	assert_float(absf(live.angle_to(shown))).is_greater(0.05)  # a mixed read WOULD have been wrong by several degrees
	var shot := aim.solve_shot()
	assert_vector(shot.direction).is_equal_approx(shown, Vector2(0.0001, 0.0001))
	assert_vector(aim.shown_direction()).is_equal_approx(shown, Vector2(0.0001, 0.0001))
	assert_float(aim.last_shot_live_error_deg).is_greater(2.0)


# ---- walls: the muzzle never ends up behind an obstacle ---------------------------------------------------------


func test_free_space_spawns_at_the_card_tip() -> void:
	var aim := _aim()
	aim.aim_override = Vector2.RIGHT
	await get_tree().physics_frame
	var shot := aim.solve_shot()
	assert_bool(shot.ok).is_true()
	assert_bool(shot.pulled_back).is_false()
	assert_vector(shot.origin).is_equal_approx(
		FAR + Vector2(aim.muzzle_distance(Vector2.RIGHT), 0), Vector2(0.001, 0.001)
	)


func test_wall_inside_the_orbit_pulls_the_muzzle_back_so_the_whole_projectile_fits() -> void:
	var aim := _aim()
	aim.aim_override = Vector2.RIGHT
	_wall(FAR + Vector2(22, 0), Vector2(2, 80))  # thin wall, face at x = 21: between the pivot and the end of the projectile
	await get_tree().physics_frame
	await get_tree().physics_frame
	var shot := aim.solve_shot()
	assert_bool(shot.ok).is_true()
	assert_bool(shot.pulled_back).is_true()
	# face (21) - half projectile length (7.75) - margin (1.5): the projectile front stops just short of the wall
	assert_float(shot.origin.x - FAR.x).is_equal_approx(21.0 - 7.75 - 1.5, 0.05)
	assert_float(shot.origin.y).is_equal_approx(FAR.y, 0.001)


func test_wall_just_past_the_card_tip_also_pulls_back() -> void:
	var aim := _aim()
	aim.aim_override = Vector2.RIGHT
	_wall(FAR + Vector2(25, 0), Vector2(2, 80))  # face at 24: beyond the tip (18) but inside the projectile reach
	await get_tree().physics_frame
	await get_tree().physics_frame
	var shot := aim.solve_shot()
	assert_bool(shot.ok).is_true()
	assert_bool(shot.pulled_back).is_true()
	assert_float(shot.origin.x - FAR.x).is_equal_approx(24.0 - 7.75 - 1.5, 0.05)


func test_point_blank_wall_blocks_the_shot() -> void:
	var aim := _aim()
	aim.aim_override = Vector2.RIGHT
	_wall(FAR + Vector2(13, 0), Vector2(2, 80))  # face at 12: not even a visible gap would fit
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(aim.solve_shot().ok).is_false()


func test_pivot_inside_a_tall_collider_blocks_toward_the_wall_only() -> void:
	# standing right below a tall wall: the collider spans from 47 px above the pivot to 9 px below it (the player's own
	# collision capsule ends 11 px below the pivot, so this is as close as a wall can get), so it contains the pivot
	# while the feet are free. RC2 (human playtest): every direction that is FREE must fire, sideways included (it used
	# to be blocked "along the wall"); only the shot INTO the wall stays blocked. A sideways shot is born below the
	# wall face, never inside it.
	var aim := _aim()
	_wall(FAR + Vector2(0, -19), Vector2(60, 56))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for deg in [0.0, 90.0, 180.0]:
		aim.aim_override = Vector2.from_angle(deg_to_rad(deg))
		var shot := aim.solve_shot()
		(
			assert_bool(shot.ok)
			. override_failure_message("a free direction must fire next to the wall @%s" % deg)
			. is_true()
		)
		assert_float(shot.origin.y - FAR.y).override_failure_message("born below the wall face").is_greater(9.0)
	aim.aim_override = Vector2.UP
	assert_bool(aim.solve_shot().ok).override_failure_message("into the wall must stay blocked").is_false()


func test_a_wall_behind_or_beyond_the_tip_does_not_matter() -> void:
	var aim := _aim()
	aim.aim_override = Vector2.RIGHT
	_wall(FAR + Vector2(-12, 0), Vector2(2, 80))  # behind
	_wall(FAR + Vector2(40, 0), Vector2(2, 80))  # beyond the projectile reach: it will meet it in flight, as it should
	await get_tree().physics_frame
	await get_tree().physics_frame
	var shot := aim.solve_shot()
	assert_bool(shot.ok).is_true()
	assert_bool(shot.pulled_back).is_false()


func test_an_obstacle_below_the_aim_line_does_not_block_a_shot_that_flies_above_it() -> void:
	var aim := _aim()
	aim.aim_override = Vector2.RIGHT
	_wall(FAR + Vector2(10, 14), Vector2(16, 16))  # y = 6..22 below the path (path half-width 3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(aim.solve_shot().ok).is_true()


func test_a_volley_keeps_its_direction_when_solved_again() -> void:
	var aim := _aim()
	aim.aim_override = Vector2.RIGHT
	await get_tree().physics_frame
	var shot := aim.solve_shot(Vector2.DOWN)  # the volley started aiming down; the card has moved on
	assert_vector(shot.direction).is_equal(Vector2.DOWN)
	assert_vector(shot.origin).is_equal_approx(
		FAR + Vector2(0, aim.muzzle_distance(Vector2.DOWN)), Vector2(0.001, 0.001)
	)


# ---- Shooter vector API ------------------------------------------------------------------------------------------


func test_shooter_vector_shot_origin_direction_and_rotation() -> void:
	var previous_scene := get_tree().current_scene
	var holder := Node2D.new()
	holder.add_child(Node2D.new())
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var shooter := (load("res://player/character_components/shooter.tscn") as PackedScene).instantiate() as Shooter
	shooter.projectile_config = load("res://player/projectile/playerProjectile/basic_projectile.tres")
	holder.add_child(shooter)
	for deg in ANGLES:
		for c in holder.get_children():
			if c is Projectile:
				c.free()
		var dir := Vector2.from_angle(deg_to_rad(deg))
		shooter.shoot_vector(Vector2(300, 200), dir, 1)
		var p: Projectile = null
		for c in holder.get_children():
			if c is Projectile:
				p = c
		assert_object(p).override_failure_message("no projectile @%s" % deg).is_not_null()
		assert_vector(p.global_position).is_equal_approx(Vector2(300, 200), Vector2(0.001, 0.001))
		assert_vector(p.direction).override_failure_message("dir @%s" % deg).is_equal_approx(
			dir, Vector2(0.0001, 0.0001)
		)
		# the sprite's visual heading (mirrored art for leftward shots) must equal the flight direction
		var heading := Vector2.from_angle(p.rotation) * (-1.0 if p.basic_projectile.flip_h else 1.0)
		assert_vector(heading).override_failure_message("sprite heading @%s" % deg).is_equal_approx(
			dir, Vector2(0.0001, 0.0001)
		)
	get_tree().current_scene = previous_scene
	holder.queue_free()


func test_shooter_volley_follows_the_resolver_and_skips_when_it_returns_null() -> void:
	var previous_scene := get_tree().current_scene
	var holder := Node2D.new()
	holder.add_child(Node2D.new())
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var shooter := (load("res://player/character_components/shooter.tscn") as PackedScene).instantiate() as Shooter
	shooter.projectile_config = load("res://player/projectile/playerProjectile/basic_projectile.tres")
	shooter.shoot_interval = 0.03
	holder.add_child(shooter)
	var calls := [0]
	var resolver := func(_dir: Vector2) -> Variant:
		calls[0] += 1
		return Vector2(500 + calls[0] * 10, 0) if calls[0] != 2 else null  # 2nd follow-up blocked
	shooter.shoot_vector(Vector2(100, 0), Vector2.RIGHT, 4, resolver)
	await await_millis(400)
	var xs: Array[float] = []
	for c in holder.get_children():
		if c is Projectile:
			xs.append(c.global_position.x)
	assert_int(xs.size()).is_equal(3)  # 1 first + 3 follow-ups - 1 blocked
	get_tree().current_scene = previous_scene
	holder.queue_free()
