## M4.1 characterization of the dash timing, measured in real physics frames (not assumed from the exports).
## `dash_cooldown_timer` is decremented in two places of Player._physics_process (twice per frame), so the
## cooldown the designer typed (1.0 s) does not match the real one. The behaviour is PRESERVED here and documented;
## changing it is a movement-rhythm decision (docs/ai-dev-environment/technical-backlog.md, proposal P-DASH).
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


func test_measured_dash_rhythm_is_preserved() -> void:
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = Vector2(400, 400)
	_holder.add_child(player)
	await get_tree().physics_frame
	var m: Dictionary = await _measure(player)
	prints("MEASURED dash:", m, "declared duration", player.dash_duration, "cooldown", player.dash_cooldown)
	# declared: 0.35 s of dash + 1.0 s of cooldown counted after it = 1.35 s. Real: the cooldown runs at double speed.
	assert_float(m["dash_end_s"]).is_equal_approx(player.dash_duration, 0.05)
	assert_float(m["ready_s"]).is_equal_approx(m["dash_end_s"] + player.dash_cooldown / 2.0, 0.05)
