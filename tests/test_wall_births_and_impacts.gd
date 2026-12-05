## M1 Final Polish: births near walls and corners (real physics) and the impact feedback kinds.
extends GdUnitTestSuite

const PROJECTILE_SCENE := preload("res://player/projectile.tscn")
const FAR := Vector2(5000, 5000)
const BASIC_PROJECTILE := "res://player/projectile/playerProjectile/basic_projectile.tres"
const SHOOTER_SCENE := "res://player/character_components/shooter.tscn"

var _root: Node2D
var _previous_scene: Node


func before_test() -> void:
	CardAim.deterministic_input = true
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root


func after_test() -> void:
	CardAim.deterministic_input = false
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_root.queue_free()


## A body stand-in like the Player: [Back, Sprite, Front] siblings and the aim added last.
func _body() -> Dictionary:
	var body := Node2D.new()
	body.position = FAR
	_root.add_child(body)
	var back := Node2D.new()
	back.name = "Back"
	body.add_child(back)
	var sprite := Node2D.new()
	sprite.name = "Sprite"
	body.add_child(sprite)
	var front := Node2D.new()
	front.name = "Front"
	body.add_child(front)
	var aim := CardAim.new()
	aim.position = Vector2(0, -16)
	aim.body_sprite = sprite
	body.add_child(aim)
	return {"body": body, "sprite": sprite, "aim": aim}


func _aim_at(aim: CardAim, deg: float) -> void:
	aim.aim_override = Vector2.from_angle(deg_to_rad(deg))
	await get_tree().process_frame


func _wall(center: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 8
	body.position = FAR + center
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	_root.add_child(body)
	return body


# ---- births near walls and corners (real physics) ----------------------------------------------------------------


func _hull_overlaps(space: PhysicsDirectSpaceState2D, pos: Vector2, dir: Vector2) -> bool:
	var rect := RectangleShape2D.new()
	rect.size = Vector2(15.5, 6)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = rect
	q.transform = Transform2D(dir.angle(), pos)
	q.collision_mask = 12
	return not space.intersect_shape(q, 1).is_empty()


func _assert_all_directions_born_legally(aim: CardAim, label: String) -> Dictionary:
	var stats := {"free": 0, "pulled": 0, "blocked": 0}
	var space := aim.get_world_2d().direct_space_state
	for i in range(72):
		var dir := Vector2.from_angle(deg_to_rad(i * 5.0 + 1.0))
		aim.aim_override = dir
		var shot := aim.solve_shot()
		if not shot.ok:
			stats.blocked += 1
			continue
		stats.pulled += 1 if shot.pulled_back else 0
		stats.free += 0 if shot.pulled_back else 1
		(
			assert_bool(_hull_overlaps(space, shot.origin, dir))
			. override_failure_message("%s: born overlapping a wall @%s" % [label, i * 5 + 1])
			. is_false()
		)
		var path := PhysicsRayQueryParameters2D.create(aim.orbit_center(), shot.origin, 12)
		(
			assert_bool(space.intersect_ray(path).is_empty() or _hull_overlaps(space, aim.orbit_center(), dir))
			. override_failure_message("%s: born past a wall @%s" % [label, i * 5 + 1])
			. is_true()
		)
	return stats


func _walls_ready() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_character_against_a_wall_no_direction_is_born_inside_it() -> void:
	var aim := CardAim.new()
	aim.position = FAR
	_root.add_child(aim)
	_wall(Vector2(11, 0), Vector2(2, 120))  # face 10 px from the pivot: touching the body
	await _walls_ready()
	var stats := _assert_all_directions_born_legally(aim, "against a wall")
	assert_int(stats.blocked).override_failure_message("shots toward the wall are blocked").is_greater(0)
	assert_int(stats.free).override_failure_message("shots away from the wall still leave").is_greater(20)


func test_character_near_a_corner_no_direction_is_born_inside_it() -> void:
	for corner in [Vector2(14, 14), Vector2(14, -14), Vector2(-14, 14), Vector2(-14, -14)]:
		var aim := CardAim.new()
		aim.position = FAR
		_root.add_child(aim)
		_wall(corner + Vector2(signf(corner.x), signf(corner.y)) * 20.0, Vector2(40, 40))  # a box whose corner is at `corner`
		await _walls_ready()
		_assert_all_directions_born_legally(aim, "corner %s" % corner)
		aim.queue_free()
		for c in _root.get_children():
			if c is StaticBody2D:
				c.queue_free()
		await get_tree().physics_frame


func test_a_thin_pole_beside_the_path_does_not_kill_the_shot_at_birth() -> void:
	# regression of the playtest-era rule: three rays skipped a 2 px pole that still overlapped the projectile
	var aim := CardAim.new()
	aim.position = FAR
	_root.add_child(aim)
	_wall(Vector2(20, 5), Vector2(2, 2))
	await _walls_ready()
	var stats := _assert_all_directions_born_legally(aim, "pole")
	assert_int(stats.free + stats.pulled).is_greater(60)


func test_shot_parallel_to_a_wall_leaves_and_flies_along_it() -> void:
	var aim := CardAim.new()
	aim.position = FAR
	_root.add_child(aim)
	_wall(Vector2(0, 22), Vector2(200, 2))  # wall 21 px below the pivot, shots go RIGHT along it
	await _walls_ready()
	aim.aim_override = Vector2.RIGHT
	var shot := aim.solve_shot()
	assert_bool(shot.ok).is_true()
	assert_bool(shot.pulled_back).is_false()
	assert_vector(shot.origin).is_equal_approx(FAR + Vector2(0, -16) * 0 + Vector2(18, 0), Vector2(0.01, 0.01))


func test_shot_away_from_a_wall_is_born_at_the_normal_muzzle() -> void:
	var aim := CardAim.new()
	aim.position = FAR
	_root.add_child(aim)
	_wall(Vector2(11, 0), Vector2(2, 120))  # wall on the right, shooting LEFT
	await _walls_ready()
	aim.aim_override = Vector2.LEFT
	var shot := aim.solve_shot()
	assert_bool(shot.ok).is_true()
	assert_bool(shot.pulled_back).is_false()


func test_shot_toward_a_wall_is_blocked_close_and_pulled_back_in_the_middle() -> void:
	var aim := CardAim.new()
	aim.position = FAR
	_root.add_child(aim)
	_wall(Vector2(11, 0), Vector2(2, 120))
	await _walls_ready()
	aim.aim_override = Vector2.RIGHT
	assert_bool(aim.solve_shot().ok).is_false()  # point blank: nothing spawns, nothing is consumed
	for c in _root.get_children():
		if c is StaticBody2D:
			c.queue_free()
	await get_tree().physics_frame
	_wall(Vector2(23, 0), Vector2(2, 120))  # face 22 px away
	await _walls_ready()
	var shot := aim.solve_shot()
	assert_bool(shot.ok).is_true()
	assert_bool(shot.pulled_back).is_true()
	# the projectile front (origin + 7.75) stops short of the face (x = 22)
	assert_float(shot.origin.x - FAR.x + 7.75).is_less(22.0)


func test_card_visually_inside_a_wall_never_spawns_the_projectile_inside_it() -> void:
	# the card is a placeholder drawn at the orbit radius; a wall right behind it can contain it visually. The projectile
	# is what matters: it is born clear of the wall or the shot is blocked
	var aim := CardAim.new()
	aim.position = FAR
	_root.add_child(aim)
	_wall(Vector2(16, 0), Vector2(10, 120))  # spans x 11..21: contains the card (x = 14) and the muzzle (18)
	await _walls_ready()
	aim.aim_override = Vector2.RIGHT
	assert_bool(aim.solve_shot().ok).is_false()
	var stats := _assert_all_directions_born_legally(aim, "card in wall")
	assert_int(stats.blocked).is_greater(0)


func test_a_projectile_born_by_the_rule_really_survives_the_first_frames() -> void:
	# end to end with the real projectile and real physics: legal births are not killed at birth
	var aim := CardAim.new()
	aim.position = FAR
	_root.add_child(aim)
	_wall(Vector2(0, 22), Vector2(200, 2))
	_wall(Vector2(20, -9), Vector2(2, 2))
	await _walls_ready()
	var shooter := (load(SHOOTER_SCENE) as PackedScene).instantiate() as Shooter
	shooter.collision_layer = 64
	shooter.collision_mask = 780
	shooter.projectile_config = load(BASIC_PROJECTILE)
	_root.add_child(shooter)
	var survivors := 0
	var legal := 0
	for i in range(36):
		var dir := Vector2.from_angle(deg_to_rad(i * 10.0))
		aim.aim_override = dir
		var shot := aim.solve_shot()
		if not shot.ok:
			continue
		legal += 1
		shooter.shoot_vector(shot.origin, shot.direction, 1)
		var projectile := shooter.last_projectile
		for f in range(3):
			await get_tree().physics_frame
		if is_instance_valid(projectile) and projectile.hit_kind == "":
			survivors += 1
		elif is_instance_valid(projectile):
			# it hit something: it must be a wall IN FRONT of it, not one it was born inside
			assert_str(projectile.hit_kind).is_equal("wall")
			(
				assert_float(projectile.global_position.distance_to(shot.origin))
				. override_failure_message("hit at birth @%s" % (i * 10))
				. is_greater(0.5)
			)
		projectile.queue_free()
	assert_int(legal).is_greater(20)
	assert_int(survivors).is_greater(10)


# ---- impact feedback ---------------------------------------------------------------------------------------------


func test_projectile_tells_an_enemy_hit_from_a_wall_hit_and_an_expiry() -> void:
	var packed := PROJECTILE_SCENE
	var cfg := load(BASIC_PROJECTILE) as ProjectileConfig
	var kinds := {}
	for kind in ["enemy", "wall", "expired"]:
		var p := packed.instantiate() as Projectile
		p.set_config(cfg)
		p.impact_fx = true
		_root.add_child(p)
		var before := _count_particles()
		p.show_hit(kind)
		kinds[kind] = _count_particles() - before
		assert_str(p.hit_kind).is_equal(kind)
		assert_bool(p.hit).is_true()
	assert_int(kinds.enemy).override_failure_message("enemy hit: element burst + white sparks").is_equal(2)
	assert_int(kinds.wall).override_failure_message("wall hit: one dull dust puff").is_equal(1)
	assert_int(kinds.expired).override_failure_message("an expired projectile touched nothing").is_equal(0)


func test_hurt_box_area_counts_as_an_enemy_hit_and_a_body_as_a_wall() -> void:
	var packed := PROJECTILE_SCENE
	var cfg := load(BASIC_PROJECTILE) as ProjectileConfig
	var p := packed.instantiate() as Projectile
	p.set_config(cfg)
	_root.add_child(p)
	var hurt := HurtBox.new()
	p._on_area_entered(hurt)
	hurt.free()
	assert_str(p.hit_kind).is_equal("enemy")
	var q := packed.instantiate() as Projectile
	q.set_config(cfg)
	_root.add_child(q)
	var body := StaticBody2D.new()
	q._on_body_shape_entered(RID(), body, 0, 0)
	body.free()
	assert_str(q.hit_kind).is_equal("wall")


func test_enemy_projectiles_keep_their_look_no_impact_fx() -> void:
	var packed := PROJECTILE_SCENE
	var p := packed.instantiate() as Projectile
	p.set_config(load(BASIC_PROJECTILE))
	_root.add_child(p)  # impact_fx stays false, as the enemy shooters leave it
	var before := _count_particles()
	p.show_hit("enemy")
	assert_int(_count_particles() - before).is_equal(0)


func test_hit_flash_brightens_then_restores_and_survives_repeats() -> void:
	var sprite := Sprite2D.new()
	_root.add_child(sprite)
	CombatFx.hit_flash(sprite)
	assert_float(sprite.modulate.r).is_greater(1.5)
	CombatFx.hit_flash(sprite)  # a second hit while flashing must not stack or leave it bright
	await get_tree().create_timer(0.3).timeout
	assert_vector(Vector2(sprite.modulate.r, sprite.modulate.g)).is_equal_approx(Vector2.ONE, Vector2(0.01, 0.01))
	assert_float(sprite.modulate.a).is_equal(1.0)


func _count_particles() -> int:
	var n := 0
	for c in _root.get_children():
		if c is CPUParticles2D:
			n += 1
	return n
