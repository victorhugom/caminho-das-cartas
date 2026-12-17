## RC11.2: a recuperacao de travamento planeja uma rota fisica local (corpo real, mascara real) e a SEGUE ate o fim, em vez de
## voltar a obedecer a uma navegacao que manda o inimigo de novo contra um obstaculo que ela nao conhece.
extends GdUnitTestSuite


class Walker:
	extends CharacterBody2D
	var unstick := EnemyUnstick.new()
	var goal := Vector2.ZERO
	var speed := 100.0
	var pass_goal := true  # a "navegacao" cega anda em linha reta ate o alvo (como a malha sem o obstaculo)

	func _physics_process(delta: float) -> void:
		var wanted := global_position.direction_to(goal) * speed
		velocity = unstick.step(self, delta, wanted, goal if pass_goal else Vector2.INF)
		move_and_slide()


var _root: Node2D


func before_test() -> void:
	_root = Node2D.new()
	add_child(_root)


func after_test() -> void:
	_root.free()


func _wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 8
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	body.position = rect.get_center()
	_root.add_child(body)


func _walker(at: Vector2, goal: Vector2) -> Walker:
	var w := Walker.new()
	w.collision_mask = 8
	var hit := CollisionShape2D.new()
	hit.name = "HitBox"
	var cap := CapsuleShape2D.new()
	cap.radius = 3.5
	cap.height = 18.0
	hit.shape = cap
	hit.rotation = PI / 2.0
	w.add_child(hit)
	w.goal = goal
	_root.add_child(w)
	w.global_position = at
	return w


func _run(w: Walker, seconds: float, stop_within := 40.0) -> float:
	var t := 0.0
	while t < seconds and w.global_position.distance_to(w.goal) > stop_within:
		await get_tree().physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
	return t


func test_a_wall_straight_ahead_is_bypassed_and_the_goal_reached_without_going_through_it() -> void:
	_wall(Rect2(-45, 20, 90, 12))  # 90 x 12 px at y 20..32, x -45..45
	var w := _walker(Vector2(0, -20), Vector2(0, 120))
	var t := await _run(w, 12.0)
	assert_float(w.global_position.distance_to(w.goal)).is_less_equal(40.0)
	assert_float(t).is_less(8.0)  # progress, not just a longer deadline
	assert_int(w.unstick.plans).is_greater_equal(1)
	assert_int(w.unstick.plan_failures).is_equal(0)


func test_without_a_goal_the_old_sideways_detour_is_used() -> void:
	_wall(Rect2(-45, 20, 90, 12))
	var w := _walker(Vector2(0, -20), Vector2(0, 120))
	w.pass_goal = false  # no goal passed: legacy behaviour, no planning
	await _run(w, 4.0)
	assert_int(w.unstick.plans).is_equal(0)
	assert_int(w.unstick.recoveries).is_greater_equal(1)


func test_a_fully_enclosed_goal_finds_no_route_and_falls_back_to_the_detour() -> void:
	_wall(Rect2(-300, 20, 600, 12))  # a wall wider than the planning box: no way round inside the box
	var w := _walker(Vector2(0, -20), Vector2(0, 160))
	await _run(w, 4.0)
	assert_float(w.global_position.y).is_less(20.0)  # never crossed the wall
	assert_int(w.unstick.plans + w.unstick.plan_failures).is_greater_equal(1)


func test_the_planning_never_costs_more_than_its_budget_per_frame() -> void:
	assert_int(EnemyUnstick.PLAN_BUDGET).is_less_equal(150)
	assert_int(EnemyUnstick.PLAN_MAX_QUERIES).is_less_equal(3000)
