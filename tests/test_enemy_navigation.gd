extends GdUnitTestSuite
## RC11: inimigos presos em props. A malha de navegacao das regioes nao pode cobrir o que a fisica bloqueia (props da
## composicao, tiles de colisao), e a recuperacao de travamento (EnemyUnstick) so age quando a intencao de andar nao vira
## deslocamento. O comportamento real (inimigo andando e contornando) e medido por tools/diag/run_enemy_stuck.ps1.

var _previous_scene: Node
var _root: Node2D
var _extra: Array[Node] = []


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null


func _region(id: String) -> Region:
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	return region


func _first_block(region_id: String) -> Dictionary:
	for o: Dictionary in RegionComposition.data_for(region_id).get("objects", []):
		if o.has("block"):
			return o
	return {}


## O mesmo prop da regiao 01 que o diagnostico usa (ArvoreCopa2): caminho de um lado ao outro NAO atravessa o corpo.
func test_the_navigation_path_goes_around_a_fixed_prop() -> void:
	var region := _region("01_despertar")
	await get_tree().process_frame
	await get_tree().physics_frame
	var map := region.get_viewport().world_2d.navigation_map
	var found := 0
	for o: Dictionary in RegionComposition.data_for("01_despertar").get("objects", []):
		if not o.has("block"):
			continue
		var base := Vector2(float(o["pos"][0]), float(o["pos"][1]))
		var half := Vector2(float(o["block"][0]), float(o["block"][1])) * 0.5
		var rect := Rect2(base + Vector2(-half.x, -half.y * 2.0), half * 2.0)
		var center := rect.get_center()
		var a := center + Vector2(0.0, -(90.0 + half.y))
		var b := center + Vector2(0.0, 90.0 + half.y)
		if NavigationServer2D.map_get_closest_point(map, a).distance_to(a) > 2.0:
			continue
		if NavigationServer2D.map_get_closest_point(map, b).distance_to(b) > 2.0:
			continue
		var path := NavigationServer2D.map_get_path(map, a, b, true)
		assert_int(path.size()).is_greater(1)
		for k in path.size() - 1:
			for t in 10:
				assert_bool(rect.has_point(path[k].lerp(path[k + 1], t / 10.0))).is_false()
		found += 1
	assert_int(found).is_greater(0)  # o caso existe: o teste nao passa vazio


func test_the_mesh_keeps_a_margin_from_every_fixed_prop() -> void:
	var region := _region("04_travessia")
	await get_tree().process_frame
	await get_tree().physics_frame
	var map := region.get_viewport().world_2d.navigation_map
	var checked := 0
	for o: Dictionary in RegionComposition.data_for("04_travessia").get("objects", []):
		if not o.has("block"):
			continue
		var base := Vector2(float(o["pos"][0]), float(o["pos"][1]))
		var half := Vector2(float(o["block"][0]), float(o["block"][1])) * 0.5
		var rect := Rect2(base + Vector2(-half.x, -half.y * 2.0), half * 2.0).grow(Region.NAV_BODY_MARGIN - 2.0)
		# o centro do prop NAO e caminhavel: o ponto da malha mais proximo fica fora do retangulo + margem
		var nearest := NavigationServer2D.map_get_closest_point(map, rect.get_center())
		assert_bool(rect.has_point(nearest)).is_false()
		checked += 1
	assert_int(checked).is_greater(0)


func test_the_wall_layers_of_the_ground_are_not_walkable() -> void:
	var region := _region("03_descoberta")
	await get_tree().process_frame
	await get_tree().physics_frame
	var blockers := region._tile_blockers(region.ground)
	# a malha nao cobre nenhum ponto interno de um tile com colisao de parede (o corpo do inimigo colide)
	var map := region.get_viewport().world_2d.navigation_map
	var inside := 0
	for poly in blockers:
		var c := Vector2.ZERO
		for p in poly:
			c += p
		c /= float(poly.size())
		if Geometry2D.is_point_in_polygon(c, poly) and NavigationServer2D.map_get_closest_point(map, c).distance_to(c) < 1.0:
			inside += 1
	assert_int(inside).is_equal(0)


func test_unstick_ignores_an_enemy_that_is_really_moving() -> void:
	var unstick := EnemyUnstick.new()
	var body := auto_free(Node2D.new()) as Node2D
	add_child(body)
	var velocity := Vector2(64.0, 0.0)
	for i in 120:  # 2 s andando 64 px/s: deslocamento real = pedido
		body.global_position += velocity / 60.0
		assert_vector(unstick.step(body, 1.0 / 60.0, velocity)).is_equal(velocity)
	assert_int(unstick.recoveries).is_equal(0)


func test_unstick_detours_sideways_when_the_enemy_wants_to_move_but_does_not() -> void:
	var unstick := EnemyUnstick.new()
	var body := auto_free(Node2D.new()) as Node2D
	add_child(body)
	var wanted := Vector2(64.0, 0.0)
	var detoured := false
	for i in 120:  # empurrando uma parede: pede 64 px/s e nao sai do lugar
		var used := unstick.step(body, 1.0 / 60.0, wanted)
		if absf(used.y) > 1.0:
			detoured = true
			assert_float(used.length()).is_equal_approx(64.0, 0.01)  # a velocidade do inimigo nao aumenta
	assert_bool(detoured).is_true()
	assert_int(unstick.recoveries).is_equal(1)


func test_unstick_keeps_the_same_side_while_attempts_chain() -> void:
	var unstick := EnemyUnstick.new()
	var body := auto_free(Node2D.new()) as Node2D
	add_child(body)
	var wanted := Vector2(0.0, 64.0)
	var signs: Array[float] = []
	for i in 600:  # 10 s preso: varias tentativas encadeadas
		var used := unstick.step(body, 1.0 / 60.0, wanted)
		if absf(used.x) > 1.0 and (signs.is_empty() or signs[-1] != signf(used.x)):
			signs.append(signf(used.x))
	assert_int(unstick.recoveries).is_greater(1)
	assert_int(signs.size()).is_less(3)  # nao alterna de lado a cada tentativa


func test_unstick_does_nothing_when_disabled_or_when_not_trying_to_move() -> void:
	var off := EnemyUnstick.new()
	off.enabled = false
	var body := auto_free(Node2D.new()) as Node2D
	add_child(body)
	for i in 120:
		assert_vector(off.step(body, 1.0 / 60.0, Vector2(64.0, 0.0))).is_equal(Vector2(64.0, 0.0))
	var idle := EnemyUnstick.new()
	for i in 240:  # nao chamar `step` = pausa (ataque, dano): nada acumula
		pass
	for i in 120:
		assert_vector(idle.step(body, 1.0 / 60.0, Vector2.ZERO)).is_equal(Vector2.ZERO)
	assert_int(idle.recoveries).is_equal(0)
