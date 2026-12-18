## RC11: the mana-capacity card ("Expansao Arcana"). Collected with the initial capacity of 3 it gives capacity 4 at once
## and the HUD shows the 4th (empty) sphere; each valid acquisition is exactly +1 up to the ceiling of 10; no double grant;
## it never takes a hand slot. Real Player, real HUD, real atomic profile store in an isolated folder.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const CARD_SCENE := "res://inventory/pickable_items/pickableCard.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const KEY_SCENE := "res://inventory/pickable_items/pickableGoldKey.tscn"
const DIR := "user://_test_mana_capacity_card"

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
	player.ability_hud.card_discovery.config.pause_combat = false
	return player


func _card(spot: String, id: StringName = UpgradeCatalog.ARCANE) -> PickableCard:
	var pickable := (load(CARD_SCENE) as PackedScene).instantiate() as PickableCard
	pickable.name = "Up_%s" % spot
	pickable.item_id = spot
	pickable.single_use_id = id
	_holder.add_child(pickable)
	return pickable


func _key(spot: String) -> PickableGoldKey:
	var key := (load(KEY_SCENE) as PackedScene).instantiate() as PickableGoldKey
	key.name = "Key_%s" % spot
	key.item_id = spot
	_holder.add_child(key)
	return key


func _shown_orbs(player: Player) -> int:
	player.ability_hud._refresh()
	return player.ability_hud.mana_orbs.count


func test_a_new_run_starts_with_three_spheres() -> void:
	var player := _enter()
	assert_float(player.mana.maximum).is_equal(3.0)
	assert_int(_shown_orbs(player)).is_equal(3)


func test_collecting_the_card_with_capacity_three_gives_four_at_once_and_shows_the_fourth_empty_sphere() -> void:
	var player := _enter()
	player.mana.current = player.mana.maximum  # full balance: the upgrade must not be refused
	assert_int(player.collect_pickup(_card("A"))).is_equal(PickupResolver.Outcome.UPGRADE_FOUND)
	assert_float(player.mana.maximum).is_equal(4.0)
	assert_float(player.mana.current).is_equal(3.0)  # the balance is kept, not restored
	assert_int(_shown_orbs(player)).is_equal(4)
	assert_float(player.ability_hud.mana_orbs.real_fraction(3)).is_equal(0.0)  # empty (regenerates), not locked/absent
	assert_float(player.ability_hud.mana_orbs.real_fraction(2)).is_equal(1.0)
	assert_bool(player.run_cards.owned.has(UpgradeCatalog.ARCANE)).is_false()  # no hand slot, no equipping


func test_the_new_sphere_fills_by_regeneration() -> void:
	var player := _enter()
	player.mana.current = 3.0
	player.collect_pickup(_card("A"))
	player.mana.tick(2.0)  # 0.5/s
	assert_float(player.mana.current).is_equal_approx(4.0, 0.001)


func test_the_same_collection_never_grants_twice() -> void:
	var player := _enter()
	player.collect_pickup(_card("A"))
	var again := player.collect_pickup(_card("A"))  # a repeated callback / re-entry of the same spot
	assert_float(player.mana.maximum).is_equal(4.0)
	assert_int(again).is_not_equal(PickupResolver.Outcome.UPGRADE_FOUND)
	var other := player.collect_pickup(_card("B"))  # the card is permanent progression: another spot pays the orb instead
	assert_float(player.mana.maximum).is_equal(4.0)
	assert_int(other).is_not_equal(PickupResolver.Outcome.UPGRADE_FOUND)


func test_the_capacity_is_kept_in_the_same_run_and_in_the_next_with_the_profile() -> void:
	var player := _enter()
	player.collect_pickup(_card("A"))
	assert_float(_enter().mana.maximum).is_equal(4.0)  # entering another area in the same run
	Globals.start_new_run()
	assert_float(_enter().mana.maximum).is_equal(4.0)  # profile-derived (M4.4: the upgrade is permanent progression)
	Globals.profile = ProfileStore.new(DIR + "/profile.json").load_profile()  # reopen the app
	Globals.run = null
	Globals.start_new_run()
	assert_float(_enter().mana.maximum).is_equal(4.0)


func test_nine_to_ten_is_the_ceiling_and_ten_never_shows_an_eleventh() -> void:
	var player := _enter()
	player.mana.set_capacity(9.0)
	assert_float(player.mana.expand_capacity(1.0)).is_equal(1.0)
	assert_float(player.mana.maximum).is_equal(10.0)
	assert_float(player.mana.expand_capacity(1.0)).is_equal(0.0)  # at the cap: no gain, no phantom sphere
	assert_float(player.mana.maximum).is_equal(10.0)
	assert_int(_shown_orbs(player)).is_equal(10)


func test_a_failed_save_grants_nothing_and_keeps_the_card_in_the_world() -> void:
	var player := _enter()
	Globals.profile_store.fail_step = "write_tmp"
	var card := _card("A")
	player.collect_pickup(card)
	assert_float(player.mana.maximum).is_equal(3.0)
	assert_bool(Globals.profile.is_consumed(UpgradeCatalog.ARCANE)).is_false()
	assert_bool(card.is_queued_for_deletion()).is_false()


func test_the_region_01_reward_is_the_capacity_card_and_shows_it_as_a_mana_card() -> void:
	# RC12: the card is part of the region from the start (layout `upgrade`), not the prize of the wave
	var def := EncounterCatalog.get_def(&"r01_despertar")
	assert_int(def.reward).is_equal(EncounterDefinition.Reward.NONE)
	var layout := RegionLayout.load_file("res://world/layouts/01_despertar.txt")
	var placed: Array = []
	for ch: String in layout.upgrades:
		placed.append(layout.upgrades[ch]["id"])
	assert_array(placed).contains_exactly([String(UpgradeCatalog.ARCANE)])
	# playtest RC12: a mana card in the world is anonymous like any other card (no orb over the back)
	var pedestal := RegionPedestal.new()
	pedestal.setup(RegionPedestal.Kind.UPGRADE, "upg_arcane_1", "upgrade:test:a", "", "Carta", Globals.current_run().world)
	add_child(pedestal)
	await get_tree().process_frame
	assert_object(pedestal.drop_view).is_not_null()
	assert_object(pedestal.drop_view.get_node_or_null("Back/ManaMark")).is_null()
	pedestal.free()


func test_the_encounter_reward_applies_the_capacity_and_says_so() -> void:
	var player := _enter()
	var world := Globals.current_run().world
	var text := EncounterRewards.grant(player, EncounterDefinition.Reward.UPGRADE, "upg_arcane_1", "encounter:r01_despertar", world)
	assert_str(text).is_equal("Capacidade de mana +1")
	assert_float(player.mana.maximum).is_equal(4.0)
	# the same claim a second time: nothing (once per run), and the capacity does not grow again
	assert_str(EncounterRewards.grant(player, EncounterDefinition.Reward.UPGRADE, "upg_arcane_1", "encounter:r01_despertar", world)).is_equal("")
	assert_float(player.mana.maximum).is_equal(4.0)


## The handoff's integrated flow: first mana card -> 4 spheres -> key -> die -> new run -> key still there -> reopen.
func test_integrated_flow_card_key_death_new_run_reopen() -> void:
	var player := _enter()
	player.collect_pickup(_card("A"))
	assert_int(_shown_orbs(player)).is_equal(4)
	player.collect_pickup(_key("maingoldkey1"))
	assert_int(player.inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)
	Globals.end_run("death")
	Globals.start_new_run()
	var next := _enter()
	assert_int(next.inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)
	var door := Interactable.new()
	door.requires_item = true
	door.required_item_type = Enums.ITEM_TYPE.Key_Gold
	door.required_item_quantity = 1
	add_child(door)
	door.interactor = next
	assert_bool(door.can_interact()).is_true()  # the corresponding access
	door.free()
	Globals.profile = ProfileStore.new(DIR + "/profile.json").load_profile()  # close and reopen the app
	Globals.run = null
	Globals.start_new_run()
	var reopened := _enter()
	assert_int(reopened.inventory.has_item(Enums.ITEM_TYPE.Key_Gold).size()).is_equal(1)
	assert_float(reopened.mana.maximum).is_equal(4.0)


## A distinct acquisition of the same kind is a legitimate later upgrade: 4 -> 5 (each id grants once).
func test_a_second_distinct_capacity_card_gives_five_and_each_card_grants_only_once() -> void:
	var player := _enter()
	player.collect_pickup(_card("A"))
	assert_float(player.mana.maximum).is_equal(4.0)
	var second := _card("B", UpgradeCatalog.ARCANE_2)
	assert_int(player.collect_pickup(second)).is_equal(PickupResolver.Outcome.UPGRADE_FOUND)
	assert_float(player.mana.maximum).is_equal(5.0)
	assert_int(_shown_orbs(player)).is_equal(5)
	var repeated := _card("C", UpgradeCatalog.ARCANE_2)
	assert_int(player.collect_pickup(repeated)).is_not_equal(PickupResolver.Outcome.UPGRADE_FOUND)
	assert_float(player.mana.maximum).is_equal(5.0)
	Globals.profile = ProfileStore.new(DIR + "/profile.json").load_profile()  # reopen the app
	Globals.run = null
	Globals.start_new_run()
	assert_float(_enter().mana.maximum).is_equal(5.0)
	assert_float(PlayerStats.derive(Globals.profile).max_mana).is_equal(5.0)


## An RC11 save (capacity 4 = Expansao Arcana consumed, keys not recorded yet) keeps its progress on this version.
func test_an_rc11_save_with_capacity_four_loads_with_four_and_keeps_everything_else() -> void:
	var profile := PlayerProfile.create_new()
	profile.unlock_card(&"fire", "SPOT_FIRE")
	profile.consumed.append(String(UpgradeCatalog.ARCANE))  # exactly what an RC11 save holds
	var saved := profile.to_dict()
	assert_int(ProfileStore.new(DIR + "/profile.json").save(PlayerProfile.from_dict(saved))).is_equal(OK)
	var loaded := ProfileStore.new(DIR + "/profile.json").load_profile()
	assert_bool(loaded.is_consumed(UpgradeCatalog.ARCANE)).is_true()
	assert_bool(loaded.has_card(&"fire")).is_true()
	assert_float(PlayerStats.derive(loaded).max_mana).is_equal(4.0)
	Globals.profile = loaded
	Globals.run = null
	Globals.start_new_run()
	assert_float(_enter().mana.maximum).is_equal(4.0)  # not zeroed, not doubled
