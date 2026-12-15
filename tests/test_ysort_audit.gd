## RC2 (playtest): depth-order audit. Standard: everything that shares the ground plane (player, monster, enemies,
## props, doors, trees, walls) sorts by its FEET: y_sort_enabled along the whole chain up to the scene root, no private
## z_index. Deliberately independent layers (ground, flat decor, bridges, effects, HUD) are listed and checked apart.
extends GdUnitTestSuite

const DUNGEONS: Array[String] = [
	"res://levels/dungeons/dungeon_1.tscn",
	"res://levels/dungeons/dungeon_2.tscn",
	"res://levels/dungeons/dungeon_3.tscn",
	"res://levels/dungeons/dungeon_4.tscn",
]

var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	get_tree().current_scene = self


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	Globals.player = null


func _region(id: String) -> Region:
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	Globals.start_new_run()
	add_child(region)
	return region


func _chain_sorts(node: Node, root: Node) -> bool:
	var current := node.get_parent()
	while current != null and current != root.get_parent():
		if current is CanvasItem and not (current as CanvasItem).y_sort_enabled:
			return false
		current = current.get_parent()
	return true


func test_every_region_sorts_walls_player_and_enemies_by_their_feet() -> void:
	for id: String in WorldMap.REGIONS:
		var region := _region(id)
		await get_tree().process_frame
		assert_bool(region.y_sort_enabled).override_failure_message("%s: Region must y-sort" % id).is_true()
		assert_bool(region.walls.y_sort_enabled).override_failure_message("%s: Walls must y-sort" % id).is_true()
		assert_int(region.walls.z_index).is_equal(0)  # same plane as the player: only the y decides
		assert_int(region.ground.z_index).is_less(0)  # the floor is deliberately below everything
		assert_bool(region.enemies_root.y_sort_enabled).is_true()
		assert_int(region.player.z_index).is_equal(0)
		assert_bool((region.player as CanvasItem).y_sort_enabled).is_true()
		# every standing decor sprite (trees, rocks, ruins, vegetation) sorts by its base inside the y-sorted Region
		for child in region.get_children():
			if (
				child is Sprite2D
				and child.has_meta(&"decor_kind")
				and not region.get_meta(&"flat_kinds", []).has(child)
			):
				var sprite := child as Sprite2D
				if sprite.z_index == 0:  # flat decor lives in FlatDecor (z -1), not here
					(
						assert_bool(sprite.y_sort_enabled)
						. override_failure_message("%s: standing decor must y-sort" % id)
						. is_true()
					)
		region.free()
		await get_tree().process_frame


func test_dungeon_entities_share_one_depth_plane() -> void:
	for path in DUNGEONS:
		var scene := (load(path) as PackedScene).instantiate()
		var bodies := scene.find_children("*", "CharacterBody2D", true, false)
		assert_int(bodies.size()).is_greater(0)
		for body in bodies:
			(
				assert_int((body as CanvasItem).z_index)
				. override_failure_message("%s %s: private z_index" % [path.get_file(), body.name])
				. is_equal(0)
			)
			(
				assert_bool(_chain_sorts(body, scene))
				. override_failure_message("%s %s: broken y-sort chain" % [path.get_file(), body.name])
				. is_true()
			)
		assert_bool((scene.get_node("Wall") as TileMapLayer).y_sort_enabled).is_true()
		assert_bool((scene.get_node("Furniture") as TileMapLayer).y_sort_enabled).is_true()
		scene.free()
