## Non-invasive smoke tests: every script, scene and resource of the game must load,
## autoloads must resolve and the input actions the game relies on must exist.
## Nothing here instantiates scenes or mutates files.
extends GdUnitTestSuite

const FileScan := preload("res://tests/support/file_scan.gd")

const REQUIRED_INPUT_ACTIONS: PackedStringArray = [
	"ui_left",
	"ui_right",
	"ui_up",
	"ui_down",
	"ui_interact",
	"ui_attack",
	"ui_block",
	"ui_dash",
	"ui_draw_cards",
	"ui_special_attack",
	"ui_pause",
	"ui_next_message",
	"ui_cancel_message",
	"ui_full_screen",
]

## Pre-existing defects, documented instead of hidden. Remove an entry when it is fixed;
## test_known_broken_allowlist_has_no_stale_paths() fails if an entry points to a missing file.
const KNOWN_BROKEN_SCENES := {
	"res://props/chair.tscn": "built-in script declares class_name (not allowed); unreferenced restaurant prototype",
}


func test_known_broken_allowlist_has_no_stale_paths() -> void:
	# Keeps the allowlist honest: a deleted/renamed scene must leave the list.
	# (Loading a broken scene would only log an engine error, so existence is what we check.)
	for path in KNOWN_BROKEN_SCENES:
		(
			assert_bool(FileAccess.file_exists(path))
			. override_failure_message("%s no longer exists: remove it from KNOWN_BROKEN_SCENES" % path)
			. is_true()
		)


func test_all_game_scripts_load() -> void:
	var failures := PackedStringArray()
	var scripts := FileScan.list_files("res://", [".gd"])
	assert_int(scripts.size()).is_greater(0)
	for path in scripts:
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			failures.append(path)
	assert_array(failures).override_failure_message("Scripts that failed to load/compile: %s" % [failures]).is_empty()


func test_all_game_scenes_load() -> void:
	var failures := PackedStringArray()
	var scenes := FileScan.list_files("res://", [".tscn"])
	assert_int(scenes.size()).is_greater(0)
	for path in scenes:
		if KNOWN_BROKEN_SCENES.has(path):
			continue
		var scene := load(path) as PackedScene
		if scene == null or not scene.can_instantiate():
			failures.append(path)
	assert_array(failures).override_failure_message("Scenes that failed to load: %s" % [failures]).is_empty()


func test_all_game_resources_load() -> void:
	var failures := PackedStringArray()
	for path in FileScan.list_files("res://", [".tres"]):
		if load(path) == null:
			failures.append(path)
	assert_array(failures).override_failure_message("Resources that failed to load: %s" % [failures]).is_empty()


func test_all_shaders_load() -> void:
	var failures := PackedStringArray()
	for path in FileScan.list_files("res://", [".gdshader"]):
		if load(path) as Shader == null:
			failures.append(path)
	assert_array(failures).override_failure_message("Shaders that failed to load: %s" % [failures]).is_empty()


func test_autoloads_resolve() -> void:
	var failures := PackedStringArray()
	var count := 0
	for prop in ProjectSettings.get_property_list():
		var setting_name := str(prop["name"])
		if not setting_name.begins_with("autoload/"):
			continue
		count += 1
		var value := str(ProjectSettings.get_setting(setting_name)).trim_prefix("*")
		if not ResourceLoader.exists(value):
			failures.append("%s -> %s" % [setting_name, value])
	assert_int(count).is_greater(0)
	(
		assert_array(failures)
		. override_failure_message("Autoloads pointing to missing resources: %s" % [failures])
		. is_empty()
	)


func test_main_scene_exists() -> void:
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	(
		assert_bool(ResourceLoader.exists(main_scene))
		. override_failure_message("main_scene missing: %s" % main_scene)
		. is_true()
	)


func test_required_input_actions_exist() -> void:
	var missing := PackedStringArray()
	for action in REQUIRED_INPUT_ACTIONS:
		if not InputMap.has_action(action):
			missing.append(action)
	(
		assert_array(missing)
		. override_failure_message("Input actions missing from the Input Map: %s" % [missing])
		. is_empty()
	)
