extends GdUnitTestSuite

const ROOT := "D:/scratch/omdc-userdata/tests"
var GDUNIT := PackedStringArray(["--headless", "-s", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"])


func _eval(
	cmd: PackedStringArray, user_args: PackedStringArray, root: String, force: String, user_dir: String
) -> String:
	return TestIsolationGuard.evaluate(cmd, user_args, root, force, user_dir)


func test_a_normal_game_session_is_never_restricted() -> void:
	var real := "C:/Users/p/AppData/Roaming/Godot/app_userdata/Game"
	assert_str(_eval(PackedStringArray(["--path", "x"]), PackedStringArray(), "", "", real)).is_empty()


func test_an_automated_run_in_the_isolated_directory_is_allowed() -> void:
	var ok := ROOT + "/Godot/app_userdata/Game"
	assert_str(_eval(GDUNIT, PackedStringArray(), ROOT, "", ok)).is_empty()
	assert_str(_eval(GDUNIT, PackedStringArray(), ROOT.replace("/", "\\"), "", ok.to_upper())).is_empty()


func test_an_automated_run_without_isolation_is_refused() -> void:
	var real := "C:/Users/p/AppData/Roaming/Godot/app_userdata/Game"
	assert_str(_eval(GDUNIT, PackedStringArray(), "", "", real)).contains("not set")
	assert_str(_eval(PackedStringArray(), PackedStringArray(["--scenario=a.json"]), "", "", real)).contains("not set")
	assert_str(_eval(PackedStringArray(), PackedStringArray(), "", "1", real)).contains("not set")


func test_an_automated_run_pointing_at_the_real_profile_is_refused() -> void:
	var real := "C:/Users/p/AppData/Roaming/Godot/app_userdata/Game"
	assert_str(_eval(GDUNIT, PackedStringArray(), ROOT, "", real)).contains("outside the isolated directory")


func test_this_very_run_is_isolated() -> void:
	# the proof that the tooling isolates the suite it is running: user:// is the scratch directory
	assert_str(TestIsolationGuard.check()).is_empty()
	assert_str(OS.get_environment(TestIsolationGuard.ENV_ROOT)).is_not_empty()
