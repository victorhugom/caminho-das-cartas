## Save V0.5 - campanha x perfil x partida: Novo jogo, Continuar, descoberta de cartas, integridade dos arquivos,
## migracao, reinicio dos autoloads, duplicacao de recompensas e isolamento. Tudo em pastas descartaveis de `user://`
## (o isolamento do APPDATA e garantido por TestIsolationGuard; o teste final o comprova).
extends GdUnitTestSuite

const DIR := "user://_test_save_v05"
const SETTINGS := "user://settings.cfg"
const AUDIO := "user://audio_settings.cfg"

var _saved_profile: PlayerProfile
var _saved_store: ProfileStore
var _saved_run: RunState
var _saved_reserve: bool
var _store: ProfileStore


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	_saved_run = Globals.run
	_saved_reserve = Globals.playtest_reserve
	_wipe()
	DirAccess.make_dir_recursive_absolute(DIR)
	_store = ProfileStore.new(DIR + "/profile.json")
	_store.legacy_dir = DIR + "/legacy"
	_store.stamp_provider = func() -> String: return "T"
	Globals.profile_store = _store
	Globals.profile = PlayerProfile.create_new(7)
	Globals.run = null
	Globals.playtest_reserve = false
	ProfileCatalog.reset_extra()


func after_test() -> void:
	Globals.profile = _saved_profile
	Globals.profile_store = _saved_store
	Globals.run = _saved_run
	Globals.playtest_reserve = _saved_reserve
	ProfileCatalog.reset_extra()
	_wipe()


func _wipe() -> void:
	for sub in ["/legacy", ""]:
		var folder: String = DIR + sub
		if DirAccess.dir_exists_absolute(folder):
			for f in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder + "/" + f)
			DirAccess.remove_absolute(folder)


func _write(file_path: String, text: String) -> void:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _advanced() -> PlayerProfile:
	var p := PlayerProfile.create_new(9)
	for id in ProfileCatalog.collection_ids():
		p.unlock_card(id, "spot_%s" % id)
	p.find_single_use(&"upg_arcane_1", "orb_a")
	p.consume(&"upg_arcane_1")
	p.find_single_use(&"unlock_monster", "orb_b")
	p.record_run_end(true)
	return p


func _files(prefix: String) -> int:
	var n := 0
	for f in DirAccess.get_files_at(DIR):
		n += 1 if f.begins_with(prefix) else 0
	return n


func _build_cards() -> Array:
	var b := Globals.starting_build()
	var out: Array = []
	for id in b["hand"]:
		if id != &"":
			out.append(id)
	out.append_array(b["reserve"])
	return out


# ------------------------------------------------------------------ primeira inicializacao / Novo jogo


func test_first_boot_without_a_save_is_a_new_campaign_that_cannot_continue() -> void:
	var p := _store.load_profile()
	assert_int(_store.last_status).is_equal(ProfileStore.Status.NEW)
	assert_array(p.collection_ids()).contains_exactly([&"basic"])
	assert_bool(MenuFlow.can_continue(p)).is_false()
	assert_bool(FileAccess.file_exists(_store.path)).is_false()  # nothing written until the first change


func test_new_game_with_an_empty_profile_needs_no_confirmation_and_writes_a_valid_initial_save() -> void:
	assert_bool(MenuFlow.needs_overwrite_confirmation(Globals.profile)).is_false()
	assert_bool(MenuFlow.begin_new_profile()).is_true()
	assert_bool(FileAccess.file_exists(_store.path)).is_true()
	var reloaded := ProfileStore.new(_store.path).load_profile()
	assert_array(reloaded.collection_ids()).contains_exactly([&"basic"])
	assert_bool(MenuFlow.can_continue(reloaded)).is_false()
	assert_array(_build_cards()).contains_exactly([&"basic"])


func test_new_game_after_an_advanced_campaign_resets_everything_but_keeps_a_copy() -> void:
	Globals.profile = _advanced()
	_store.save(Globals.profile)
	assert_bool(MenuFlow.needs_overwrite_confirmation(Globals.profile)).is_true()
	Globals.start_new_run()
	assert_bool(Globals.run.is_active()).is_true()
	assert_bool(MenuFlow.begin_new_profile()).is_true()
	var p := Globals.profile
	assert_array(p.collection_ids()).contains_exactly([&"basic"])
	assert_bool(p.found.is_empty() and p.consumed.is_empty() and p.claimed_spots.is_empty()).is_true()
	assert_int(int(p.stats["runs"])).is_equal(0)
	assert_object(Globals.run).is_null()
	assert_float(PlayerStats.derive(p).max_mana).is_equal(PlayerStats.base().max_mana)  # the approved initial capacity
	assert_array(_build_cards()).contains_exactly([&"basic"])
	assert_int(_files("profile.reset-")).is_equal(1)
	# the archived campaign is intact in the copy
	var archived := ProfileStore.new(DIR + "/profile.reset-T.json").load_profile()
	assert_int(archived.collection_ids().size()).is_equal(ProfileCatalog.collection_ids().size())


func test_new_game_after_discovering_every_card_does_not_keep_them() -> void:
	var p := PlayerProfile.create_new(3)
	for id in ProfileCatalog.collection_ids():
		p.unlock_card(id, "")
	assert_int(p.collection_ids().size()).is_equal(ProfileCatalog.collection_ids().size())
	Globals.profile = p
	_store.save(p)
	MenuFlow.begin_new_profile()
	assert_array(Globals.profile.collection_ids()).contains_exactly([&"basic"])
	assert_array(ProfileStore.new(_store.path).load_profile().collection_ids()).contains_exactly([&"basic"])


func test_two_new_games_in_the_same_second_never_overwrite_an_archived_campaign() -> void:
	Globals.profile = _advanced()
	_store.save(Globals.profile)
	MenuFlow.begin_new_profile()
	Globals.profile = _advanced()
	_store.save(Globals.profile)
	MenuFlow.begin_new_profile()
	assert_int(_files("profile.reset-")).is_equal(2)


func test_after_a_new_game_a_corrupt_main_file_cannot_resurrect_the_old_campaign() -> void:
	# root-cause neighbour: `.bak` used to hold the ARCHIVED campaign right after a reset
	Globals.profile = _advanced()
	_store.save(Globals.profile)
	_store.save(Globals.profile)
	MenuFlow.begin_new_profile()
	_write(_store.path, "{ not json")
	var again := ProfileStore.new(_store.path)
	again.stamp_provider = func() -> String: return "C"
	var p := again.load_profile()
	assert_bool(p.has_progression()).is_false()
	assert_array(p.collection_ids()).contains_exactly([&"basic"])


func test_new_game_never_touches_the_personal_settings() -> void:
	var created := []
	for path in [SETTINGS, AUDIO]:
		if not FileAccess.file_exists(path):
			_write(path, "[test]\nvalue=1\n")
			created.append(path)
	var before := [FileAccess.get_sha256(SETTINGS), FileAccess.get_sha256(AUDIO)]
	Globals.profile = _advanced()
	_store.save(Globals.profile)
	MenuFlow.begin_new_profile()
	assert_array([FileAccess.get_sha256(SETTINGS), FileAccess.get_sha256(AUDIO)]).is_equal(before)
	for path: String in created:
		DirAccess.remove_absolute(path)


func test_new_game_resets_the_autoload_state_of_the_campaign() -> void:
	Globals.playtest_reserve = true  # a dev-deck toggle left over from an earlier session
	Globals.start_new_run()
	var old_run := Globals.run
	Globals.reset_campaign_state(PlayerProfile.create_new(5))
	assert_bool(old_run.is_active()).is_false()
	assert_object(Globals.run).is_null()
	assert_bool(Globals.playtest_reserve).is_equal(Globals._dev_deck_default())
	assert_bool(Globals.start_mode == Globals.StartMode.REAL_COLLECTION).is_true()


func test_a_future_version_save_is_never_replaced_by_a_new_game() -> void:
	_write(_store.path, JSON.stringify({"profile_version": 99, "profile_id": "x"}))
	var before := FileAccess.get_sha256(_store.path)
	Globals.profile = _store.load_profile()
	assert_bool(MenuFlow.begin_new_profile()).is_false()
	assert_str(FileAccess.get_sha256(_store.path)).is_equal(before)


# ------------------------------------------------------------------ Continuar


func test_continue_is_disabled_without_a_valid_campaign_and_enabled_with_one() -> void:
	assert_bool(MenuFlow.can_continue(null)).is_false()
	assert_bool(MenuFlow.can_continue(PlayerProfile.create_new())).is_false()
	_store.save(_advanced())
	assert_bool(MenuFlow.can_continue(ProfileStore.new(_store.path).load_profile())).is_true()


func test_continue_restores_collection_upgrades_and_does_not_grant_anything_else() -> void:
	var original := _advanced()
	_store.save(original)
	var loaded := ProfileStore.new(_store.path).load_profile()
	Globals.profile = loaded
	assert_array(loaded.collection_ids()).is_equal(original.collection_ids())
	assert_array(loaded.consumed).is_equal(original.consumed)
	assert_array(loaded.found).is_equal(original.found)
	assert_array(loaded.claimed_spots).is_equal(original.claimed_spots)
	assert_float(PlayerStats.derive(loaded).max_mana).is_equal(PlayerStats.derive(original).max_mana)
	assert_float(PlayerStats.derive(loaded).max_mana).is_greater(PlayerStats.base().max_mana)
	assert_bool(loaded.has_card(&"basic")).is_true()
	assert_dict(loaded.to_dict()).is_equal(original.to_dict())


func test_a_corrupt_main_file_with_a_valid_backup_continues_with_the_backup() -> void:
	var p := _advanced()
	_store.save(p)
	_store.save(p)  # now .bak exists
	_write(_store.path, "garbage")
	var loader := ProfileStore.new(_store.path)
	loader.stamp_provider = func() -> String: return "Q"
	var loaded := loader.load_profile()
	assert_int(loader.last_status).is_equal(ProfileStore.Status.RECOVERED_FROM_BACKUP)
	assert_bool(MenuFlow.can_continue(loaded)).is_true()
	assert_bool(FileAccess.file_exists(DIR + "/profile.corrupt-Q.json")).is_true()  # quarantined, never deleted


func test_corrupt_main_and_backup_start_a_new_campaign_that_cannot_continue() -> void:
	_write(_store.path, "garbage")
	_write(_store.path + ".bak", "also garbage")
	var loader := ProfileStore.new(_store.path)
	loader.stamp_provider = func() -> String: return "Z"
	var loaded := loader.load_profile()
	assert_int(loader.last_status).is_equal(ProfileStore.Status.CORRUPT_RESET)
	assert_bool(MenuFlow.can_continue(loaded)).is_false()
	assert_array(loaded.collection_ids()).contains_exactly([&"basic"])


# ------------------------------------------------------------------ descoberta de cartas


func test_catalog_is_not_the_collection() -> void:
	assert_int(ProfileCatalog.collection_ids().size()).is_greater(1)
	assert_int(PlayerProfile.create_new().collection_ids().size()).is_equal(1)


func test_first_card_unlock_is_recorded_saved_and_revealed_once_per_campaign() -> void:
	assert_int(CardReward.unlock(&"fire", "spot_fire")).is_equal(PlayerProfile.Result.DONE)
	var reloaded := ProfileStore.new(_store.path).load_profile()  # it hit the disk at once
	assert_bool(reloaded.has_card(&"fire")).is_true()
	assert_bool(reloaded.is_new_card(&"fire")).is_true()
	# collecting it again: a known card, no second reveal
	Globals.profile = reloaded
	assert_int(CardReward.unlock(&"fire", "spot_fire")).is_equal(PlayerProfile.Result.ALREADY)
	# a new campaign can discover it again
	MenuFlow.begin_new_profile()
	assert_int(CardReward.unlock(&"fire", "spot_fire")).is_equal(PlayerProfile.Result.DONE)


func test_collecting_a_known_card_or_spot_twice_never_duplicates_rewards() -> void:
	CardReward.unlock(&"water", "s1")
	CardReward.unlock(&"water", "s1")
	assert_int(int(Globals.profile.collection["water"])).is_equal(1)
	assert_int(Globals.profile.claimed_spots.size()).is_equal(1)
	assert_int(Globals.profile.find_single_use(&"upg_vitality_1", "o1")).is_equal(PlayerProfile.Result.DONE)
	assert_int(Globals.profile.find_single_use(&"upg_vitality_1", "o1")).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(Globals.profile.consume(&"upg_vitality_1")).is_equal(PlayerProfile.Result.DONE)
	assert_int(Globals.profile.consume(&"upg_vitality_1")).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(Globals.profile.find_single_use(&"upg_vitality_1", "o2")).is_equal(PlayerProfile.Result.ALREADY)


func test_save_and_load_twice_does_not_double_upgrades() -> void:
	var p := _advanced()
	var once := PlayerStats.derive(p).max_mana
	for i in 3:
		_store.save(p)
		p = ProfileStore.new(_store.path).load_profile()
	assert_float(PlayerStats.derive(p).max_mana).is_equal(once)


# ------------------------------------------------------------------ integridade / migracao


func test_an_interrupted_save_leaves_the_previous_file_and_stray_temp_is_harmless() -> void:
	_store.save(_advanced())
	var good := FileAccess.get_sha256(_store.path)
	_write(_store.path + ".tmp", '{"profile_version": 1, "collection": {"fire": 1')  # a crash while writing
	var loaded := ProfileStore.new(_store.path).load_profile()
	assert_bool(loaded.has_progression()).is_true()
	assert_str(FileAccess.get_sha256(_store.path)).is_equal(good)
	assert_int(_store.save(loaded)).is_equal(OK)  # the next save overwrites the leftover
	assert_bool(ProfileStore.new(_store.path).load_profile().has_progression()).is_true()


func test_a_crash_at_every_step_of_the_save_keeps_a_loadable_campaign() -> void:
	var first := PlayerProfile.create_new(2)
	first.unlock_card(&"fire", "")
	_store.save(first)
	var second := PlayerProfile.create_new(2)
	second.unlock_card(&"fire", "")
	second.unlock_card(&"water", "")
	for step in ["write_tmp", "verify", "backup", "replace"]:
		_store.fail_step = step
		assert_int(_store.save(second)).is_not_equal(OK)
		_store.fail_step = ""
		var loaded := ProfileStore.new(_store.path).load_profile()
		assert_bool(loaded.has_card(&"fire")).is_true()
		assert_bool(loaded.has_card(&"water")).is_false()  # never a half-written mix


func test_an_older_save_without_the_newer_fields_loads_without_granting_cards() -> void:
	# shape of a save written before `examined`/`journey` existed
	_write(
		_store.path,
		JSON.stringify(
			{
				"profile_version": 1,
				"profile_id": "old",
				"collection": {"fire": 1},
				"found": [],
				"consumed": [],
				"claimed_spots": [],
				"seen": ["fire"],
				"stats": {"runs": 0, "victories": 0},
			}
		)
	)
	var p := _store.load_profile()
	assert_array(p.collection_ids()).contains_exactly_in_any_order([&"basic", &"fire"])
	assert_bool(p.is_new_card(&"fire")).is_false()


func test_a_save_with_unknown_or_inflated_data_never_unlocks_the_catalog() -> void:
	_write(
		_store.path,
		JSON.stringify(
			{
				"profile_version": 1,
				"collection": {"fire": 99, "no_such_card": 1, "water": "yes"},
				"found": [],
				"consumed": [],
				"claimed_spots": [],
				"seen": [],
			}
		)
	)
	var p := _store.load_profile()
	assert_int(int(p.collection["fire"])).is_equal(1)
	assert_bool(p.has_card(&"water")).is_false()
	assert_bool(p.has_card(&"no_such_card")).is_false()


func test_legacy_files_unlock_nothing_and_are_only_copied() -> void:
	_write(DIR + "/inventory_data.tres", "[gd_resource type=\"Resource\"]")
	var copied := _store.backup_legacy([DIR + "/inventory_data.tres"])
	assert_array(copied).contains_exactly(["inventory_data.tres"])
	assert_array(_store.load_profile().collection_ids()).contains_exactly([&"basic"])


# ------------------------------------------------------------------ partida x campanha / isolamento


func test_starting_a_run_or_ending_it_never_changes_the_campaign() -> void:
	Globals.profile = _advanced()
	var before := Globals.profile.to_dict()
	Globals.start_new_run()
	Globals.end_run("death")
	Globals.start_new_run()
	assert_dict(Globals.profile.to_dict()).is_equal(before)


func test_the_dev_deck_is_opt_in_only() -> void:
	assert_bool(OS.get_environment("OMDC_START_MODE") == "").is_true()
	assert_bool(Globals._dev_deck_default()).is_false()


func test_test_data_is_isolated_from_the_real_player_folder() -> void:
	var root := OS.get_environment(TestIsolationGuard.ENV_ROOT)
	assert_str(root).is_not_empty()
	assert_str(OS.get_user_data_dir().replace("\\", "/")).starts_with(root.replace("\\", "/"))
	assert_str(ProjectSettings.globalize_path(_store.path).replace("\\", "/")).starts_with(root.replace("\\", "/"))
