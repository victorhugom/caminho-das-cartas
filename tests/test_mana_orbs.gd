## Mana orbs (ManaOrbs; one orb = one unit; atlas V02 in Sprint 09B): how many, which frame of the atlas from the real
## balance (no mask, no timer), the juice that decorates it (pulse, spend flash, denied blink, a new orb materialising)
## and the real HUD around it.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"


func _orbs(maximum := 3.0, current := -1.0) -> ManaOrbs:
	var pool := ManaPool.new(maximum, 0.5)
	if current >= 0.0:
		pool.current = current
	var orbs := auto_free(ManaOrbs.new()) as ManaOrbs
	orbs.bind(pool)
	return orbs


func test_one_sphere_per_unit_of_the_capacity() -> void:
	assert_int(ManaOrbs.orb_count(3.0)).is_equal(3)
	assert_int(ManaOrbs.orb_count(4.0)).is_equal(4)
	assert_int(ManaOrbs.orb_count(10.0)).is_equal(10)
	assert_int(ManaOrbs.orb_count(3.5)).is_equal(4)  # a partial last sphere is still shown
	assert_int(ManaOrbs.orb_count(0.0)).is_equal(0)


func test_spheres_are_empty_partial_or_full() -> void:
	# 2.5 units of 4: two full, a half, an empty one
	assert_float(ManaOrbs.orb_fraction(2.5, 0)).is_equal(1.0)
	assert_float(ManaOrbs.orb_fraction(2.5, 1)).is_equal(1.0)
	assert_float(ManaOrbs.orb_fraction(2.5, 2)).is_equal_approx(0.5, 1e-6)
	assert_float(ManaOrbs.orb_fraction(2.5, 3)).is_equal(0.0)
	assert_float(ManaOrbs.orb_fraction(1.8, 1)).is_equal_approx(0.8, 1e-6)  # a fractional balance, never rounded


func test_the_frame_grows_in_ten_levels_from_the_real_balance() -> void:
	assert_int(ManaOrbs.frame_for_fraction(0.0)).is_equal(0)
	assert_int(ManaOrbs.frame_for_fraction(0.1)).is_equal(1)
	assert_int(ManaOrbs.frame_for_fraction(0.5)).is_equal(5)
	assert_int(ManaOrbs.frame_for_fraction(0.9)).is_equal(9)
	assert_int(ManaOrbs.frame_for_fraction(0.999)).is_equal(9)  # never full before the unit is spendable
	assert_int(ManaOrbs.frame_for_fraction(1.0)).is_equal(10)
	var previous := -1
	for i in 101:
		var frame := ManaOrbs.frame_for_fraction(i / 100.0)
		assert_int(frame).is_greater_equal(previous)  # monotonic
		previous = frame
	# f = clamp(mana - i, 0, 1) per unit: 2.5 of 4 = full, full, half, empty
	assert_array([0, 1, 2, 3].map(func(i: int) -> int: return ManaOrbs.frame_for(2.5, i))).is_equal([10, 10, 5, 0])


func test_a_full_orb_is_only_shown_when_the_unit_is_really_spendable() -> void:
	var orbs := _orbs(3.0, 0.0)
	orbs.pool.current = 0.9999999  # inside the pool's own tolerance: spendable, so full
	assert_bool(orbs.pool.can_spend(1.0)).is_true()
	assert_int(orbs.frame_of(0)).is_equal(10)
	orbs.pool.current = 0.99  # not spendable: the 9th level
	assert_bool(orbs.pool.can_spend(1.0)).is_false()
	assert_int(orbs.frame_of(0)).is_equal(9)


func test_the_screen_follows_the_real_balance_with_no_timer() -> void:
	var orbs := _orbs(10.0, 1.0)
	orbs.pool.add(5.0, &"orb")
	assert_int(orbs.frame_of(3)).is_equal(10)  # the frame is read from the pool at once, no chasing value
	orbs._process(0.0)
	assert_float(orbs.shown).is_equal(6.0)
	assert_bool(orbs.is_settled()).is_true()
	orbs.pool.spend(2.0)
	assert_int(orbs.frame_of(5)).is_equal(0)
	assert_int(orbs.frame_of(3)).is_equal(10)
	orbs.pool.current = 3.4  # a fractional balance, never rounded
	assert_array([0, 1, 2, 3, 4].map(func(i: int) -> int: return orbs.frame_of(i))).is_equal([10, 10, 10, 4, 0])


func test_the_atlas_is_the_native_v02_sheet() -> void:
	var atlas := load(ManaOrbs.ATLAS) as Texture2D
	assert_vector(Vector2(atlas.get_size())).is_equal(Vector2(ManaOrbs.FRAMES * ManaOrbs.FRAME_PX, ManaOrbs.FRAME_PX))
	assert_int(_orbs().texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)


func test_natural_regeneration_grows_the_core_slowly_without_any_pulse() -> void:
	var orbs := _orbs(10.0, 0.0)
	for i in 120:
		orbs.pool.tick(1.0 / 60.0)
		orbs._process(1.0 / 60.0)
	assert_float(orbs.shown).is_equal_approx(1.0, 1e-3)  # 2 s = 1 unit, followed 1:1
	assert_int(orbs.kill_pulses).is_equal(0)
	assert_int(orbs.pulse_left(0)).is_equal(0)


func test_a_reward_pulses_only_the_spheres_it_filled() -> void:
	var orbs := _orbs(4.0, 0.5)
	orbs.pool.add(2.0, &"orb")  # 0.5 -> 2.5: spheres 0, 1 and 2 grow, sphere 3 does not
	assert_int(orbs.kill_pulses).is_equal(1)
	assert_int(orbs.pulse_left(0)).is_equal(1)
	assert_int(orbs.pulse_left(1)).is_equal(1)
	assert_int(orbs.pulse_left(2)).is_equal(1)
	assert_int(orbs.pulse_left(3)).is_equal(0)
	orbs._process(0.5)
	assert_int(orbs.pulse_left(0)).is_equal(0)  # the pulse is short


func test_spending_flashes_the_spheres_that_lost_mana_and_a_refusal_blinks_all() -> void:
	var orbs := _orbs(3.0, 3.0)
	orbs.pool.spend(2.0)  # 3 -> 1: spheres 2 and 1 empty, sphere 0 stays full
	assert_int(orbs.spend_flashes).is_equal(1)
	assert_int(orbs.spend_left(2)).is_equal(1)
	assert_int(orbs.spend_left(1)).is_equal(1)
	assert_int(orbs.spend_left(0)).is_equal(0)
	orbs.flash_denied()
	assert_int(orbs.denied_flashes).is_equal(1)


func test_a_new_sphere_materialises_when_the_maximum_grows_and_not_when_it_is_first_built() -> void:
	var orbs := _orbs(3.0, 3.0)
	assert_int(orbs.count).is_equal(3)
	assert_int(orbs.materialized).is_equal(0)  # building the HUD is not an animation
	orbs.pool.set_capacity(4.0)
	orbs._process(0.0)
	assert_int(orbs.count).is_equal(4)
	assert_int(orbs.materialized).is_equal(1)
	assert_float(orbs.appear_of(3)).is_less(1.0)
	orbs._process(1.0)
	assert_float(orbs.appear_of(3)).is_equal(1.0)
	assert_float(orbs.custom_minimum_size.x).is_greater(3.0 * UiTokens.ORB)  # the row got wider


func test_the_real_hud_shows_3_spheres_then_4_after_arcane_expansion_and_keeps_the_value_label() -> void:
	var saved_profile := Globals.profile
	var saved_dev := Globals.playtest_reserve
	Globals.profile = PlayerProfile.create_new()
	Globals.playtest_reserve = false
	Globals.run = null
	Globals.start_new_run()
	var holder := Node2D.new()
	holder.scene_file_path = DUNGEON_1
	holder.add_child(Node2D.new())
	get_tree().root.add_child(holder)
	var previous := get_tree().current_scene
	get_tree().current_scene = holder
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	holder.add_child(player)
	player.ability_hud._refresh()
	assert_int(player.ability_hud.mana_orbs.count).is_equal(3)
	assert_bool("mana_label" in player.ability_hud).is_false()  # no numeric count (Sprint 10)
	Globals.run.apply_profile_stats(_with_arcane())
	player.ability_hud._refresh()
	player.ability_hud.mana_orbs._process(0.0)
	assert_int(player.ability_hud.mana_orbs.count).is_equal(4)
	assert_float(player.mana.current).is_less(4.0)  # the new unit starts empty
	get_tree().current_scene = previous
	holder.free()
	Globals.run = null
	Globals.profile = saved_profile
	Globals.playtest_reserve = saved_dev


func _with_arcane() -> PlayerStats:
	var profile := PlayerProfile.create_new()
	profile.find_single_use(UpgradeCatalog.ARCANE, "S")
	profile.consume(UpgradeCatalog.ARCANE)
	return PlayerStats.derive(profile)
