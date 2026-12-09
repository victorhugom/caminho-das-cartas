## Mana economy V01 (Sprint 05, D-115) with the real pool, run and Player. Mana in UNITS: 3 at the start, 10 at most,
## 0.5 unit/s on the game clock, whole-number costs, no kill reward, capacity that grows empty and fills by itself.
## Generic and parametrized: every card and every capacity is checked by the same rules.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const EYE_SCENE := "res://enemies/enemyEye.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const DUNGEON_2 := "res://levels/dungeons/dungeon_2.tscn"
const DIR := "user://_test_mana_economy"

var _holder: Node2D
var _previous_scene: Node
var _saved_profile: PlayerProfile
var _saved_store: ProfileStore
var _saved_dev_deck: bool
var _telemetry_enabled: bool


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	_saved_dev_deck = Globals.playtest_reserve
	_telemetry_enabled = RunTelemetry.enabled
	RunTelemetry.enabled = false
	Globals.profile_store = ProfileStore.new(DIR + "/profile.json")
	Globals.profile_store.legacy_dir = DIR + "/legacy"
	Globals.profile = PlayerProfile.create_new()
	Globals.playtest_reserve = false
	Globals.run = null
	Globals.start_new_run()
	_previous_scene = get_tree().current_scene


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_holder):
		_holder.free()
	RunTelemetry.enabled = _telemetry_enabled
	Globals.run = null
	Globals.profile = _saved_profile
	Globals.profile_store = _saved_store
	Globals.playtest_reserve = _saved_dev_deck
	for sub in ["", "/legacy"]:
		if DirAccess.dir_exists_absolute(DIR + sub):
			for f in DirAccess.get_files_at(DIR + sub):
				DirAccess.remove_absolute(DIR + sub + "/" + f)
	DirAccess.remove_absolute(DIR + "/legacy")
	DirAccess.remove_absolute(DIR)


func _enter(scene_path := DUNGEON_1) -> Player:
	if is_instance_valid(_holder):
		_holder.free()
	_holder = Node2D.new()
	_holder.scene_file_path = scene_path
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = Vector2(400, 400)
	_holder.add_child(player)
	return player


func _eye() -> EnemyEye:
	var eye := (load(EYE_SCENE) as PackedScene).instantiate() as EnemyEye
	eye.position = Vector2(2000, 2000)
	_holder.add_child(eye)
	return eye


func test_a_profile_without_upgrades_starts_with_3_units_and_3_hearts() -> void:
	var player := _enter()
	assert_float(player.mana.maximum).is_equal(3.0)
	assert_float(player.mana.current).is_equal(3.0)
	assert_float(player.mana.hard_cap).is_equal(10.0)
	assert_int(player.health.max_health).is_equal(9)
	assert_int(ManaOrbs.orb_count(player.mana.maximum)).is_equal(3)


func test_arcane_expansion_starts_the_run_with_4_units_derived_from_the_profile() -> void:
	Globals.profile.find_single_use(UpgradeCatalog.ARCANE, "S")
	Globals.profile.consume(UpgradeCatalog.ARCANE)
	Globals.start_new_run()
	var player := _enter()
	assert_float(player.mana.maximum).is_equal(4.0)
	assert_float(player.mana.current).is_equal(4.0)
	# the capacity is a DERIVED value: the base stays 3 and nothing of it is in the saved profile
	assert_float(PlayerBaseStats.max_mana()).is_equal(3.0)
	assert_bool(FileAccess.get_file_as_string(DIR + "/profile.json").contains("max_mana")).is_false()
	Globals.start_new_run()
	Globals.start_new_run()
	assert_float(_enter().mana.maximum).is_equal(4.0)  # starting runs again never accumulates


func test_saves_stay_compatible_the_capacity_never_exceeds_10_whatever_was_consumed() -> void:
	# a profile that consumed every mana upgrade a save could hold: base 3 + at most the cap of the catalog = 10
	var profile := PlayerProfile.create_new()
	for id in UpgradeCatalog.ids():
		profile.consumed.append(String(id))
	assert_float(PlayerStats.derive(profile).max_mana).is_less_equal(AbilityTuning.MANA_MAX_CAPACITY)
	assert_float(PlayerBaseStats.max_mana() + UpgradeCatalog.BONUS_CAP[UpgradeCatalog.Stat.MANA]).is_equal(
		AbilityTuning.MANA_MAX_CAPACITY
	)
	assert_float(PlayerStats.derive(PlayerProfile.create_new()).max_mana).is_equal(3.0)


func test_a_new_unit_from_an_upgrade_mid_run_starts_empty_and_fills_by_regeneration() -> void:
	var player := _enter()
	var before := player.mana.current
	Globals.profile.find_single_use(UpgradeCatalog.ARCANE, "S")
	Globals.profile.consume(UpgradeCatalog.ARCANE)
	Globals.run.apply_profile_stats(PlayerStats.derive(Globals.profile))
	assert_float(player.mana.maximum).is_equal(4.0)
	assert_float(player.mana.current).is_equal(before)  # not filled
	player.mana.tick(2.0 + 1e-3)
	assert_float(player.mana.current).is_equal_approx(4.0, 1e-3)


func test_natural_regeneration_is_half_a_unit_per_second_on_the_game_clock() -> void:
	var pool := ManaPool.new()
	pool.current = 0.0
	for i in 300:
		pool.tick(1.0 / 60.0)  # 5 s
	assert_float(pool.current).is_equal_approx(2.5, 1e-3)
	assert_float(pool.recovered_natural).is_equal_approx(2.5, 1e-3)
	var slowed := ManaPool.new()
	slowed.current = 0.0
	slowed.tick(10.0 * 0.2)  # the ritual's 20% slow motion: the delta already carries it
	assert_float(slowed.current).is_equal_approx(1.0, 1e-4)


func test_a_paused_game_does_not_regenerate_mana() -> void:
	var player := _enter()
	player.mana.current = 1.0
	get_tree().paused = true
	for i in 10:
		await get_tree().physics_frame
	assert_float(player.mana.current).is_equal(1.0)
	get_tree().paused = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(player.mana.current).is_greater(1.0)  # and it resumes by itself


func test_kills_do_not_feed_mana_so_nothing_forces_farming() -> void:
	var player := _enter()
	player.mana.current = 1.0
	_eye().health.apply_damage(3.0, player)
	assert_float(player.mana.current).is_equal(1.0)
	player.on_enemy_killed(auto_free(VoidBoss.new()))  # not in the tree: only its type matters
	assert_float(player.mana.current).is_equal(1.0)


func test_every_card_costs_a_whole_number_of_units_from_1_to_10() -> void:
	var ids := AbilityTuning.shot_ids()
	ids.append(AbilityTuning.LIFE)
	var cheapest := 99.0
	for id in ids:
		var cost := AbilityTuning.get_def(id).mana_cost
		assert_float(cost).override_failure_message("%s: %s is not a whole cost" % [id, cost]).is_equal(roundf(cost))
		assert_float(cost).is_between(float(AbilityTuning.MANA_COST_MIN), float(AbilityTuning.MANA_COST_MAX))
		cheapest = minf(cheapest, cost)
	assert_float(cheapest).is_equal(1.0)  # at least one fight option for a single unit
	assert_float(AbilityTuning.get_def(AbilityTuning.BASIC).mana_cost).is_equal(1.0)


func test_a_cast_pays_the_whole_cost_and_leaves_the_fraction_of_the_balance() -> void:
	var pool := ManaPool.new()
	pool.current = 2.6
	assert_bool(pool.can_spend(3.0)).is_false()  # 2.6 units do not pay a 3-unit card
	assert_int(pool.whole_units()).is_equal(2)
	assert_bool(pool.spend(2.0)).is_true()
	assert_float(pool.current).is_equal_approx(0.6, 1e-6)
	assert_float(ManaOrbs.orb_fraction(pool.current, 0)).is_equal_approx(0.6, 1e-6)  # a partly filled sphere


func test_mana_survives_scene_changes_and_a_new_run_refills_it() -> void:
	var a := _enter(DUNGEON_1)
	a.mana.spend(2.0)
	var kept := a.mana.current
	var b := _enter(DUNGEON_2)
	assert_float(b.mana.current).is_equal(kept)
	assert_float(b.mana.maximum).is_equal(3.0)
	Globals.end_run("death")
	Globals.start_new_run()
	assert_float(_enter(DUNGEON_1).mana.current).is_equal(3.0)


func test_the_player_telemetry_counts_denied_casts_and_orbs_as_observation_only() -> void:
	RunTelemetry.enabled = true
	RunTelemetry.directory = DIR + "/telemetry"
	Globals.start_new_run()
	var player := _enter()
	player.mana.current = 1.0
	player._deny(&"fire")
	var record := RunTelemetry.finish("test", player.mana)
	RunTelemetry.enabled = false
	for f in DirAccess.get_files_at(DIR + "/telemetry"):
		DirAccess.remove_absolute(DIR + "/telemetry/" + f)
	DirAccess.remove_absolute(DIR + "/telemetry")
	RunTelemetry.directory = RunTelemetry.DIR
	assert_int(int(record["mana_denied"])).is_equal(1)
	assert_float(float(record["mana_max_mp"])).is_equal(3.0)
