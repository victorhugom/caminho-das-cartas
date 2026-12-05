## Bug M1 (playtest, 2nd report): shots "did not happen" above and to the right of the red portal in the lobby, with
## sparks next to the card. The shot was solved and fired, then the projectile was destroyed in its first physics frame:
## the lobby's CheckDeckArea (a plain trigger Area2D on the "furniture" layer, 222x97 px around the portal) is inside
## the projectile's collision mask, and Projectile._on_area_entered destroyed it for ANY area ("other").
## CardAim.solve_shot only queries bodies, so it never saw it. Triggers must not stop a projectile; hurt boxes still do.
extends GdUnitTestSuite

const BASIC_PROJECTILE := "res://player/projectile/playerProjectile/basic_projectile.tres"
const SHOOTER_SCENE := "res://player/character_components/shooter.tscn"
const FAR := Vector2(6000, 6000)

var _root: Node2D
var _previous_scene: Node
var _shooter: Shooter


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	_shooter = (load(SHOOTER_SCENE) as PackedScene).instantiate() as Shooter
	_shooter.collision_layer = 64
	_shooter.collision_mask = 780  # the player's Shooter: furniture, wall, enemy hurt box (+ enemy projectiles, stripped)
	_shooter.projectile_config = load(BASIC_PROJECTILE)
	_root.add_child(_shooter)


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	_root.queue_free()


func _area(layer: int, size: Vector2, script: GDScript = null) -> Area2D:
	var area: Area2D = Area2D.new() if script == null else script.new()
	area.collision_layer = layer
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	area.add_child(shape)
	area.position = FAR
	_root.add_child(area)
	return area


func _fire_from_inside(area_layer: int, hurt := false) -> Projectile:
	var area := _area(area_layer, Vector2(200, 100), HurtBox if hurt else null)
	assert_object(area).is_not_null()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_shooter.shoot_vector(FAR + Vector2(10, 0), Vector2.RIGHT, 1)
	var projectile := _shooter.last_projectile
	for _i in range(5):
		await get_tree().physics_frame
	return projectile


func test_a_trigger_area_on_the_furniture_layer_does_not_destroy_a_projectile() -> void:
	var projectile := await _fire_from_inside(4)  # like the lobby's CheckDeckArea
	assert_bool(is_instance_valid(projectile)).is_true()
	(
		assert_str(projectile.hit_kind)
		. override_failure_message("a plain trigger killed the shot: %s" % projectile.hit_kind)
		. is_equal("")
	)
	assert_bool(projectile.hit).is_false()


func test_a_trigger_area_on_the_wall_layer_does_not_destroy_a_projectile() -> void:
	var projectile := await _fire_from_inside(8)
	assert_str(projectile.hit_kind).is_equal("")


func test_a_hurt_box_still_stops_the_projectile_as_an_enemy_hit() -> void:
	var projectile := await _fire_from_inside(256, true)
	assert_str(projectile.hit_kind).is_equal("enemy")


func test_a_solid_body_still_stops_the_projectile_as_a_wall_hit() -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 8
	wall.position = FAR + Vector2(40, 0)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4, 100)
	shape.shape = rect
	wall.add_child(shape)
	_root.add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_shooter.shoot_vector(FAR, Vector2.RIGHT, 1)
	var projectile := _shooter.last_projectile
	for _i in range(40):
		await get_tree().physics_frame
	assert_str(projectile.hit_kind).is_equal("wall")
