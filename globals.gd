extends Node

## The Player of the scene in progress. A scene change frees the old Player, and a stale reference would raise
## "Trying to cast a freed object" at every `Globals.player as X` (every lobby -> region transition): it reads as null then.
var player: Node:
	get:
		return _player if is_instance_valid(_player) else null
	set(value):
		_player = value
var _player: Node

var next_scence_path := "res://levels/main.tscn"
var previous_scence_path:= "res://levels/main.tscn"
var loading_screen := preload("res://gui/loadingScreen.tscn")
var camera_zoom : float = 2.0
## The current run (M3): health, mana, cooldowns, cards, draw state, upgrades. Survives scene changes.
var run: RunState
## The PERMANENT profile (M4.1): collection, single-use cards found/consumed, claimed one-time spots. Completely
## separate from `run`: starting or ending a run never touches it. Loaded on first use (see `current_profile`).
var profile: PlayerProfile
## Which profile file this game uses (M4.3b). Default: the player's own `user://profile.json`. A named slot
## (environment variable OMDC_PROFILE=<name> or the user argument `-- --profile=<name>`) uses its own folder
## `user://profiles/<name>/`, so a playtest on a fresh profile never reads, overwrites or loses the real one nor
## its backups. Only [A-Za-z0-9_-] names are accepted; anything else falls back to the default profile.
var profile_slot := _profile_slot_from_environment()
var profile_store := ProfileStore.new(profile_path_for(profile_slot))
## How a run starts (M4.3). DEV_DECK = the playtest deck (every ability at hand to try the draw and the inventory, it
## ignores the profile); REAL_COLLECTION = the player's permanent collection (the campaign). Save V0.5: EVERY build
## defaults to REAL_COLLECTION. The dev deck used to be the default of debug builds, and the Android playtest APK is a
## debug export, so a "Novo jogo" started with every card unlocked (root cause, tests/test_save_v05_root_cause.gd).
## DEV_DECK is now an explicit opt-in: environment variable OMDC_START_MODE=dev, the user argument `-- --dev-deck`, or
## the toggle button of the journey-preparation screen (debug builds).
enum StartMode { DEV_DECK, REAL_COLLECTION }

## true = DEV_DECK. Kept under this name because the tests and the scenarios set it; `start_mode` is the readable view.
var playtest_reserve := _dev_deck_default()
var start_mode: StartMode:
	get:
		return StartMode.DEV_DECK if playtest_reserve else StartMode.REAL_COLLECTION
	set(value):
		playtest_reserve = value == StartMode.DEV_DECK


## The run in progress; a missing or ended one is replaced by a new run (e.g. a dungeon opened directly).
func current_run() -> RunState:
	if run == null or not run.is_active():
		start_new_run()
	return run


func start_new_run() -> void:
	if run != null and run.is_active():
		RunTelemetry.finish("new_run_started", run.mana)  # a run left without dying (e.g. after a win): its record
	var build := starting_build()
	run = RunState.new_run(build["hand"], build["reserve"])
	run.init_stats(PlayerStats.derive(current_profile()))
	restore_keys(run, current_profile())
	RunTelemetry.begin(run, run_context() if RunTelemetry.enabled else {})


## RC11: puts the keys the profile has acquired into the run's inventory (what the HUD counts and the doors check), once
## each by id. Done BEFORE any door or HUD reads the run. Calling it again changes nothing.
static func restore_keys(for_run: RunState, from_profile: PlayerProfile) -> void:
	for id in from_profile.keys:
		_add_key_once(for_run, id)


## The run holds the key `id` exactly once (the profile is the source of truth; the run's inventory is derived).
func ensure_key_in_run(id: String) -> void:
	if id != "":
		_add_key_once(current_run(), id)


static func _add_key_once(for_run: RunState, id: String) -> void:
	for item in for_run.items:
		if item.item_type == Enums.ITEM_TYPE.Key_Gold and item.item_id == id:
			return
	var key := InventoryItem.new()
	key.display_name = "Chave Dourada"
	key.description = "Chave Dourada"
	key.item_type = Enums.ITEM_TYPE.Key_Gold
	key.item_id = id
	for_run.items.append(key)


## The hand and the reserve a run starts with in the current start mode: the playtest deck, or the profile's
## journey (saved selection, or the collection up to 12 cards with its first 3 in hand).
func starting_build() -> Dictionary:
	if playtest_reserve:
		return {"hand": AbilityTuning.PLAYTEST_LOADOUT, "reserve": AbilityTuning.playtest_deck()}
	var plan := current_profile().journey_plan()
	var hand := _ids(plan["hand"])
	var reserve: Array[StringName] = []
	for id in _ids(plan["deck"]):
		if not hand.has(id):
			reserve.append(id)
	# single-use cards found and not used yet travel with the player between runs (they take priority over the room)
	for id in current_profile().found:
		var card := StringName(id)
		if UpgradeCatalog.has(card) and not reserve.has(card) and not hand.has(card):
			while hand.size() + reserve.size() >= PlayerProfile.JOURNEY_CAPACITY and not reserve.is_empty():
				reserve.pop_back()
			reserve.append(card)
	return {"hand": hand, "reserve": reserve}


## Switches the start mode (debug toggle of the preparation screen) and rebuilds the not yet started run's cards.
func switch_start_mode(mode: StartMode) -> void:
	start_mode = mode
	if run != null and run.is_active() and not run.build_confirmed:
		var build := starting_build()
		run.cards.reset_build(build["hand"], build["reserve"])
		RunTelemetry.set_context(run_context())


## What a run started with, for the dev telemetry: which deck mode and whether the profile had progression.
func run_context() -> Dictionary:
	var current := current_profile()
	return {
		"start_mode": "dev_deck" if playtest_reserve else "real_collection",
		"profile_state": "with_progression" if current.has_progression() else "new",
		"collection_at_start": current.collection_ids().size(),
		"profile_slot": profile_slot if profile_slot != "" else "default",
	}


static func _ids(raw: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in raw:
		out.append(StringName(str(id)))
	return out


static func profile_path_for(slot: String) -> String:
	if slot == "":
		return ProfileStore.DEFAULT_PATH
	return "user://profiles/%s/profile.json" % slot


static func _profile_slot_from_environment() -> String:
	var chosen := OS.get_environment("OMDC_PROFILE")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):
			chosen = arg.substr("--profile=".length())
	if chosen == "" or not RegEx.create_from_string("^[A-Za-z0-9_-]{1,40}$").search(chosen):
		return ""
	return chosen


static func _dev_deck_default() -> bool:
	var chosen := OS.get_environment("OMDC_START_MODE").to_lower()
	var args := OS.get_cmdline_user_args()
	if chosen == "real" or args.has("--real-collection"):
		return false
	if chosen == "dev" or args.has("--dev-deck"):
		return true
	return false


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


## Starts a NEW CAMPAIGN in memory (the file side is `ProfileStore.reset_progress`): drops the run in progress and the
## loaded profile reference, and returns the start mode to its boot default (a dev-deck toggle from an earlier session
## must not leak into the new campaign). Personal settings (audio, controls, graphics) live in their own files and
## are not touched.
func reset_campaign_state(fresh_profile: PlayerProfile) -> void:
	end_run("new_campaign")
	run = null
	profile = fresh_profile
	playtest_reserve = _dev_deck_default()


func end_run(cause := "ended") -> void:
	if run != null:
		if run.is_active():
			RunTelemetry.finish(cause, run.mana)
		run.end()


func _init() -> void:
	TestIsolationGuard.enforce()  # automated runs never touch the player's real user:// data


func _ready() -> void:
	# M4.1: the legacy save files are copied ONCE to user://legacy_backup/ at startup (never read, migrated or deleted)
	profile_store.backup_legacy()
	if OS.is_debug_build():  # proof, in the log, of which profile this run uses (tools/playtest.ps1)
		print("[profile] slot='%s' file=%s" % [profile_slot, ProjectSettings.globalize_path(profile_store.path)])


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_full_screen"):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
