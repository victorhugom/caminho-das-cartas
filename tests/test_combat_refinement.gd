## M1 refinement: D-31 (same cadence in every direction), D-32 (ordinary projectiles ignore each other, the door stays
## open for future interceptor cards) and D-33 (the shot follows the cursor as rendered).
extends GdUnitTestSuite

const SHOOTER_SCENE := "res://player/character_components/shooter.tscn"
const BASIC_PROJECTILE := "res://player/projectile/playerProjectile/basic_projectile.tres"
const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	_holder.queue_free()


func _shooter(layer: int, mask: int) -> Shooter:
	var s := (load(SHOOTER_SCENE) as PackedScene).instantiate() as Shooter
	s.collision_layer = layer
	s.collision_mask = mask
	s.projectile_config = load(BASIC_PROJECTILE)
	_holder.add_child(s)
	return s


func _last(shooter: Shooter) -> Projectile:
	return shooter.last_projectile


# ---- D-31 ---------------------------------------------------------------------------------------------------------


func test_cooldown_is_the_same_in_every_direction() -> void:
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.animation_player = player.get_node("AnimationPlayer") as AnimationPlayer
	var card := load("res://cards/configs/card_config_basic_shoot.tres") as CardConfig
	var data := card.CardData as CardDataProjectile
	var expected := 0.5 / maxf(float(data.shoot_speed), 0.01)
	for deg in [0.0, 30.0, 90.0, 150.0, 180.0, 210.0, 270.0, 330.0]:
		var dir := Vector2.from_angle(deg_to_rad(deg))
		(
			assert_float(player.fire_cooldown_for(data, dir))
			. override_failure_message("cooldown @%s" % deg)
			. is_equal_approx(expected, 0.0001)
		)
	player.free()


# ---- D-32 ---------------------------------------------------------------------------------------------------------


func test_ordinary_projectiles_do_not_listen_for_other_projectiles() -> void:
	var player_shooter := _shooter(64, 780)
	var enemy_shooter := _shooter(512, 108)
	player_shooter.shoot_vector(Vector2(0, 0), Vector2.RIGHT, 1)
	enemy_shooter.shoot_vector(Vector2(0, 0), Vector2.LEFT, 1)
	assert_int(_last(player_shooter).collision_mask & 512).is_equal(0)
	assert_int(_last(enemy_shooter).collision_mask & 64).is_equal(0)
	# everything else is untouched: walls, furniture, hurtboxes
	assert_int(_last(player_shooter).collision_mask).is_equal(780 & ~512)
	assert_int(_last(enemy_shooter).collision_mask).is_equal(108 & ~64)
	# the string API used by the Eye and the Sausage Monster goes through the same rule
	enemy_shooter.left_marker = Marker2D.new()
	enemy_shooter.right_marker = Marker2D.new()
	enemy_shooter.up_marker = Marker2D.new()
	enemy_shooter.down_marker = Marker2D.new()
	for m in [
		enemy_shooter.left_marker, enemy_shooter.right_marker, enemy_shooter.up_marker, enemy_shooter.down_marker
	]:
		enemy_shooter.add_child(m)
	var before := _holder.get_children().filter(func(n: Node) -> bool: return n is Projectile)
	enemy_shooter.shoot("left", 1)
	var added := _holder.get_children().filter(func(n: Node) -> bool: return n is Projectile and not before.has(n))
	assert_int(added.size()).is_equal(1)
	assert_int((added[0] as Projectile).collision_mask).is_equal(108 & ~64)


func test_head_on_ordinary_projectiles_pass_through_each_other() -> void:
	var player_shooter := _shooter(64, 780)
	var enemy_shooter := _shooter(512, 108)
	player_shooter.shoot_vector(Vector2(0, 0), Vector2.RIGHT, 1)
	enemy_shooter.shoot_vector(Vector2(120, 0), Vector2.LEFT, 1)  # same line, they cross at ~x=60 after ~0.33 s
	for i in range(60):
		await get_tree().physics_frame
	assert_bool(_last(player_shooter).hit).is_false()
	assert_bool(_last(enemy_shooter).hit).is_false()
	# they really crossed
	assert_float(_last(player_shooter).global_position.x).is_greater(_last(enemy_shooter).global_position.x)


func test_an_interceptor_shooter_still_meets_projectiles() -> void:
	var player_shooter := _shooter(64, 780)
	player_shooter.intercepts_projectiles = true
	var enemy_shooter := _shooter(512, 108)
	assert_int(player_shooter.projectile_mask()).is_equal(780)
	player_shooter.shoot_vector(Vector2(0, 0), Vector2.RIGHT, 1)
	enemy_shooter.shoot_vector(Vector2(120, 0), Vector2.LEFT, 1)
	for i in range(60):
		await get_tree().physics_frame
	var met := player_shooter.last_projectile_hit
	assert_bool(met).override_failure_message("the interceptor met the other").is_true()
