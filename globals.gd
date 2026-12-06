extends Node

var player: Node

var next_scence_path := "res://levels/main.tscn"
var previous_scence_path:= "res://levels/main.tscn"
var loading_screen := preload("res://gui/loadingScreen.tscn")
var camera_zoom : float = 2.0
## The current run (M3): health, mana, cooldowns, cards, draw state, upgrades. Survives scene changes.
var run: RunState
## The PERMANENT profile (M4.1): collection, single-use cards found/consumed, claimed one-time spots. Completely
## separate from `run`: starting or ending a run never touches it. Loaded on first use (see `current_profile`).
var profile: PlayerProfile
var profile_store := ProfileStore.new()
## Playtest builds start with a reserve of cards so the draw and the inventory can be tried without exploring.
## Production builds (release exports) start with an empty reserve: cards come from the dungeons.
var playtest_reserve := OS.is_debug_build()


## The run in progress; a missing or ended one is replaced by a new run (e.g. a dungeon opened directly).
func current_run() -> RunState:
	if run == null or not run.is_active():
		start_new_run()
	return run


func start_new_run() -> void:
	if run != null and run.is_active():
		RunTelemetry.finish("new_run_started", run.mana)  # a run left without dying (e.g. after a win): its record
	var reserve: Array[StringName] = AbilityTuning.STARTING_RESERVE
	if playtest_reserve:
		reserve = AbilityTuning.PLAYTEST_DECK
	var loadout: Array[StringName] = AbilityTuning.PRODUCTION_LOADOUT
	if playtest_reserve:
		loadout = AbilityTuning.PLAYTEST_LOADOUT
	run = RunState.new_run(loadout, reserve)
	RunTelemetry.begin(run)


## The permanent profile, loaded from disk on first use. Legacy files are copied once to `user://legacy_backup/`
## (never read, never migrated, never deleted).
func current_profile() -> PlayerProfile:
	if profile == null:
		profile_store.backup_legacy()
		profile = profile_store.load_profile()
		if profile_store.last_message != "":
			push_warning("Profile: %s" % profile_store.last_message)
	return profile


## Writes the profile after a change. Returns OK or an Error code (the game keeps going on failure).
func save_profile() -> Error:
	return profile_store.save(current_profile())


func end_run(cause := "ended") -> void:
	if run != null:
		if run.is_active():
			RunTelemetry.finish(cause, run.mana)
		run.end()

func _ready() -> void:
	# M4.1: the legacy save files are copied ONCE to user://legacy_backup/ at startup (never read, migrated or deleted)
	profile_store.backup_legacy()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_full_screen"):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
