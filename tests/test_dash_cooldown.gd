## M4.1 characterization of the dash timing, measured in real physics frames (not assumed from the exports).
## Before the fix `dash_cooldown_timer` was decremented twice per frame (typed 1.0 s = real 0.5 s).
## The behaviour is PRESERVED;
## M4.1 (approved): ONE decrement and dash_cooldown = 0.5 reproduce the measured rhythm exactly.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node


func before_test() -> void:
	Globals.run = null
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_DECK)
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/dungeons/dungeon_1.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_holder):
		_holder.free()
	Globals.run = null


## Frames (physics) from the dash input until the dash ends, and until another dash is accepted.
func _measure(player: Player) -> Dictionary:
	player.dash()
	var frames := 0
	var ended := -1
	var ready_at := -1
	while frames < 600:
		await get_tree().physics_frame
		frames += 1
		if ended < 0 and not player.is_dashing:
			ended = frames
		if ready_at < 0 and player.dash_cooldown_timer <= 0.0:
			ready_at = frames
			break
	var rate := float(Engine.physics_ticks_per_second)
	return {"dash_end_s": ended / rate, "ready_s": ready_at / rate}


func test_dash_rhythm_is_the_approved_measured_one_after_the_single_decrement_fix() -> void:
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = Vector2(400, 400)
	_holder.add_child(player)
	await get_tree().physics_frame
	var m: Dictionary = await _measure(player)
	prints("MEASURED dash after fix:", m, "declared duration", player.dash_duration, "cooldown", player.dash_cooldown)
	# before the fix (two decrements, dash_cooldown = 1.0): dash ended at 0.3667 s, next dash at 0.8667 s
	assert_float(player.dash_cooldown).is_equal(0.5)
	assert_float(m["dash_end_s"]).is_equal_approx(0.367, 0.02)
	assert_float(m["ready_s"]).is_equal_approx(0.867, 0.02)


func test_the_cooldown_is_decremented_in_one_place_only() -> void:
	var source := (load("res://player/player.gd") as GDScript).source_code
	var count := 0
	for line in source.split(String.chr(10)):
		if line.strip_edges().begins_with("dash_cooldown_timer -="):
			count += 1
	assert_int(count).is_equal(1)
