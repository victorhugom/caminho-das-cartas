extends Node

var player: Node

var next_scence_path := "res://levels/main.tscn"
var previous_scence_path:= "res://levels/main.tscn"
var loading_screen := preload("res://gui/loadingScreen.tscn")
var camera_zoom : float = 2.0
## The current run (M3): health, mana, cooldowns, cards, draw state, upgrades. Survives scene changes.
var run: RunState
## Playtest builds start with a reserve of cards so the draw and the inventory can be tried without exploring.
## Production builds (release exports) start with an empty reserve: cards come from the dungeons.
var playtest_reserve := OS.is_debug_build()


## The run in progress; a missing or ended one is replaced by a new run (e.g. a dungeon opened directly).
func current_run() -> RunState:
	if run == null or not run.is_active():
		start_new_run()
	return run


func start_new_run() -> void:
	var reserve: Array[StringName] = AbilityTuning.STARTING_RESERVE
	if playtest_reserve:
		reserve = AbilityTuning.PLAYTEST_DECK
	var loadout: Array[StringName] = AbilityTuning.PRODUCTION_LOADOUT
	if playtest_reserve:
		loadout = AbilityTuning.PLAYTEST_LOADOUT
	run = RunState.new_run(loadout, reserve)


func end_run() -> void:
	if run != null:
		run.end()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_full_screen"):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
