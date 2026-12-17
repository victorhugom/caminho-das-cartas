## M4.4 upgrade cards with a REAL Player: find (pickup) -> keep -> equip -> hold the key -> applied at once -> kept
## after death/victory/new run, with the real HUD, the real atomic profile store and an isolated profile folder.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const CARD_SCENE := "res://inventory/pickable_items/pickableCard.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const DIR := "user://_test_upgrade_player"
const HOLD_FRAMES := 40  # 0.5 s at 60 physics ticks/s is 30 frames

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
	# finding an upgrade for the first time plays the discovery reveal, which pauses the world by design (Polish V0.3):
	# these tests are about the HOLD, so the reveal is configured not to pause here
	player.ability_hud.card_discovery.config.pause_combat = false
	return player


func _upgrade_pickup(id: StringName, spot: String) -> PickableCard:
	var pickable := (load(CARD_SCENE) as PackedScene).instantiate() as PickableCard
	pickable.name = "Up_%s" % spot
	pickable.item_id = spot
	pickable.single_use_id = id
	_holder.add_child(pickable)
	return pickable


func _reload() -> PlayerProfile:
	return ProfileStore.new(DIR + "/profile.json").load_profile()


## picks the card up and puts it in slot 2 (index 1), as the player would in the deck screen
## RC12: capacity cards (life/mana) are applied on collection, so the hold-to-use flow is exercised with Agility, or with a
## capacity card an OLDER save still holds as FOUND (recorded by the previous version, never used): that one is put in
## the profile and the reserve directly, exactly as the old pickup left it.
func _find_and_equip(player: Player, id: StringName, spot: String) -> void:
	if UpgradeCatalog.applies_on_collect(id):
		Globals.profile.find_single_use(id, spot)
		Globals.save_profile()
		player.run_cards.acquire(id)
	else:
		player.collect_pickup(_upgrade_pickup(id, spot))
	var unit := player.run_cards.owned.find(id)
	assert_int(unit).is_greater_equal(0)
	player.run_cards.equip(unit, 1)


func _hold(player: Player, slot: int, frames := HOLD_FRAMES) -> void:
	player.press_slot(slot)
	for i in frames:
		await get_tree().physics_frame


# ---- discover and keep ---------------------------------------------------------------------------------------------


func test_finding_the_card_records_it_saves_it_and_it_is_in_the_deck_but_not_used() -> void:
	var player := _enter()
	var outcome := player.collect_pickup(_upgrade_pickup(UpgradeCatalog.AGILITY, "UP_G"))
	assert_int(outcome).is_equal(PickupResolver.Outcome.UPGRADE_FOUND)
	assert_bool(Globals.profile.is_found(UpgradeCatalog.AGILITY)).is_true()
	assert_bool(player.run_cards.owned.has(UpgradeCatalog.AGILITY)).is_true()
	assert_bool(_reload().is_found(UpgradeCatalog.AGILITY)).is_true()  # on disk right away
	assert_int(player.run.health_max).is_equal(6)  # finding is not using: nothing changed yet


func test_the_same_card_cannot_be_found_twice_in_any_spot() -> void:
	var player := _enter()
	player.collect_pickup(_upgrade_pickup(UpgradeCatalog.AGILITY, "UP_G"))
	var again := player.collect_pickup(_upgrade_pickup(UpgradeCatalog.AGILITY, "UP_G2"))
	assert_int(again).is_equal(PickupResolver.Outcome.MANA_ORB_FULL)  # no second card: the spot is an orb (full mana)
	assert_int(player.run_cards.owned.count(UpgradeCatalog.AGILITY)).is_equal(1)


func test_a_found_card_not_used_yet_comes_back_in_the_next_run() -> void:
	var player := _enter()
	player.collect_pickup(_upgrade_pickup(UpgradeCatalog.AGILITY, "UP_G"))
	Globals.start_new_run()  # died / left: a new journey starts
	var next := _enter()
	assert_bool(next.run_cards.owned.has(UpgradeCatalog.AGILITY)).is_true()


func test_with_a_full_deck_the_card_stays_in_the_world_and_nothing_is_recorded() -> void:
	var player := _enter()
	while not player.run_cards.is_full():
		player.run_cards.acquire(&"wind")
	var outcome := player.collect_pickup(_upgrade_pickup(UpgradeCatalog.AGILITY, "UP_G"))
	assert_int(outcome).is_equal(PickupResolver.Outcome.NO_ROOM)
	assert_bool(Globals.profile.is_found(UpgradeCatalog.AGILITY)).is_false()


func test_a_failed_pickup_save_leaves_the_card_in_the_world() -> void:
	var player := _enter()
	Globals.profile_store.fail_step = "write_tmp"
	player.collect_pickup(_upgrade_pickup(UpgradeCatalog.VITALITY, "UP_V"))
	Globals.profile_store.fail_step = ""
	assert_bool(Globals.profile.is_found(UpgradeCatalog.VITALITY)).is_false()
	assert_bool(player.run_cards.owned.has(UpgradeCatalog.VITALITY)).is_false()


# ---- use ------------------------------------------------------------------------------------------------------------


func test_holding_the_key_applies_vitality_at_once_updates_the_hearts_and_consumes_the_card() -> void:
	var player := _enter()
	_find_and_equip(player, UpgradeCatalog.VITALITY, "UP_V")
	player.health.current_health = 4
	await _hold(player, 1)
	assert_int(player.upgrades_activated).is_equal(1)
	assert_int(player.health.max_health).is_equal(7)
	assert_int(player.health.current_health).is_equal(5)  # 4 + only the 1 new sphere
	assert_int(Hud.health_bar.get_child_count()).is_equal(3)  # the 7th sphere opens a third (partial) triangle
	assert_bool(Globals.profile.is_consumed(UpgradeCatalog.VITALITY)).is_true()
	assert_bool(player.run_cards.owned.has(UpgradeCatalog.VITALITY)).is_false()  # the slot and the space are free
	assert_bool(_reload().is_consumed(UpgradeCatalog.VITALITY)).is_true()


func test_releasing_before_half_a_second_cancels_and_uses_nothing() -> void:
	var player := _enter()
	_find_and_equip(player, UpgradeCatalog.VITALITY, "UP_V")
	player.press_slot(1)
	for i in 10:
		await get_tree().physics_frame
	assert_float(player.upgrade_activator.progress()).is_greater(0.0)
	player.upgrade_activator.release(1)
	for i in HOLD_FRAMES:
		await get_tree().physics_frame
	assert_int(player.upgrades_activated).is_equal(0)
	assert_int(player.health.max_health).is_equal(6)
	assert_bool(Globals.profile.is_found(UpgradeCatalog.VITALITY)).is_true()
	assert_bool(player.run_cards.owned.has(UpgradeCatalog.VITALITY)).is_true()


## RC11: the capacity card is applied the moment it is collected (no slot, no equipping, no hold)
func test_arcane_expansion_grows_the_mana_bar_by_one_empty_unit_on_collection() -> void:
	var player := _enter()
	player.mana.current = 2.0
	player.collect_pickup(_upgrade_pickup(UpgradeCatalog.ARCANE, "UP_A"))
	assert_float(player.mana.maximum).is_equal(AbilityTuning.MAX_MANA + 1.0)
	assert_float(player.mana.current).is_equal(2.0)  # the balance is kept: nothing is granted, the new unit starts empty
	assert_bool(player.run_cards.owned.has(UpgradeCatalog.ARCANE)).is_false()  # never takes a hand/deck slot
	player.ability_hud._refresh()
	assert_int(player.ability_hud.mana_orbs.count).is_equal(4)


func test_agility_speeds_the_walk_5_percent_and_never_touches_the_dash() -> void:
	var player := _enter()
	var walk: Variant = player.walk_speed
	var dash_speed: Variant = player.dash_speed
	var dash_cooldown: Variant = player.dash_cooldown
	var dash_duration: Variant = player.dash_duration
	_find_and_equip(player, UpgradeCatalog.AGILITY, "UP_G")
	await _hold(player, 1)
	assert_float(player.walk_speed).is_equal_approx(float(walk) * 1.05, 0.001)
	assert_float(player.speed).is_equal_approx(float(walk) * 1.05, 0.001)
	assert_float(float(player.dash_speed)).is_equal(float(dash_speed))
	assert_float(float(player.dash_cooldown)).is_equal(float(dash_cooldown))
	assert_float(float(player.dash_duration)).is_equal(float(dash_duration))


func test_the_speed_is_not_reapplied_by_loading_scenes() -> void:
	var player := _enter()
	var walk: Variant = player.walk_speed
	_find_and_equip(player, UpgradeCatalog.AGILITY, "UP_G")
	await _hold(player, 1)
	for scene in 4:
		var next := _enter()  # a scene change: the Player is created again and reads the run
		assert_float(next.walk_speed).is_equal_approx(float(walk) * 1.05, 0.001)  # 168, never 176.4 / 185.2 ...


func test_a_failed_save_while_using_consumes_nothing_and_the_retry_works() -> void:
	var player := _enter()
	_find_and_equip(player, UpgradeCatalog.VITALITY, "UP_V")
	Globals.profile_store.fail_step = "replace"
	await _hold(player, 1)
	Globals.profile_store.fail_step = ""
	assert_int(player.health.max_health).is_equal(6)
	assert_bool(Globals.profile.is_consumed(UpgradeCatalog.VITALITY)).is_false()
	assert_bool(player.run_cards.owned.has(UpgradeCatalog.VITALITY)).is_true()
	await _hold(player, 1)
	assert_int(player.health.max_health).is_equal(7)


# ---- keep ------------------------------------------------------------------------------------------------------------


func test_the_benefit_persists_after_death_victory_and_a_new_journey() -> void:
	var player := _enter()
	_find_and_equip(player, UpgradeCatalog.VITALITY, "UP_V")
	await _hold(player, 1)
	Globals.end_run("death")
	Globals.start_new_run()
	var next := _enter()
	assert_int(next.health.max_health).is_equal(7)
	assert_int(next.health.current_health).is_equal(7)
	assert_bool(next.run_cards.owned.has(UpgradeCatalog.VITALITY)).is_false()  # consumed once, not given again
	Globals.end_run("victory")
	Globals.start_new_run()
	assert_int(_enter().health.max_health).is_equal(7)  # after a victory too, and after a reload from disk
	Globals.profile = _reload()
	Globals.start_new_run()
	assert_int(_enter().health.max_health).is_equal(7)
