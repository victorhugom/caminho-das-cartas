## RC2 (playtest humano): a Dungeon I enemy was reported "absurdly fast". Measures the REAL chase speed (px/s) of every
## enemy placed in the real dungeon scenes, in a real physics world, and compares it with the speed its type declares.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const DUNGEONS := [
	"res://levels/dungeons/dungeon_1.tscn",
	"res://levels/dungeons/dungeon_2.tscn",
	"res://levels/dungeons/dungeon_3.tscn",
	"res://levels/dungeons/dungeon_4.tscn",
]
## The TriEye script still multiplies its declared speed by 2 (LEGACY_SPEED_FACTOR, measured and preserved by M4.1);
## the Eye moves at its declared speed. A third or fourth move per frame would show up here as a sustained excess.
const TOLERANCE := 1.10

var _previous_scene: Node
var _scene: Node


func before_test() -> void:
	Globals.run = null
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_DECK)
	_previous_scene = get_tree().current_scene


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_scene):
		_scene.free()
	Globals.run = null


func _measure(path: String) -> Array[String]:
	_scene = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_scene.add_child(player)
	await get_tree().physics_frame
	var enemies: Array[CharacterBody2D] = []
	for node in _scene.find_children("*", "CharacterBody2D", true, false):
		if node != player and (node.get_script() != null) and "speed" in node and "hurt_box" in node:
			enemies.append(node)
	var peak := {}  # name -> sustained chase speed: the 75th percentile of the per-frame steps (a push is not a speed)
	for e in enemies:
		peak[e] = 0.0
		var steps: Array[float] = []
		if not is_instance_valid(e):
			continue
		player.global_position = e.global_position + Vector2(110, 0)  # inside its tracking distance, in sight
		var last := e.global_position
		for i in 90:  # 1.5 s of real physics
			await get_tree().physics_frame
			if not is_instance_valid(e):
				break
			var step: float = e.global_position.distance_to(last) * Engine.physics_ticks_per_second
			last = e.global_position
			if i > 20:  # skip the first frames (the path request)
				steps.append(step)
		steps.sort()
		if not steps.is_empty():
			peak[e] = steps[int(steps.size() * 0.75)]
	var out: Array[String] = []
	for e in enemies:
		var factor := 2.0 if e.get_script().resource_path.ends_with("enemy_tri_eye.gd") else 1.0
		var allowed := float(e.get("speed")) * factor * TOLERANCE
		out.append(
			(
				"%s|%s|declared=%s|buff=%.2f|time_scale=%.2f|tps=%d|recoveries=%d|peak=%.1f|allowed=%.1f"
				% [
					path.get_file(), e.name, str(e.get("speed")),
					(e.buffs.speed_multiplier() if "buffs" in e and e.buffs != null else 1.0),
					Engine.time_scale, Engine.physics_ticks_per_second,
					(e.unstick.recoveries if "unstick" in e else 0),
					peak[e], allowed
				]
			)
		)
	return out


func test_no_dungeon_enemy_moves_faster_than_its_declared_speed() -> void:
	var too_fast: Array[String] = []
	for path: String in DUNGEONS:
		var lines := await _measure(path)
		for line in lines:
			prints("SPEED", line)
			if float(line.split("peak=")[1].split("|")[0]) > float(line.split("allowed=")[1]):
				too_fast.append(line)
		_scene.free()
		await get_tree().process_frame
	assert_array(too_fast).is_empty()
