## D-112 (V22 Fogo V04): the Fire card marks a ground point and a meteor falls on it. Authorised numbers: 48-192 px from
## the card, 32 px impact radius, 0.33 s of conjuration + 0.25 s of fall = 0.58 s to the impact, impact art at 2x, the
## card's damage (2.5) once per enemy and only at the impact, walls protect. Cost/cooldown/uses are the card's own.
## The cast runs on its own clock: the tests drive `_process` by hand, so timing is exact whatever the machine does.
extends GdUnitTestSuite

const POINT := Vector2(4000, 4000)
const HURT_LAYER := 256  # enemy_hurtbox
const MASK := 268  # the player's projectile mask: furniture + wall + enemy hurt box

var _root: Node2D
var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().current_scene = _previous_scene
	_root.queue_free()


## An enemy like the real ones: a body at its feet with a hurt box 15 px above them.
func _enemy(feet: Vector2, size := Vector2(10, 10)) -> HurtBox:
	var body := Node2D.new()
	_root.add_child(body)
	body.global_position = feet
	var health := Health.new()
	health.max_health = 50
	body.add_child(health)
	var box := HurtBox.new()
	box.health = health
	box.collision_layer = HURT_LAYER
	box.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	box.add_child(shape)
	body.add_child(box)
	box.position = Vector2(0, -15)
	return box


func _wall(at: Vector2, size := Vector2(8, 200)) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 8  # wall
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	_root.add_child(body)
	body.global_position = at


## Starts a cast at `point` with its own clock switched off: `_step` advances it.
func _cast(point := POINT) -> FireMeteor:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var def := AbilityTuning.get_def(AbilityTuning.FIRE)
	var meteor := FireMeteor.cast(_root, null, point, def, null, MASK)
	meteor.set_process(false)
	return meteor


func _step(meteor: FireMeteor, seconds: float) -> void:
	meteor._process(seconds)


func _hp(box: HurtBox) -> int:
	return box.health.current_health


func test_fire_is_a_meteor_and_keeps_its_card_numbers() -> void:
	var def := AbilityTuning.get_def(AbilityTuning.FIRE)
	assert_int(def.delivery).is_equal(AbilityDef.Delivery.METEOR)
	assert_float(def.damage_per_projectile()).is_equal(2.5)
	assert_float(def.mana_cost).is_equal(4.0)
	assert_float(def.cooldown).is_equal(0.90)
	assert_float(def.target_range_min).is_equal(48.0)
	assert_float(def.target_range).is_equal(192.0)
	assert_float(def.area_radius).is_equal(32.0)
	assert_float(_fire().conjure + _fire().fall).is_equal_approx(0.58, 1e-6)
	assert_float(_fire().impact_scale).is_equal(2.0)


func test_nothing_is_hurt_before_the_impact_and_the_impact_is_at_058_s() -> void:
	var box := _enemy(POINT + Vector2(0, 10))
	var meteor := await _cast()
	_step(meteor, 0.32)
	assert_str(String(meteor.phase)).is_equal("conjuring")
	_step(meteor, 0.02)  # 0.34 s: the conjuration (0.33 s) is over
	assert_str(String(meteor.phase)).is_equal("falling")
	_step(meteor, 0.23)  # 0.57 s: still in the air
	assert_bool(meteor.has_impacted).is_false()
	assert_int(_hp(box)).is_equal(50)
	_step(meteor, 0.02)  # 0.59 s: the impact
	assert_bool(meteor.has_impacted).is_true()
	assert_str(String(meteor.phase)).is_equal("impact")
	assert_int(_hp(box)).is_equal(48)  # 2.5 damage: 2 whole HP now, the 0.5 stays in the carry of the Health
	assert_int(meteor.targets_damaged).is_equal(1)


func test_the_damage_is_the_card_damage_once_per_enemy() -> void:
	var wide := _enemy(POINT + Vector2(0, 15), Vector2(60, 40))  # covers the whole area: still one hit
	var meteor := await _cast()
	_step(meteor, 0.6)
	assert_int(meteor.targets_damaged).is_equal(1)
	assert_int(_hp(wide)).is_equal(48)
	_step(meteor, 0.6)  # a later frame never hurts again
	assert_int(_hp(wide)).is_equal(48)


func test_every_enemy_inside_the_radius_is_hurt_and_the_ones_outside_are_not() -> void:
	# hurt boxes are 15 px above the feet: feet y = point.y + 15 puts the box at the point's height
	var a := _enemy(POINT + Vector2(0, 15))
	var b := _enemy(POINT + Vector2(20, 15))
	var c := _enemy(POINT + Vector2(-20, 15))
	var inside_edge := _enemy(POINT + Vector2(0, 15 + 25))  # box 25 px below the point: its near edge is 20 px away
	var outside := _enemy(POINT + Vector2(60, 15))  # nearest edge 55 px away
	var meteor := await _cast()
	_step(meteor, 0.6)
	for box in [a, b, c, inside_edge]:
		assert_int(_hp(box)).is_equal(48)
	assert_int(_hp(outside)).is_equal(50)
	assert_int(meteor.targets_damaged).is_equal(4)


func test_the_damage_radius_is_32_px() -> void:
	# 10x10 boxes level with the point: the near edge is 27 px (inside 32) or 37 px (outside) away
	var inside := _enemy(POINT + Vector2(32, 15))
	var outside := _enemy(POINT + Vector2(-42, 15))
	var meteor := await _cast()
	_step(meteor, 0.6)
	assert_int(_hp(inside)).is_equal(48)
	assert_int(_hp(outside)).is_equal(50)


func test_a_wall_between_the_centre_and_an_enemy_protects_it() -> void:
	_wall(POINT + Vector2(14, 0))  # between the centre and the enemy standing 22 px east, inside the radius
	var behind := _enemy(POINT + Vector2(22, 15))
	var same_side := _enemy(POINT + Vector2(-20, 15))
	var meteor := await _cast()
	_step(meteor, 0.6)
	assert_int(_hp(behind)).is_equal(50)
	assert_int(_hp(same_side)).is_equal(48)
	assert_int(meteor.targets_shielded).is_equal(1)
	assert_int(meteor.targets_damaged).is_equal(1)


func test_the_wall_is_judged_on_the_ground_plane_where_the_feet_are() -> void:
	# a low wall on the feet row (y 8..24 below the point): the hurt box, 15 px above the feet, is level with the point
	# and above the wall, but the enemy stands behind it, so the ground path to its feet is blocked
	_wall(POINT + Vector2(14, 16), Vector2(4, 16))
	var behind := _enemy(POINT + Vector2(22, 15))
	var meteor := await _cast()
	_step(meteor, 0.6)
	assert_int(_hp(behind)).is_equal(50)
	assert_int(meteor.targets_shielded).is_equal(1)


func test_a_wall_beside_the_area_does_not_protect_anyone() -> void:
	_wall(POINT + Vector2(80, 0))  # beyond the enemy, not between it and the centre
	var box := _enemy(POINT + Vector2(22, 15))
	var meteor := await _cast()
	_step(meteor, 0.6)
	assert_int(_hp(box)).is_equal(48)
	assert_int(meteor.targets_shielded).is_equal(0)


func test_an_enemy_that_walks_in_before_the_impact_is_hurt_and_one_that_leaves_is_not() -> void:
	var leaver := _enemy(POINT + Vector2(0, 15))
	var arriver := _enemy(POINT + Vector2(200, 15))
	var meteor := await _cast()
	_step(meteor, 0.3)
	leaver.get_parent().global_position = POINT + Vector2(200, 100)
	arriver.get_parent().global_position = POINT + Vector2(10, 15)
	await get_tree().physics_frame  # the physics server sees the new positions
	await get_tree().physics_frame
	_step(meteor, 0.3)  # 0.6 s: the impact looks at who is inside NOW
	assert_int(_hp(leaver)).is_equal(50)
	assert_int(_hp(arriver)).is_equal(48)


func test_the_point_is_fixed_and_the_meteor_falls_straight_down_onto_it() -> void:
	var meteor := await _cast()
	assert_vector(meteor.global_position).is_equal(POINT)
	_step(meteor, 0.34)
	var sprite := meteor.get_node("Meteor") as AnimatedSprite2D
	assert_float(sprite.position.x).is_equal(0.0)  # no sideways drift
	assert_float(sprite.position.y).is_equal_approx(-_fire().height, 3.0)  # starts high above
	assert_float(sprite.rotation).is_equal_approx(PI / 2.0, 1e-4)  # the +X art turned: the head points down
	_step(meteor, 0.2)
	assert_float(sprite.position.y).is_between(-_fire().height, 0.0)
	assert_float(sprite.position.x).is_equal(0.0)
	assert_vector(meteor.global_position).is_equal(POINT)  # the point never moved


func test_the_impact_art_is_2x_and_matches_the_damage_area() -> void:
	var meteor := await _cast()
	_step(meteor, 0.6)
	var blast := meteor.get_node("Impact") as AnimatedSprite2D
	assert_object(blast).is_not_null()
	assert_vector(blast.scale).is_equal(Vector2(2, 2))
	# 32x32 cell at 2x = 64 px across = the diameter of the 32 px damage radius
	assert_float(FireMeteor.FRAME_SIZE.x * blast.scale.x).is_equal(meteor.radius * 2.0)


## the fire card's own meteor parameters (they live in cards/defs/fire.tres)
func _fire() -> MeteorDelivery:
	return CardCatalog.card(&"fire").delivery as MeteorDelivery


func test_the_cast_frees_itself_after_the_impact_animation() -> void:
	var meteor := await _cast()
	meteor.set_process(true)
	var lifetime: float = _fire().conjure + _fire().fall + FireMeteor.FRAMES / FireMeteor.IMPACT_FPS
	await get_tree().create_timer(lifetime + 0.5).timeout
	assert_bool(is_instance_valid(meteor)).is_false()
	await get_tree().process_frame
	assert_int(_root.get_children().filter(func(n): return n is FireMeteor).size()).is_equal(0)


func test_an_enemy_that_cannot_be_hurt_is_ignored() -> void:
	var box := _enemy(POINT + Vector2(0, 15))
	box.can_be_hurt = false
	var meteor := await _cast()
	_step(meteor, 0.6)
	assert_int(_hp(box)).is_equal(50)
	assert_int(meteor.targets_damaged).is_equal(0)


func test_a_point_inside_a_wall_is_not_a_legal_target() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var feet := POINT + Vector2(-100, 0)
	assert_bool(FireMeteor.target_ok(_root.get_world_2d(), feet, POINT)).is_true()
	_wall(POINT, Vector2(40, 40))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(FireMeteor.target_ok(_root.get_world_2d(), feet, POINT)).is_false()


func test_a_point_behind_a_wall_is_not_reachable_from_the_caster() -> void:
	_wall(POINT + Vector2(-60, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var feet := POINT + Vector2(-100, 0)
	assert_bool(FireMeteor.target_ok(_root.get_world_2d(), feet, POINT)).is_false()
	assert_bool(FireMeteor.target_ok(_root.get_world_2d(), feet, POINT + Vector2(-80, 40))).is_true()  # same side


func test_a_wall_beyond_the_point_does_not_matter() -> void:
	_wall(POINT + Vector2(60, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(FireMeteor.target_ok(_root.get_world_2d(), POINT + Vector2(-100, 0), POINT)).is_true()
