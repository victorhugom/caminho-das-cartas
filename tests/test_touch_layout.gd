## Android playtest V0.1, stage C: the touch HUD layout as a pure function of viewport and safe area (real ratios).
extends GdUnitTestSuite

const VIEWS := {
	"16:9 phone": Vector2(1152, 648),
	"20:9 phone": Vector2(1440, 648),
	"19.5:9 phone": Vector2(1404, 648),
	"16:10 tablet": Vector2(1152, 720),
	"4:3 tablet": Vector2(1152, 864),
	"21:9 wide": Vector2(1512, 648),
}


func test_no_two_controls_overlap_on_any_ratio() -> void:
	for label: String in VIEWS:
		var rects := TouchLayout.solid_rects(TouchLayout.compute(VIEWS[label]))
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				(
					assert_bool(rects[i].intersects(rects[j]))
					. override_failure_message(
						"%s: control %d overlaps control %d (%s / %s)" % [label, i, j, rects[i], rects[j]]
					)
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


func test_the_cards_are_bottom_right_and_the_stick_zone_is_bottom_left_and_free_of_buttons() -> void:
	for label: String in VIEWS:
		var view: Vector2 = VIEWS[label]
		var layout := TouchLayout.compute(view)
		var zone: Rect2 = layout["stick_zone"]
		for rect in TouchLayout.solid_rects(layout):
			(
				assert_bool(zone.intersects(rect))
				. override_failure_message("%s: stick zone covers %s" % [label, rect])
				. is_false()
			)
		for card: Rect2 in layout["cards"]:
			assert_float(card.get_center().x).is_greater(view.x * 0.5)
			assert_float(card.get_center().y).is_greater(view.y * 0.5)
		assert_float(zone.size.x).is_greater(220.0)
		assert_bool(zone.has_point(layout["stick_home"])).is_true()


func test_cards_are_big_enough_to_touch() -> void:
	var card := TouchLayout.compute(Vector2(1152, 648))["cards"][0] as Rect2
	# on a 1080-px-tall phone one unit is 1.67 px: a card must be at least ~9 mm (>= 100 units wide at 400 dpi is generous)
	assert_float(card.size.x).is_greater_equal(100.0)
	assert_float(card.size.y).is_greater_equal(150.0)


func test_insets_convert_physical_safe_area_to_viewport_units() -> void:
	# 2400x1080 screen, view 1440x648 (scale 0.6): 120 px notch left, 60 px bar right, 30 px gesture bar bottom
	var safe := Rect2i(120, 0, 2400 - 120 - 60, 1080 - 30)
	var inset := TouchLayout.insets(safe, Vector2i(2400, 1080), Vector2(1440, 648))
	assert_float(inset.x).is_equal_approx(72.0, 0.01)
	assert_float(inset.z).is_equal_approx(36.0, 0.01)
	assert_float(inset.w).is_equal_approx(18.0, 0.01)
	assert_vector(Vector2(inset.y, 0)).is_equal(Vector2.ZERO)


func test_no_safe_area_information_means_no_insets() -> void:
	assert_object(TouchLayout.insets(Rect2i(), Vector2i.ZERO, Vector2(1152, 648))).is_equal(Vector4.ZERO)
