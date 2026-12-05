## Combat 2.0 / M1 — characterization tests written BEFORE the change (they pass on the old 4-direction code).
## They pin what must NOT change while the aim becomes 360 degrees: the string API of Shooter (used by EnemyEye and
## SausageMonster), the numbers of every card, the attack-animation lengths (the reference for the cadence), and
## how a card loses uses.
extends GdUnitTestSuite

const SHOOTER_SCENE := "res://player/character_components/shooter.tscn"
const BASIC_PROJECTILE := "res://player/projectile/playerProjectile/basic_projectile.tres"
const HAND_SCENE := "res://player/character_components/cardHand.tscn"
const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _shooter: Shooter


func before_test() -> void:
	# Shooter adds projectiles as siblings of current_scene.get_child(0): give it a scene to live in.
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_shooter = (load(SHOOTER_SCENE) as PackedScene).instantiate() as Shooter
	_shooter.position = Vector2(100, 100)
	_shooter.left_marker = _marker("L", Vector2(-15, -16))
	_shooter.right_marker = _marker("R", Vector2(15, -16))
	_shooter.up_marker = _marker("U", Vector2(1, -50))
	_shooter.down_marker = _marker("D", Vector2(1, -3))
	_shooter.projectile_config = load(BASIC_PROJECTILE)
	_holder.add_child(_shooter)


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	_holder.queue_free()


func _marker(marker_name: String, pos: Vector2) -> Marker2D:
	var m := Marker2D.new()
	m.name = marker_name
	m.position = pos
	_shooter.add_child(m)
	return m


func _projectiles() -> Array[Projectile]:
	var out: Array[Projectile] = []
	for c in _holder.get_children():
		if c is Projectile:
			out.append(c)
	return out


# ---- Shooter string API (EnemyEye / SausageMonster) --------------------------------------------------------------

func test_shoot_by_direction_name_uses_that_marker_and_axis() -> void:
	var cases := {
		"left": [Vector2(85, 84), Vector2(-1, 0)],
		"right": [Vector2(115, 84), Vector2(1, 0)],
		"up": [Vector2(101, 50), Vector2(0, -1)],
		"down": [Vector2(101, 97), Vector2(0, 1)],
	}
	for dir_name in cases:
		for p in _projectiles():
			p.free()
		_shooter.shoot(dir_name, 1)
		var shots := _projectiles()
		assert_int(shots.size()).override_failure_message("%s: expected 1 projectile" % dir_name).is_equal(1)
		assert_vector(shots[0].global_position).override_failure_message("%s origin" % dir_name).is_equal(cases[dir_name][0])
		assert_vector(shots[0].direction).override_failure_message("%s direction" % dir_name).is_equal(cases[dir_name][1])


func test_shoot_passes_speed_scale_and_collision_to_the_projectile() -> void:
	_shooter.projectile_speed = 123
	_shooter.projectile_scale = 3
	_shooter.collision_layer = 64
	_shooter.collision_mask = 780
	_shooter.shoot("right", 1)
	var p := _projectiles()[0]
	assert_int(p.speed).is_equal(123)
	assert_vector(p.scale).is_equal(Vector2(3, 3))
	assert_int(p.collision_layer).is_equal(64)
	# 780 minus the enemy-projectile layer (512): ordinary projectiles no longer collide with each other (D-32)
	assert_int(p.collision_mask).is_equal(780 & ~512)


func test_volley_spawns_count_projectiles_from_the_locked_origin() -> void:
	_shooter.shoot_interval = 0.05
	_shooter.shoot("left", 3)
	await await_millis(400)
	var shots := _projectiles()
	assert_int(shots.size()).is_equal(3)
	# the first projectile already moved; every projectile was BORN at the same locked marker position
	assert_vector(shots[0].direction).is_equal(Vector2(-1, 0))
	assert_vector(shots[2].direction).is_equal(Vector2(-1, 0))


func test_enemy_style_targeted_shot_aims_at_target_plus_16px() -> void:
	# EnemyEye calls shoot(direction, 1, target_position). The projectile aims at target + Vector2(16, 0) (legacy quirk, kept).
	var target := Vector2(400, 60)
	_shooter.shoot("down", 1, target)
	var p := _projectiles()[0]
	var expected := (target + Vector2(16, 0) - p.global_position).normalized()
	assert_vector(p.direction).is_equal_approx(expected, Vector2(0.0001, 0.0001))


# ---- cards and cadence reference --------------------------------------------------------------------------------

func test_card_numbers_are_the_reference_values() -> void:
	# name -> [DPS (projectile count), projectile_speed, shoot_speed, shoot_interval, MaxCardUsage]
	var table := {
		"card_config_basic_shoot": [1, 180, 1, 0.3, 9999999],
		"card_config_basic_shoot_double": [2, 180, 1, 0.3, 10],
		"card_config_fire_shoot": [3, 180, 1, 0.15, 7],
		"card_config_earth_shoot": [1, 150, 1, 1.0, 10],
		"card_config_water_shoot": [1, 200, 2, 0.3, 10],
		"card_config_air_shoot": [1, 300, 2, 0.1, 20],
	}
	for n in table:
		var cfg := load("res://cards/configs/%s.tres" % n) as CardConfig
		var d := cfg.CardData as CardDataProjectile
		var want: Array = table[n]
		assert_array([d.DPS, d.projectile_speed, d.shoot_speed, snappedf(d.shoot_interval, 0.001), cfg.MaxCardUsage]) \
			.override_failure_message("card %s changed" % n).is_equal(want)


func test_attack_animation_lengths_are_the_cadence_reference() -> void:
	# Today the time between two shots = attack_<dir> length / shoot_speed. Combat 2.0 keeps exactly that cadence.
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate()
	var ap := player.get_node("AnimationPlayer") as AnimationPlayer
	var lengths := {"attack_down": 0.5, "attack_left": 0.5, "attack_right": 0.6, "attack_up": 0.5}
	for a in lengths:
		assert_float(ap.get_animation(a).length).override_failure_message(a).is_equal_approx(lengths[a], 0.001)
	player.free()


func _hand_with(extra: CardConfig = null, qty := 1) -> CardHand:
	var hand := (load(HAND_SCENE) as PackedScene).instantiate() as CardHand
	var deck: Array[DeckCardItem] = []
	if extra:
		var item := DeckCardItem.new()
		item.card_config = extra
		item.quantity = qty
		deck.append(item)
	hand.deck_cards = deck
	add_child(hand)
	return hand


func test_basic_card_is_created_selected_and_loses_one_use_per_shot() -> void:
	var hand: CardHand = auto_free(_hand_with())
	hand.draw_cards(1)
	assert_object(hand.card_selected).is_not_null()
	assert_str(hand.card_selected.card_config.Name).is_equal("Tiro Básico")
	assert_int(hand.card_selected.current_usage).is_equal(9999999)
	hand.use_selected_card()
	assert_int(hand.card_selected.current_usage).is_equal(9999998)


func test_special_card_is_consumed_and_selection_falls_back_to_the_basic_card() -> void:
	var fire := load("res://cards/configs/card_config_fire_shoot.tres") as CardConfig
	var hand: CardHand = auto_free(_hand_with(fire, 1))
	hand.draw_cards(1)
	hand.select_card(2)  # base card is slot 1, the drawn fire card slot 2
	assert_str(hand.card_selected.card_config.Name).is_equal("Tiro de Fogo")
	for i in 7:
		hand.use_selected_card()
	assert_str(hand.card_selected.card_config.Name).is_equal("Tiro Básico")
