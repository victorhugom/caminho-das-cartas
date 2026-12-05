extends Node

var player: Node

var next_scence_path := "res://levels/main.tscn"
var previous_scence_path:= "res://levels/main.tscn"
var loading_screen := preload("res://gui/loadingScreen.tscn")
var camera_zoom : float = 2.0
## Cards of the current run (M3.3). The lobby starts a new run; scenes of the same run share it.
var run_cards: RunCardState


func current_run_cards() -> RunCardState:
	if run_cards == null:
		run_cards = RunCardState.new_run()
	return run_cards


func start_new_run() -> void:
	run_cards = RunCardState.new_run()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_full_screen"):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
