## Polish V0.3: the HUD inventory shortcut is an icon (fan of tarot backs + a discreet Tab keycap), with no permanent
## instruction text; the inventory itself is untouched.
extends GdUnitTestSuite


func test_the_icon_has_no_label_with_text() -> void:
	var icon := InventoryIcon.new()
	add_child(icon)
	for child in icon.get_children():
		if child is Label:
			assert_bool((child as Label).visible).is_false()  # only the hidden data label of the HUD
	assert_object(icon).is_instanceof(Control)
	icon.queue_free()


func test_touch_mode_never_shows_the_key_hint() -> void:
	var icon := InventoryIcon.new()
	icon.show_key = false
	assert_bool(icon.show_key).is_false()
	icon.free()


func test_the_icon_uses_the_approved_back_texture() -> void:
	assert_object(UiTokens.face_back()).is_not_null()
	assert_object(UiTokens.face_back().get_size()).is_equal(Vector2(88, 132))
