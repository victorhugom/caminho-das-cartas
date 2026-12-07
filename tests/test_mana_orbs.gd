## M4.5 radial mana spheres (ManaOrbs): how many, how full, the area law of the radial fill, the
## juice that decorates the
## real value (kill pulse, spend flash, denied blink, a new sphere materialising) and the real HUD around it.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"


func _orbs(maximum := 30.0, current := -1.0) -> ManaOrbs:
	var pool := ManaPool.new(maximum, 1.0)
	if current >= 0.0:
		pool.current = current
	var orbs := auto_free(ManaOrbs.new()) as ManaOrbs
	orbs.bind(pool)
	return orbs


func test_one_sphere_per_10_mp_of_the_maximum() -> void:
	assert_int(ManaOrbs.orb_count(30.0)).is_equal(3)
	assert_int(ManaOrbs.orb_count(40.0)).is_equal(4)
	assert_int(ManaOrbs.orb_count(100.0)).is_equal(10)
	assert_int(ManaOrbs.orb_count(35.0)).is_equal(4)  # a partial last sphere is still shown
	assert_int(ManaOrbs.orb_count(0.0)).is_equal(0)


func test_spheres_are_empty_partial_or_full() -> void:
	# 25 MP of 40: two full, a half, an empty one
	assert_float(ManaOrbs.orb_fraction(25.0, 0)).is_equal(1.0)
	assert_float(ManaOrbs.orb_fraction(25.0, 1)).is_equal(1.0)
	assert_float(ManaOrbs.orb_fraction(25.0, 2)).is_equal_approx(0.5, 1e-6)
	assert_float(ManaOrbs.orb_fraction(25.0, 3)).is_equal(0.0)
	assert_float(ManaOrbs.orb_fraction(18.0, 1)).is_equal_approx(0.8, 1e-6)  # a 12 MP cast leaves 0.8, not a rounded value


func test_the_radial_fill_grows_from_the_centre_with_area_proportional_to_the_fraction() -> void:
	assert_int(ManaOrbs.lit_cells(0.0)).is_equal(0)
	assert_int(ManaOrbs.lit_cells(1.0)).is_equal(ManaOrbs.interior_cells())
	var total := float(ManaOrbs.interior_cells())
	var previous := 0
	for f in [0.1, 0.25, 0.5, 0.75, 0.9]:
		var lit := ManaOrbs.lit_cells(f)
		assert_int(lit).is_greater(previous)  # monotonic
		assert_float(lit / total).is_equal_approx(f, 0.06)  # the lit AREA is the real fraction (radius ~ sqrt)
		previous = lit
	assert_float(ManaOrbs.core_radius(0.25)).is_equal_approx(ManaOrbs.core_radius(1.0) * 0.5, 1e-6)  # r ~ sqrt(f)
	assert_float(ManaOrbs.core_radius(0.0)).is_equal(0.0)


func test_a_tiny_mana_still_shows_a_visible_core_and_the_screen_is_never_above_the_real_value() -> void:
	var orbs := _orbs(30.0, 0.0)
	orbs.pool.current = 1.0  # 1 MP: a tenth of the first sphere
	orbs._process(1.0)
	assert_float(orbs.shown).is_equal(1.0)
	assert_int(ManaOrbs.lit_cells(orbs.shown_fraction(0))).is_greater(0)


func test_the_displayed_value_chases_the_real_one_fast_and_ends_exact() -> void:
	var orbs := _orbs(30.0, 5.0)
	orbs.pool.add(20.0, &"kill")  # a kill reward: the sphere expands quickly, not instantly
	orbs._process(0.05)
	assert_float(orbs.shown).is_between(5.0, 25.0)
	assert_bool(orbs.is_settled()).is_false()
	orbs._process(0.2)
	assert_bool(orbs.is_settled()).is_true()
	assert_float(orbs.shown).is_equal(25.0)
	orbs.pool.spend(12.0)  # a cast contracts quickly
	orbs._process(0.2)
	assert_float(orbs.shown).is_equal(13.0)


func test_natural_regeneration_grows_the_core_slowly_without_any_pulse() -> void:
	var orbs := _orbs(30.0, 0.0)
	for i in 120:
		orbs.pool.tick(1.0 / 60.0)
		orbs._process(1.0 / 60.0)
	assert_float(orbs.shown).is_equal_approx(2.0, 1e-3)  # 2 s = 2 MP, followed 1:1
	assert_int(orbs.kill_pulses).is_equal(0)
	assert_int(orbs.pulse_left(0)).is_equal(0)


func test_a_kill_pulses_only_the_spheres_it_filled() -> void:
	var orbs := _orbs(40.0, 5.0)
	orbs.pool.add(20.0, &"kill")  # 5 -> 25: spheres 0, 1 and 2 grow, sphere 3 does not
	assert_int(orbs.kill_pulses).is_equal(1)
	assert_int(orbs.pulse_left(0)).is_equal(1)
	assert_int(orbs.pulse_left(1)).is_equal(1)
	assert_int(orbs.pulse_left(2)).is_equal(1)
	assert_int(orbs.pulse_left(3)).is_equal(0)
	orbs._process(0.5)
	assert_int(orbs.pulse_left(0)).is_equal(0)  # the pulse is short


func test_spending_flashes_the_spheres_that_lost_mana_and_a_refusal_blinks_all() -> void:
	var orbs := _orbs(30.0, 30.0)
	orbs.pool.spend(12.0)  # 30 -> 18: sphere 2 empties, sphere 1 loses 0.2
	assert_int(orbs.spend_flashes).is_equal(1)
	assert_int(orbs.spend_left(2)).is_equal(1)
	assert_int(orbs.spend_left(1)).is_equal(1)
	assert_int(orbs.spend_left(0)).is_equal(0)
	orbs.flash_denied()
	assert_int(orbs.denied_flashes).is_equal(1)


func test_a_new_sphere_materialises_when_the_maximum_grows_and_not_when_it_is_first_built() -> void:
	var orbs := _orbs(30.0, 30.0)
	assert_int(orbs.count).is_equal(3)
	assert_int(orbs.materialized).is_equal(0)  # building the HUD is not an animation
	orbs.pool.maximum = 40.0
	orbs._process(0.0)
	assert_int(orbs.count).is_equal(4)
	assert_int(orbs.materialized).is_equal(1)
	assert_float(orbs.appear_of(3)).is_less(1.0)
	orbs._process(1.0)
	assert_float(orbs.appear_of(3)).is_equal(1.0)
	assert_float(orbs.custom_minimum_size.x).is_greater(3 * ManaOrbs.CELL * 2.0 * ManaOrbs.GRID)  # the row got wider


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
	assert_str(player.ability_hud.mana_label.text).is_equal("30 / 30")
	Globals.run.apply_profile_stats(_with_arcane())
	player.ability_hud._refresh()
	player.ability_hud.mana_orbs._process(0.0)
	assert_int(player.ability_hud.mana_orbs.count).is_equal(4)
	assert_str(player.ability_hud.mana_label.text).is_equal("40 / 40")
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
