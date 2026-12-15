## Twin-stick touch layout (RC3) as a pure function of viewport and safe area, on the real ratios.
extends GdUnitTestSuite

const VIEWS := {
	"16:9 phone": Vector2(1152, 648),
	"20:9 phone": Vector2(1440, 648),
	"19.5:9 phone": Vector2(1404, 648),
	"16:10 tablet": Vector2(1152, 720),
	"4:3 tablet": Vector2(1152, 864),
	"21:9 wide": Vector2(1512, 648),
}


func test_no_two_buttons_overlap_on_any_ratio() -> void:
	for label: String in VIEWS:
		var rects := TouchLayout.solid_rects(TouchLayout.compute(VIEWS[label]))
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				(
					assert_bool(rects[i].intersects(rects[j]))
					. override_failure_message("%s: button %d overlaps button %d" % [label, i, j])
					. is_false()
				)


func test_every_control_stays_inside_the_safe_area_with_notch_insets() -> void:
	var inset := Vector4(48.0, 0.0, 48.0, 20.0)  # a notch on the left, a rounded corner right, a gesture bar
	for label: String in VIEWS:
		var layout := TouchLayout.compute(VIEWS[label], inset)
		var area: Rect2 = layout["area"]
		for rect in TouchLayout.solid_rects(layout):
			(
				assert_bool(area.encloses(rect))
				. override_failure_message("%s: %s leaves %s" % [label, rect, area])
				. is_true()
			)
		for key in ["move_zone", "aim_zone"]:
			assert_bool(area.encloses(layout[key])).is_true()


func test_left_stick_left_aim_stick_right_and_the_hand_strip_between_them() -> void:
	for label: String in VIEWS:
		var view: Vector2 = VIEWS[label]
		var layout := TouchLayout.compute(view)
		var move: Rect2 = layout["move_zone"]
		var aim: Rect2 = layout["aim_zone"]
		var keep: Rect2 = layout["hand_keepout"]
		assert_bool(move.intersects(aim)).is_false()
		assert_bool(move.intersects(keep)).is_false()
		assert_bool(aim.intersects(keep)).is_false()
		assert_float(move.get_center().x).is_less(view.x * 0.5)
		assert_float(aim.get_center().x).is_greater(view.x * 0.5)
		assert_bool(move.has_point(layout["move_home"])).is_true()
		assert_bool(aim.has_point(layout["aim_home"])).is_true()
		assert_float(move.size.x).is_greater(220.0)
		assert_float(aim.size.x).is_greater(220.0)


func test_buttons_are_near_the_right_thumb_and_never_over_the_hand_or_the_aim_stick() -> void:
	for label: String in VIEWS:
		var layout := TouchLayout.compute(VIEWS[label])
		var keep: Rect2 = layout["hand_keepout"]
		var home: Vector2 = layout["aim_home"]
		for key in ["action", "ultimate", "dodge", "interact"]:
			var rect: Rect2 = layout[key]
			assert_bool(keep.intersects(rect)).is_false()
			assert_bool(rect.get_center().x > VIEWS[label].x * 0.5).is_true()
			# outside the aim stick disc, within thumb reach of it
			var distance := rect.get_center().distance_to(home)
			assert_float(distance).is_greater(TouchLayout.AIM_RADIUS + rect.size.x * 0.5)
			assert_float(distance).is_less(300.0)


func test_buttons_are_big_enough_to_touch() -> void:
	var layout := TouchLayout.compute(Vector2(1152, 648))
	for key in ["action", "ultimate", "dodge", "interact", "inventory"]:
		assert_float((layout[key] as Rect2).size.x).is_greater_equal(56.0)
	assert_float((layout["action"] as Rect2).size.x).is_greater_equal((layout["dodge"] as Rect2).size.x)


func test_insets_convert_physical_pixels_to_viewport_units() -> void:
	var inset := TouchLayout.insets(Rect2i(100, 0, 2200, 1080), Vector2i(2400, 1080), Vector2(1152, 518))
	assert_float(inset.x).is_equal_approx(48.0, 0.01)
	assert_float(inset.z).is_equal_approx(48.0, 0.01)
	assert_float(inset.y).is_equal_approx(0.0, 0.01)
	assert_object(TouchLayout.insets(Rect2i(), Vector2i.ZERO, Vector2(1152, 648))).is_equal(Vector4.ZERO)
