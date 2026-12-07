## M4.5 mana economy with the real pool, run and Player: 30 MP base, +10 with Arcane Expansion (derived, never stored
## as a base), 1 MP/s regeneration on the game clock, 20 MP per common kill (capped, once, 0 for the boss), costs that
## are not multiples of 10, persistence between scenes and the reset of a new run.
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


func test_a_profile_without_upgrades_starts_with_30_mana_and_3_hearts() -> void:
	var player := _enter()
	assert_float(player.mana.maximum).is_equal(30.0)
	assert_float(player.mana.current).is_equal(30.0)
	assert_int(player.health.max_health).is_equal(9)
	assert_int(ManaOrbs.orb_count(player.mana.maximum)).is_equal(3)


func test_arcane_expansion_starts_the_run_with_40_mana_derived_from_the_profile() -> void:
	Globals.profile.find_single_use(UpgradeCatalog.ARCANE, "S")
	Globals.profile.consume(UpgradeCatalog.ARCANE)
	Globals.start_new_run()
	var player := _enter()
	assert_float(player.mana.maximum).is_equal(40.0)
	assert_float(player.mana.current).is_equal(40.0)
	# the maximum is a DERIVED value: the base stays 30 and nothing of it is in the saved profile
	assert_float(PlayerBaseStats.max_mana()).is_equal(30.0)
	assert_bool(FileAccess.get_file_as_string(DIR + "/profile.json").contains("max_mana")).is_false()
	Globals.start_new_run()
	Globals.start_new_run()
	assert_float(_enter().mana.maximum).is_equal(40.0)  # starting runs again never accumulates


func test_natural_regeneration_is_1_mp_per_second_on_the_game_clock() -> void:
	var pool := ManaPool.new()
	pool.current = 0.0
	for i in 600:
		pool.tick(1.0 / 60.0)
	assert_float(pool.current).is_equal_approx(10.0, 1e-3)
	assert_float(pool.recovered_natural).is_equal_approx(10.0, 1e-3)
	var slowed := ManaPool.new()
	slowed.current = 0.0
	slowed.tick(10.0 * 0.2)  # the ritual's 20% slow motion: the delta already carries it
	assert_float(slowed.current).is_equal_approx(2.0, 1e-4)


func test_a_paused_game_does_not_regenerate_mana() -> void:
	var player := _enter()
	player.mana.current = 10.0
	get_tree().paused = true
	for i in 10:
		await get_tree().physics_frame
	get_tree().paused = false
	assert_float(player.mana.current).is_equal(10.0)


func test_a_common_kill_gives_20_mana_once_capped_at_the_maximum() -> void:
	var player := _enter()
	var eye := _eye()
	player.mana.current = 4.0
	eye.health.apply_damage(3.0, player)
	assert_float(player.mana.current).is_equal(24.0)
	eye.health.apply_damage(3.0, player)  # the corpse again: no second reward
	assert_float(player.mana.current).is_equal(24.0)
	var second := _eye()
	second.health.apply_damage(3.0, player)  # 24 + 20 would be 44: capped at 30, the rest is wasted
	assert_float(player.mana.current).is_equal(30.0)
	assert_float(player.mana.wasted_at_full).is_equal(14.0)
	assert_float(player.mana.recovered_kills).is_equal(26.0)


func test_a_kill_with_arcane_expansion_is_capped_at_40() -> void:
	Globals.profile.find_single_use(UpgradeCatalog.ARCANE, "S")
	Globals.profile.consume(UpgradeCatalog.ARCANE)
	Globals.start_new_run()
	var player := _enter()
	player.mana.current = 30.0
	_eye().health.apply_damage(3.0, player)
	assert_float(player.mana.current).is_equal(40.0)


func test_the_boss_pays_no_mana_and_there_is_no_elite_category() -> void:
	assert_float(AbilityTuning.MANA_PER_BOSS_KILL).is_equal(0.0)
	var player := _enter()
	player.mana.current = 5.0
	player.on_enemy_killed(auto_free(VoidBoss.new()))  # not in the tree: only its type matters
	assert_float(player.mana.current).is_equal(5.0)


func test_card_costs_are_not_multiples_of_10_and_were_not_changed() -> void:
	var costs := {&"fire": 12.0, &"water": 8.0, &"wind": 15.0, &"earth": 10.0, &"life": 25.0}
	var not_multiples := 0
	for id: StringName in costs:
		var cost := AbilityTuning.get_def(id).mana_cost
		assert_float(cost).is_equal(costs[id])  # the M3 numbers, untouched by the new economy
		assert_float(cost).is_less_equal(AbilityTuning.MAX_MANA)  # every card stays castable from a full 30
		if not is_zero_approx(fmod(cost, ManaOrbs.MP_PER_ORB)):
			not_multiples += 1
	assert_int(not_multiples).is_equal(4)
	var pool := ManaPool.new()
	pool.spend(12.0)  # a 12 MP cast: 18 MP left = 1 full sphere + 0.8 + 0 ... never rounded to a multiple of 10
	assert_float(pool.current).is_equal(18.0)
	assert_float(ManaOrbs.orb_fraction(pool.current, 1)).is_equal_approx(0.8, 1e-6)


func test_mana_survives_scene_changes_and_a_new_run_refills_it() -> void:
	var a := _enter(DUNGEON_1)
	a.mana.spend(12.0)
	var kept := a.mana.current
	var b := _enter(DUNGEON_2)
	assert_float(b.mana.current).is_equal(kept)
	assert_float(b.mana.maximum).is_equal(30.0)
	Globals.end_run("death")
	Globals.start_new_run()
	assert_float(_enter(DUNGEON_1).mana.current).is_equal(30.0)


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
	assert_float(float(record["mana_max_mp"])).is_equal(30.0)
