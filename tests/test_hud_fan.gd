## HUD em leque V01: pure geometry (mana 3..10, life groups, hand poses, ammunition row), the life triangles bound to a
## real Health, the hover rule of the fan (visible rest area, stable, keeps a raised card) and the single ammo row.
extends GdUnitTestSuite

const VIEW := Vector2(1152.0, 648.0)


func test_design_maps_to_the_viewport_bottom_centre() -> void:
	assert_float(HudGeometry.scale_for(VIEW)).is_equal_approx(1.8, 0.0001)
	var centre := HudGeometry.to_view(Vector2(320.0, 360.0), VIEW)
	assert_vector(centre).is_equal_approx(Vector2(576.0, 648.0), Vector2(0.01, 0.01))
	# a wider viewport keeps the centre on the middle and the scale on the height
	var wide := Vector2(1600.0, 648.0)
	assert_float(HudGeometry.to_view(Vector2(320.0, 336.0), wide).x).is_equal_approx(800.0, 0.01)
	assert_float(HudGeometry.scale_for(wide)).is_equal_approx(1.8, 0.0001)


func test_mana_row_has_exactly_the_unlocked_units_centred_for_3_to_10() -> void:
	for capacity in range(3, 11):
		var xs: Array[float] = []
		for i in capacity:
			xs.append(HudGeometry.row_x(i, capacity, 320.0, 15.0))
		assert_int(xs.size()).is_equal(capacity)
		assert_float((xs[0] + xs[-1]) * 0.5).is_equal_approx(320.0, 0.0001)  # the row is centred
		for i in range(1, capacity):
			assert_float(xs[i] - xs[i - 1]).is_equal_approx(15.0, 0.0001)  # even steps, no jumps


func test_life_groups_are_triangles_of_three_with_an_incomplete_last_group() -> void:
	var cases := {0: [], 1: [1], 2: [2], 3: [3], 4: [3, 1], 5: [3, 2], 9: [3, 3, 3], 12: [3, 3, 3, 3]}
	for max_life: int in cases:
		var expected: Array = cases[max_life]
		assert_int(HudGeometry.life_groups(max_life)).is_equal(expected.size())
		for g in expected.size():
			assert_int(HudGeometry.life_units_in_group(max_life, g)).is_equal(expected[g])
	# fill order: a group of 3 lights top, bottom-left, bottom-right
	assert_int(HudGeometry.life_lit_in_group(7, 9, 0)).is_equal(3)
	assert_int(HudGeometry.life_lit_in_group(7, 9, 1)).is_equal(3)
	assert_int(HudGeometry.life_lit_in_group(7, 9, 2)).is_equal(1)
	assert_int(HudGeometry.life_lit_in_group(-3, 9, 0)).is_equal(0)  # overkill never goes below zero
	assert_int(HudGeometry.life_lit_in_group(99, 9, 2)).is_equal(3)  # nor above the maximum


func test_life_rows_wrap_downwards_from_the_top_left_corner() -> void:
	var first := HudGeometry.life_group_center(0)
	assert_vector(HudGeometry.life_group_center(2)).is_equal_approx(first + Vector2(60.0, 0.0), Vector2(0.01, 0.01))
	assert_float(HudGeometry.life_group_center(3).x).is_equal_approx(first.x, 0.01)  # the 4th group wraps down, not right
	assert_float(HudGeometry.life_group_center(3).y).is_greater(first.y)


func test_v02_layout_portrait_life_top_left_mana_centred_ammo_right_segment() -> void:
	for view in [Vector2(1152.0, 648.0), Vector2(1920.0, 1080.0), Vector2(1280.0, 720.0), Vector2(800.0, 600.0)]:
		var s := HudGeometry.scale_for(view)
		var portrait := HudGeometry.to_view_tl(HudGeometry.PORTRAIT_CENTER, view)
		var life := HudGeometry.to_view_tl(HudGeometry.life_group_center(0), view)
		assert_float(portrait.x).is_less(view.x * 0.15)
		assert_float(portrait.y).is_less(view.y * 0.15)  # top-left corner
		assert_float(life.x).is_greater(portrait.x)  # life beside the portrait, never over it
		assert_float(life.y).is_equal_approx(portrait.y, 1.0)
		# V02 mana: centred under the three cards, ten units still inside the bar and clear of the Ultimate
		var mana_centre := HudGeometry.to_view(HudGeometry.MANA_CENTER, view)
		assert_float(mana_centre.x).is_equal_approx(view.x * 0.5, 0.5)
		assert_float(mana_centre.y).is_greater(HudGeometry.hand_pose_view(1, HudGeometry.Pose.REST, view)["center"].y)
		# V02 ammunition: the right segment of the bar, between the arch's foot and the Ultimate
		var ammo := HudGeometry.ammo_centers(6, view)
		var arch := HudGeometry.rect_to_view(Rect2(HudGeometry.BASE_CENTER_POS, HudGeometry.BASE_CENTER_SIZE), view)
		assert_float(ammo[0].x).is_greater(arch.end.x)
		assert_float(ammo[5].x + HudGeometry.AMMO_DOT * s * 0.5).is_less(HudGeometry.ultimate_rect(view).position.x)
		assert_float(ammo[2].y).is_equal_approx(mana_centre.y + s, 0.01)  # the mana sits one design unit higher
		# ultimate stays on the right
		assert_float(HudGeometry.ultimate_rect(view).position.x).is_greater(view.x * 0.5)


func test_hand_poses_raise_and_straighten() -> void:
	for slot in 3:
		var rest := HudGeometry.hand_pose(slot, HudGeometry.Pose.REST)
		var hover := HudGeometry.hand_pose(slot, HudGeometry.Pose.HOVER)
		var picked := HudGeometry.hand_pose(slot, HudGeometry.Pose.SELECTED)
		assert_float((hover["center"] as Vector2).y).is_less((rest["center"] as Vector2).y)
		assert_float((picked["center"] as Vector2).y).is_less((hover["center"] as Vector2).y)  # selected > hover
		assert_float(float(hover["rot"])).is_equal(0.0)
		assert_float(float(picked["rot"])).is_equal(0.0)
	assert_float(float(HudGeometry.hand_pose(1, HudGeometry.Pose.REST)["rot"])).is_equal(0.0)
	assert_float(float(HudGeometry.hand_pose(0, HudGeometry.Pose.REST)["rot"])).is_less(0.0)
	assert_float(float(HudGeometry.hand_pose(2, HudGeometry.Pose.REST)["rot"])).is_greater(0.0)


func test_ammo_row_is_centred_and_shrinks_instead_of_dropping_dots() -> void:
	for count in [2, 3, 6, 12, 30]:
		var dots := HudGeometry.ammo_centers(count, VIEW)
		assert_int(dots.size()).is_equal(count)
		assert_float((dots[0].x + dots[-1].x) * 0.5).is_equal_approx(HudGeometry.to_view(HudGeometry.AMMO_CENTER, VIEW).x, 0.01)  # V02: centred in the right segment
		assert_float(dots[-1].x - dots[0].x).is_less_equal(HudGeometry.AMMO_MAX_WIDTH * HudGeometry.scale_for(VIEW))
	var three := HudGeometry.ammo_centers(3, VIEW)
	assert_float(three[1].x - three[0].x).is_equal_approx(21.6, 0.01)


func test_ammo_row_follows_the_charges_and_hides_without_them() -> void:
	var row: AmmoRow = auto_free(AmmoRow.new())
	add_child(row)
	row.set_state(0, 0)  # no selection
	assert_bool(row.visible).is_false()
	row.set_state(1, 1)  # a card without per-activation charges (the infinite basic shot)
	assert_bool(row.visible).is_false()
	row.set_state(4, 3)
	assert_bool(row.visible).is_true()
	assert_int(row.total).is_equal(4)
	assert_int(row.left).is_equal(3)
	row.set_state(4, 0)  # exhausted: all dark, still shown
	assert_bool(row.visible).is_true()
	assert_int(row.left).is_equal(0)
	row.set_state(4, 9)  # never more lit than granted
	assert_int(row.left).is_equal(4)


# ---- the life triangles on a real Health -----------------------------------------------------------------------------


func _bar(max_hp: int) -> LifeTriangles:
	var health: Health = auto_free(Health.new())
	health.max_health = max_hp
	add_child(health)
	var bar: LifeTriangles = auto_free(LifeTriangles.new())
	add_child(bar)
	bar.health = health
	return bar


func test_life_triangles_track_damage_heal_and_overkill() -> void:
	var bar := _bar(9)
	assert_int(bar.get_child_count()).is_equal(3)  # one group per 3 HP: the HealthBar contract
	assert_array(bar.lit_units()).is_equal([3, 3, 3])
	bar.update_hearts(7)
	assert_array(bar.lit_units()).is_equal([3, 3, 1])
	bar.update_hearts(0)
	assert_array(bar.lit_units()).is_equal([0, 0, 0])
	bar.update_hearts(-5)
	assert_array(bar.lit_units()).is_equal([0, 0, 0])
	bar.update_hearts(100)
	assert_array(bar.lit_units()).is_equal([3, 3, 3])


func test_life_triangles_show_only_existing_units_in_incomplete_groups() -> void:
	var bar := _bar(5)
	assert_array(bar.existing_units()).is_equal([3, 2])
	bar.update_hearts(4)
	assert_array(bar.lit_units()).is_equal([3, 1])


func test_life_triangles_follow_a_permanent_maximum_change() -> void:
	var bar := _bar(9)
	bar.health.set_max_health(12, 3)  # the permanent upgrade: +3 max, +3 healed
	assert_int(bar.get_child_count()).is_equal(4)  # one group more (vitality), as one heart more before


# ---- hover rule of the fan -------------------------------------------------------------------------------------------


func _fan(with_base: bool) -> HandFan:
	var fan: HandFan = auto_free(HandFan.new())
	add_child(fan)
	fan.size = VIEW
	for i in 3:
		fan.add_slot(Control.new())
	if with_base:
		var base: HudBase = auto_free(HudBase.new())
		base.part = HudBase.Part.CENTER
		add_child(base)
		base.size = VIEW
		fan.base = base
	return fan


func test_pick_hits_the_visible_rest_area_of_each_card() -> void:
	var fan := _fan(true)
	assert_int(fan.pick(Vector2(500.0, 540.0))).is_equal(0)
	assert_int(fan.pick(Vector2(576.0, 540.0))).is_equal(1)
	assert_int(fan.pick(Vector2(652.0, 540.0))).is_equal(2)
	assert_int(fan.pick(Vector2(300.0, 540.0))).is_equal(-1)  # empty space left of the hand
	assert_int(fan.pick(Vector2(576.0, 300.0))).is_equal(-1)  # far above


func test_the_part_of_a_card_behind_the_base_is_not_hittable() -> void:
	var fan := _fan(true)
	assert_int(fan.pick(Vector2(576.0, 610.0))).is_equal(-1)  # inside the card, but under the opaque base
	var bare := _fan(false)
	assert_int(bare.pick(Vector2(576.0, 610.0))).is_equal(1)


func test_hover_keeps_a_raised_card_and_never_changes_the_selection() -> void:
	var fan := _fan(true)
	fan.selected = 2
	fan.update_hover(Vector2(576.0, 540.0))
	assert_int(fan.hover).is_equal(1)
	assert_int(fan.selected).is_equal(2)  # hover is only a visual: it does not select
	# the pointer rises with the card: it is above the REST area now, but still over the raised card -> keeps it
	var raised := HudGeometry.hand_pose_view(1, HudGeometry.Pose.HOVER, VIEW)
	var top_point := (raised["center"] as Vector2) + Vector2(0.0, -float(raised["scale"]) * 60.0)
	fan.update_hover(top_point)
	assert_int(fan.hover).is_equal(1)
	fan.update_hover(Vector2(100.0, 100.0))
	assert_int(fan.hover).is_equal(-1)


func test_poses_follow_selection_and_hover_without_clipping_the_rest_card() -> void:
	var fan := _fan(true)
	fan.selected = 0
	fan.hover = 1
	for i in 3:
		fan.step_slot(i, 1.0)  # instant: no tween in a unit test
	assert_int(fan.pose_of(0)).is_equal(HudGeometry.Pose.SELECTED)
	assert_int(fan.pose_of(1)).is_equal(HudGeometry.Pose.HOVER)
	assert_int(fan.pose_of(2)).is_equal(HudGeometry.Pose.REST)
	assert_int(fan.slots[0].z_index).is_equal(1)
	assert_int(fan.slots[2].z_index).is_equal(0)
	assert_bool(fan.clip_contents).is_true()


# ---- the fan HUD never takes the mouse -------------------------------------------------------------------------------


func _all_ignore_mouse(node: Node) -> bool:
	if node is Control and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return false
	for child in node.get_children():
		if not _all_ignore_mouse(child):
			return false
	return true


func test_no_part_of_the_fan_hud_intercepts_the_mouse() -> void:
	var fan := _fan(true)
	for slot in fan.slots:
		slot.add_child(CardWidget.new())  # the real hand puts a CardWidget in every slot
	var row: AmmoRow = auto_free(AmmoRow.new())
	add_child(row)
	row.set_state(5, 5)
	var bar := _bar(9)
	assert_bool(_all_ignore_mouse(fan)).is_true()
	assert_bool(_all_ignore_mouse(fan.base)).is_true()
	assert_bool(_all_ignore_mouse(row)).is_true()
	assert_bool(_all_ignore_mouse(bar)).is_true()
	var wings: HudBase = auto_free(HudBase.new())
	add_child(wings)
	assert_bool(_all_ignore_mouse(wings)).is_true()


func test_life_triangles_listen_to_one_health_at_a_time() -> void:
	var bar := _bar(9)
	var first := bar.health
	var second: Health = auto_free(Health.new())
	second.max_health = 6
	add_child(second)
	bar.health = second  # the transformation hands the bar to another Health
	assert_bool(first.health_changed.is_connected(bar.update_hearts)).is_false()
	bar.health = second  # and re-assigning the same one never connects twice (no engine error)
	assert_int(second.health_changed.get_connections().size()).is_equal(1)
	assert_int(bar.get_child_count()).is_equal(2)
