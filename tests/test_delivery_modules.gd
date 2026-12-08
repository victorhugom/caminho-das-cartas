## Sprint 03 (D-113): the shared delivery modules take THEIR parameters from the card, not from Fire/Earth constants.
## New behaviour only: the area burst, the per-card meteor/sequence parameters, the module registry and the generic
## arena rings. (Fire / Earth keep their own approved suites; the catalog suite casts every card through the Player.)
extends GdUnitTestSuite

const POINT := Vector2(4000, 4000)
const MASK := 268
const FIRE_ART := "res://assets/props/projectile/fire_v04/"

var _root: Node2D
var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	_root.queue_free()


func _enemy(feet: Vector2) -> HurtBox:
	var body := Node2D.new()
	_root.add_child(body)
	body.global_position = feet
	var health := Health.new()
	health.max_health = 50
	body.add_child(health)
	var box := HurtBox.new()
	box.health = health
	box.collision_layer = 256
	box.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(10, 10)
	shape.shape = rect
	box.add_child(shape)
	body.add_child(box)
	box.position = Vector2(0, -15)
	return box


func _def(module: DeliveryModule, radius := 24.0) -> AbilityDef:
	var def := AbilityDef.new()
	def.id = &"zz_module_probe"
	def.damage_mult = 2.0
	def.area_radius = radius
	def.target_range = 160.0
	def.target_range_min = 20.0
	def.module = module
	def.delivery = module.legacy_delivery()
	return def


func test_the_registry_knows_every_module_and_builds_independent_instances() -> void:
	for kind in [&"projectile", &"sequential", &"meteor", &"area_burst"]:
		var a := DeliveryModule.create(kind)
		var b := DeliveryModule.create(kind)
		assert_object(a).is_not_null()
		assert_str(String(a.kind_name())).is_equal(String(kind))
		assert_bool(a == b).is_false()  # a card owns its own parameters
	assert_object(DeliveryModule.create(&"nope")).is_null()


func test_original_cards_run_through_modules_carrying_their_own_constants() -> void:
	var fire := AbilityTuning.get_def(&"fire").get_module() as MeteorDelivery
	assert_float(fire.conjure).is_equal(AbilityTuning.FIRE_METEOR_CONJURE)
	assert_float(fire.fall).is_equal(AbilityTuning.FIRE_METEOR_FALL)
	var earth := AbilityTuning.get_def(&"earth").get_module() as SequentialDelivery
	assert_int(earth.count).is_equal(AbilityTuning.EARTH_SPIKE_COUNT)
	assert_float(earth.spacing).is_equal(AbilityTuning.EARTH_SPIKE_SPACING)
	assert_object(AbilityTuning.get_def(&"water").get_module()).is_instanceof(ProjectileDelivery)


func test_a_meteor_card_uses_its_own_timing_not_the_fire_constants() -> void:
	var module := MeteorDelivery.new()
	module.conjure = 0.1
	module.fall = 0.1
	module.impact_scale = 1.5
	var def := _def(module)
	var meteor := FireMeteor.cast(_root, null, POINT, def, null, MASK, module)
	meteor.set_process(false)
	assert_float(meteor.total_time()).is_equal_approx(0.2, 1e-6)
	assert_float(meteor.impact_scale).is_equal(1.5)
	assert_float(meteor.radius).is_equal(24.0)  # the card's own area_radius
	meteor._process(0.19)
	assert_bool(meteor.has_impacted).is_false()
	meteor._process(0.02)
	assert_bool(meteor.has_impacted).is_true()


func test_area_burst_hurts_at_once_inside_its_radius_and_only_once() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var inside := _enemy(POINT + Vector2(10, 0))
	var outside := _enemy(POINT + Vector2(60, 0))
	var module := AreaBurstDelivery.new()
	var def := _def(module, 24.0)
	var burst := FireMeteor.cast(_root, null, POINT, def, null, MASK, module)
	assert_bool(burst.has_impacted).is_true()  # no conjuration, no fall
	assert_int(inside.health.current_health).is_equal(48)  # 2.0 of damage = 2 whole HP
	assert_int(outside.health.current_health).is_equal(50)
	assert_int(burst.targets_damaged).is_equal(1)


func test_area_burst_with_a_delay_waits_then_hurts() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var target := _enemy(POINT)
	var module := AreaBurstDelivery.new()
	module.conjure = 0.3
	var burst := FireMeteor.cast(_root, null, POINT, _def(module), null, MASK, module)
	burst.set_process(false)
	assert_bool(burst.has_impacted).is_false()
	assert_int(target.health.current_health).is_equal(50)
	burst._process(0.31)
	assert_bool(burst.has_impacted).is_true()
	assert_int(target.health.current_health).is_equal(48)


func test_area_burst_is_protected_by_walls_like_the_meteor() -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 8
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(6, 120)
	shape.shape = rect
	wall.add_child(shape)
	_root.add_child(wall)
	wall.global_position = POINT + Vector2(10, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var behind := _enemy(POINT + Vector2(20, 0))
	var module := AreaBurstDelivery.new()
	FireMeteor.cast(_root, null, POINT, _def(module, 32.0), null, MASK, module)
	assert_int(behind.health.current_health).is_equal(50)


func test_a_sequential_card_uses_its_own_count_and_spacing() -> void:
	var module := SequentialDelivery.new()
	module.count = 3
	module.spacing = 20.0
	module.interval = 0.05
	var def := _def(module)
	var spikes := EarthSpikes.cast(_root, Vector2(5000, 5000), Vector2.RIGHT, def, null, MASK, 5000.0, module)
	assert_int(spikes.planned.size()).is_equal(3)
	assert_float(spikes.planned[1].x - spikes.planned[0].x).is_equal_approx(20.0, 1e-3)


func test_a_projectile_card_copies_its_numbers_into_the_def() -> void:
	var module := ProjectileDelivery.new()
	module.count = 3
	module.interval = 0.2
	module.speed = 111.0
	var def := AbilityDef.new()
	module.apply_to(def)
	assert_int(def.projectiles).is_equal(3)
	assert_float(def.shoot_interval).is_equal(0.2)
	assert_float(def.projectile_speed).is_equal(111.0)


func test_the_generic_arena_draws_the_rings_of_the_card_under_test() -> void:
	var arena := FirePlaytest.FireArena.new()
	var module := MeteorDelivery.new()
	var def := _def(module)
	def.id = &"zz_arena_probe"
	arena.set_card(def)
	assert_float(arena.ring_min).is_equal(20.0)
	assert_float(arena.ring_max).is_equal(160.0)
	assert_str(arena.card_line).contains("zz_arena_probe")
	var projectile := FirePlaytest.FireArena.new()
	projectile.set_card(_def(ProjectileDelivery.new()))
	assert_float(projectile.ring_max).is_equal(0.0)  # a projectile has no ground range to draw
	arena.free()
	projectile.free()
