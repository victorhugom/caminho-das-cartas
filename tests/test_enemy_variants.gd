# gdlint: disable=max-public-methods
## Sprint 09A: variantes de inimigo, parametrizado pelo catalogo (variante nova = um .tres entra sozinha).
extends GdUnitTestSuite

const SHOT := preload("res://player/projectile.tscn")

var _root: Node2D
var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())  # o Shooter cria os projeteis como irmaos do primeiro filho da cena atual
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null


func _spawn(id: StringName, at := Vector2.ZERO) -> Node2D:
	return EnemyCatalog.spawn(id, _root, at)


func _target(at: Vector2) -> Node2D:
	var node := CharacterBody2D.new()
	_root.add_child(node)
	node.global_position = at
	return node


## paredes de teste: corpo na camada 8 (a mesma das paredes do mapa)
func _wall(centre: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 8
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	_root.add_child(body)
	body.global_position = centre
	return body


func _homing_shot(
	origin: Vector2, dir: Vector2, target: Node2D, turn_deg: float, life: float, speed := 140.0
) -> Projectile:
	var config := EnemyCatalog.get_def(&"eye_t2").make_projectile_config(
		load("res://player/projectile/enemyProjectile/enemy_eye_projectile.tres")
	)
	var projectile := SHOT.instantiate() as Projectile
	projectile.set_config(config)
	projectile.collision_layer = 512
	projectile.collision_mask = 108 & ~(64 | 512)
	projectile.speed = speed
	projectile.homing_target = target
	projectile.homing_turn_rate = deg_to_rad(turn_deg)
	projectile.lifetime = life
	_root.add_child(projectile)
	projectile.global_position = origin
	projectile.launch(dir)
	return projectile


# ---- catalogo (dados) -----------------------------------------------------------------------------------------------


func test_eye_and_melee_have_three_tiers_and_the_xama_only_the_basic() -> void:
	assert_int(EnemyCatalog.all().size()).is_equal(7)  # Sprint 09B: Medium/Advanced do Xama sao so arte futura
	for family: StringName in EnemyDefinition.FAMILIES:
		var tiers := EnemyCatalog.family(family).map(func(d: EnemyDefinition) -> int: return d.tier)
		assert_array(tiers).is_equal([1] if family == &"xama" else [1, 2, 3])


func test_every_definition_is_valid_and_its_assets_exist() -> void:
	for def in EnemyCatalog.all():
		assert_array(def.problems()).override_failure_message("variante %s" % def.id).is_empty()
		assert_str(String(def.id)).is_equal("%s_t%d" % [def.family, def.tier])
		if def.sprite_sheet != null:
			var original := (load(def.scene_path) as PackedScene).instantiate()
			var base_texture := (original.get_node("Sprite2D") as Sprite2D).texture
			original.free()
			assert_vector(Vector2(def.sprite_sheet.get_size())).is_equal(Vector2(base_texture.get_size()))  # mesmo layout


func test_tier_one_reproduces_the_original_scenes() -> void:
	for family: StringName in [&"eye", &"melee"]:
		var def := EnemyCatalog.family(family)[0]
		assert_bool(def.is_original()).is_true()
		var original := (load(def.scene_path) as PackedScene).instantiate()
		var variant := _spawn(def.id)
		assert_int((variant.get_node("Health") as Health).max_health).is_equal(
			(original.get_node("Health") as Health).max_health
		)
		assert_int(variant.get(&"speed")).is_equal(original.get(&"speed"))
		assert_int(variant.get(&"tracking_distance")).is_equal(original.get(&"tracking_distance"))
		# Sprint 09B: o Basic usa o atlas Coral aprovado (pacote Enemy Tiers); mesmo layout e tamanho da cena original
		var shown := (variant.get_node("Sprite2D") as Sprite2D).texture
		assert_object(shown).is_same(def.sprite_sheet)
		assert_vector(Vector2(shown.get_size())).is_equal(
			Vector2((original.get_node("Sprite2D") as Sprite2D).texture.get_size())
		)
		original.free()


func test_the_original_scenes_still_have_no_definition() -> void:
	for path in ["res://enemies/enemyEye.tscn", "res://enemies/enemyTriEye.tscn"]:
		var enemy := (load(path) as PackedScene).instantiate()
		assert_object(enemy.get(&"definition")).is_null()
		enemy.free()


func test_every_variant_applies_its_numbers_to_the_base_scene() -> void:
	for def in EnemyCatalog.all():
		var base := (load(def.scene_path) as PackedScene).instantiate()
		var enemy := _spawn(def.id)
		assert_int((enemy.get_node("Health") as Health).max_health).is_equal(def.max_health)
		assert_int((enemy.get_node("Health") as Health).current_health).is_equal(def.max_health)
		assert_int(enemy.get(&"speed")).is_equal(roundi(float(base.get(&"speed")) * def.speed_scale))
		if def.sprite_sheet != null:
			assert_object((enemy.get_node("Sprite2D") as Sprite2D).texture).is_same(def.sprite_sheet)
		if def.family == &"melee":
			assert_float((enemy.get_node("MeleeCollisionBox") as MeleeCollisionBox).effective_damage()).is_equal(
				def.damage
			)
		# a barra de vida nasce com a vida da variante (a definicao e aplicada antes dela ler a vida)
		assert_int((enemy.get_node("HealthBar") as Node).get_child_count()).is_equal(def.max_health)
		base.free()


func test_the_requested_values_of_each_tier_are_configured() -> void:
	var eyes := EnemyCatalog.family(&"eye")
	assert_array(eyes.map(func(d: EnemyDefinition) -> int: return d.max_health)).is_equal([3, 5, 9])
	assert_int(eyes[0].attack_behavior).is_equal(EnemyDefinition.Attack.STRAIGHT)
	assert_int(eyes[1].attack_behavior).is_equal(EnemyDefinition.Attack.HOMING)
	assert_int(eyes[2].attack_behavior).is_equal(EnemyDefinition.Attack.HOMING)
	assert_int(eyes[1].projectile_count).is_equal(1)
	assert_int(eyes[2].projectile_count).is_equal(3)
	assert_float(eyes[2].damage).is_greater_equal(eyes[0].damage)
	var melee := EnemyCatalog.family(&"melee")
	assert_array(melee.map(func(d: EnemyDefinition) -> int: return d.max_health)).is_equal([3, 6, 9])
	assert_array(melee.map(func(d: EnemyDefinition) -> float: return d.speed_scale)).is_equal([1.0, 1.2, 1.4])
	assert_array(melee.map(func(d: EnemyDefinition) -> float: return d.damage)).is_equal([1.0, 1.3, 1.6])


func test_homing_variants_never_chase_forever_and_have_a_readable_cadence() -> void:
	for def in EnemyCatalog.all():
		if def.attack_behavior != EnemyDefinition.Attack.HOMING:
			continue
		assert_float(def.projectile_lifetime).is_between(0.5, 6.0)
		assert_float(def.homing_turn_degrees).is_between(20.0, 180.0)  # nunca vira "de uma vez"
		assert_float(def.projectile_speed).is_less(160.0)  # mais lento que a caminhada do jogador (160 px/s)
		assert_float(def.telegraph_seconds).is_greater_equal(0.3)  # antecipacao antes de cada rajada
		assert_float(def.attack_cooldown).is_greater_equal(0.5)  # intervalo entre rajadas
		if def.projectile_count > 1:
			assert_float(def.burst_interval).is_greater_equal(0.15)


func test_a_new_variant_built_only_from_data_works_without_code_changes() -> void:
	var def := EnemyCatalog.get_def(&"eye_t2").duplicate() as EnemyDefinition
	def.id = &"eye_t9"
	def.max_health = 7
	def.projectile_count = 2
	def.burst_interval = 0.3
	assert_array(def.problems()).is_empty()
	var enemy := (load(def.scene_path) as PackedScene).instantiate()
	enemy.set(&"definition", def)
	_root.add_child(enemy)
	assert_int((enemy.get_node("Health") as Health).max_health).is_equal(7)


func test_invalid_definitions_are_reported() -> void:
	var def := EnemyDefinition.new()
	def.id = &"torta"
	def.family = &"eye"
	def.scene_path = "res://enemies/enemyEye.tscn"
	def.attack_behavior = EnemyDefinition.Attack.HOMING  # sem curva nem vida util
	def.projectile_count = 3  # sem intervalo
	assert_int(def.problems().size()).is_greater_equal(3)


# ---- velocidade ----


func test_melee_tiers_move_at_120_and_140_percent_of_the_original_speed() -> void:
	# sem navegacao a cena nao anda: a velocidade DECLARADA e a medida pelo script, verificada sobre o valor aplicado
	var base := roundf(float((load("res://enemies/enemyTriEye.tscn") as PackedScene).instantiate().get(&"speed")))
	var t2 := _spawn(&"melee_t2")
	var t3 := _spawn(&"melee_t3")
	assert_float(float(t2.get(&"speed")) / base).is_equal_approx(1.2, 0.02)
	assert_float(float(t3.get(&"speed")) / base).is_equal_approx(1.4, 0.02)


# ---- projeteis teleguiados ----


func test_a_homing_shot_curves_toward_the_target_with_a_limited_turn_rate() -> void:
	var target := _target(Vector2(0, 200))
	var shot := _homing_shot(Vector2.ZERO, Vector2.RIGHT, target, 90.0, 4.0)
	var worst := 0.0
	var last := shot.direction
	for i in 30:  # 0.5 s a 60 fps
		shot._process(1.0 / 60.0)
		worst = maxf(worst, rad_to_deg(last.angle_to(shot.direction)))
		last = shot.direction
	var turned := rad_to_deg(Vector2.RIGHT.angle_to(shot.direction))
	assert_float(worst).override_failure_message("giro por quadro: %f graus" % worst).is_less_equal(1.51)  # 90/60
	assert_float(turned).is_between(40.0, 46.0)  # ~90 graus/s x 0.5 s: curva, mas nao instantanea
	assert_float(shot.direction.length()).is_equal_approx(1.0, 0.001)


func test_a_homing_shot_waits_before_steering_and_without_a_target_flies_straight() -> void:
	var target := _target(Vector2(0, 200))
	var shot := _homing_shot(Vector2.ZERO, Vector2.RIGHT, target, 90.0, 4.0)
	shot.homing_delay = 0.3
	for i in 12:  # 0.2 s: ainda reto
		shot._process(1.0 / 60.0)
	assert_vector(shot.direction).is_equal(Vector2.RIGHT)
	var plain := _homing_shot(Vector2(0, -300), Vector2.RIGHT, null, 90.0, 4.0)
	for i in 30:
		plain._process(1.0 / 60.0)
	assert_vector(plain.direction).is_equal(Vector2.RIGHT)


func test_the_player_can_dodge_a_homing_shot_by_moving_sideways() -> void:
	var target := _target(Vector2(200, 0))
	var shot := _homing_shot(Vector2.ZERO, Vector2.RIGHT, target, 90.0, 4.0)
	# o jogador faz um desvio lateral rapido (esquiva: 320 px/s) no instante em que o tiro esta perto
	var min_distance := INF
	for i in 240:
		if is_instance_valid(shot) and shot.global_position.distance_to(target.global_position) < 90.0:
			target.global_position.y += 320.0 / 60.0
		shot._process(1.0 / 60.0)
		min_distance = minf(min_distance, shot.global_position.distance_to(target.global_position))
	assert_float(min_distance).is_greater(28.0)  # nunca encosta: curva limitada nao acompanha o desvio


func test_a_homing_shot_expires_by_lifetime_and_is_freed() -> void:
	var target := _target(Vector2(5000, 0))
	var shot := _homing_shot(Vector2.ZERO, Vector2.UP, target, 20.0, 0.2)
	await await_millis(450)
	assert_bool(is_instance_valid(shot) and not shot.is_queued_for_deletion() and not shot.hit).is_false()
	assert_str(shot.hit_kind if is_instance_valid(shot) else "expired").is_equal("expired")


func test_a_homing_shot_stops_at_walls() -> void:
	var target := _target(Vector2(400, 0))
	_wall(Vector2(100, 0), Vector2(8, 200))
	var shot := _homing_shot(Vector2.ZERO, Vector2.RIGHT, target, 90.0, 4.0, 200.0)
	for i in 90:
		await await_idle_frame()
		if not is_instance_valid(shot) or shot.hit:
			break
	assert_bool(is_instance_valid(shot) and shot.hit).is_true()
	assert_str(shot.hit_kind).is_equal("wall")


func test_every_homing_variant_fires_the_configured_burst_with_the_homing_setup() -> void:
	for def in EnemyCatalog.all():
		if def.attack_behavior != EnemyDefinition.Attack.HOMING:
			continue
		var target := _target(Vector2(120, 0))
		Globals.player = target as Node
		var enemy := _spawn(def.id, Vector2.ZERO)
		enemy.set(&"target", target)
		enemy.set(&"is_dying", false)
		enemy.direction = "right"
		enemy._execute_attack()
		await await_millis(int(def.burst_interval * 1000.0 * def.projectile_count) + 120)
		var shots := _root.find_children("*", "Projectile", false, false)
		assert_int(shots.size()).override_failure_message("rajada de %s" % def.id).is_equal(def.projectile_count)
		for shot: Projectile in shots:
			assert_object(shot.homing_target).is_same(target)
			assert_float(shot.homing_turn_rate).is_equal_approx(deg_to_rad(def.homing_turn_degrees), 0.001)
			assert_float(shot.lifetime).is_equal(def.projectile_lifetime)
			assert_float(float(shot.speed)).is_equal(def.projectile_speed)
			assert_float(shot.effective_damage()).is_equal(def.damage)
			assert_object(shot.basic_projectile.texture).is_same(def.projectile_sheet)  # identidade visual propria
			shot.free()
		enemy.free()
		target.free()


func test_the_original_eye_still_fires_one_plain_non_homing_shot() -> void:
	var target := _target(Vector2(120, 0))
	var enemy := (load("res://enemies/enemyEye.tscn") as PackedScene).instantiate()
	_root.add_child(enemy)
	enemy.target = target
	enemy.direction = "right"
	enemy.target_position = target.global_position
	enemy._execute_attack()
	var shots := _root.find_children("*", "Projectile", false, false)
	assert_int(shots.size()).is_equal(1)
	assert_object((shots[0] as Projectile).homing_target).is_null()
	assert_float((shots[0] as Projectile).effective_damage()).is_equal(1.0)


func test_player_projectiles_are_not_affected_by_homing_state() -> void:
	var projectile := SHOT.instantiate() as Projectile
	assert_object(projectile.homing_target).is_null()
	assert_float(projectile.homing_turn_rate).is_equal(0.0)
	assert_float(projectile.lifetime).is_equal(0.0)
	projectile.free()


# ---- dano e telegrafo ----


func test_fractional_melee_damage_accumulates_to_the_configured_average() -> void:
	var health := Health.new()
	health.max_health = 999
	_root.add_child(health)
	health.current_health = 999
	var melee := (
		(EnemyCatalog.spawn(&"melee_t2", _root, Vector2.ZERO).get_node("MeleeCollisionBox")) as MeleeCollisionBox
	)
	for i in 10:
		health.apply_damage(melee.effective_damage())
	assert_int(999 - health.current_health).is_equal(13)  # 10 golpes de 1.3 = 13 PV exatos


func test_telegraph_is_cancelled_when_the_eye_is_hit_and_resets_its_look() -> void:
	var target := _target(Vector2(120, 0))
	var enemy := _spawn(&"eye_t3")
	enemy.set(&"target", target)
	enemy.direction = "right"
	enemy._start_telegraph()
	await await_millis(150)
	assert_bool(enemy._telegraph_tween.is_valid()).is_true()
	enemy._on_damaged()
	assert_bool(enemy.sprite_2d.self_modulate == Color.WHITE).is_true()
	assert_bool(enemy._telegraph_tween.is_valid()).is_false()
