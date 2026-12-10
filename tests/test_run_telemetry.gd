## M4.1 dev-only telemetry: it records, it never changes gameplay, and it is inert when disabled (production).
extends GdUnitTestSuite

const DIR := "user://_test_telemetry"

var _was_enabled: bool
var _was_dir: String


func before_test() -> void:
	_was_enabled = RunTelemetry.enabled
	_was_dir = RunTelemetry.directory
	RunTelemetry.directory = DIR
	RunTelemetry.enabled = true
	RunTelemetry.last_record = {}


func after_test() -> void:
	RunTelemetry.enabled = _was_enabled
	RunTelemetry.directory = _was_dir
	RunTelemetry.last_record = {}
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR + "/" + f)
		DirAccess.remove_absolute(DIR)
	Globals.run = null


func _new_run() -> RunState:
	return RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_DECK)


func test_a_run_is_recorded_with_units_and_written_locally() -> void:
	var run := _new_run()
	RunTelemetry.begin(run)
	RunTelemetry.area("res://levels/lobby.tscn")
	RunTelemetry.area("res://levels/lobby.tscn")  # same area twice: one entry
	RunTelemetry.area("res://levels/dungeons/dungeon_1.tscn")
	RunTelemetry.count(&"keys")
	var enemy := Node.new()
	RunTelemetry.shot(&"fire", 12.0)
	RunTelemetry.shot(&"fire", 12.0)
	RunTelemetry.ability(&"life", 25.0)
	RunTelemetry.hit(enemy)
	RunTelemetry.enemy_defeated(enemy)
	RunTelemetry.damage_taken(2.0, "Eye")
	RunTelemetry.damage_taken(1.0, "TriEye")
	RunTelemetry.healed(3.0)
	RunTelemetry.shuffled()
	var record := RunTelemetry.finish("death", run.mana)
	enemy.free()
	assert_array(record["area_order"]).contains_exactly(
		["res://levels/lobby.tscn", "res://levels/dungeons/dungeon_1.tscn"]
	)
	assert_int(record["keys"]).is_equal(1)
	assert_int(record["shots"]).is_equal(2)
	assert_int(record["hits"]).is_equal(1)
	assert_int(record["enemies_faced"]).is_equal(1)
	assert_int(record["enemies_defeated"]).is_equal(1)
	assert_float(record["mana_spent_mp"]).is_equal(49.0)
	assert_dict(record["cards_used"]).is_equal({&"fire": 2, &"life": 1})
	assert_float(record["damage_taken_hp"]).is_equal(3.0)
	assert_dict(record["damage_by_source_hp"]).is_equal({"Eye": 2.0, "TriEye": 1.0})
	assert_str(record["death_cause"]).is_equal("TriEye")
	assert_int(record["heals"]).is_equal(1)
	assert_float(record["healed_hp"]).is_equal(3.0)
	assert_int(record["shuffles"]).is_equal(1)
	assert_str(record["units"]["health"]).contains("1 heart = 3 HP")
	assert_float(record["combat_s"] + record["non_combat_s"]).is_equal_approx(record["duration_s"], 0.02)
	assert_int(DirAccess.get_files_at(DIR).size()).is_equal(1)


func test_disabled_telemetry_is_inert() -> void:
	RunTelemetry.enabled = false
	RunTelemetry.begin(_new_run())
	RunTelemetry.shot(&"fire", 12.0)
	RunTelemetry.damage_taken(3.0, "Eye")
	assert_dict(RunTelemetry.finish("death")).is_empty()
	assert_bool(DirAccess.dir_exists_absolute(DIR)).is_false()


func test_a_finished_run_is_not_recorded_twice() -> void:
	var run := _new_run()
	RunTelemetry.begin(run)
	assert_dict(RunTelemetry.finish("death", run.mana)).is_not_empty()
	assert_dict(RunTelemetry.finish("death", run.mana)).is_empty()
	assert_int(DirAccess.get_files_at(DIR).size()).is_equal(1)


func test_mana_counters_separate_natural_kill_and_wasted() -> void:
	var pool := ManaPool.new(100.0, 8.0)
	pool.spend(30.0)
	pool.tick(1.0)  # +8 natural
	pool.add(5.0, &"kill")
	assert_float(pool.current).is_equal(83.0)
	pool.add(50.0, &"kill")  # only 17 fit: 33 wasted
	assert_float(pool.current).is_equal(100.0)
	pool.tick(1.0)  # full: 8 wasted
	assert_float(pool.recovered_natural).is_equal(8.0)
	assert_float(pool.recovered_kills).is_equal(22.0)
	assert_float(pool.wasted_at_full).is_equal(41.0)


func test_the_counters_do_not_change_the_mana_behaviour() -> void:
	var a := ManaPool.new(100.0, 8.0)
	var b := ManaPool.new(100.0, 8.0)
	for step in 40:
		a.spend(7.0)
		b.spend(7.0)
		a.tick(0.1)
		b.add(8.0 * 0.1)  # untagged: same mana, no natural counter
		a.add(5.0, &"kill")
		b.add(5.0)
	assert_float(a.current).is_equal_approx(b.current, 0.0001)
	assert_float(b.recovered_natural).is_equal(0.0)


func test_a_new_run_through_globals_and_an_end_run_write_one_record() -> void:
	Globals.run = null
	Globals.start_new_run()
	RunTelemetry.shot(&"fire", 12.0)
	Globals.end_run("death")
	assert_int(RunTelemetry.last_record["shots"]).is_equal(1)
	Globals.end_run("death")  # already ended: no second record
	assert_int(DirAccess.get_files_at(DIR).size()).is_equal(1)


func test_a_new_run_closes_the_previous_one_that_never_died() -> void:
	Globals.run = null
	Globals.start_new_run()
	RunTelemetry.shot(&"water", 8.0)
	Globals.start_new_run()  # e.g. back in the lobby after a win
	assert_str(RunTelemetry.last_record["cause"]).is_equal("new_run_started")
	assert_int(RunTelemetry.last_record["shots"]).is_equal(1)
	Globals.end_run("death")


func test_the_record_has_per_region_segments_and_the_boss_fight_time() -> void:
	var run := _new_run()
	RunTelemetry.begin(run)
	RunTelemetry.region("01_despertar", run.mana)
	RunTelemetry.damage_taken(2.0, "enemyTriEye")
	RunTelemetry.shot(&"basic", 1.0)
	RunTelemetry.count(&"rewards")
	RunTelemetry.region("02_primeiro_contato", run.mana)
	RunTelemetry.damage_taken(1.0, "enemyEye")
	RunTelemetry.boss_started()
	RunTelemetry.damage_taken(3.0, "VoidBoss")
	RunTelemetry.boss_ended("defeated")
	var record := RunTelemetry.finish("completed", run.mana)
	var regions: Array = record["regions"]
	assert_int(regions.size()).is_equal(2)
	assert_str(regions[0]["id"]).is_equal("01_despertar")
	assert_float(regions[0]["damage"]).is_equal(2.0)
	assert_float(regions[0]["shots"]).is_equal(1.0)
	assert_float(regions[0]["rewards"]).is_equal(1.0)
	assert_float(regions[1]["damage"]).is_equal(4.0)  # 1 + 3 do chefe
	assert_float(regions[0]["mana_cap"]).is_equal(AbilityTuning.MANA_START_CAPACITY)
	assert_str(record["boss"]["outcome"]).is_equal("defeated")
	assert_float(record["boss"]["damage_taken_hp"]).is_equal(3.0)
	assert_int(record["deaths"]).is_equal(0)
	assert_str(record["uses_remaining"]).is_equal("unlimited")


func test_dying_during_the_boss_fight_closes_the_fight_as_player_died() -> void:
	var run := _new_run()
	RunTelemetry.begin(run)
	RunTelemetry.boss_started()
	var record := RunTelemetry.finish("death", run.mana)
	assert_str(record["boss"]["outcome"]).is_equal("player_died")
	assert_int(record["deaths"]).is_equal(1)
