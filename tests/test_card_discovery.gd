## Polish V0.3: first discovery of a card (reveal) versus a known card (toast), decided by the PERMANENT profile. The
## overlay only presents; these tests also prove it never pauses what it did not pause, never replays after a reload,
## queues simultaneous discoveries and leaves mana alone.
extends GdUnitTestSuite

const PROFILE_DIR := "user://_test_discovery"

var _saved_profile: PlayerProfile
var _saved_store: ProfileStore
var _overlay: CardDiscoveryOverlay


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	Globals.profile_store = ProfileStore.new(PROFILE_DIR + "/profile.json")
	Globals.profile_store.legacy_dir = PROFILE_DIR + "/legacy"
	Globals.profile = PlayerProfile.create_new()
	_overlay = CardDiscoveryOverlay.new()
	_overlay.config = CardDiscoveryConfig.new()
	_overlay.config.duration = 0.8
	add_child(_overlay)


func after_test() -> void:
	get_tree().paused = false
	if is_instance_valid(_overlay):
		_overlay.free()
	Globals.profile = _saved_profile
	Globals.profile_store = _saved_store


func test_a_card_never_collected_before_is_revealed_and_pauses_the_combat() -> void:
	CardReward.unlock(&"fire", "spot_fire")
	assert_bool(_overlay.revealing).is_true()
	assert_array(_overlay.reveals_started).contains_exactly([&"fire"])
	assert_bool(get_tree().paused).is_true()
	await await_signal_on(_overlay, "reveal_finished", [&"fire"], 4000)
	assert_bool(get_tree().paused).is_false()  # what the reveal paused, it restores
	assert_bool(_overlay.revealing).is_false()


func test_the_reveal_swallows_taps_so_nothing_leaks_to_the_game() -> void:
	CardReward.unlock(&"water", "spot_water")
	var stage := _overlay.get_node("Root/Reveal") as Control
	assert_int(stage.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)


func test_a_known_card_only_shows_a_toast_and_never_pauses() -> void:
	CardReward.unlock(&"fire", "spot_fire")
	await await_signal_on(_overlay, "reveal_finished", [&"fire"], 4000)
	CardReward.unlock(&"fire", "spot_fire_again")  # a common card is a recurring reward: already in the collection
	assert_array(_overlay.reveals_started).contains_exactly([&"fire"])  # not revealed again
	assert_bool(get_tree().paused).is_false()
	assert_int(_overlay.get_node("Root/Toasts").get_child_count()).is_equal(1)
	assert_int(Globals.current_profile().collection["fire"]).is_equal(1)  # never duplicated


func test_after_save_and_load_the_first_discovery_is_not_replayed() -> void:
	CardReward.unlock(&"earth", "spot_earth")
	await await_signal_on(_overlay, "reveal_finished", [&"earth"], 4000)
	Globals.profile = Globals.profile_store.load_profile()  # what a restart does
	_overlay.reveals_started.clear()  # a new session of the HUD
	CardReward.unlock(&"earth", "spot_earth_2")
	assert_array(_overlay.reveals_started).is_empty()
	assert_int(_overlay.get_node("Root/Toasts").get_child_count()).is_equal(1)


func test_simultaneous_discoveries_are_revealed_one_at_a_time_and_none_is_lost() -> void:
	CardReward.unlock(&"fire", "a")
	CardReward.unlock(&"water", "b")
	CardReward.unlock(&"earth", "c")
	assert_array(_overlay.reveals_started).contains_exactly([&"fire"])  # only one on stage; two wait
	await await_signal_on(_overlay, "reveal_finished", [&"earth"], 8000)
	assert_array(_overlay.reveals_started).contains_exactly([&"fire", &"water", &"earth"])
	assert_bool(get_tree().paused).is_false()


func test_it_never_unpauses_a_tree_someone_else_paused() -> void:
	get_tree().paused = true  # e.g. the inventory/ritual is open
	CardReward.unlock(&"fire", "spot_fire")
	await await_signal_on(_overlay, "reveal_finished", [&"fire"], 4000)
	assert_bool(get_tree().paused).is_true()


func test_pausing_the_combat_is_configurable() -> void:
	_overlay.config.pause_combat = false
	CardReward.unlock(&"fire", "spot_fire")
	assert_bool(_overlay.revealing).is_true()
	assert_bool(get_tree().paused).is_false()


func test_the_reveal_does_not_touch_mana_or_the_deck() -> void:
	Globals.run = RunState.new_run()
	var mana_before := Globals.run.mana.current
	var owned_before := Globals.run.cards.owned.size()
	CardReward.unlock(&"fire", "spot_fire")
	await await_signal_on(_overlay, "reveal_finished", [&"fire"], 4000)
	assert_float(Globals.run.mana.current).is_equal(mana_before)
	assert_int(Globals.run.cards.owned.size()).is_equal(owned_before)  # the overlay never adds a card
	Globals.run = null


func test_the_beats_always_add_up_to_the_configured_duration() -> void:
	var config := CardDiscoveryConfig.new()
	for seconds in [0.8, 2.0, 3.5]:
		config.duration = seconds
		var total := 0.0
		for beat in config.beats():
			total += beat
		assert_float(total).is_equal_approx(seconds, 0.001)


func test_an_unknown_id_shows_nothing() -> void:
	CardDiscoveryOverlay.announce(&"not_a_card", true)
	assert_bool(_overlay.revealing).is_false()
	assert_int(_overlay.get_node("Root/Toasts").get_child_count()).is_equal(0)
