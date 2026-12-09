## D-110 (V22 Terra V04): the Earth card raises spikes in a line along the aim instead of firing a projectile.
## Approved numbers: 5 spikes, 32 px apart, 0.08 s apart, stopped by the first wall, the card's damage (3) at most once
## per target per cast, the last spike also bursts over the AREA radius (32 px). Mana/cooldown/uses unchanged.
extends GdUnitTestSuite

const ORIGIN := Vector2(4000, 4000)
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


func _enemy(at: Vector2, size := Vector2(10, 10)) -> HurtBox:
	var health := Health.new()
	health.max_health = 50
	_root.add_child(health)
	var box := HurtBox.new()
	box.health = health
	box.collision_layer = HURT_LAYER
	box.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	box.add_child(shape)
	_root.add_child(box)
	box.global_position = at
	return box


func _wall(at: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 8  # wall
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 200)
	shape.shape = rect
	body.add_child(shape)
	_root.add_child(body)
	body.global_position = at


func _cast(dir := Vector2.RIGHT, ground_y := NAN) -> EarthSpikes:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var def := AbilityTuning.get_def(AbilityTuning.EARTH)
	return EarthSpikes.cast(_root, ORIGIN, dir, def, null, MASK, ground_y)


## the earth card's own spike parameters (they live in cards/defs/earth.tres)
func _earth() -> SequentialDelivery:
	return CardCatalog.card(&"earth").delivery as SequentialDelivery


func _wait_all() -> void:
	var spikes := _earth()
	await get_tree().create_timer(spikes.interval * spikes.count + 0.1).timeout


func test_earth_is_ground_spikes_and_keeps_its_card_numbers() -> void:
	var def := AbilityTuning.get_def(AbilityTuning.EARTH)
	assert_int(def.delivery).is_equal(AbilityDef.Delivery.GROUND_SPIKES)
	assert_float(def.damage_per_projectile()).is_equal(3.0)
	assert_float(def.mana_cost).is_equal(3.0)
	assert_float(def.cooldown).is_equal(1.10)


func test_the_other_shot_cards_still_fire_projectiles() -> void:
	for id in [AbilityTuning.BASIC, AbilityTuning.WATER, AbilityTuning.WIND]:
		assert_int(AbilityTuning.get_def(id).delivery).is_equal(AbilityDef.Delivery.PROJECTILE)
	# Fogo V04 (D-112) has its own delivery; it is covered by test_fire_meteor.gd
	assert_int(AbilityTuning.get_def(AbilityTuning.FIRE).delivery).is_equal(AbilityDef.Delivery.METEOR)


func test_an_open_line_has_five_spikes_32_px_apart_along_the_aim() -> void:
	var dir := Vector2(1, 1).normalized()
	var spikes := await _cast(dir)
	assert_int(spikes.planned.size()).is_equal(5)
	for i in 5:
		var expected := ORIGIN + dir * 32.0 * (i + 1)
		assert_float(spikes.planned[i].distance_to(expected)).is_less(0.01)
	assert_bool(spikes.stopped_by_wall).is_false()


func test_the_first_wall_stops_the_line() -> void:
	_wall(ORIGIN + Vector2(80, 0))
	var spikes := await _cast()
	assert_bool(spikes.stopped_by_wall).is_true()
	assert_int(spikes.planned.size()).is_equal(2)  # 32 and 64 px; the wall face is at 76 px


func test_spikes_rise_one_after_another() -> void:
	# slow game time to 10 %: a few real frames then cover far less than one 80 ms interval, whatever the machine does
	Engine.time_scale = 0.1
	var spikes := await _cast()
	assert_int(spikes.spikes_spawned).is_equal(1)
	for i in 3:
		await get_tree().process_frame
	var after_frames := spikes.spikes_spawned
	Engine.time_scale = 1.0
	assert_int(after_frames).is_less(4)  # growing, not the whole line at once (a slow first frame may add a spike)
	await _wait_all()
	assert_int(spikes.spikes_spawned).is_equal(5)


func test_the_hit_radius_of_a_spike_is_14_px() -> void:
	# 10x10 enemies beside the 2nd spike (64 px): the nearest edge is 11 px away (inside 14) or 19 px away (outside)
	var inside := _enemy(ORIGIN + Vector2(64, 16))
	var outside := _enemy(ORIGIN + Vector2(64, 24))
	var spikes := await _cast()
	await _wait_all()
	assert_int(inside.health.current_health).is_equal(47)
	assert_int(outside.health.current_health).is_equal(50)
	assert_int(spikes.targets_damaged).is_equal(1)


func test_an_enemy_on_the_line_takes_the_card_damage_once() -> void:
	# a wide enemy covering spikes 2 and 3 is still hurt only once
	var box := _enemy(ORIGIN + Vector2(80, 0), Vector2(60, 10))
	var spikes := await _cast()
	await _wait_all()
	assert_int(box.health.current_health).is_equal(47)
	assert_int(spikes.targets_damaged).is_equal(1)


func test_the_last_spike_bursts_over_the_area_but_middle_spikes_do_not() -> void:
	var beside_last := _enemy(ORIGIN + Vector2(160, 25))  # 20 px off the last spike's hit circle, inside 32 px
	var beside_middle := _enemy(ORIGIN + Vector2(64, 25))  # same offset beside spike 2: outside its 14 px circle
	var spikes := await _cast()
	await _wait_all()
	assert_int(beside_last.health.current_health).is_equal(47)
	assert_int(beside_middle.health.current_health).is_equal(50)
	assert_int(spikes.targets_damaged).is_equal(1)


func test_an_enemy_that_cannot_be_hurt_is_ignored() -> void:
	var box := _enemy(ORIGIN + Vector2(32, 0))
	box.can_be_hurt = false
	var spikes := await _cast()
	await _wait_all()
	assert_int(box.health.current_health).is_equal(50)
	assert_int(spikes.targets_damaged).is_equal(0)


func test_the_cast_frees_itself_after_its_animation() -> void:
	var spikes := await _cast()
	var lifetime: float = _earth().interval * 4 + EarthSpikes.FRAMES / EarthSpikes.FPS
	await get_tree().create_timer(lifetime + 0.2).timeout
	assert_bool(is_instance_valid(spikes)).is_false()
	await get_tree().process_frame
	assert_int(_root.get_children().filter(func(n): return n.name.begins_with("Spike")).size()).is_equal(0)


func test_the_line_lies_on_the_ground_row_under_the_card() -> void:
	var feet := ORIGIN.y + 20.0
	var spikes := await _cast(Vector2(1, 1).normalized(), feet)
	assert_vector(spikes.ground_start).is_equal(Vector2(ORIGIN.x, feet))
	for i in 5:
		var expected := Vector2(ORIGIN.x, feet) + Vector2(1, 1).normalized() * 32.0 * (i + 1)
		assert_float(spikes.planned[i].distance_to(expected)).is_less(0.01)
	# the card (cast sprite) stays at the card; each spike is a node of its own at its ground point
	assert_vector(spikes.global_position).is_equal(ORIGIN)
	await _wait_all()
	var nodes := _root.get_children().filter(func(n): return n.name.begins_with("Spike"))
	assert_int(nodes.size()).is_equal(5)
	assert_vector(nodes[0].global_position).is_equal(spikes.planned[0])


func test_the_ground_row_decides_who_is_hit() -> void:
	var feet := ORIGIN.y + 20.0
	var on_ground := _enemy(Vector2(ORIGIN.x + 64, feet))  # on the feet row: hit by the 2nd spike
	var at_card_height := _enemy(Vector2(ORIGIN.x + 96, ORIGIN.y - 5))  # 25 px off the ground row: not hit
	var spikes := await _cast(Vector2.RIGHT, feet)
	await _wait_all()
	assert_int(on_ground.health.current_health).is_equal(47)
	assert_int(at_card_height.health.current_health).is_equal(50)
	assert_int(spikes.targets_damaged).is_equal(1)


func test_the_wall_ray_runs_on_the_ground_row() -> void:
	var feet := ORIGIN.y + 20.0
	var high := StaticBody2D.new()  # a wall at card height only: does not touch the ground row
	high.collision_layer = 8
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 10)
	shape.shape = rect
	high.add_child(shape)
	_root.add_child(high)
	high.global_position = ORIGIN + Vector2(80, -30)
	var free_line := await _cast(Vector2.RIGHT, feet)
	assert_bool(free_line.stopped_by_wall).is_false()
	assert_int(free_line.planned.size()).is_equal(5)
	await _wait_all()
	_wall(Vector2(ORIGIN.x + 80, feet))  # a wall on the ground row cuts it
	var cut_line := await _cast(Vector2.RIGHT, feet)
	assert_bool(cut_line.stopped_by_wall).is_true()
	assert_int(cut_line.planned.size()).is_equal(2)
