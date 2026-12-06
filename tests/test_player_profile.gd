## M4.1 permanent profile: new profile, save/load, run restart without loss, idempotent unlocks, corruption
## recovery, version migration, write failures, legacy backup. Files live in a throw-away `user://` folder.
extends GdUnitTestSuite

const DIR := "user://_test_profile"

var _store: ProfileStore


func before_test() -> void:
	_wipe()
	_store = ProfileStore.new(DIR + "/profile.json")
	_store.legacy_dir = DIR + "/legacy"
	_store.stamp_provider = func() -> String: return "T"
	ProfileCatalog.reset_extra()


func after_test() -> void:
	_wipe()
	ProfileCatalog.reset_extra()
	Globals.run = null


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for sub in ["", "/legacy"]:
		var folder: String = DIR + sub
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for f in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder + "/" + f)
	DirAccess.remove_absolute(DIR + "/legacy")
	DirAccess.remove_absolute(DIR)


func _write(file_path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _text(file_path: String) -> String:
	return FileAccess.get_file_as_string(file_path)


func test_new_profile_only_owns_the_basic_card_and_is_not_written_yet() -> void:
	var profile := _store.load_profile()
	assert_int(_store.last_status).is_equal(ProfileStore.Status.NEW)
	assert_int(profile.version).is_equal(PlayerProfile.CURRENT_VERSION)
	assert_str(profile.profile_id).is_not_empty()
	assert_dict(profile.collection).is_equal({"basic": 1})
	assert_array(profile.found).is_empty()
	assert_array(profile.consumed).is_empty()
	assert_bool(FileAccess.file_exists(_store.path)).is_false()


func test_save_and_load_round_trip() -> void:
	var profile := _store.load_profile()
	profile.unlock_card(&"fire", "SPOT_FIRE")
	profile.find_single_use(&"unlock_monster", "SPOT_SAUSAGE")
	profile.record_run_end(true)
	assert_int(_store.save(profile)).is_equal(OK)
	var again := ProfileStore.new(_store.path).load_profile()
	assert_bool(again.has_card(&"fire")).is_true()
	assert_bool(again.is_found(&"unlock_monster")).is_true()
	assert_array(again.claimed_spots).contains_exactly(["SPOT_FIRE", "SPOT_SAUSAGE"])
	assert_str(again.profile_id).is_equal(profile.profile_id)
	assert_int(int(again.stats["runs"])).is_equal(1)
	assert_int(int(again.stats["victories"])).is_equal(1)


func test_new_run_does_not_touch_the_profile() -> void:
	var profile := PlayerProfile.create_new()
	profile.unlock_card(&"earth", "S1")
	profile.find_single_use(&"unlock_monster", "S2")
	var before := profile.to_dict()
	Globals.profile = profile
	Globals.start_new_run()
	Globals.end_run()
	Globals.start_new_run()
	assert_dict(Globals.profile.to_dict()).is_equal(before)
	Globals.profile = null


func test_unlock_card_is_idempotent_per_card_and_per_spot() -> void:
	var profile := PlayerProfile.create_new()
	assert_int(profile.unlock_card(&"fire", "A")).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.unlock_card(&"fire", "A")).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(profile.unlock_card(&"fire", "B")).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(int(profile.collection["fire"])).is_equal(1)
	assert_array(profile.claimed_spots).contains_exactly(["A", "B"])
	assert_int(profile.unlock_card(&"unknown_card", "C")).is_equal(PlayerProfile.Result.INVALID)
	assert_bool(profile.is_spot_claimed("C")).is_false()


func test_single_use_card_found_then_consumed_exactly_once() -> void:
	var profile := PlayerProfile.create_new()
	assert_int(profile.consume(&"unlock_monster")).is_equal(PlayerProfile.Result.NOT_FOUND)
	assert_int(profile.find_single_use(&"unlock_monster", "S")).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.find_single_use(&"unlock_monster", "S")).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(profile.consume(&"unlock_monster")).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.consume(&"unlock_monster")).is_equal(PlayerProfile.Result.ALREADY)
	assert_bool(profile.is_unlocked(&"unlock_monster")).is_true()
	assert_bool(profile.is_found(&"unlock_monster")).is_false()
	# a consumed card is never granted again, even from a new spot
	assert_int(profile.find_single_use(&"unlock_monster", "OTHER")).is_equal(PlayerProfile.Result.ALREADY)


func test_corrupt_main_recovers_from_backup() -> void:
	var profile := _store.load_profile()
	profile.unlock_card(&"water", "W1")
	_store.save(profile)
	profile.unlock_card(&"wind", "W2")
	_store.save(profile)  # the backup now holds the "water only" state
	_write(_store.path, '{"profile_version": 1, "collec')  # truncated main
	var loaded := _store.load_profile()
	assert_int(_store.last_status).is_equal(ProfileStore.Status.RECOVERED_FROM_BACKUP)
	assert_bool(loaded.has_card(&"water")).is_true()
	assert_bool(FileAccess.file_exists(DIR + "/profile.corrupt-T.json")).is_true()
	# the recovered state was written back: next load is clean
	assert_int(ProfileStore.new(_store.path).load_profile().collection.size()).is_greater(0)


func test_corrupt_main_and_backup_quarantine_never_delete() -> void:
	_write(_store.path, "not json at all")
	_write(_store.path + ".bak", "{also broken")
	var loaded := _store.load_profile()
	assert_int(_store.last_status).is_equal(ProfileStore.Status.CORRUPT_RESET)
	assert_dict(loaded.collection).is_equal({"basic": 1})
	assert_str(_text(DIR + "/profile.corrupt-T.json")).is_equal("not json at all")
	assert_str(_text(DIR + "/profile.corrupt-T-2.json")).is_equal("{also broken")


func test_wrong_structure_counts_as_corrupt() -> void:
	_write(_store.path, '{"profile_version": 1, "collection": [1,2], "found": [], "consumed": []}')
	_store.load_profile()
	assert_int(_store.last_status).is_equal(ProfileStore.Status.CORRUPT_RESET)


func test_unknown_ids_are_dropped_and_consumed_wins_over_found() -> void:
	var data := {
		"profile_version": 1,
		"collection": {"fire": 5, "removed_card": 1},
		"found": ["unlock_monster", "ghost"],
		"consumed": ["unlock_monster"],
		"claimed_spots": ["A", ""],
		"seen": ["fire", "nope"],
	}
	var profile := PlayerProfile.from_dict(data)
	assert_int(int(profile.collection["fire"])).is_equal(ProfileCatalog.max_copies("fire"))
	assert_bool(profile.collection.has("removed_card")).is_false()
	assert_array(profile.found).is_empty()
	assert_array(profile.consumed).contains_exactly(["unlock_monster"])
	assert_array(profile.claimed_spots).contains_exactly(["A"])
	assert_array(profile.seen).contains_exactly(["fire", "basic"])  # the baseline card is always owned and seen
	assert_int(profile.dropped.size()).is_equal(4)


func _step_add_collection(data: Dictionary) -> Dictionary:
	data["collection"] = {"fire": 1}
	return data


func _step_cards_list(data: Dictionary) -> Dictionary:
	var out := {"collection": {}}
	for card: String in data["cards"]:
		out["collection"][card] = 1
	return out


func test_migration_chain_runs_each_step_in_order() -> void:
	var steps := {0: _step_add_collection}
	var migrated := PlayerProfile.migrate({"profile_version": 0}, steps, 1)
	assert_int(int(migrated["profile_version"])).is_equal(1)
	assert_dict(migrated["collection"]).contains_keys(["fire"])
	# a missing step cannot be skipped
	assert_dict(PlayerProfile.migrate({"profile_version": 0}, {}, 1)).is_empty()
	# the real chain is the identity at the current version
	var current := {"profile_version": PlayerProfile.CURRENT_VERSION, "x": 1}
	assert_dict(PlayerProfile.migrate(current)).is_equal(current)


func test_old_version_file_is_migrated_on_load() -> void:
	_write(_store.path, '{"profile_version": 0, "cards": ["fire"]}')
	_store.migration_steps = {0: _step_cards_list}
	# CURRENT_VERSION is 1: the step turns v0 into v1
	var profile := _store.load_profile()
	assert_int(_store.last_status).is_equal(ProfileStore.Status.LOADED)
	assert_bool(profile.has_card(&"fire")).is_true()


func test_future_version_is_read_only_and_file_untouched() -> void:
	var future := '{"profile_version": 99, "something_new": true}'
	_write(_store.path, future)
	var profile := _store.load_profile()
	assert_int(_store.last_status).is_equal(ProfileStore.Status.FUTURE_VERSION)
	assert_bool(_store.read_only).is_true()
	profile.unlock_card(&"fire", "X")
	assert_int(_store.save(profile)).is_equal(ERR_LOCKED)
	assert_str(_text(_store.path)).is_equal(future)


func test_write_failures_keep_the_previous_file_intact() -> void:
	var profile := _store.load_profile()
	profile.unlock_card(&"fire", "A")
	assert_int(_store.save(profile)).is_equal(OK)
	var good := _text(_store.path)
	profile.unlock_card(&"water", "B")
	for step in ["write_tmp", "verify", "backup", "replace"]:
		_store.fail_step = step
		assert_int(_store.save(profile)).is_not_equal(OK)
		assert_str(_text(_store.path)).is_equal(good)
		assert_bool(FileAccess.file_exists(_store.path + ".tmp")).is_false()
		assert_str(_store.last_message).is_not_empty()
	_store.fail_step = ""
	assert_int(_store.save(profile)).is_equal(OK)
	assert_bool(ProfileStore.new(_store.path).load_profile().has_card(&"water")).is_true()


func test_save_to_an_unwritable_location_fails_cleanly() -> void:
	# the parent of the profile path is a plain FILE: no folder can be created or written there
	_write(DIR + "/blocker", "x")
	var broken := ProfileStore.new(DIR + "/blocker/profile.json")
	assert_int(broken.save(PlayerProfile.create_new())).is_not_equal(OK)
	assert_str(_text(DIR + "/blocker")).is_equal("x")


func test_reset_keeps_a_copy() -> void:
	var profile := _store.load_profile()
	profile.unlock_card(&"earth", "E")
	_store.save(profile)
	var fresh := _store.reset_progress()
	assert_dict(fresh.collection).is_equal({"basic": 1})
	assert_bool(FileAccess.file_exists(DIR + "/profile.reset-T.json")).is_true()
	assert_bool(ProfileStore.new(_store.path).load_profile().has_card(&"earth")).is_false()


func test_legacy_files_are_copied_once_and_never_modified() -> void:
	var source := DIR + "/inventory_data.tres"
	_write(source, "legacy-v1")
	var list: Array[String] = [source]
	assert_array(_store.backup_legacy(list)).contains_exactly(["inventory_data.tres"])
	assert_str(_text(DIR + "/legacy/inventory_data.tres")).is_equal("legacy-v1")
	_write(source, "legacy-v2")
	assert_array(_store.backup_legacy(list)).is_empty()
	assert_str(_text(DIR + "/legacy/inventory_data.tres")).is_equal("legacy-v1")
	assert_str(_text(source)).is_equal("legacy-v2")


func test_globals_backs_up_the_real_legacy_files_at_startup_without_touching_them() -> void:
	var before := {}
	for source in ProfileStore.LEGACY_FILES:
		before[source] = FileAccess.get_sha256(source) if FileAccess.file_exists(source) else ""
	var saved_store := Globals.profile_store
	Globals.profile_store = _store
	Globals._ready()
	Globals.profile_store = saved_store
	for source in ProfileStore.LEGACY_FILES:
		var copy: String = DIR + "/legacy/" + source.get_file()
		assert_bool(FileAccess.file_exists(copy)).is_equal(FileAccess.file_exists(source))
		assert_str(FileAccess.get_sha256(source) if FileAccess.file_exists(source) else "").is_equal(before[source])
		if FileAccess.file_exists(source):
			assert_str(FileAccess.get_sha256(copy)).is_equal(before[source])
