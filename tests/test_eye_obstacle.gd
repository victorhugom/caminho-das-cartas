extends GdUnitTestSuite
## RC11.2: o atirador (eye) com um obstaculo que RETEM a visao entre ele e o jogador, em arena real de fisica e navegacao.
## Regras atuais preservadas: so um colisor chamado "Wall" bloqueia a visao (EnemyEye.is_seeing_player); o inimigo so persegue
## dentro de `tracking_distance`; para e mira quando ve (is_attacking). Nada de percepcao ampliada: o jogador esta a ~130 px,
## dentro do alcance de perseguicao, mas atras de uma parede de 80 px de altura; existe passagem pelas pontas.

const WALL := Rect2(-6, -40, 12, 80)  # corpo fisico da parede (x -6..6, y -40..40)
const MARGIN := 14.0

var _previous_scene: Node
var _root: Node2D
var _player: CharacterBody2D
var _eye: Node2D


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.start_new_run()
	_build_arena()
	_player = CharacterBody2D.new()  # the eye's sight rays (mask 8 | 32) only detect a body on the player's layer
	_player.name = "StubPlayer"
	_player.collision_layer = 32
	_player.collision_mask = 0
	var body := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 6.0
	capsule.height = 20.0
	body.shape = capsule
	_player.add_child(body)
	_root.add_child(_player)
	Globals.player = _player


func after_test() -> void:
	Globals.player = null
	get_tree().current_scene = _previous_scene
	_root.free()


func _build_arena() -> void:
	var wall := StaticBody2D.new()
	wall.name = "Wall"  # the only name that blocks sight in EnemyEye.is_seeing_player
	wall.collision_layer = 8
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = WALL.size
	shape.shape = box
	wall.add_child(shape)
	wall.position = WALL.get_center()
	_root.add_child(wall)
	# Explicit convex pieces around the wall (its footprint grown by MARGIN is a hole): left, top, right, bottom. Shared edges
	# carry the same vertices so the pieces connect.
	var x := 6.0 + MARGIN  # 20
	var y := 40.0 + MARGIN  # 54
	var poly := NavigationPolygon.new()
	var verts := PackedVector2Array([
		Vector2(-320, -200), Vector2(-x, -200), Vector2(-x, -y), Vector2(-x, y), Vector2(-x, 200), Vector2(-320, 200),  # 0-5 left
		Vector2(x, -200), Vector2(x, -y), Vector2(x, y), Vector2(x, 200), Vector2(320, 200), Vector2(320, -200),  # 6-11 right
	])
	poly.vertices = verts
	poly.add_polygon(PackedInt32Array([0, 1, 2, 3, 4, 5]))  # left
	poly.add_polygon(PackedInt32Array([1, 6, 7, 2]))  # top
	poly.add_polygon(PackedInt32Array([6, 11, 10, 9, 8, 7]))  # right
	poly.add_polygon(PackedInt32Array([3, 8, 9, 4]))  # bottom
	var region := NavigationRegion2D.new()
	region.navigation_polygon = poly
	_root.add_child(region)


func _spawn_eye(at: Vector2) -> void:
	_eye = EnemyCatalog.spawn(&"eye_t1", _root, at)
	_eye.set("tracking_distance", 400.0)
	_eye.set("target", _player)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Runs `seconds`, recording: first frame the eye sees the player, frames it moved while attacking, attacks started,
## the farthest it travelled, and whether it ever overlapped the wall.
func _watch(seconds: float, log: Dictionary) -> void:
	var prev: Vector2 = _eye.global_position
	var was_attacking: bool = _eye.get("is_attacking") == true
	for f in int(seconds * 60.0):
		await get_tree().physics_frame
		var attacking: bool = _eye.get("is_attacking") == true
		if not log.has("saw_at") and _eye.is_seeing_player():
			log["saw_at"] = f
		if attacking and _eye.global_position.distance_to(prev) > 1.0:
			log["moved_while_attacking"] = int(log.get("moved_while_attacking", 0)) + 1
		if attacking and not was_attacking:
			log["attacks"] = int(log.get("attacks", 0)) + 1
			log.get_or_add("attack_frames", []).append(f)
		if WALL.grow(2.0).has_point(_eye.global_position):
			log["inside_wall"] = true
		log["max_dist_from_start"] = maxf(float(log.get("max_dist_from_start", 0.0)), _eye.global_position.distance_to(log.get_or_add("start", _eye.global_position)))
		prev = _eye.global_position
		was_attacking = attacking


func test_the_eye_goes_round_a_sight_blocking_wall_stops_to_aim_and_resumes_when_the_player_hides_again() -> void:
	_player.global_position = Vector2(70, 0)
	_spawn_eye(Vector2(-60, 0))
	await _frames(8)  # the first path request
	assert_bool(_eye.is_seeing_player()).is_false()  # the wall hides the player: no perception through it
	var first := {}
	await _watch(14.0, first)
	assert_bool(first.has("inside_wall")).is_false()  # never through the obstacle
	assert_float(float(first["max_dist_from_start"])).is_greater(50.0)  # it moved round the wall to reach a firing position
	assert_bool(first.has("saw_at")).is_true()
	assert_int(int(first.get("attacks", 0))).is_greater_equal(1)  # stopped to aim/attack
	assert_int(int(first.get("moved_while_attacking", 0))).is_equal(0)
	# the player hides behind the wall again (fixture): the eye must resume moving to find a new firing position
	var before: Vector2 = _eye.global_position
	_player.global_position = Vector2(-70, 0) if before.x > 0.0 else Vector2(70, 0)
	var second := {}
	await _watch(14.0, second)
	assert_bool(second.has("inside_wall")).is_false()
	assert_float(float(second["max_dist_from_start"])).is_greater(40.0)  # resumed the movement
	assert_int(int(second.get("attacks", 0))).is_greater_equal(1)  # and attacked again from the new position
	assert_int(int(second.get("moved_while_attacking", 0))).is_equal(0)
