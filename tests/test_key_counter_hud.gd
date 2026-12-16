## RC11: the key counter is shown ONCE, at the top-left directly below the life, on phone and tablet viewports; the
## approved bottom layout (hand, mana, ammo, Ultimate) is untouched.
extends GdUnitTestSuite

const VIEWS := {
	"phone_16_9": Vector2(1920, 1080),
	"phone_20_9": Vector2(2400, 1080),
	"small_phone": Vector2(1280, 576),
	"tablet_16_10": Vector2(2560, 1600),
	"tablet_4_3": Vector2(1600, 1200),
}


func _key_rect(view: Vector2, groups: int) -> Rect2:
	var s := HudGeometry.scale_for(view)
	var centre := HudGeometry.to_view_tl(HudGeometry.keys_center(groups), view)
	var size := Vector2(30.0, HudGeometry.KEYS_HEIGHT) * s
	return Rect2(centre - size * 0.5, size)


func test_the_counter_sits_below_the_life_piece_and_inside_every_viewport() -> void:
	for name: String in VIEWS:
		var view: Vector2 = VIEWS[name]
		for groups in [1, 3, 4, 6]:
			var s := HudGeometry.scale_for(view)
			var life := HudGeometry.life_panel_rect(groups)
			var life_view := Rect2(life.position * s, life.size * s)
			var keys := _key_rect(view, groups)
			assert_float(keys.position.y).is_greater_equal(life_view.end.y)  # "%s/%d: below the life" % [name, groups]
			assert_bool(keys.intersects(life_view)).is_false()
			assert_bool(Rect2(Vector2.ZERO, view).encloses(keys)).is_true()
			assert_float(keys.position.x).is_greater_equal(0.0)


func test_the_counter_never_touches_the_bottom_layout() -> void:
	for name: String in VIEWS:
		var view: Vector2 = VIEWS[name]
		var keys := _key_rect(view, 6)
		var ult := HudGeometry.ultimate_rect(view)
		assert_bool(keys.intersects(ult)).is_false()
		for slot in 3:
			assert_bool(keys.intersects(Rect2(HudGeometry.to_view(Vector2(HudGeometry.HAND_X[slot], HudGeometry.REST_TOP[slot]), view), Vector2(40, 60) * HudGeometry.scale_for(view)))).is_false()
		assert_float(keys.end.y).is_less(view.y * 0.5)  # upper half: it is no longer a bottom element


func test_the_real_hud_has_one_counter_at_the_top_left_and_shows_the_persistent_state() -> void:
	var hud := (load("res://gui/HUD.tscn") as PackedScene).instantiate() as Control
	add_child(hud)
	await get_tree().process_frame
	var boxes := hud.find_children("KeyBox", "", true, false)
	assert_int(boxes.size()).is_equal(1)  # a single display
	var box := boxes[0] as Control
	var view := hud.get_viewport().get_visible_rect().size
	var rect := box.get_global_rect()
	assert_float(rect.position.x).is_less(view.x * 0.25)
	assert_float(rect.position.y).is_less(view.y * 0.5)  # no longer at the bottom
	var life_bottom := HudGeometry.life_panel_rect(3).end.y * HudGeometry.scale_for(view)
	assert_float(rect.position.y).is_greater_equal(life_bottom - 1.0)
	# the counter is derived from the run's inventory, which is restored from the profile
	var saved_profile := Globals.profile
	Globals.profile = PlayerProfile.create_new()
	Globals.profile.acquire_key("a")
	Globals.profile.acquire_key("b")
	Globals.run = null
	Globals.start_new_run()
	var inventory := Inventory.new()
	add_child(inventory)
	hud.inventory = inventory
	assert_str(hud.key_count_label.text.strip_edges()).is_equal("2")
	inventory.free()
	Globals.run = null
	Globals.profile = saved_profile
	hud.free()
