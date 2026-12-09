## Last M1 gameplay adjustment: the TriEye was too fast for dungeon 2 (speed 64 and two move_and_slide() per physics
## frame, i.e. about 4x the Eye) and was removed from that dungeon only. Its scene, script and sprites are untouched and
## it stays in the other dungeons. Its balance review is a backlog item of M4 (docs/demo-1.0/m4-balance-progression).
extends GdUnitTestSuite

const DUNGEON_2 := "res://levels/dungeons/dungeon_2.tscn"
const TRI_EYE := "res://enemies/enemyTriEye.tscn"
const OTHER_DUNGEONS := [
	"res://levels/dungeons/dungeon_1.tscn",
	"res://levels/dungeons/dungeon_3.tscn",
	"res://levels/dungeons/dungeon_4.tscn",
]


func _instances_of(root: Node, scene_path: String) -> Array:
	var found := []
	for node in root.find_children("*", "", true, false):
		if node.scene_file_path == scene_path:
			found.append(node)
	return found


func test_dungeon_2_has_no_tri_eye_but_keeps_its_eyes() -> void:
	var root := (load(DUNGEON_2) as PackedScene).instantiate()
	add_child(root)
	assert_int(_instances_of(root, TRI_EYE).size()).is_equal(0)
	assert_int(_instances_of(root, "res://enemies/enemyEye.tscn").size()).is_equal(6)
	root.queue_free()


func test_dungeon_2_progression_does_not_depend_on_the_removed_enemy() -> void:
	var root := (load(DUNGEON_2) as PackedScene).instantiate()
	add_child(root)
	# the key, the exit and the start door exist; nothing in the scene counts or waits for enemies
	assert_object(root.get_node_or_null("PickableGoldKey")).is_not_null()
	assert_object(root.get_node_or_null("Exit")).is_not_null()
	assert_object(root.get_node_or_null("DungeonStart")).is_not_null()
	assert_object(root.get_node_or_null("InteractableSwitch")).is_not_null()
	for node in root.find_children("*", "Node", true, false):
		var script: Script = node.get_script()
		# the Sprint 08 atmosphere reads the enemy group ONLY to relieve the fog during combat (purely visual, no progression)
		if script != null and not node is EnvironmentController:
			assert_bool("enemies" in script.source_code and "get_nodes_in_group" in script.source_code).is_false()
	root.queue_free()


func test_the_tri_eye_scene_is_preserved_and_still_used_elsewhere() -> void:
	var packed := load(TRI_EYE) as PackedScene
	assert_object(packed).is_not_null()
	var enemy := packed.instantiate()
	assert_int(enemy.speed).is_equal(64)  # configuration preserved for the M4 review
	enemy.free()
	for path in OTHER_DUNGEONS:
		var root := (load(path) as PackedScene).instantiate()
		add_child(root)
		assert_int(_instances_of(root, TRI_EYE).size()).override_failure_message(path).is_greater(0)
		root.queue_free()
