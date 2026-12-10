extends GdUnitTestSuite
## Sprint 09E: props da identidade colocados de verdade nos quatro interiores, escolhidos pelas plantas reais, sem
## sobrepor portas/chaves/NPCs/inimigos, com pouca decoracao e composicoes diferentes entre as dungeons 1 e 2.

const SCENES: Array[String] = [
	"res://levels/dungeons/dungeon_1.tscn",
	"res://levels/dungeons/dungeon_2.tscn",
	"res://levels/dungeons/dungeon_3.tscn",
	"res://levels/dungeons/dungeon_4.tscn",
]

var _previous_scene: Node
var _extra: Array[Node] = []


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	Globals.player = null
	Globals.start_new_run()


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	get_tree().current_scene = _previous_scene
	Globals.player = null


func _dungeon(path: String) -> Node2D:
	var scene := (load(path) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	_extra.append(scene)
	return scene


func _wanted(path: String) -> int:
	var total := 0
	for step: Array in DungeonDecor.RECIPES[path]:
		total += int(step[1])
	return total


func _histogram(decor: DungeonDecor) -> Dictionary:
	var out := {}
	for entry in decor.placed:
		out[entry["prop"]] = int(out.get(entry["prop"], 0)) + 1
	return out


func test_every_dungeon_gets_most_of_its_recipe_and_never_more_than_it() -> void:
	for path in SCENES:
		var scene := _dungeon(path)
		var decor := scene.get_node("DungeonDecor") as DungeonDecor
		# as plantas sao apertadas: a receita pode perder alguns itens, nunca passar dela, e fica com a maior parte
		assert_int(decor.placed.size()).is_less_equal(_wanted(path))
		assert_int(decor.placed.size()).is_greater_equal(5)
		print("DECOR ", path.get_file(), " ", _histogram(decor))
		assert_int(decor.placed.size()).is_less_equal(12)  # pouca decoracao
		scene.free()
		_extra.clear()
		Globals.player = null


func test_props_keep_their_distance_from_anchors_and_from_each_other() -> void:
	for path in SCENES:
		var scene := _dungeon(path)
		var decor := scene.get_node("DungeonDecor") as DungeonDecor
		var anchors := DungeonDecor._anchors(scene)
		for i in decor.placed.size():
			var at: Vector2 = decor.placed[i]["position"]
			for anchor in anchors:
				assert_float(at.distance_to(anchor)).is_greater_equal(DungeonDecor.ANCHOR_CLEAR - 14.0)
			for j in range(i + 1, decor.placed.size()):
				assert_float(at.distance_to(decor.placed[j]["position"])).is_greater_equal(DungeonDecor.MIN_SPACING)
		scene.free()
		_extra.clear()
		Globals.player = null


func test_props_stand_on_free_floor_against_a_wall_and_never_in_the_middle_of_a_room() -> void:
	for path in SCENES:
		var scene := _dungeon(path)
		var decor := scene.get_node("DungeonDecor") as DungeonDecor
		var floor_layer := scene.get_node("Floor") as TileMapLayer
		var wall_layer := scene.get_node("Wall") as TileMapLayer
		for entry in decor.placed:
			var cell: Vector2i = entry["cell"]
			assert_bool(floor_layer.get_cell_source_id(cell) != -1).is_true()
			assert_bool(wall_layer.get_cell_source_id(cell) == -1).is_true()
			if entry["solid"]:
				var kind := DungeonDecor._kind_of(_free_cells(floor_layer, wall_layer), cell)
				assert_bool(kind == DungeonDecor.KIND_CORNER or kind == DungeonDecor.KIND_EDGE).is_true()
		scene.free()
		_extra.clear()
		Globals.player = null


func _free_cells(floor_layer: TileMapLayer, wall_layer: TileMapLayer) -> Dictionary:
	var free := {}
	for cell in floor_layer.get_used_cells():
		free[cell] = true
	for cell in wall_layer.get_used_cells():
		free.erase(cell)
	return free


func test_the_plan_is_deterministic_and_the_two_castelinho_dungeons_differ() -> void:
	var first := _dungeon(SCENES[0])
	var plan_a := DungeonDecor.plan(first)
	var plan_b := DungeonDecor.plan(first)
	assert_array(plan_a).is_equal(plan_b)
	var d1 := _histogram(first.get_node("DungeonDecor"))
	first.free()
	_extra.clear()
	Globals.player = null
	var second := _dungeon(SCENES[1])
	var d2 := _histogram(second.get_node("DungeonDecor"))
	assert_dict(d1).is_not_equal(d2)  # mesma identidade (arte), composicao diferente
	assert_int(int(d1.get("caixa", 0))).is_greater(int(d2.get("caixa", 0)))
	assert_int(int(d2.get("fissura", 0))).is_greater(int(d1.get("fissura", 0)))
	assert_str(DungeonIdentity.for_scene(SCENES[0])).is_equal(DungeonIdentity.for_scene(SCENES[1]))


func test_solid_props_have_a_small_hand_written_base_on_the_wall_layer_and_ground_marks_none() -> void:
	for path in SCENES:
		var scene := _dungeon(path)
		var decor := scene.get_node("DungeonDecor") as DungeonDecor
		for holder in decor.get_children():
			var body := holder.get_node_or_null("Base") as StaticBody2D
			var is_solid := false
			for kind in DungeonDecor.SOLID_KINDS:
				if holder.name.begins_with(kind + "_"):
					is_solid = true
			assert_bool(body != null).is_equal(is_solid)
			if body != null:
				assert_int(body.collision_layer).is_equal(8)
				assert_float(((body.get_child(0) as CollisionShape2D).shape as RectangleShape2D).size.y).is_less(12.0)
		scene.free()
		_extra.clear()
		Globals.player = null
