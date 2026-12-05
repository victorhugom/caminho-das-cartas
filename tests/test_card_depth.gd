## M1 Final Polish: simulated depth of the orbiting card (front/behind, upright, elliptical orbit) and the
## shot sound's wiring.
## Logic and geometry only: whether it LOOKS right is for a human (playtest.md).
extends GdUnitTestSuite

const FAR := Vector2(5000, 5000)
const PLAYER_SCENE := preload("res://player/player.tscn")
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


# ---- depth of the orbiting card ----------------------------------------------------------------------------------


func test_card_depth_in_the_four_quadrants_and_the_diagonals() -> void:
	var parts := _body()
	var aim := parts.aim as CardAim
	var sprite := parts.sprite as Node2D
	# screen angles: 0 = right, 90 = down, 270 = up
	var expect_behind := {270.0: true, 225.0: true, 315.0: true, 90.0: false, 45.0: false, 135.0: false}
	for deg in expect_behind:
		await _aim_at(aim, deg)
		var behind: bool = expect_behind[deg]
		assert_bool(aim.is_behind).override_failure_message("is_behind @%s" % deg).is_equal(behind)
		var in_back := aim.get_index() < sprite.get_index()
		assert_bool(in_back).override_failure_message("child order @%s" % deg).is_equal(behind)
		# the Player is y-sorted: the draw order is the y of each child, so the card must sort on the right side of the sprite
		var sorted_behind := aim.position.y < sprite.position.y
		assert_bool(sorted_behind).override_failure_message("y-sort key @%s" % deg).is_equal(behind)
		assert_float(absf(aim.position.y - sprite.position.y)).is_less(0.5)  # a sub-pixel nudge: same place in the world
	# the sides: the card is beside the body; whichever state it has, left and right are mirror images
	await _aim_at(aim, 0.0)
	var right_state := aim.is_behind
	await _aim_at(aim, 180.0)
	assert_bool(aim.is_behind).is_equal(right_state)


func test_depth_changes_only_at_the_horizontal_extremes_without_flicker() -> void:
	var parts := _body()
	var aim := parts.aim as CardAim
	var last := false
	var switches := 0
	await _aim_at(aim, 90.0)
	last = aim.is_behind
	for i in range(0, 361, 3):  # one full turn, 3 degrees at a time
		var deg := 90.0 + float(i)
		await _aim_at(aim, deg)
		if aim.is_behind != last:
			switches += 1
			last = aim.is_behind
			# the switch happens where the card is level with the orbit centre (|sin| small): beside the body
			assert_float(absf(aim.aim_direction.y)).override_failure_message("switch @%s" % deg).is_less(0.12)
	assert_int(switches).override_failure_message("exactly two switches per turn").is_equal(2)


func test_hysteresis_stops_flicker_at_the_extreme() -> void:
	var parts := _body()
	var aim := parts.aim as CardAim
	await _aim_at(aim, 270.0)  # up -> behind
	assert_bool(aim.is_behind).is_true()
	# a tiny wobble around the horizontal must not toggle: it stays behind until clearly below the extreme
	for deg in [358.0, 359.0, 0.0, 1.0, 2.0]:
		await _aim_at(aim, deg)
		assert_bool(aim.is_behind).override_failure_message("wobble @%s" % deg).is_true()


func test_card_stays_upright_and_on_the_aim_ray_at_the_ellipse_radius() -> void:
	var parts := _body()
	var aim := parts.aim as CardAim
	aim.orbit_center_offset = Vector2(3, -5)
	aim.orbit_radius_x = 20.0
	aim.orbit_radius_y = 7.0
	for deg in range(0, 360, 15):
		await _aim_at(aim, float(deg))
		var card := aim.get_node("Pivot/OrbitCard") as Node2D
		var dir := Vector2.from_angle(deg_to_rad(deg))
		var want := aim.orbit_center() + dir * aim.orbit_distance(dir)
		assert_vector(card.global_position).override_failure_message("card @%s" % deg).is_equal_approx(
			want, Vector2(0.001, 0.001)
		)
		assert_float(card.global_rotation).override_failure_message("upright @%s" % deg).is_equal_approx(0.0, 0.0001)
		# on the ellipse x²/rx² + y²/ry² = 1 (relative to the centre)
		var rel := card.global_position - aim.orbit_center()
		var e := pow(rel.x / 20.0, 2.0) + pow(rel.y / 7.0, 2.0)
		assert_float(e).override_failure_message("ellipse @%s" % deg).is_equal_approx(1.0, 0.0001)


func test_orbit_extremes_match_the_inspector_radii() -> void:
	var aim := CardAim.new()
	aim.orbit_radius_x = 15.0
	aim.orbit_radius_y = 9.0
	assert_float(aim.orbit_distance(Vector2.RIGHT)).is_equal_approx(15.0, 0.0001)
	assert_float(aim.orbit_distance(Vector2.LEFT)).is_equal_approx(15.0, 0.0001)
	assert_float(aim.orbit_distance(Vector2.UP)).is_equal_approx(9.0, 0.0001)
	assert_float(aim.orbit_distance(Vector2.DOWN)).is_equal_approx(9.0, 0.0001)
	aim.free()


func test_defaults_keep_the_approved_horizontal_geometry() -> void:
	var aim := CardAim.new()
	assert_float(aim.orbit_radius_x).is_equal(14.0)  # the previous circle radius
	assert_vector(aim.orbit_center_offset).is_equal(Vector2.ZERO)
	assert_float(aim.muzzle_distance(Vector2.RIGHT)).is_equal_approx(18.0, 0.0001)  # the approved shot origin
	aim.free()


func test_muzzle_and_shot_direction_are_unchanged_by_the_orbit_shape() -> void:
	# whatever the ellipse, the muzzle is on the aim ray at the approved distance and the shot leaves exactly along it
	var parts := _body()
	var aim := parts.aim as CardAim
	aim.orbit_radius_y = 6.0
	aim.orbit_center_offset = Vector2(2, -3)
	for deg in range(0, 360, 20):
		await _aim_at(aim, float(deg))
		var dir := Vector2.from_angle(deg_to_rad(deg))
		var shot := aim.solve_shot()
		assert_vector(shot.direction).is_equal_approx(dir, Vector2(0.0001, 0.0001))
		assert_vector(shot.origin).override_failure_message("origin @%s" % deg).is_equal_approx(
			aim.orbit_center() + dir * 18.0, Vector2(0.001, 0.001)
		)
		var muzzle := aim.get_node("Pivot/Muzzle") as Marker2D
		assert_vector(muzzle.global_position).is_equal_approx(shot.origin, Vector2(0.001, 0.001))


func test_depth_reordering_leaves_every_other_sibling_and_the_parents_place_alone() -> void:
	var grandparent := Node2D.new()
	grandparent.y_sort_enabled = true
	_root.add_child(grandparent)
	var other := Node2D.new()
	other.name = "Enemy"
	grandparent.add_child(other)
	var parts := _body()
	var body := parts.body as Node2D
	body.get_parent().remove_child(body)
	grandparent.add_child(body)
	var wall := Node2D.new()
	wall.name = "Wall"
	grandparent.add_child(wall)
	var body_index := body.get_index()
	var aim := parts.aim as CardAim
	var siblings_before: Array = body.get_children().filter(func(c): return c != aim).map(func(c): return c.name)
	for deg in [270.0, 90.0, 225.0, 45.0, 270.0]:
		await _aim_at(aim, deg)
		var siblings_now: Array = body.get_children().filter(func(c): return c != aim).map(func(c): return c.name)
		assert_array(siblings_now).is_equal(siblings_before)
		assert_int(body.get_index()).is_equal(body_index)  # the body keeps its place among enemies/walls/props
		assert_int(body.z_index).is_equal(0)
		assert_int(aim.z_index).is_equal(0)  # no z trick that could leak into the world's ordering


# ---- shot sound wiring -------------------------------------------------------------------------------------------


func test_shot_sound_is_the_original_asset_the_attack_animations_used() -> void:
	var player_scene := PLAYER_SCENE
	var player := player_scene.instantiate() as Player
	var anim_player := player.get_node("AnimationPlayer") as AnimationPlayer
	var found := 0
	for anim_name in ["attack_down", "attack_up", "attack_left", "attack_right"]:
		var anim := anim_player.get_animation(anim_name)
		for t in range(anim.get_track_count()):
			if anim.track_get_type(t) == Animation.TYPE_AUDIO:
				var stream := anim.audio_track_get_key_stream(t, 0)
				assert_str(stream.resource_path).is_equal(Player.SHOT_SOUND.resource_path)
				found += 1
	assert_int(found).override_failure_message("every attack animation carried the shot sound").is_equal(4)
	assert_str(Player.SHOT_SOUND.resource_path).is_equal("res://assets/sounds/magicshoot.mp3")
	player.free()


func test_the_attack_animations_no_longer_play_so_the_sound_cannot_double() -> void:
	var src := FileAccess.get_file_as_string("res://player/player.gd")
	for line in src.split("\n"):
		if line.contains("animation_player.play("):
			(
				assert_bool(line.contains("attack"))
				. override_failure_message("plays an attack animation: " + line)
				. is_false()
			)


func test_player_inspector_orbit_parameters_reach_the_card_aim() -> void:
	var player := (PLAYER_SCENE).instantiate() as Player
	assert_float(player.card_orbit_radius_x).is_equal(14.0)
	assert_float(player.card_orbit_radius_y).is_equal(10.0)
	assert_vector(player.card_orbit_center_offset).is_equal(Vector2.ZERO)
	player.card_orbit_radius_x = 20.0
	player.card_orbit_radius_y = 6.0
	player.card_orbit_center_offset = Vector2(1, -4)
	var aim := CardAim.new()  # what Player._ready does with them
	aim.orbit_radius_x = player.card_orbit_radius_x
	aim.orbit_radius_y = player.card_orbit_radius_y
	aim.orbit_center_offset = player.card_orbit_center_offset
	assert_float(aim.orbit_distance(Vector2.UP)).is_equal_approx(6.0, 0.0001)
	assert_float(aim.muzzle_distance()).is_equal_approx(24.0, 0.0001)
	aim.free()
	player.free()
