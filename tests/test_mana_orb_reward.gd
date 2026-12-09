## M4.5 alternative reward: the spot of a permanent upgrade that is already taken pays a mana orb (+10 MP, never the
## maximum, once per run, not consumed at full mana, not back after a scene reload, back in the next run).
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const CARD_SCENE := "res://inventory/pickable_items/pickableCard.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const DIR := "user://_test_mana_orb"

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


func _spot(spot := "UP_V") -> PickableCard:
	var pickable := (load(CARD_SCENE) as PackedScene).instantiate() as PickableCard
	pickable.name = "Spot_%s" % spot
	pickable.item_id = spot
	pickable.single_use_id = UpgradeCatalog.VITALITY
	_holder.add_child(pickable)
	return pickable


## the permanent card of the spot was already taken and used in an earlier run
func _take_the_card_in_an_earlier_run() -> void:
	Globals.profile.find_single_use(UpgradeCatalog.VITALITY, "UP_V")
	Globals.profile.consume(UpgradeCatalog.VITALITY)
	Globals.start_new_run()


func test_a_fresh_spot_still_gives_the_card_not_the_orb() -> void:
	var player := _enter()
	var pickable := _spot()
	assert_str(pickable.inventory_item.display_name).is_equal(UpgradeCatalog.display_name(UpgradeCatalog.VITALITY))
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.UPGRADE_FOUND)


func test_the_taken_spot_shows_and_pays_an_orb_of_3_units_without_raising_the_capacity() -> void:
	_take_the_card_in_an_earlier_run()
	var player := _enter()
	var pickable := _spot()
	assert_str(pickable.inventory_item.display_name).is_equal("Orbe de mana")
	player.mana.set_capacity(10.0)
	player.mana.current = 2.0
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.MANA_ORB)
	assert_float(player.mana.current).is_equal(5.0)
	assert_float(player.mana.maximum).is_equal(10.0)  # recovers, never raises the capacity
	assert_float(player.mana.recovered_orbs).is_equal(3.0)
	assert_bool(pickable.is_queued_for_deletion()).is_true()
	assert_int(player.run_cards.owned.count(UpgradeCatalog.VITALITY)).is_equal(0)  # never the card again


func test_a_nearly_full_pool_takes_only_what_fits() -> void:
	_take_the_card_in_an_earlier_run()
	var player := _enter()
	player.mana.current = 1.5
	player.collect_pickup(_spot())
	assert_float(player.mana.current).is_equal(3.0)
	assert_float(player.mana.recovered_orbs).is_equal(1.5)


func test_with_full_mana_the_orb_is_not_consumed_and_waits_in_the_world() -> void:
	_take_the_card_in_an_earlier_run()
	var player := _enter()
	var pickable := _spot()
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.MANA_ORB_FULL)
	assert_bool(pickable.is_queued_for_deletion()).is_false()
	assert_bool(Globals.run.is_spot_collected(pickable.run_key())).is_false()
	assert_str(pickable.interactable.interact_message).contains("Mana cheia")
	player.mana.set_capacity(10.0)
	player.mana.current = 5.0  # later, with room, it can be taken
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.MANA_ORB)
	assert_float(player.mana.current).is_equal(8.0)


func test_the_orb_does_not_come_back_when_the_scene_reloads_but_returns_in_the_next_run() -> void:
	_take_the_card_in_an_earlier_run()
	var player := _enter()
	player.mana.current = 0.0
	player.collect_pickup(_spot())
	player.mana.current = 0.0
	var again := _enter()  # leaving the level and coming back, same run
	var spot := _spot()
	assert_bool(spot.is_queued_for_deletion()).is_true()  # no infinite recovery by reloading
	assert_float(again.mana.current).is_equal(0.0)
	Globals.end_run("death")
	Globals.start_new_run()
	_enter()
	assert_bool(_spot().is_queued_for_deletion()).is_false()  # a new run: the spot pays again


func test_the_message_and_the_catalog_of_outcomes_name_the_orb() -> void:
	var item := InventoryItem.new()
	item.display_name = "Orbe de mana"
	assert_str(PickupResolver.message(PickupResolver.Outcome.MANA_ORB, item)).is_equal("+3 de mana")
	assert_str(PickupResolver.message(PickupResolver.Outcome.MANA_ORB_FULL, item)).contains("Mana cheia")
	assert_float(AbilityTuning.MANA_ORB_AMOUNT).is_equal(3.0)
