## M4.1 collection state: run-scoped keys/pickups (a new run brings them back, scene changes keep them), no more
## `inventory_data.tres`, and a named outcome for every pickup (nothing lost silently). Real Players + real pickups.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const CARD_SCENE := "res://inventory/pickable_items/pickableCard.tscn"
const KEY_SCENE := "res://inventory/pickable_items/pickableGoldKey.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const DUNGEON_2 := "res://levels/dungeons/dungeon_2.tscn"
const FIRE := "res://cards/configs/card_config_fire_shoot.tres"
const EARTH := "res://cards/configs/card_config_earth_shoot.tres"
const DOUBLE := "res://cards/configs/card_config_basic_shoot_double.tres"
const SAUSAGE := "res://cards/configs/card_config_transform_sausage.tres"
const PROFILE_DIR := "user://_test_pickups"
const LEGACY := "user://inventory_data.tres"

var _holder: Node2D
var _previous_scene: Node
var _saved_profile: PlayerProfile
var _saved_store: ProfileStore


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	Globals.profile_store = ProfileStore.new(PROFILE_DIR + "/profile.json")
	Globals.profile_store.legacy_dir = PROFILE_DIR + "/legacy"
	Globals.profile = PlayerProfile.create_new()
	Globals.run = null
	Globals.playtest_reserve = true
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_DECK)
	_previous_scene = get_tree().current_scene


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_holder):
		_holder.free()
	Globals.run = null
	Globals.profile = _saved_profile
	Globals.profile_store = _saved_store
	for sub in ["", "/legacy"]:
		if DirAccess.dir_exists_absolute(PROFILE_DIR + sub):
			for f in DirAccess.get_files_at(PROFILE_DIR + sub):
				DirAccess.remove_absolute(PROFILE_DIR + sub + "/" + f)
	DirAccess.remove_absolute(PROFILE_DIR + "/legacy")
	DirAccess.remove_absolute(PROFILE_DIR)


func _enter(scene_path: String) -> Player:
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


func _pickup(scene: String, node_name: String, id: String, config_path := "") -> PickableItem:
	var pickable := (load(scene) as PackedScene).instantiate() as PickableItem
	pickable.name = node_name
	pickable.item_id = id
	if config_path != "":
		(pickable as PickableCard).card_config = load(config_path) as CardConfig
	_holder.add_child(pickable)
	return pickable


func _legacy_hash() -> String:
	return FileAccess.get_sha256(LEGACY) if FileAccess.file_exists(LEGACY) else ""


func _fill_deck(player: Player) -> void:
	while not player.run_cards.is_full():
		player.run_cards.acquire(&"fire")


func test_a_collected_card_returns_with_a_new_run_but_a_key_stays_acquired_for_good() -> void:
	var player := _enter(DUNGEON_1)
	var key := _pickup(KEY_SCENE, "Key", "K1")
	var card := _pickup(CARD_SCENE, "Card", "C1", FIRE)
	assert_int(player.collect_pickup(key)).is_equal(PickupResolver.Outcome.GRANTED)
	assert_int(player.collect_pickup(card)).is_equal(PickupResolver.Outcome.GRANTED)
	assert_int(player.inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)
	# the same run, a new scene (leaving the level and coming back): still collected, key still carried
	var again := _enter(DUNGEON_1)
	var key2 := _pickup(KEY_SCENE, "Key", "K1")
	assert_bool(key2.is_queued_for_deletion()).is_true()
	assert_int(again.inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)
	# dying and starting over: the run's collected spots are cleared (the card is back), but the KEY is permanent in the
	# profile (RC11): it stays acquired, is not offered again and is still carried
	Globals.end_run()
	var fresh := _enter(DUNGEON_1)
	var key3 := _pickup(KEY_SCENE, "Key", "K1")
	assert_bool(key3.is_queued_for_deletion()).is_true()
	assert_int(fresh.inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)
	assert_int(Globals.run.collected_spots.size()).is_equal(0)
	assert_bool(_pickup(CARD_SCENE, "Card", "C1", FIRE).is_queued_for_deletion()).is_false()


func test_duplicate_or_missing_ids_never_hide_another_pickup() -> void:
	var player := _enter(DUNGEON_2)
	var a := _pickup(CARD_SCENE, "PickableCard", "SAME", FIRE)
	var b := _pickup(CARD_SCENE, "PickableCard2", "SAME", EARTH)
	var no_id := _pickup(KEY_SCENE, "PickableGoldKey", "")
	assert_bool(no_id.run_key().ends_with("|PickableGoldKey")).is_true()  # a missing id still gets a usable key
	player.collect_pickup(a)
	assert_bool(b.is_queued_for_deletion()).is_false()  # collecting A (same id) never took B with it
	_enter(DUNGEON_2)
	var b2 := _pickup(CARD_SCENE, "PickableCard2", "SAME", EARTH)
	var key2 := _pickup(KEY_SCENE, "PickableGoldKey", "")
	# common cards and keys are recurring rewards (D-106): a spot claimed in an earlier run is there again, and a
	# duplicated id is a DATA defect anyway (tests/test_item_ids.gd keeps the scenes free of them)
	assert_bool(b2.is_queued_for_deletion()).is_false()
	assert_bool(key2.is_queued_for_deletion()).is_false()


func test_inventory_no_longer_writes_the_legacy_file() -> void:
	var before := _legacy_hash()
	var player := _enter(DUNGEON_1)
	player.collect_pickup(_pickup(KEY_SCENE, "Key", "K9"))
	player.collect_pickup(_pickup(CARD_SCENE, "Card", "C9", FIRE))
	assert_str(_legacy_hash()).is_equal(before)


func test_outcome_valid_card_is_granted_into_the_deck() -> void:
	var player := _enter(DUNGEON_1)
	var owned := player.run_cards.owned.size()
	var outcome := player.collect_pickup(_pickup(CARD_SCENE, "Earth", "E1", EARTH))
	assert_int(outcome).is_equal(PickupResolver.Outcome.GRANTED)
	assert_int(player.run_cards.owned.size()).is_equal(owned + 1)
	assert_bool(player.run_cards.owned.has(&"earth")).is_true()


func test_outcome_not_implemented_card_stays_in_the_world() -> void:
	var player := _enter(DUNGEON_1)
	var pickable := _pickup(CARD_SCENE, "Double", "D1", DOUBLE)
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.NOT_IMPLEMENTED)
	assert_bool(pickable.is_queued_for_deletion()).is_false()
	assert_str(pickable.interactable.interact_message).contains("em breve")
	assert_bool(Globals.run.is_spot_collected(pickable.run_key())).is_false()


func test_outcome_reserved_salsicha_is_recorded_in_the_profile_once() -> void:
	var player := _enter(DUNGEON_1)
	var pickable := _pickup(CARD_SCENE, "Sausage", "S1", SAUSAGE)
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.RESERVED)
	assert_bool(pickable.is_queued_for_deletion()).is_true()
	assert_bool(Globals.profile.is_found(&"unlock_monster")).is_true()
	assert_bool(Globals.profile.is_consumed(&"unlock_monster")).is_false()  # M5 uses it, not M4.1
	assert_bool(FileAccess.file_exists(PROFILE_DIR + "/profile.json")).is_true()
	# a later run: the spot is already claimed, so nothing is granted again
	Globals.end_run()
	_enter(DUNGEON_1)
	var again := _pickup(CARD_SCENE, "Sausage", "S1", SAUSAGE)
	assert_bool(again.is_queued_for_deletion()).is_true()
	assert_array(Globals.profile.found).contains_exactly(["unlock_monster"])


func test_outcome_config_error_when_the_card_resource_is_missing() -> void:
	var player := _enter(DUNGEON_1)
	var pickable := _pickup(CARD_SCENE, "Broken", "B1")
	pickable.inventory_item.resouce = null
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.CONFIG_ERROR)
	assert_bool(pickable.is_queued_for_deletion()).is_false()


func test_deck_full_refuse_leaves_the_pickup_in_the_world() -> void:
	var player := _enter(DUNGEON_1)
	_fill_deck(player)
	var pickable := _pickup(CARD_SCENE, "Earth", "E2", EARTH)
	assert_int(player.collect_pickup(pickable)).is_equal(PickupResolver.Outcome.DECK_FULL)
	assert_object(player.pending_pickup).is_same(pickable)
	assert_bool(player.ritual.is_open).is_true()
	player.ritual.close()  # refuse
	assert_object(player.pending_pickup).is_null()
	assert_bool(pickable.is_queued_for_deletion()).is_false()
	assert_bool(Globals.run.is_spot_collected(pickable.run_key())).is_false()
	assert_int(player.run_cards.owned.size()).is_equal(AbilityTuning.INVENTORY_CAPACITY)


func test_deck_full_replace_consumes_the_pickup_and_adds_the_card() -> void:
	var player := _enter(DUNGEON_1)
	_fill_deck(player)
	var pickable := _pickup(CARD_SCENE, "Earth", "E3", EARTH)
	player.collect_pickup(pickable)
	player.ritual._on_replace_clicked(0)
	assert_object(player.pending_pickup).is_null()
	assert_bool(pickable.is_queued_for_deletion()).is_true()
	assert_bool(Globals.run.is_spot_collected(pickable.run_key())).is_true()
	assert_int(player.run_cards.owned.size()).is_equal(AbilityTuning.INVENTORY_CAPACITY)
	assert_bool(player.run_cards.owned.has(&"earth")).is_true()


func test_classify_covers_every_outcome_without_a_scene() -> void:
	var run := Globals.run
	var profile := PlayerProfile.create_new()
	var card := InventoryItem.new()
	card.item_type = Enums.ITEM_TYPE.Card
	card.resouce = load(FIRE)
	assert_int(PickupResolver.classify(card, "S", run, profile)).is_equal(PickupResolver.Outcome.GRANTED)
	card.resouce = load(SAUSAGE)
	assert_int(PickupResolver.classify(card, "S", run, profile)).is_equal(PickupResolver.Outcome.RESERVED)
	profile.find_single_use(&"unlock_monster", "S")
	assert_int(PickupResolver.classify(card, "S", run, profile)).is_equal(PickupResolver.Outcome.ALREADY_UNLOCKED)
	card.resouce = load(DOUBLE)
	assert_int(PickupResolver.classify(card, "S", run, profile)).is_equal(PickupResolver.Outcome.NOT_IMPLEMENTED)
	assert_int(PickupResolver.classify(null, "S", run, profile)).is_equal(PickupResolver.Outcome.CONFIG_ERROR)
	var other := InventoryItem.new()
	other.item_type = 99 as Enums.ITEM_TYPE
	assert_int(PickupResolver.classify(other, "S", run, profile)).is_equal(PickupResolver.Outcome.CONFIG_ERROR)
