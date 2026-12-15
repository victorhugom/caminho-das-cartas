class_name TestHudRefineP1
extends GdUnitTestSuite
## RC5 geometry of the HUD (the screenshots are the visual evidence): the bar is the ornamental kit placed 1:1, the mana
## sits inside it, the life frame holds the portrait and every group, and the narrow centre stays centred.

const VIEWS: Array[Vector2] = [Vector2(1152.0, 648.0), Vector2(1920.0, 1080.0), Vector2(800.0, 600.0)]


func test_the_bar_is_centred_and_its_arch_crop_matches_the_bar() -> void:
	var bar := Rect2(HudGeometry.BAR_POS, HudGeometry.BAR_SIZE)
	assert_float(bar.get_center().x).is_equal_approx(320.0, 0.01)
	assert_float(bar.end.x).is_less_equal(HudGeometry.DESIGN.x)
	assert_float(bar.end.y).is_less_equal(HudGeometry.DESIGN.y)
	var centre := Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE)
	assert_bool(bar.encloses(centre)).is_true()
	assert_float(centre.get_center().x).is_equal_approx(320.0, 1.0)
	assert_float(centre.position.y).is_equal(bar.position.y)  # the crop keeps the full height: same pixels as the base


func test_the_mana_row_sits_inside_the_bar_and_ten_units_fit_left_of_the_arch() -> void:
	assert_float(HudGeometry.MANA_CENTER.y).is_greater(HudGeometry.BAR_POS.y + 22.0)
	assert_float(HudGeometry.MANA_CENTER.y).is_less(HudGeometry.BAR_POS.y + 34.0)
	for view in VIEWS:
		var s := HudGeometry.scale_for(view)
		var fit := clampf(HudGeometry.BAR_INNER_H * s / float(UiTokens.ORB), 0.4, 1.0)
		var width := 10.0 * float(UiTokens.ORB + UiTokens.ORB_GAP) * fit / s  # design units
		assert_float(HudGeometry.MANA_RIGHT_X - width).is_greater_equal(HudGeometry.BAR_POS.x + 12.0)
	assert_float(HudGeometry.MANA_RIGHT_X).is_less(HudGeometry.BASE_CENTER_POS.x + 8.0)


func test_the_ammunition_stays_inside_the_narrow_centre() -> void:
	for view in VIEWS:
		var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), view)
		var ammo := HudGeometry.ammo_centers(5, view)
		assert_float(ammo[0].x).is_greater(rect.position.x)
		assert_float(ammo[ammo.size() - 1].x).is_less(rect.end.x)
		assert_float(ammo[0].y).is_between(rect.position.y, rect.end.y)


func test_the_life_frame_holds_the_portrait_and_every_group_and_the_keys_sit_below_it() -> void:
	for groups in [1, 3, 4, 6]:
		var frame := HudGeometry.life_panel_rect(groups)
		var portrait := Rect2(
			HudGeometry.PORTRAIT_CENTER - Vector2.ONE * HudGeometry.PORTRAIT_RING * 0.5,
			Vector2.ONE * HudGeometry.PORTRAIT_RING
		)
		assert_bool(frame.encloses(portrait)).is_true()
		for g in groups:
			var c := HudGeometry.life_group_center(g)
			assert_bool(frame.encloses(Rect2(c - Vector2(17.0, 17.0), Vector2(34.0, 34.0)))).is_true()
		assert_float(HudGeometry.keys_pos(groups).y).is_greater(frame.end.y)


func test_the_lobby_bar_draws_its_own_centre_and_combat_leaves_it_to_the_ability_hud() -> void:
	var wings: HudBase = auto_free(HudBase.new())
	wings.part = HudBase.Part.WINGS
	assert_bool(wings.fill_center).is_false()
	wings.fill_center = true
	assert_bool(wings.fill_center).is_true()
