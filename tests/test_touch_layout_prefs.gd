## V02: persistence, validation and application of the player's touch layout. Simulated geometry, no device.
extends GdUnitTestSuite

const TMP := "user://test_touch_layout.cfg"
const VIEWS: Array[Vector2] = [Vector2(1152, 648), Vector2(1440, 648), Vector2(1037, 648), Vector2(1152, 720)]


func after_test() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))


func test_the_default_layout_is_the_factory_one_when_there_are_no_preferences() -> void:
	for view in VIEWS:
		var factory := TouchLayout.compute(view)
		var with_empty := TouchLayout.compute(view, Vector4.ZERO, TouchLayoutPrefs.new())
		for key: String in factory:
			assert_that(with_empty[key]).is_equal(factory[key])
		assert_float(float(factory["move_radius"])).is_equal(TouchLayout.STICK_RADIUS)


func test_a_saved_layout_loads_back_identical() -> void:
	var prefs := TouchLayoutPrefs.new()
	prefs.set_position_of("aim", Vector2(0.2, 0.7))
	prefs.set_scale_of("action", 1.3)
	prefs.opacity = 0.6
	prefs.aim_dead_zone = 0.3
	assert_int(prefs.save(TMP)).is_equal(OK)
	var back := TouchLayoutPrefs.load_from(TMP)
	assert_bool(back.same_as(prefs)).is_true()
	assert_bool(back.is_default()).is_false()


func test_invalid_values_fall_back_without_breaking_the_rest() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("positions", "aim", Vector2(NAN, 0.5))
	cfg.set_value("positions", "dodge", Vector2(9.0, -4.0))  # out of range: clamped into the safe area
	cfg.set_value("positions", "nonsense", Vector2(0.5, 0.5))
	cfg.set_value("scales", "action", "huge")
	cfg.set_value("scales", "ultimate", 99.0)
	cfg.set_value("overlay", "opacity", -3.0)
	cfg.set_value("overlay", "aim_dead_zone", "x")
	cfg.save(TMP)
	var prefs := TouchLayoutPrefs.load_from(TMP)
	assert_bool(prefs.has_position("aim")).is_false()
	assert_bool(prefs.has_position("nonsense")).is_false()
	assert_vector(prefs.positions["dodge"]).is_equal(Vector2(1.0, 0.0))
	assert_float(prefs.scale_of("action")).is_equal(1.0)
	assert_float(prefs.scale_of("ultimate")).is_equal(TouchLayoutPrefs.SCALE_MAX)
	assert_float(prefs.opacity).is_equal(TouchLayoutPrefs.OPACITY_MIN)
	assert_float(prefs.aim_dead_zone).is_equal(TouchAimRouter.AIM_DEAD_ZONE)


func test_a_missing_or_corrupted_file_gives_the_default() -> void:
	assert_bool(TouchLayoutPrefs.load_from("user://does_not_exist.cfg").is_default()).is_true()
	var file := FileAccess.open(TMP, FileAccess.WRITE)
	file.store_string("[[[ not a config")
	file.close()
	assert_bool(TouchLayoutPrefs.load_from(TMP).is_default()).is_true()


func test_positions_are_normalised_to_the_safe_area_and_survive_a_change_of_resolution() -> void:
	var prefs := TouchLayoutPrefs.new()
	prefs.set_position_of("dodge", Vector2(0.25, 0.5))
	for view in VIEWS:
		var inset := Vector4(40.0, 10.0, 40.0, 20.0)  # a notch and a gesture bar
		var layout := TouchLayout.compute(view, inset, prefs)
		var area: Rect2 = layout["area"]
		var centre := (layout["dodge"] as Rect2).get_center()
		assert_float((centre.x - area.position.x) / area.size.x).is_equal_approx(0.25, 0.001)
		assert_float((centre.y - area.position.y) / area.size.y).is_equal_approx(0.5, 0.001)


func test_every_control_stays_inside_the_safe_area_even_with_extreme_preferences() -> void:
	var prefs := TouchLayoutPrefs.new()
	for id in TouchLayoutPrefs.IDS:
		prefs.set_position_of(id, Vector2(1.0, 1.0))
		prefs.set_scale_of(id, TouchLayoutPrefs.SCALE_MAX)
	for view in VIEWS:
		var layout := TouchLayout.compute(view, Vector4(30.0, 8.0, 30.0, 16.0), prefs)
		var area: Rect2 = layout["area"]
		for id in TouchLayoutPrefs.IDS:
			var c := TouchLayout.center_of(layout, id)
			var r := TouchLayout.radius_of(layout, id)
			assert_bool(area.grow(0.01).encloses(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))).is_true()


func test_the_stick_zones_never_overlap_and_contain_their_own_home() -> void:
	var cases := [
		{},
		{"move": Vector2(0.85, 0.7), "aim": Vector2(0.12, 0.7)},  # swapped sides
		{"move": Vector2(0.1, 0.4), "aim": Vector2(0.1, 0.85)},  # both on the left, stacked
		{"move": Vector2(0.9, 0.8), "aim": Vector2(0.7, 0.8)},  # both on the right, side by side
	]
	for entry: Dictionary in cases:
		var prefs := TouchLayoutPrefs.new()
		for id: String in entry:
			prefs.set_position_of(id, entry[id])
		for view in VIEWS:
			var layout := TouchLayout.compute(view, Vector4.ZERO, prefs)
			var move_zone: Rect2 = layout["move_zone"]
			var aim_zone: Rect2 = layout["aim_zone"]
			assert_bool(move_zone.intersection(aim_zone).has_area()).is_false()
			assert_bool(move_zone.grow(1.0).has_point(layout["move_home"])).is_true()
			assert_bool(aim_zone.grow(1.0).has_point(layout["aim_home"])).is_true()


func test_overlaps_are_reported_for_the_editor_warning_and_the_default_has_none() -> void:
	assert_array(TouchLayout.overlaps(TouchLayout.compute(Vector2(1152, 648)))).is_empty()
	var prefs := TouchLayoutPrefs.new()
	prefs.positions["dodge"] = (
		(TouchLayout.compute(Vector2(1152, 648))["action"] as Rect2).get_center() / Vector2(1152, 648)
	)
	var found := TouchLayout.overlaps(TouchLayout.compute(Vector2(1152, 648), Vector4.ZERO, prefs))
	assert_bool(found.any(func(pair: Array) -> bool: return pair.has("dodge") and pair.has("action"))).is_true()
	prefs.reset()
	prefs.set_position_of("move", Vector2(0.5, 0.9))  # under the hand
	found = TouchLayout.overlaps(TouchLayout.compute(Vector2(1152, 648), Vector4.ZERO, prefs))
	assert_bool(found.any(func(pair: Array) -> bool: return pair.has("move") and pair.has("hand"))).is_true()
