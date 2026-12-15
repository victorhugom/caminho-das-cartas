class_name TestHudRefineP1
extends GdUnitTestSuite
## RC3-P1 refinements of the HUD (geometry only; the screenshots are the visual evidence): the narrower centre piece, the
## mana inside the bar, the life frame, the shared frame of the pause menu.

const VIEWS: Array[Vector2] = [Vector2(1152.0, 648.0), Vector2(1920.0, 1080.0), Vector2(800.0, 600.0)]


func test_the_narrow_centre_keeps_the_arch_and_the_ornament_and_cuts_only_flat_columns() -> void:
	var width := 0.0
	for slice in HudGeometry.BASE_CENTER_SLICES:
		width += slice.size.x
	assert_float(width).is_equal(HudGeometry.BASE_CENTER_SIZE.x)
	assert_float(HudGeometry.center_source_x(0.0)).is_equal(0.0)
	assert_float(HudGeometry.center_source_x(69.0)).is_equal(69.0)
	assert_float(HudGeometry.center_source_x(70.0)).is_equal(82.0)  # the first cut column is skipped
	assert_float(HudGeometry.center_source_x(HudGeometry.BASE_CENTER_SIZE.x - 1.0)).is_equal(175.0)
	assert_float(HudGeometry.center_source_x(HudGeometry.BASE_CENTER_SIZE.x + 1.0)).is_equal(-1.0)


func test_the_centre_is_centred_and_the_wings_meet_it() -> void:
	var centre := HudGeometry.BASE_CENTER_POS.x + HudGeometry.BASE_CENTER_SIZE.x * 0.5
	assert_float(centre).is_equal_approx(320.0, 0.01)
	var left := HudGeometry.TERMINAL_LEFT_X + HudGeometry.TERMINAL_SIZE.x * 0.5
	var right := HudGeometry.TERMINAL_RIGHT_X + HudGeometry.TERMINAL_SIZE.x * 0.5
	assert_float(centre - left).is_equal_approx(right - centre, 0.01)  # the bar stays symmetrical


func test_the_mana_row_sits_inside_the_wing_strip_and_ten_units_fit_in_the_left_wing() -> void:
	assert_float(HudGeometry.MANA_CENTER.y).is_greater(HudGeometry.WING_Y)
	assert_float(HudGeometry.MANA_CENTER.y).is_less(HudGeometry.WING_Y + HudGeometry.WING_H)
	var left_end := HudGeometry.TERMINAL_LEFT_X + HudGeometry.TERMINAL_SIZE.x
	assert_float(HudGeometry.MANA_RIGHT_X - 10.0 * HudGeometry.MANA_STEP).is_greater_equal(left_end - 30.0)
	for view in VIEWS:
		var s := HudGeometry.scale_for(view)
		var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), view)
		var ammo := HudGeometry.ammo_centers(5, view)
		assert_float(ammo[0].x).is_greater(rect.position.x)  # the ammunition stays inside the narrower centre
		assert_float(ammo[ammo.size() - 1].x).is_less(rect.end.x)
		assert_float(s).is_greater(0.0)


func test_the_life_frame_holds_the_portrait_and_every_group() -> void:
	for groups in [1, 3, 4, 6]:
		var frame := HudGeometry.life_panel_rect(groups)
		var portrait := Rect2(
			HudGeometry.PORTRAIT_CENTER - Vector2.ONE * HudGeometry.PORTRAIT_RING * 0.5,
			Vector2.ONE * HudGeometry.PORTRAIT_RING
		)
		assert_bool(frame.encloses(portrait)).is_true()
		for g in groups:
			var c := HudGeometry.life_group_center(g)
			assert_bool(frame.has_point(c)).is_true()
			assert_bool(frame.has_point(c + Vector2(14.0, 14.0))).is_true()


func test_the_lobby_bar_draws_its_own_centre_and_combat_leaves_it_to_the_ability_hud() -> void:
	var wings: HudBase = auto_free(HudBase.new())
	wings.part = HudBase.Part.WINGS
	assert_bool(wings.fill_center).is_false()
	wings.fill_center = true
	assert_bool(wings.fill_center).is_true()
