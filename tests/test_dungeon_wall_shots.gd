## RC2 (playtest humano): the basic shot must still leave in FREE directions when the player is pressed against a wall
## of the real Dungeon I (top wall reported). Real tiles, real physics, real Player; no stand-in colliders.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const DUNGEON := "res://levels/dungeons/dungeon_1.tscn"

var _previous_scene: Node
var _dungeon: Node


func before_test() -> void:
	CardAim.deterministic_input = true
	Globals.run = null
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_DECK)
	_previous_scene = get_tree().current_scene
	_dungeon = (load(DUNGEON) as PackedScene).instantiate()
	get_tree().root.add_child(_dungeon)
	get_tree().current_scene = _dungeon


func after_test() -> void:
	CardAim.deterministic_input = false
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_dungeon):
		_dungeon.free()
	Globals.run = null


## Walks the player up (negative y) from `from` until the body is blocked: flush against the wall above.
func _press_against_top_wall(player: Player, from: Vector2) -> bool:
	player.global_position = from
	await get_tree().physics_frame
	for i in 400:
		var hit := player.move_and_collide(Vector2(0, -1), false, 0.08, false)
		if hit != null:
			return hit.get_normal().y > 0.9  # flush against a wall that is really ABOVE (its face looks down)
	return false


## True when nothing solid (walls/furniture) lies within `reach` px along `dir` from the player's chest.
func _is_free(player: Player, dir: Vector2, reach: float) -> bool:
	var space := player.get_world_2d().direct_space_state
	var chest := PhysicsPointQueryParameters2D.new()
	chest.position = player.card_aim.orbit_center()
	chest.collision_mask = 12
	# the shot is born at the chest; when the chest is INSIDE the wall the waist is the honest starting point
	var from := player.card_aim.orbit_center()
	if not space.intersect_point(chest, 1).is_empty():
		from = player.global_position + Vector2(0, 4)
	var query := PhysicsRayQueryParameters2D.create(from, from + dir * reach, 12)
	if not space.intersect_ray(query).is_empty():
		return false
	var rect := RectangleShape2D.new()
	rect.size = Vector2(32, 14)  # generous: the projectile hull (15.5 x 6) plus margins, born ~18 px out
	var overlap := PhysicsShapeQueryParameters2D.new()
	overlap.shape = rect
	overlap.transform = Transform2D(dir.angle(), from + dir * 18.0)
	overlap.collision_mask = 12
	return space.intersect_shape(overlap, 1).is_empty()


func test_free_directions_fire_when_pressed_against_every_top_wall_of_dungeon_1() -> void:
	var existing := Globals.player
	if existing != null and is_instance_valid(existing) and existing.get_parent() != null:
		existing.get_parent().remove_child(existing)
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_dungeon.add_child(player)
	await get_tree().physics_frame
	var failures: Array[String] = []
	var tested := 0
	for x in range(150, 1900, 40):
		for y in [1050.0, 750.0, 450.0]:
			if not await _press_against_top_wall(player, Vector2(x, y)):
				continue
			await get_tree().physics_frame
			tested += 1
			for deg in [0, 45, 90, 135, 180]:  # right, down-right, down, down-left, left: all AWAY from the top wall
				var dir := Vector2.from_angle(deg_to_rad(deg))
				if not _is_free(player, dir, 40.0):
					continue
				player.card_aim.aim_override = dir
				var shot := player.card_aim.solve_shot()
				if not shot.ok:
					failures.append("x=%d y=%d deg=%d at %s" % [x, y, deg, str(player.global_position)])
	prints("walls tested:", tested, "blocked free shots:", failures.size())
	for line in failures.slice(0, 12):
		prints("  BLOCKED", line)
	assert_int(tested).is_greater(0)
	assert_array(failures).is_empty()
