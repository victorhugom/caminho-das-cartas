## M4.3 journey preparation: the permanent collection, the 12-card journey deck and the 3-slot hand stay separate; the
## collection panel takes unlocked cards in and out of the journey; the journey the player prepared is remembered;
## the start mode (dev deck / real collection) is explicit and reported by the telemetry.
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


# ---- journey preparation -------------------------------------------------------------------------------------------


func _prepare() -> DeckManager:
	_unlock_all()
	Globals.start_new_run()
	var player := _enter()
	player.run.build_confirmed = false
	var screen := player.deck_manager
	screen.open()
	screen._place_all(false)
	return screen


func test_the_collection_panel_takes_cards_in_and_out_of_the_journey_without_losing_any() -> void:
	var screen := _prepare()
	var cards := screen.player.run_cards
	assert_int(cards.owned.size()).is_equal(6)
	screen.open_collection()
	assert_bool(screen.collection_open).is_true()
	assert_bool(screen.toggle_in_journey(&"wind")).is_true()  # leaves the journey
	assert_bool(cards.owned.has(&"wind")).is_false()
	assert_bool(Globals.profile.has_card(&"wind")).is_true()  # but never leaves the collection
	assert_bool(screen.toggle_in_journey(&"wind")).is_true()  # and comes back
	assert_bool(cards.owned.has(&"wind")).is_true()
	assert_bool(screen.toggle_in_journey(&"nope")).is_false()


func test_the_collection_panel_marks_new_cards_and_examining_clears_them() -> void:
	var screen := _prepare()
	Globals.profile.examined.clear()
	Globals.profile.ensure_baseline()
	screen.open_collection()
	assert_bool(screen._collection_tiles[&"earth"].get_node("NewBadge").visible).is_true()
	assert_bool(screen._collection_tiles[&"basic"].get_node("NewBadge").visible).is_false()
	assert_str(screen.collection_button.text).contains("5 nova")
	screen._tile_tooltip(&"earth")
	assert_bool(screen._collection_tiles[&"earth"].get_node("NewBadge").visible).is_false()
	assert_bool(Globals.profile.is_new_card(&"earth")).is_false()
	assert_bool(ProfileStore.new(DIR + "/profile.json").load_profile().is_new_card(&"earth")).is_false()  # saved at once
	assert_str(screen.collection_button.text).contains("4 nova")


func test_the_journey_deck_refuses_cards_beyond_its_capacity_and_says_so() -> void:
	var screen := _prepare()
	var cards := screen.player.run_cards
	screen.open_collection()
	for id: StringName in [&"wind", &"earth", &"life"]:
		screen.toggle_in_journey(id)
	cards.capacity = cards.owned.size()  # a full journey (the real capacity is 12; the collection has 6 cards today)
	assert_bool(screen.toggle_in_journey(&"earth")).is_false()
	assert_int(screen.journey_denials).is_equal(1)
	assert_int(cards.owned.size()).is_equal(cards.capacity)
	assert_str(screen.last_message).contains("cheia")
	assert_int(Globals.profile.collection_ids().size()).is_equal(6)


func test_removing_a_card_from_the_journey_empties_its_slot_and_keeps_the_others() -> void:
	var screen := _prepare()
	var cards := screen.player.run_cards
	cards.reset_build([&"basic", &"fire", &"water"], [&"wind", &"earth", &"life"], 5)
	screen.toggle_in_journey(&"basic")
	assert_array(cards.equipped_ids()).is_equal([&"", &"fire", &"water"])
	assert_array(cards.owned).is_equal([&"fire", &"water", &"wind", &"earth", &"life"])
	screen.toggle_in_journey(&"fire")
	assert_array(cards.equipped_ids()).is_equal([&"", &"", &"water"])


func test_the_three_slots_are_filled_from_the_collection_and_the_journey_is_remembered() -> void:
	var screen := _prepare()
	var cards := screen.player.run_cards
	screen.open_collection()
	screen.toggle_in_journey(&"basic")
	screen.toggle_in_journey(&"life")
	screen.close_collection()
	var units: Array[int] = []
	for id: StringName in [&"water", &"earth", &"fire"]:
		units.append(cards.owned.find(id))
	for slot in 3:
		screen.drop(units[slot], slot)
	assert_array(cards.equipped_ids()).is_equal([&"water", &"earth", &"fire"])
	screen._on_confirm_pressed()
	var saved := _reload()
	assert_array(saved.journey_hand).is_equal(["water", "earth", "fire"])
	assert_array(saved.journey_deck).contains_exactly_in_any_order(["fire", "water", "wind", "earth"])
	Globals.profile = null  # restart the game: the next real run starts with what the player prepared
	Globals.start_new_run()
	assert_array(Globals.run.cards.equipped_ids()).is_equal([&"water", &"earth", &"fire"])
	assert_array(Globals.run.cards.owned).contains_exactly_in_any_order([&"fire", &"water", &"wind", &"earth"])
	assert_bool(Globals.current_profile().has_card(&"basic")).is_true()  # left out of the journey, still owned


func test_the_collection_is_only_reachable_while_preparing_the_journey() -> void:
	_unlock_all()
	Globals.start_new_run()
	var player := _enter()
	player.deck_manager.open_collection()  # the screen is not open (exploring / combat): nothing happens
	assert_bool(player.deck_manager.collection_open).is_false()
	player.run.build_confirmed = false
	player.deck_manager.open()
	player.run.build_confirmed = true  # the journey started
	player.deck_manager.toggle_start_mode()
	assert_int(Globals.start_mode).is_equal(Globals.StartMode.REAL_COLLECTION)  # the mode cannot change mid-run


func test_the_ritual_still_draws_only_from_the_journey_deck() -> void:
	_unlock_all()
	Globals.start_new_run()
	var player := _enter()
	player.run_cards.reset_build([&"basic", &"", &""], [&"fire", &"water", &"wind", &"earth"], 9)
	var round_one := player.run_cards.open_draw()
	assert_int(round_one["result"]).is_equal(RunCardState.Result.OK)
	assert_bool(round_one["created"]).is_true()
	assert_int(player.run_cards.draw.options.size()).is_greater(0)
	for unit in player.run_cards.draw.options:
		assert_bool(unit >= 0 and unit < player.run_cards.owned.size()).is_true()
		assert_bool(player.run_cards.equipped.has(unit)).is_false()
	assert_bool(player.run_cards.hand_has_shot()).is_true()  # no build unable to fight


# ---- start mode and telemetry --------------------------------------------------------------------------------------


func test_the_start_mode_is_explicit_and_the_toggle_rebuilds_an_unstarted_run() -> void:
	Globals.playtest_reserve = true
	Globals.start_new_run()
	assert_int(Globals.start_mode).is_equal(Globals.StartMode.DEV_DECK)
	assert_int(Globals.run.cards.owned.size()).is_equal(8)
	Globals.run.build_confirmed = false
	Globals.switch_start_mode(Globals.StartMode.REAL_COLLECTION)
	assert_array(Globals.run.cards.owned).is_equal([&"basic"])
	assert_array(Globals.run.cards.equipped_ids()).is_equal([&"basic", &"", &""])
	Globals.run.build_confirmed = true
	Globals.switch_start_mode(Globals.StartMode.DEV_DECK)  # a started run keeps its cards, only the next one changes
	assert_array(Globals.run.cards.owned).is_equal([&"basic"])


func test_the_telemetry_record_tells_the_start_mode_and_the_profile_state() -> void:
	RunTelemetry.directory = DIR
	RunTelemetry.enabled = true
	RunTelemetry.begin(Globals.run, Globals.run_context())
	var fresh := RunTelemetry.finish("death", Globals.run.mana)
	assert_str(fresh["start_mode"]).is_equal("real_collection")
	assert_str(fresh["profile_state"]).is_equal("new")
	Globals.profile.unlock_card(&"fire", "T1")
	Globals.playtest_reserve = true
	RunTelemetry.begin(Globals.run, Globals.run_context())
	RunTelemetry.journey([&"basic", &"fire"], [&"basic", &"fire", &""])
	var later := RunTelemetry.finish("death", Globals.run.mana)
	assert_str(later["start_mode"]).is_equal("dev_deck")
	assert_str(later["profile_state"]).is_equal("with_progression")
	assert_int(later["collection_at_start"]).is_equal(2)
	assert_array(later["journey"]["deck"]).is_equal([&"basic", &"fire"])
	for file_name in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file_name)
