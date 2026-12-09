## M3 final refinement (D-85): what a projectile does on contact. Conventional = one target, once; piercing = each
## target once, flies on; area = every valid target in the radius, once. Plus the experimental card numbers.
extends GdUnitTestSuite

const HURT_BOX := preload("res://player/character_components/hurtBox.tscn")
const HEALTH := preload("res://player/character_components/health.tscn")
const PROJECTILE := preload("res://player/projectile.tscn")

var _holder: Node2D


func before_test() -> void:
	_holder = Node2D.new()
	get_tree().root.add_child(_holder)


func after_test() -> void:
	_holder.free()


func _target(at: Vector2, hp: int) -> HurtBox:
	var box := HURT_BOX.instantiate() as HurtBox
	box.collision_layer = 128
	box.collision_mask = 64
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = 8.0
	box.add_child(shape)
	var health := HEALTH.instantiate() as Health
	health.max_health = hp
	box.add_child(health)
	box.health = health
	box.position = at
	_holder.add_child(box)
	health.current_health = hp
	return box


func _projectile(at: Vector2, damage: float, behavior: Projectile.Behavior) -> Projectile:
	var p := PROJECTILE.instantiate() as Projectile
	p.set_config(AbilityTuning.get_def(&"fire").projectile_config)
	p.collision_layer = 64
	p.collision_mask = 128
	p.damage_override = damage
	p.behavior = behavior
	p.speed = 0.0
	_holder.add_child(p)
	p.global_position = at
	p.launch(Vector2.RIGHT)
	return p


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func test_a_conventional_projectile_hurts_only_one_of_two_overlapping_enemies() -> void:
	var a := _target(Vector2(100, 100), 5)
	var b := _target(Vector2(100, 100), 5)
	var p := _projectile(Vector2(100, 100), 2.0, Projectile.Behavior.CONVENTIONAL)
	await _frames(4)
	var hurt := int(a.health.current_health < 5) + int(b.health.current_health < 5)
	assert_int(hurt).is_equal(1)
	assert_int(5 * 2 - a.health.current_health - b.health.current_health).is_equal(2)  # damaged exactly once
	assert_int(p.targets_damaged).is_equal(1)


func test_a_conventional_projectile_never_damages_the_same_target_twice() -> void:
	var a := _target(Vector2(100, 100), 9)
	var p := _projectile(Vector2(100, 100), 2.0, Projectile.Behavior.CONVENTIONAL)
	await _frames(2)
	assert_bool(p.claim_hit(a)).is_false()  # a later collision signal of the same shot: refused
	assert_bool(p.claim_hit(a)).is_false()
	assert_int(a.health.current_health).is_equal(7)


func test_a_piercing_projectile_hits_each_target_once_and_flies_on() -> void:
	var a := _target(Vector2(100, 100), 9)
	var b := _target(Vector2(104, 100), 9)
	var p := _projectile(Vector2(100, 100), 1.0, Projectile.Behavior.PIERCING)
	await _frames(4)
	assert_int(a.health.current_health).is_equal(8)
	assert_int(b.health.current_health).is_equal(8)
	assert_bool(p.hit).is_false()  # it did not stop
	assert_bool(p.claim_hit(a)).is_false()  # but never a second time on the same one


func test_an_area_projectile_hurts_every_target_in_the_radius_once() -> void:
	var a := _target(Vector2(100, 100), 9)
	var b := _target(Vector2(120, 100), 9)
	var far := _target(Vector2(300, 100), 9)
	var p := _projectile(Vector2(100, 100), 2.0, Projectile.Behavior.AREA)
	p.area_radius = 40.0
	await _frames(4)
	assert_int(a.health.current_health).is_equal(7)
	assert_int(b.health.current_health).is_equal(7)
	assert_int(far.health.current_health).is_equal(9)
	assert_int(p.targets_damaged).is_equal(2)
	assert_bool(p.claim_hit(a)).is_false()  # the burst happens once


func test_earth_kills_a_three_hp_eye_with_one_hit() -> void:
	var eye := _target(Vector2(100, 100), 3)
	var dead := [false]
	eye.health.health_empty.connect(func() -> void: dead[0] = true)
	var damage := AbilityTuning.get_def(&"earth").damage_per_projectile()
	_projectile(Vector2(100, 100), damage, Projectile.Behavior.CONVENTIONAL)
	await _frames(4)
	assert_bool(dead[0]).is_true()
	assert_int(eye.health.current_health).is_less_equal(0)


func test_the_experimental_card_numbers_of_the_final_refinement() -> void:
	var expected := {
		&"basic": [1.0, 1.0, 0.45],  # mana in whole units since Sprint 05 (provisional costs)
		&"fire": [2.5, 4.0, 0.90],  # V22 Fogo V04 (D-112): 0.50 -> 0.90 s
		&"water": [1.5, 2.0, 0.35],
		&"wind": [2.0, 5.0, 0.75],
		&"earth": [3.0, 3.0, 1.10],
	}
	for id: StringName in expected:
		var def := AbilityTuning.get_def(id)
		assert_float(def.damage_mult).is_equal(expected[id][0])
		assert_float(def.mana_cost).is_equal(expected[id][1])
		assert_float(def.cooldown).is_equal(expected[id][2])
		assert_int(def.behavior).is_equal(Projectile.Behavior.CONVENTIONAL)  # nothing pierces or explodes yet
	var life := AbilityTuning.get_def(&"life")
	assert_float(life.mana_cost).is_equal(6.0)
	assert_float(life.cooldown).is_equal(8.0)
	assert_int((life.effect as HealEffect).amount).is_equal(3)


func test_projectile_speed_grew_15_percent_and_earth_stays_the_slowest() -> void:
	var legacy := {&"fire": 180.0, &"water": 200.0, &"wind": 300.0, &"earth": 150.0}
	for id: StringName in legacy:
		assert_float(AbilityTuning.get_def(id).projectile_speed).is_equal_approx(legacy[id] * 1.15, 0.01)
	var earth := AbilityTuning.get_def(&"earth").projectile_speed
	for id: StringName in [&"basic", &"fire", &"water", &"wind"]:
		assert_float(earth).is_less(AbilityTuning.get_def(id).projectile_speed)


func test_speed_and_cadence_are_independent_numbers() -> void:
	var earth := AbilityTuning.get_def(&"earth")
	var water := AbilityTuning.get_def(&"water")
	assert_bool(earth.projectile_speed < water.projectile_speed and earth.cooldown > water.cooldown).is_true()
