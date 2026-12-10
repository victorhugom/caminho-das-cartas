## Polish V0.3: the enemy materialization ARCHITECTURE (no art yet, shipped disabled). While emerging an enemy is inert
## (no AI, no collisions, no hurt/contact areas); afterwards everything is restored exactly as it was.
extends GdUnitTestSuite

var _holder: Node2D
var _heard: Array[StringName] = []


func _on_cue(id: StringName) -> void:
	_heard.append(id)


func before_test() -> void:
	_holder = Node2D.new()
	add_child(_holder)
	_heard.clear()
	GlobalAudio.cue_played.connect(_on_cue)


func after_test() -> void:
	GlobalAudio.cue_played.disconnect(_on_cue)
	GlobalAudio.override_events.erase(&"enemy.materialize")
	get_tree().paused = false
	_holder.queue_free()


func _config(seconds := 0.3) -> MaterializationConfig:
	var config := MaterializationConfig.new()
	config.enabled = true
	config.duration = seconds
	return config


func _eye() -> EnemyEye:
	var enemy := (load("res://enemies/enemyEye.tscn") as PackedScene).instantiate() as EnemyEye
	_holder.add_child(enemy)
	return enemy


func test_it_ships_disabled_and_a_disabled_config_touches_nothing() -> void:
	assert_bool(MaterializationConfig.load_current().enabled).is_false()
	var enemy := _eye()
	var mode := enemy.process_mode
	var layer := enemy.collision_layer
	assert_object(EnemyMaterialization.begin(enemy)).is_null()
	assert_int(enemy.process_mode).is_equal(mode)
	assert_int(enemy.collision_layer).is_equal(layer)
	assert_bool(enemy.has_node("Materialization")).is_false()


func test_an_emerging_enemy_is_inert_and_cannot_hurt_or_be_hurt() -> void:
	var enemy := _eye()
	var layer := enemy.collision_layer
	var part := EnemyMaterialization.begin(enemy, _config())
	assert_object(part).is_not_null()
	assert_int(part.state).is_equal(EnemyMaterialization.State.EMERGING)
	assert_int(enemy.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)  # no AI, no attacks, no timers
	assert_int(enemy.collision_layer).is_equal(0)
	assert_int(enemy.collision_mask).is_equal(0)
	await get_tree().process_frame
	for area in enemy.find_children("*", "Area2D", true, false):
		assert_bool((area as Area2D).monitoring).is_false()
		assert_bool((area as Area2D).monitorable).is_false()
	assert_int(layer).is_not_equal(0)


func test_after_the_emergence_everything_is_restored_exactly() -> void:
	var enemy := _eye()
	var mode := enemy.process_mode
	var layer := enemy.collision_layer
	var mask := enemy.collision_mask
	var monitoring: Array[bool] = []
	for area in enemy.find_children("*", "Area2D", true, false):
		monitoring.append((area as Area2D).monitoring)
	var part := EnemyMaterialization.begin(enemy, _config(0.2))
	await await_signal_on(part, "finished", [enemy], 3000)
	await get_tree().process_frame
	assert_bool(is_instance_valid(part)).is_false()  # the component removes itself once the enemy is active
	assert_int(enemy.process_mode).is_equal(mode)
	assert_int(enemy.collision_layer).is_equal(layer)
	assert_int(enemy.collision_mask).is_equal(mask)
	var i := 0
	for area in enemy.find_children("*", "Area2D", true, false):
		assert_bool((area as Area2D).monitoring).is_equal(monitoring[i])
		i += 1
	assert_float(enemy.get_node("Sprite2D").modulate.a).is_equal(1.0)


func test_the_sound_cue_and_the_impact_sync_point_fire_once_in_order() -> void:
	var event := SoundCatalog.get_event(&"enemy.death").duplicate() as SoundEvent
	event.id = &"enemy.materialize"
	event.cooldown = 0.0
	GlobalAudio.override_events[&"enemy.materialize"] = event
	var enemy := _eye()
	var order: Array[String] = []
	var part := EnemyMaterialization.begin(enemy, _config(0.3))
	part.started.connect(func(_e: Node2D) -> void: order.append("started"))
	part.impact.connect(func(_e: Node2D) -> void: order.append("impact"))
	part.finished.connect(func(_e: Node2D) -> void: order.append("finished"))
	await await_signal_on(part, "finished", [enemy], 3000)
	assert_array(order).contains_exactly(["impact", "finished"])
	assert_int(_heard.count(&"enemy.materialize")).is_equal(1)


func test_it_never_starts_twice_on_the_same_enemy() -> void:
	var enemy := _eye()
	assert_object(EnemyMaterialization.begin(enemy, _config())).is_not_null()
	assert_object(EnemyMaterialization.begin(enemy, _config())).is_null()


func test_a_delivered_animation_drives_the_emergence() -> void:
	var enemy := _eye()
	var animation_player := enemy.get_node("AnimationPlayer") as AnimationPlayer
	var library := animation_player.get_animation_library("")
	var animation := Animation.new()
	animation.length = 0.2
	library.add_animation(&"materialize", animation)
	var part := EnemyMaterialization.begin(enemy, _config(5.0))  # the fallback length (5 s) must NOT be used
	await await_signal_on(part, "finished", [enemy], 3000)
	assert_bool(is_instance_valid(part)).is_false()  # the component removes itself once the enemy is active
