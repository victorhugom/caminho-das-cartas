extends GdUnitTestSuite
## PERF-01: the graphics profile is a stored preference; DESEMPENHO renders at the design resolution and drops shadows.

const TMP := "user://perf_test.cfg"


func after_test() -> void:
	DirAccess.remove_absolute(TMP)
	PerfProfile.quality = PerfProfile.default_quality()
	PerfProfile.apply(get_tree())


func test_the_choice_round_trips_through_its_own_file() -> void:
	PerfProfile.quality = PerfProfile.Quality.PERFORMANCE
	PerfProfile.show_fps = true
	assert_int(PerfProfile.save_settings(TMP)).is_equal(OK)
	PerfProfile.quality = PerfProfile.Quality.HIGH
	PerfProfile.show_fps = false
	PerfProfile.load_settings(TMP)
	assert_int(PerfProfile.quality).is_equal(PerfProfile.Quality.PERFORMANCE)
	assert_bool(PerfProfile.show_fps).is_true()


func test_a_missing_file_gives_the_platform_default() -> void:
	PerfProfile.load_settings("user://does_not_exist.cfg")
	assert_int(PerfProfile.quality).is_equal(PerfProfile.default_quality())
	assert_bool(PerfProfile.show_fps).is_false()


func test_performance_switches_the_stretch_mode_and_high_restores_it() -> void:
	PerfProfile.quality = PerfProfile.Quality.PERFORMANCE
	PerfProfile.apply(get_tree())
	assert_int(get_tree().root.content_scale_mode).is_equal(Window.CONTENT_SCALE_MODE_VIEWPORT)
	PerfProfile.quality = PerfProfile.Quality.HIGH
	PerfProfile.apply(get_tree())
	assert_int(get_tree().root.content_scale_mode).is_equal(Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)


func test_performance_turns_shadows_off_but_high_leaves_lights_alone() -> void:
	var light := auto_free(PointLight2D.new()) as PointLight2D
	light.shadow_enabled = true
	PerfProfile.quality = PerfProfile.Quality.HIGH
	PerfProfile.tune_node(light)
	assert_bool(light.shadow_enabled).is_true()
	PerfProfile.quality = PerfProfile.Quality.PERFORMANCE
	PerfProfile.tune_node(light)
	assert_bool(light.shadow_enabled).is_false()
