## M4.3b: the reward classes of the permanent profile. Recurring common cards never duplicate the unlock, a consumed
## single-use card never grants again, the "new card" marker lasts until the card is examined (and survives a restart),
## and a named profile slot never touches the real profile. Files live in a throw-away `user://` folder.
extends GdUnitTestSuite

const DIR := "user://_test_profile_rewards"

var _store: ProfileStore


func before_test() -> void:
	_wipe()
	_store = ProfileStore.new(DIR + "/profile.json")
	_store.legacy_dir = DIR + "/legacy"


func after_test() -> void:
	_wipe()


func _wipe() -> void:
	for sub in ["", "/legacy"]:
		if DirAccess.dir_exists_absolute(DIR + sub):
			for f in DirAccess.get_files_at(DIR + sub):
				DirAccess.remove_absolute(DIR + sub + "/" + f)
	DirAccess.remove_absolute(DIR + "/legacy")
	DirAccess.remove_absolute(DIR)


func _reload() -> PlayerProfile:
	return ProfileStore.new(DIR + "/profile.json").load_profile()


func test_a_common_card_found_again_at_the_same_spot_never_duplicates_the_unlock() -> void:
	var profile := PlayerProfile.create_new(3)
	assert_int(profile.unlock_card(&"fire", "F1")).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.unlock_card(&"fire", "F1")).is_equal(PlayerProfile.Result.ALREADY)  # next run, same spot
	assert_int(profile.unlock_card(&"earth", "F1")).is_equal(PlayerProfile.Result.DONE)  # the spot never blocks a card
	assert_int(int(profile.collection["fire"])).is_equal(1)
	assert_array(profile.collection_ids()).contains_exactly([&"basic", &"fire", &"earth"])


func test_a_consumed_single_use_card_never_grants_again() -> void:
	var profile := PlayerProfile.create_new(3)
	profile.find_single_use(&"unlock_monster", "S1")
	profile.consume(&"unlock_monster")
	assert_int(profile.find_single_use(&"unlock_monster", "S2")).is_equal(PlayerProfile.Result.ALREADY)
	assert_array(profile.found).is_empty()  # not found again after being consumed
	assert_array(profile.consumed).contains_exactly(["unlock_monster"])
	assert_bool(profile.is_spot_claimed("S1")).is_true()  # the one-time spot stays claimed


func test_a_new_card_is_marked_until_it_is_examined_and_the_mark_persists() -> void:
	var profile := PlayerProfile.create_new(3)
	assert_array(profile.new_cards()).is_empty()  # the basic card starts examined
	profile.unlock_card(&"fire", "F1")
	profile.unlock_card(&"earth", "E1")
	_store.save(profile)
	assert_array(_reload().new_cards()).contains_exactly([&"fire", &"earth"])  # persists across restarts
	assert_int(profile.mark_examined(&"fire")).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.mark_examined(&"fire")).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(profile.mark_examined(&"water")).is_equal(PlayerProfile.Result.INVALID)  # not in the collection
	_store.save(profile)
	assert_array(_reload().new_cards()).contains_exactly([&"earth"])


func test_a_profile_saved_before_the_marker_has_no_new_cards() -> void:
	var data := PlayerProfile.create_new(1).to_dict()
	data["collection"] = {"basic": 1, "fire": 1}
	data.erase("examined")
	assert_array(PlayerProfile.from_dict(data).new_cards()).is_empty()


func test_a_named_profile_slot_uses_its_own_folder_and_never_the_real_profile() -> void:
	assert_str(Globals.profile_path_for("")).is_equal("user://profile.json")
	assert_str(Globals.profile_path_for("playtest_1")).is_equal("user://profiles/playtest_1/profile.json")
	assert_str(Globals.profile_path_for("playtest_1")).is_not_equal(ProfileStore.DEFAULT_PATH)
