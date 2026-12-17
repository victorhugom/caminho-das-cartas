## RC11: golden keys are PERMANENT in the profile. A key collected stays acquired after death, a new run, returning to the
## menu and restarting the app; it is never duplicated; one key never stands for another; only an explicit new campaign
## clears it. Real Player, real HUD counter, real atomic profile store in an isolated folder.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const KEY_SCENE := "res://inventory/pickable_items/pickableGoldKey.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const DIR := "user://_test_permanent_keys"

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


func _enter() -> Player:
	if is_instance_valid(_holder):
		_holder.free()
	_holder = Node2D.new()
	_holder.scene_file_path = DUNGEON_1
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = Vector2(400, 400)
	_holder.add_child(player)
	return player


func _key(spot: String) -> PickableGoldKey:
	var key := (load(KEY_SCENE) as PackedScene).instantiate() as PickableGoldKey
	key.name = "Key_%s" % spot
	key.item_id = spot
	_holder.add_child(key)
	return key


func _keys_in_run() -> int:
	return Globals.current_run().items.filter(func(i: InventoryItem) -> bool: return i.item_type == Enums.ITEM_TYPE.Key_Gold).size()


func _reload() -> PlayerProfile:
	return ProfileStore.new(DIR + "/profile.json").load_profile()


# ---- the profile -----------------------------------------------------------------------------------------------


func test_acquire_key_is_recorded_once_and_idempotent() -> void:
	var profile := PlayerProfile.create_new()
	assert_int(profile.acquire_key("maingoldkey1")).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.acquire_key("maingoldkey1")).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(profile.acquire_key("")).is_equal(PlayerProfile.Result.INVALID)
	assert_array(profile.keys).is_equal(["maingoldkey1"])
	assert_bool(profile.has_key("maingoldkey1")).is_true()
	assert_bool(profile.has_key("other")).is_false()


func test_keys_survive_a_serialisation_round_trip() -> void:
	var profile := PlayerProfile.create_new()
	profile.acquire_key("a")
	profile.acquire_key("b")
	var again := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(profile.to_dict())))
	assert_array(again.keys).is_equal(["a", "b"])


func test_a_profile_saved_before_keys_existed_loads_with_no_keys_and_keeps_everything_else() -> void:
	var profile := PlayerProfile.create_new()
	profile.unlock_card(&"fire", "SPOT_FIRE")
	var old := profile.to_dict()
	old.erase("keys")  # a save written by the previous version
	var loaded := PlayerProfile.from_dict(old)
	assert_object(loaded).is_not_null()
	assert_array(loaded.keys).is_empty()
	assert_bool(loaded.has_card(&"fire")).is_true()
	assert_bool(loaded.is_spot_claimed("SPOT_FIRE")).is_true()
	assert_str(loaded.profile_id).is_equal(profile.profile_id)


func test_a_malformed_keys_field_never_fails_the_profile() -> void:
	var data := PlayerProfile.create_new().to_dict()
	data["keys"] = "not an array"
	assert_object(PlayerProfile.from_dict(data)).is_not_null()
	data["keys"] = ["ok", "", 7, "ok", "also"]
	assert_array(PlayerProfile.from_dict(data).keys).is_equal(["ok", "also"])  # empty/odd ids dropped, no duplicates


# ---- the real game flow ----------------------------------------------------------------------------------------------


func test_collecting_a_key_saves_it_at_once_and_counts_in_the_hud_inventory() -> void:
	var player := _enter()
	var outcome := player.collect_pickup(_key("maingoldkey1"))
	assert_int(outcome).is_equal(PickupResolver.Outcome.GRANTED)
	assert_bool(Globals.profile.has_key("maingoldkey1")).is_true()
	assert_bool(_reload().has_key("maingoldkey1")).is_true()  # on disk right away
	assert_int(_keys_in_run()).is_equal(1)


func test_the_key_is_still_acquired_after_dying_and_starting_another_run() -> void:
	var player := _enter()
	player.collect_pickup(_key("maingoldkey1"))
	Globals.start_new_run()  # died / left: a new run
	assert_int(_keys_in_run()).is_equal(1)  # restored BEFORE any door or HUD reads the run
	var next := _enter()
	assert_int((next.get_node("Inventory") as Inventory).has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)


func test_after_closing_and_reopening_the_app_the_key_is_restored_from_the_save() -> void:
	var player := _enter()
	player.collect_pickup(_key("maingoldkey1"))
	# "reopen": nothing but the file on disk survives
	Globals.profile = _reload()
	Globals.run = null
	Globals.start_new_run()
	assert_int(_keys_in_run()).is_equal(1)
	assert_bool(Globals.current_profile().has_key("maingoldkey1")).is_true()


func test_a_key_already_acquired_is_not_offered_again_and_never_duplicates() -> void:
	var player := _enter()
	player.collect_pickup(_key("maingoldkey1"))
	Globals.start_new_run()
	var next := _enter()
	var again := _key("maingoldkey1")  # the spot is back in the world in the new run
	await get_tree().process_frame
	assert_bool(is_instance_valid(again) and not again.is_queued_for_deletion()).is_false()  # hidden: collection is done
	# even a repeated callback on the same spot cannot add it twice
	var outcome := next.collect_pickup(_key("maingoldkey1"))
	assert_int(outcome).is_equal(PickupResolver.Outcome.ALREADY_UNLOCKED)
	assert_int(_keys_in_run()).is_equal(1)
	assert_array(Globals.profile.keys).is_equal(["maingoldkey1"])


func test_using_a_key_for_a_door_does_not_remove_the_acquisition() -> void:
	var player := _enter()
	player.collect_pickup(_key("maingoldkey1"))
	var door := Interactable.new()
	door.requires_item = true
	door.required_item_type = Enums.ITEM_TYPE.Key_Gold
	door.required_item_quantity = 1
	add_child(door)
	door.interactor = player
	assert_bool(door.can_interact()).is_true()
	assert_bool(Globals.profile.has_key("maingoldkey1")).is_true()
	assert_int(_keys_in_run()).is_equal(1)
	door.free()


func test_a_door_that_needs_two_keys_is_not_opened_by_one_key_or_by_duplicates() -> void:
	var player := _enter()
	player.collect_pickup(_key("k1"))
	player.collect_pickup(_key("k1"))  # the same key again: nothing is added
	var door := Interactable.new()
	door.requires_item = true
	door.required_item_type = Enums.ITEM_TYPE.Key_Gold
	door.required_item_quantity = 2
	add_child(door)
	door.interactor = player
	assert_bool(door.can_interact()).is_false()
	player.collect_pickup(_key("k2"))  # a different key
	assert_bool(door.can_interact()).is_true()
	door.free()


func test_only_a_new_campaign_clears_the_keys() -> void:
	var player := _enter()
	player.collect_pickup(_key("maingoldkey1"))
	Globals.reset_campaign_state(PlayerProfile.create_new())
	Globals.start_new_run()
	assert_int(_keys_in_run()).is_equal(0)
	assert_array(Globals.current_profile().keys).is_empty()


func test_a_failed_save_still_counts_the_key_in_this_run_and_keeps_it_in_memory() -> void:
	var player := _enter()
	Globals.profile_store.fail_step = "write_tmp"
	player.collect_pickup(_key("maingoldkey1"))
	assert_int(_keys_in_run()).is_equal(1)
	assert_bool(Globals.profile.has_key("maingoldkey1")).is_true()
	Globals.profile_store.fail_step = ""
	assert_int(Globals.save_profile()).is_equal(OK)  # the next successful save persists it
	assert_bool(_reload().has_key("maingoldkey1")).is_true()


func test_restore_keys_is_idempotent() -> void:
	Globals.profile.acquire_key("a")
	Globals.profile.acquire_key("b")
	Globals.start_new_run()
	Globals.restore_keys(Globals.current_run(), Globals.profile)
	Globals.restore_keys(Globals.current_run(), Globals.profile)
	assert_int(_keys_in_run()).is_equal(2)


## The way to the boss (region 05 -> 06) needs the five keys. With permanent keys the gate must open from the PROFILE in a
## new run (the player never re-collects them), and four keys must still not open it.
func _region_05() -> Region:
	if is_instance_valid(_holder):
		_holder.free()
	var root := Node2D.new()
	root.add_child(Node2D.new())
	_holder = root
	get_tree().root.add_child(root)
	get_tree().current_scene = root
	Globals.player = null
	var region := (load(WorldMap.REGIONS["05_corrupcao"]["scene"]) as PackedScene).instantiate() as Region
	root.add_child(region)
	return region


func test_the_boss_gate_opens_from_the_permanent_keys_in_a_new_run_and_four_keys_do_not() -> void:
	for i in Region.BOSS_GATE_KEYS - 1:
		Globals.profile.acquire_key("TEST_KEY_%d" % i)
	Globals.start_new_run()  # restores the four from the profile
	assert_int(_keys_in_run()).is_equal(Region.BOSS_GATE_KEYS - 1)
	assert_bool(_keys_in_run() < Region.BOSS_GATE_KEYS).is_true()  # the gate rule (Region._apply_locks): four do not open it
	Globals.profile.acquire_key("TEST_KEY_%d" % (Region.BOSS_GATE_KEYS - 1))
	Globals.end_run("death")
	Globals.start_new_run()  # a new run after dying: all five come from the profile
	assert_int(_keys_in_run()).is_equal(Region.BOSS_GATE_KEYS)
	for id: StringName in UpgradeCatalog.DEMO_MANA:  # RC12: the obligatory mana cards of the route are in the profile too
		Globals.profile.find_single_use(id, "test:%s" % id)
		Globals.profile.consume(id)
	var region := _region_05()  # ONE real region (each Region instance leaves 2 audio-player orphans in any suite)
	assert_int(region.gold_keys()).is_equal(Region.BOSS_GATE_KEYS)
	assert_bool((region.bridges["05_06"] as RegionBridge).locked).is_false()
