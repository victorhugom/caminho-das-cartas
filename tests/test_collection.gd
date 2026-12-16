## M4.3 permanent collection: a new profile owns only the basic card; accepted reward cards are unlocked for good
## (even with a full deck: "send to the collection"); refusing grants nothing; the collection, the 12-card journey
## deck and the 3-slot hand stay separate; the journey the player prepared is remembered. Real Players, real pickups.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const CARD_SCENE := "res://inventory/pickable_items/pickableCard.tscn"
const KEY_SCENE := "res://inventory/pickable_items/pickableGoldKey.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const FIRE := "res://cards/configs/card_config_fire_shoot.tres"
const EARTH := "res://cards/configs/card_config_earth_shoot.tres"
const DIR := "user://_test_collection"

var _holder: Node2D
var _previous_scene: Node
var _saved_profile: PlayerProfile
var _saved_store: ProfileStore
var _saved_dev_deck: bool
var _telemetry_enabled: bool
var _telemetry_dir: String


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	_saved_dev_deck = Globals.playtest_reserve
	_telemetry_enabled = RunTelemetry.enabled
	_telemetry_dir = RunTelemetry.directory
	Globals.profile_store = ProfileStore.new(DIR + "/profile.json")
	Globals.profile_store.legacy_dir = DIR + "/legacy"
	Globals.profile = PlayerProfile.create_new()
	Globals.playtest_reserve = false  # REAL_COLLECTION
	Globals.run = null
	Globals.start_new_run()
	_previous_scene = get_tree().current_scene


func after_test() -> void:
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_holder):
		_holder.free()
	RunTelemetry.enabled = _telemetry_enabled
	RunTelemetry.directory = _telemetry_dir
	RunTelemetry.last_record = {}
	ProfileCatalog.reset_extra()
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


func _pickup(node_name: String, id: String, config_path: String) -> PickableItem:
	var pickable := (load(CARD_SCENE) as PackedScene).instantiate() as PickableItem
	pickable.name = node_name
	pickable.item_id = id
	(pickable as PickableCard).card_config = load(config_path) as CardConfig
	_holder.add_child(pickable)
	return pickable


func _reload() -> PlayerProfile:
	return ProfileStore.new(DIR + "/profile.json").load_profile()


func _fill_deck(player: Player) -> void:
	while not player.run_cards.is_full():
		player.run_cards.acquire(&"wind")


func _unlock_all() -> void:
	for id in ProfileCatalog.collection_ids():
		Globals.profile.unlock_card(id)


# ---- profile -------------------------------------------------------------------------------------------------------


func test_a_new_profile_starts_with_only_the_basic_card() -> void:
	var profile := PlayerProfile.create_new()
	assert_array(profile.collection_ids()).is_equal([&"basic"])
	assert_bool(profile.has_progression()).is_false()
	var cards := Globals.run.cards  # a real-collection run of that profile
	assert_array(cards.owned).is_equal([&"basic"])
	assert_array(cards.equipped_ids()).is_equal([&"basic", &"", &""])


func test_a_loaded_profile_always_owns_the_basic_card_and_legacy_data_unlocks_nothing() -> void:
	var loaded := PlayerProfile.from_dict({"profile_version": 1, "collection": {}})
	assert_array(loaded.collection_ids()).is_equal([&"basic"])
	var no_collection_key := PlayerProfile.from_dict({"profile_version": 1})
	assert_array(no_collection_key.collection_ids()).is_equal([&"basic"])
	assert_bool(Globals.profile_store.backup_legacy([]).is_empty()).is_true()  # legacy files never grant cards


func test_unlocking_is_idempotent_and_never_duplicates() -> void:
	var profile := PlayerProfile.create_new()
	assert_int(profile.unlock_card(&"fire", "A")).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.unlock_card(&"fire", "A")).is_equal(PlayerProfile.Result.ALREADY)  # same spot again
	assert_int(profile.unlock_card(&"fire", "B")).is_equal(PlayerProfile.Result.ALREADY)  # a second spot, same card
	assert_int(int(profile.collection["fire"])).is_equal(1)
	assert_array(profile.collection_ids()).is_equal([&"basic", &"fire"])
	assert_int(profile.unlock_card(&"not_a_card", "C")).is_equal(PlayerProfile.Result.INVALID)


func test_the_collection_is_not_limited_to_the_journey_capacity() -> void:
	for i in 15:
		ProfileCatalog.register_collection(StringName("extra%d" % i))
	var profile := PlayerProfile.create_new()
	for i in 15:
		profile.unlock_card(StringName("extra%d" % i), "spot%d" % i)
	assert_int(profile.collection_ids().size()).is_equal(16)
	var plan := profile.journey_plan()
	assert_int((plan["deck"] as Array).size()).is_equal(PlayerProfile.JOURNEY_CAPACITY)
	assert_bool(profile.journey_is_valid(plan["deck"], plan["hand"])).is_true()
	var too_many: Array[String] = []
	for id in profile.collection_ids():
		too_many.append(String(id))
	assert_int(profile.set_journey(too_many, ["basic", "", ""])).is_equal(PlayerProfile.Result.INVALID)


func test_a_journey_is_validated_stored_and_never_trusted_from_disk() -> void:
	var profile := PlayerProfile.create_new()
	profile.unlock_card(&"fire", "A")
	assert_int(profile.set_journey(["basic", "fire"], ["fire", "", "basic"])).is_equal(PlayerProfile.Result.DONE)
	assert_int(profile.set_journey(["basic", "fire"], ["fire", "", "basic"])).is_equal(PlayerProfile.Result.ALREADY)
	assert_int(profile.set_journey(["basic", "water"], ["basic", "", ""])).is_equal(PlayerProfile.Result.INVALID)  # locked
	assert_int(profile.set_journey(["basic"], ["fire", "", ""])).is_equal(PlayerProfile.Result.INVALID)  # not in deck
	assert_int(profile.set_journey(["basic"], ["basic", "basic", ""])).is_equal(PlayerProfile.Result.INVALID)
	assert_int(profile.set_journey(["basic"], ["basic"])).is_equal(PlayerProfile.Result.INVALID)  # not 3 slots
	assert_array(profile.journey_hand).is_equal(["fire", "", "basic"])  # refused changes left it untouched
	var again := PlayerProfile.from_dict(profile.to_dict())
	assert_array(again.journey_deck).is_equal(["basic", "fire"])
	assert_array(again.journey_hand).is_equal(["fire", "", "basic"])
	var tampered := profile.to_dict()
	tampered["journey"] = {"deck": ["basic", "water"], "hand": ["basic", "", ""]}
	var repaired := PlayerProfile.from_dict(tampered)
	assert_array(repaired.journey_deck).is_empty()
	assert_array(repaired.dropped).contains(["journey"])


func test_a_newly_unlocked_card_joins_a_prepared_journey_that_has_room() -> void:
	var profile := PlayerProfile.create_new()
	profile.set_journey(["basic"], ["basic", "", ""])
	profile.unlock_card(&"fire", "A")
	assert_array(profile.journey_deck).is_equal(["basic", "fire"])


# ---- accepting a reward --------------------------------------------------------------------------------------------


func test_accepting_a_card_with_room_adds_it_to_the_deck_and_unlocks_it_permanently() -> void:
	var player := _enter()
	var outcome := player.collect_pickup(_pickup("Fire", "F1", FIRE))
	assert_int(outcome).is_equal(PickupResolver.Outcome.GRANTED)
	assert_bool(player.run_cards.owned.has(&"fire")).is_true()
	assert_bool(Globals.profile.has_card(&"fire")).is_true()
	assert_bool(_reload().has_card(&"fire")).is_true()  # saved at once, not at some later exit


func test_death_after_a_pickup_keeps_the_card_and_the_next_run_brings_it_along() -> void:
	var player := _enter()
	player.collect_pickup(_pickup("Fire", "F2", FIRE))
	Globals.end_run("death")
	Globals.profile = null  # the game was restarted: the profile is read from disk again
	Globals.start_new_run()
	assert_bool(Globals.current_profile().has_card(&"fire")).is_true()
	assert_array(Globals.run.cards.owned).contains_exactly_in_any_order([&"basic", &"fire"])
	assert_int(Globals.run.collected_spots.size()).is_equal(0)  # run state is gone, the collection is not


func test_a_new_run_resets_the_run_but_not_the_collection_nor_the_keys() -> void:
	var player := _enter()
	var key := (load(KEY_SCENE) as PackedScene).instantiate() as PickableItem
	key.name = "Key"
	key.item_id = "K1"
	_holder.add_child(key)
	player.collect_pickup(key)
	player.collect_pickup(_pickup("Earth", "E0", EARTH))
	Globals.end_run("death")
	Globals.start_new_run()
	var fresh := _enter()
	assert_int(fresh.inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)  # RC11: keys are permanent too
	assert_bool(Globals.profile.has_card(&"earth")).is_true()


func test_a_common_card_spot_is_recurring_and_never_duplicates_the_unlock() -> void:
	var player := _enter()
	player.collect_pickup(_pickup("Fire", "F3", FIRE))
	assert_int(int(Globals.profile.collection["fire"])).is_equal(1)
	Globals.end_run("death")
	Globals.start_new_run()
	var second := _enter()
	var again := _pickup("Fire", "F3", FIRE)
	assert_bool(again.is_queued_for_deletion()).is_false()  # D-106: the spot gives the card again in the next run
	var deck_before := second.run_cards.owned.size()
	assert_int(second.collect_pickup(again)).is_equal(PickupResolver.Outcome.GRANTED)
	assert_int(second.run_cards.owned.size()).is_equal(deck_before + 1)  # it joins the run's deck...
	assert_int(int(Globals.profile.collection["fire"])).is_equal(1)  # ...but the permanent unlock stays single
	assert_array(Globals.profile.collection_ids()).contains_exactly([&"basic", &"fire"])


func test_full_deck_send_to_collection_unlocks_without_touching_the_deck() -> void:
	var player := _enter()
	_fill_deck(player)
	var deck_before := player.run_cards.owned.duplicate()
	var pickable := _pickup("Earth", "E1", EARTH)
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.DECK_FULL)
	assert_bool(player.ritual.is_open).is_true()
	assert_bool(player.ritual._collect_button.visible).is_true()
	player.ritual._on_collect_pressed()
	assert_bool(Globals.profile.has_card(&"earth")).is_true()
	assert_bool(_reload().has_card(&"earth")).is_true()
	assert_array(player.run_cards.owned).is_equal(deck_before)  # deck unchanged, still full
	assert_bool(pickable.is_queued_for_deletion()).is_true()
	assert_bool(Globals.run.is_spot_collected(pickable.run_key())).is_true()
	assert_bool(player.ritual.is_open).is_false()
	assert_object(player.pending_pickup).is_null()
	assert_bool(player.pending_card == &"").is_true()


func test_full_deck_replace_also_unlocks_the_card() -> void:
	var player := _enter()
	_fill_deck(player)
	player.collect_pickup(_pickup("Earth", "E2", EARTH))
	player.ritual._on_replace_clicked(0)
	assert_bool(player.run_cards.owned.has(&"earth")).is_true()
	assert_bool(Globals.profile.has_card(&"earth")).is_true()
	assert_bool(_reload().has_card(&"earth")).is_true()


func test_full_deck_refusing_grants_no_unlock_and_leaves_the_pickup() -> void:
	var player := _enter()
	_fill_deck(player)
	var deck_before := player.run_cards.owned.duplicate()
	var pickable := _pickup("Earth", "E3", EARTH)
	player.collect_pickup(pickable)
	player.ritual._on_refuse_pressed()
	assert_bool(Globals.profile.has_card(&"earth")).is_false()
	assert_bool(_reload().has_card(&"earth")).is_false()
	assert_bool(pickable.is_queued_for_deletion()).is_false()
	assert_array(player.run_cards.owned).is_equal(deck_before)
	assert_bool(Globals.profile.is_spot_claimed("E3")).is_false()  # it can still be taken later


func test_closing_the_menu_with_escape_is_also_a_refusal() -> void:
	var player := _enter()
	_fill_deck(player)
	var pickable := _pickup("Earth", "E4", EARTH)
	player.collect_pickup(pickable)
	player.ritual.close()
	assert_bool(Globals.profile.has_card(&"earth")).is_false()
	assert_bool(pickable.is_queued_for_deletion()).is_false()


func test_a_repeated_card_can_enter_the_deck_but_cannot_be_sent_again() -> void:
	Globals.profile.unlock_card(&"earth", "OLD")
	var player := _enter()
	_fill_deck(player)
	var pickable := _pickup("Earth", "E5", EARTH)
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.DECK_FULL)
	assert_bool(player.ritual._collect_button.visible).is_false()  # nothing to add: max 1 copy
	assert_bool(player.send_pending_to_collection()).is_false()
	assert_int(int(Globals.profile.collection["earth"])).is_equal(1)
	player.ritual._on_replace_clicked(0)  # it may still replace a card of this journey
	assert_int(int(Globals.profile.collection["earth"])).is_equal(1)
	assert_array(Globals.profile.collection_ids()).is_equal([&"basic", &"earth"])
