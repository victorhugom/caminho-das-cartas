extends GdUnitTestSuite
## Pontes Suspensas V03: o tablado flutua sobre o Vazio (nenhum terreno sob ele), usa os modulos do atlas e so e
## caminhavel dentro do tablado. A fisica e testada com um corpo de hitbox parecida com a do Maguinho (capsula ~18x6).

const PLAYER_MASK := 6174
const SPEED := 120.0

var _root: Node2D
var _previous_scene: Node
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


func _probe(region: Region) -> CharacterBody2D:
	var body := CharacterBody2D.new()
	body.collision_layer = 0
	body.collision_mask = PLAYER_MASK
	body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 3.0
	capsule.height = 18.0
	shape.shape = capsule
	shape.rotation = PI / 2.0
	body.add_child(shape)
	region.add_child(body)
	return body


func _walk(body: CharacterBody2D, direction: Vector2, frames: int) -> void:
	body.velocity = direction.normalized() * SPEED
	for i in frames:
		body.move_and_slide()


func _go_to(body: CharacterBody2D, target: Vector2, frames := 600) -> bool:
	for i in frames:
		var left := target - body.position
		if left.length() < 4.0:
			return true
		body.velocity = left.normalized() * SPEED
		body.move_and_slide()
	return body.position.distance_to(target) < 4.0


func _inside_deck(bridge: RegionBridge, point: Vector2) -> bool:
	for rect in bridge.deck_rects():
		if rect.grow(1.5).has_point(point):
			return true
	return false


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_every_bridge_is_suspended_over_the_void_with_no_terrain_under_it() -> void:
	for id: String in WorldMap.REGIONS:
		var region := _region(id)
		for bridge: RegionBridge in region.bridges.values():
			for tile in RegionBridge.tiles_of_path(bridge.path):
				assert_int(region.ground.get_cell_source_id(tile)).is_equal(-1)
			assert_bool(bridge.get_children().any(func(n: Node) -> bool: return n is Sprite2D)).is_true()
		region.free()
		_extra.clear()


func test_the_curves_use_the_atlas_module_with_the_matching_ports() -> void:
	assert_str(String(BridgeAtlas.curve_for(Vector2i.RIGHT, Vector2i.UP))).is_equal("curva_NO")  # vem do oeste, sobe
	assert_str(String(BridgeAtlas.curve_for(Vector2i.RIGHT, Vector2i.DOWN))).is_equal("curva_SO")
	assert_str(String(BridgeAtlas.curve_for(Vector2i.LEFT, Vector2i.UP))).is_equal("curva_NE")
	assert_str(String(BridgeAtlas.curve_for(Vector2i.LEFT, Vector2i.DOWN))).is_equal("curva_SE")
	assert_str(String(BridgeAtlas.curve_for(Vector2i.UP, Vector2i.RIGHT))).is_equal("curva_SE")
	assert_str(String(BridgeAtlas.curve_for(Vector2i.DOWN, Vector2i.LEFT))).is_equal("curva_NO")
	assert_str(String(BridgeAtlas.anchor_for(Vector2i.LEFT))).is_equal("ancora_O")  # terra a oeste
	assert_str(String(BridgeAtlas.anchor_for(Vector2i.UP))).is_equal("ancora_N")


func test_there_are_four_l_curves_and_four_straight_bridges_in_the_table() -> void:
	var curved := 0
	for bridge_id: String in WorldMap.BRIDGES:
		if WorldMap.bridge_geometry(bridge_id)["path"].size() > 2:
			curved += 1
	assert_int(curved).is_equal(4)


func test_the_player_walks_each_bridge_from_its_island_to_past_the_seam() -> void:
	for id: String in WorldMap.REGIONS:
		var region := _region(id)
		await _settle()
		for bridge: RegionBridge in region.bridges.values():
			bridge.locked = false  # o portao do chefe e de proposito: aqui se testa so a geometria
			await _settle()
			var body := _probe(region)
			var d := Vector2(bridge.leg_dir(0))
			body.position = bridge.axis_point(0.0) - d * 48.0  # sobre o piso da ilha, atras da cabeceira
			var reached := _go_to(body, bridge.axis_point(0.0))
			var hit := body.get_last_slide_collision()
			(
				assert_bool(reached)
				. override_failure_message(
					(
						"%s/%s: cabeceira bloqueada em %s por %s"
						% [id, bridge.bridge_id, body.position, hit.get_collider() if hit else null]
					)
				)
				. is_true()
			)
			var arc := 0.0
			while arc < bridge.seam_arc + 2.0:
				arc += 1.0
				var ok := _go_to(body, bridge.axis_point(minf(arc, bridge.path_length())), 90)
				(
					assert_bool(ok)
					. override_failure_message(
						"%s/%s: travou a %.0f tiles da cabeceira em %s" % [id, bridge.bridge_id, arc, body.position]
					)
					. is_true()
				)
				if not ok:
					break
			body.free()
		region.free()
		_extra.clear()


func test_the_player_cannot_walk_off_the_deck_in_any_of_16_directions() -> void:
	for id: String in [
		"01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "d_desafio"
	]:
		var region := _region(id)
		await _settle()
		for bridge: RegionBridge in region.bridges.values():
			var samples: Array[Vector2] = []
			for arc in [3.0, bridge.seam_arc]:
				samples.append(bridge.axis_point(arc))
			for i in range(1, bridge.path.size() - 1):  # o centro de cada esquina
				samples.append((Vector2(bridge.path[i]) + Vector2(0.5, 0.5)) * RegionBridge.TILE)
			for sample in samples:
				if not _inside_deck(bridge, sample):
					continue
				for k in 16:
					var body := _probe(region)
					body.position = sample
					_walk(body, Vector2.RIGHT.rotated(TAU * float(k) / 16.0), 30)
					(
						assert_bool(_inside_deck(bridge, body.position))
						. override_failure_message(
							(
								"%s/%s: saiu do tablado a partir de %s na direcao %d: %s"
								% [id, bridge.bridge_id, sample, k, body.position]
							)
						)
						. is_true()
					)
					body.free()
		region.free()
		_extra.clear()
