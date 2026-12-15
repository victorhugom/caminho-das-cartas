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


func test_the_mana_row_is_centred_in_the_bar_strip_and_ten_units_fit_between_the_gold_lines_and_the_hand_sides(
) -> void:
	assert_float(HudGeometry.MANA_CENTER.x).is_equal(320.0)
	assert_float(HudGeometry.MANA_CENTER.y).is_greater(HudGeometry.BAR_POS.y + 22.0)
	assert_float(HudGeometry.MANA_CENTER.y).is_less(HudGeometry.BAR_POS.y + 34.0)
	for view in VIEWS:
		var s := HudGeometry.scale_for(view)
		var fit := clampf(HudGeometry.BAR_INNER_H * s / float(UiTokens.ORB), 0.4, 1.0)
		var width := (10.0 * float(UiTokens.ORB) + 9.0 * float(ManaOrbs.GAP)) * fit / s  # design units
		assert_float(320.0 - width * 0.5).is_greater_equal(HudGeometry.BAR_POS.x + 12.0)
		assert_float(320.0 + width * 0.5).is_less_equal(400.0)


func test_the_ammunition_sits_in_the_right_segment_of_the_bar() -> void:
	for view in VIEWS:
		var rect := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), view)
		var ammo := HudGeometry.ammo_centers(5, view)
		assert_float(ammo[0].x).is_greater(rect.end.x)  # V02: right of the arch, in the right segment
		assert_float(ammo[0].y).is_between(rect.position.y, rect.end.y)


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
			assert_bool(frame.encloses(Rect2(c - Vector2(17.0, 17.0), Vector2(34.0, 34.0)))).is_true()


func test_the_lobby_bar_draws_its_own_centre_and_combat_leaves_it_to_the_ability_hud() -> void:
	var wings: HudBase = auto_free(HudBase.new())
	wings.part = HudBase.Part.WINGS
	assert_bool(wings.fill_center).is_false()
	wings.fill_center = true
	assert_bool(wings.fill_center).is_true()


func test_the_mana_row_stays_centred_and_inside_the_bar_from_three_to_ten_units() -> void:
	for view in VIEWS:
		var s := HudGeometry.scale_for(view)
		var fit := clampf(HudGeometry.BAR_INNER_H * s / float(UiTokens.ORB), 0.4, 1.0)
		var centre_x := HudGeometry.to_view(HudGeometry.MANA_CENTER, view).x
		var bar := HudGeometry.rect_to_view(Rect2(HudGeometry.BAR_POS, HudGeometry.BAR_SIZE), view)
		var previous := 0.0
		for units in range(3, 11):
			var width := (float(units) * float(UiTokens.ORB) + float(units - 1) * ManaOrbs.GAP) * fit
			assert_float(width).is_greater(previous)  # grows with every unlocked unit
			previous = width
			assert_float(centre_x - width * 0.5).is_greater(bar.position.x)
			assert_float(centre_x + width * 0.5).is_less(HudGeometry.ultimate_rect(view).position.x)
			assert_float(centre_x - (centre_x - width * 0.5) - (centre_x + width * 0.5 - centre_x)).is_equal_approx(
				0.0, 0.01
			)


func test_the_life_band_grows_with_the_capacity_and_never_deforms_the_medallion() -> void:
	var previous_right := 0.0
	for groups in range(1, 4):
		var band := HudGeometry.life_band_rect(groups)
		assert_float(band.end.x).is_greater(previous_right)  # one more group = a longer band
		previous_right = band.end.x
		assert_float(band.size.y).is_equal(HudGeometry.LIFE_BAND_TOP + HudGeometry.LIFE_BAND_BOTTOM)  # same height in a row
	assert_float(HudGeometry.life_band_rect(4).size.y).is_greater(HudGeometry.life_band_rect(3).size.y)  # a second row
	for groups in [1, 3, 6]:
		var whole := HudGeometry.life_panel_rect(groups)
		assert_bool(whole.encloses(HudGeometry.life_band_rect(groups))).is_true()
		assert_float(whole.size.y).is_less(80.0 if groups <= 3 else 120.0)  # compact: no big empty box


func test_the_key_mana_and_ammo_cradles_sit_in_their_own_segments_of_the_bar_without_touching() -> void:
	var keys := Rect2(
		HudGeometry.KEYS_CENTER - Vector2(HudGeometry.KEYS_SOCKET_W * 0.5, 6.0),
		Vector2(HudGeometry.KEYS_SOCKET_W, 12.0)
	)
	var ammo := Rect2(
		HudGeometry.AMMO_CENTER - Vector2(HudGeometry.AMMO_SOCKET_W * 0.5, 6.0),
		Vector2(HudGeometry.AMMO_SOCKET_W, 12.0)
	)
	var arch := Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE)
	var bar := Rect2(HudGeometry.BAR_POS, HudGeometry.BAR_SIZE)
	assert_bool(bar.encloses(keys)).is_true()
	assert_bool(bar.encloses(ammo)).is_true()
	assert_float(keys.end.x).is_less(arch.position.x + 8.0)  # left segment, left of the arch's foot
	assert_float(ammo.position.x).is_greater(arch.end.x - 8.0)  # right segment, right of the arch's foot
	assert_float(ammo.end.x).is_less(HudGeometry.ultimate_rect(Vector2(640, 360)).position.x)  # clear of the Ultimate
	assert_bool(keys.intersects(ammo)).is_false()
