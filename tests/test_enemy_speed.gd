## M4.1 measurement of the REAL chase speed of the Eye and the TriEye, in pixels per second, in a physics world with a
## navigation map (nothing is assumed from the `speed` property). Method: put the enemy 1400 px from a still target,
## let it chase for N physics frames and divide the distance travelled by the elapsed physics time.
extends GdUnitTestSuite

const EYE := "res://enemies/enemyEye.tscn"
const TRI_EYE := "res://enemies/enemyTriEye.tscn"
const FRAMES := 60

var _root: Node2D


func before_test() -> void:
	_root = Node2D.new()
	add_child(_root)
	var region := NavigationRegion2D.new()
	var polygon := NavigationPolygon.new()
	polygon.vertices = PackedVector2Array(
		[Vector2(-3000, -3000), Vector2(3000, -3000), Vector2(3000, 3000), Vector2(-3000, 3000)]
	)
	polygon.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_polygon = polygon
	_root.add_child(region)


func after_test() -> void:
	_root.queue_free()


## Chase speed in px/s over FRAMES physics frames, after the path exists.
func _measure(scene_path: String) -> Dictionary:
	var target := Node2D.new()
	target.global_position = Vector2(1400, 0)
	_root.add_child(target)
	var enemy := (load(scene_path) as PackedScene).instantiate()
	enemy.target = target
	enemy.tracking_distance = 5000
	enemy.global_position = Vector2.ZERO
	_root.add_child(enemy)
	for i in 4:
		await get_tree().physics_frame  # the navigation map syncs
	enemy.follow_player()
	for i in 4:
		await get_tree().physics_frame
	var start: Vector2 = enemy.global_position
	for i in FRAMES:
		await get_tree().physics_frame
	var travelled: float = enemy.global_position.distance_to(start)
	var seconds := FRAMES / float(Engine.physics_ticks_per_second)
	return {"px_per_s": travelled / seconds, "declared": enemy.speed, "travelled": travelled}


func test_eye_real_speed_is_its_declared_speed() -> void:
	var m: Dictionary = await _measure(EYE)
	assert_float(m["px_per_s"]).is_equal_approx(32.0, 0.5)


## Measured before the M4.1 fix: 128.0 px/s (declared speed 64, two move_and_slide per frame). The fix keeps it:
## a technical correction, not a rebalance (the enemy rebalance is a later, separate decision).
func test_tri_eye_real_speed_is_preserved_by_the_single_slide_fix() -> void:
	var m: Dictionary = await _measure(TRI_EYE)
	assert_float(m["px_per_s"]).is_equal_approx(128.0, 1.0)
	assert_int(m["declared"]).is_equal(64)


func test_tri_eye_script_slides_once_per_physics_frame() -> void:
	var source := (load("res://enemies/enemy_tri_eye.gd") as GDScript).source_code
	var calls := 0
	for line in source.split("\n"):
		if line.strip_edges().begins_with("move_and_slide()"):
			calls += 1
	assert_int(calls).is_equal(1)
