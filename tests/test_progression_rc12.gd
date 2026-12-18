# gdlint: disable=max-public-methods
## RC12: progression rebalanced (life 6 -> 12, mana 3 -> 7), one id per acquisition, cards placed in the world from
## the start, permanent discoveries, safe migration of older profiles. Logic suites use an isolated profile store; the
## region suites build the REAL regions with an isolated in-memory profile.
extends GdUnitTestSuite

const DIR := "user://_test_progression_rc12"
const LAYOUTS := [
	"01_despertar",
	"02_primeiro_contato",
	"03_descoberta",
	"04_travessia",
	"05_corrupcao",
	"06_encontro",
	"d_desafio",
	"s_santuario",
	"x_segredo",
]

var _store: ProfileStore
var _profile: PlayerProfile
var _saved_profile: PlayerProfile
var _saved_store: ProfileStore
var _root: Node2D
var _previous_scene: Node
var _extra: Array[Node] = []
var _telemetry_enabled: bool


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	_telemetry_enabled = RunTelemetry.enabled
	RunTelemetry.enabled = false
	_store = ProfileStore.new(DIR + "/profile.json")
	_store.legacy_dir = DIR + "/legacy"
	Globals.profile_store = _store
	_profile = PlayerProfile.create_new(11)
	Globals.profile = _profile
	Globals.run = null
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null
	Globals.run = null
	Globals.profile = _saved_profile
	Globals.profile_store = _saved_store
	RunTelemetry.enabled = _telemetry_enabled
	for sub in ["", "/legacy"]:
		if DirAccess.dir_exists_absolute(DIR + sub):
			for f in DirAccess.get_files_at(DIR + sub):
				DirAccess.remove_absolute(DIR + sub + "/" + f)
	DirAccess.remove_absolute(DIR + "/legacy")
	DirAccess.remove_absolute(DIR)


func _save() -> Callable:
	return func() -> Error: return _store.save(_profile)


func _run(hp := 6) -> RunState:
	var run := RunState.new_run([&"basic", &"", &""], [])
	run.init_stats(PlayerStats.derive(_profile))
	var health := auto_free(Health.new()) as Health
	run.bind_health(health, PlayerBaseStats.max_health())
	health.current_health = hp
	run.health_current = hp
	return run


func _collect(run: RunState, id: StringName) -> UpgradeActivation.Result:
	return UpgradeActivation.collect(id, Region.upgrade_spot("test", String(id)), run, _profile, _save())


func _region(id: String) -> Region:
	Globals.start_new_run()
	Globals.current_run().world.arrival = ""
	var region := (load(WorldMap.REGIONS[id]["scene"]) as PackedScene).instantiate() as Region
	add_child(region)
	_extra.append(region)
	return region


func _upgrade_nodes(region: Region) -> Array[RegionPedestal]:
	var out: Array[RegionPedestal] = []
	for p in region.pedestals:
		if is_instance_valid(p) and p.kind == RegionPedestal.Kind.UPGRADE:
			out.append(p)
	return out


# ---- the numbers -----------------------------------------------------------------------------------------------------


func test_a_new_profile_starts_with_six_life_spheres_and_three_mana_spheres() -> void:
	var stats := PlayerStats.derive(PlayerProfile.create_new())
	assert_int(stats.max_health).is_equal(6)
	assert_float(stats.max_mana).is_equal(3.0)
	assert_array(PlayerProfile.create_new().collection.keys()).is_equal(["basic"])  # only the baseline card


func test_four_mana_cards_lead_from_three_to_seven_one_sphere_at_a_time() -> void:
	var run := _run()
	var expected := 3.0
	for id in UpgradeCatalog.DEMO_MANA:
		assert_int(_collect(run, id)).is_equal(UpgradeActivation.Result.DONE)
		expected += 1.0
		assert_float(run.mana.maximum).is_equal(expected)
	assert_float(run.mana.maximum).is_equal(7.0)
	assert_int(UpgradeCatalog.DEMO_MANA.size()).is_equal(4)


func test_six_life_cards_lead_from_six_to_twelve_one_sphere_at_a_time() -> void:
	var run := _run(6)
	var expected := 6
	for id in UpgradeCatalog.DEMO_LIFE:
		assert_int(_collect(run, id)).is_equal(UpgradeActivation.Result.DONE)
		expected += 1
		assert_int(run.health_max).is_equal(expected)
	assert_int(run.health_max).is_equal(12)
	assert_int(UpgradeCatalog.DEMO_LIFE.size()).is_equal(6)


func test_a_life_card_at_three_of_six_gives_four_of_seven_and_no_full_heal() -> void:
	var run := _run(3)
	_collect(run, UpgradeCatalog.VITALITY)
	assert_int(run.health_current).is_equal(4)
	assert_int(run.health_max).is_equal(7)


func test_the_same_acquisition_never_pays_twice_and_other_ones_of_the_family_still_do() -> void:
	var run := _run()
	assert_int(_collect(run, UpgradeCatalog.VITALITY)).is_equal(UpgradeActivation.Result.DONE)
	assert_int(_collect(run, UpgradeCatalog.VITALITY)).is_equal(UpgradeActivation.Result.ALREADY_CONSUMED)
	assert_int(run.health_max).is_equal(7)
	assert_int(_collect(run, UpgradeCatalog.VITALITY_2)).is_equal(UpgradeActivation.Result.DONE)
	assert_int(run.health_max).is_equal(8)
	assert_int(_collect(run, UpgradeCatalog.ARCANE)).is_equal(UpgradeActivation.Result.DONE)
	assert_int(_collect(run, UpgradeCatalog.ARCANE)).is_equal(UpgradeActivation.Result.ALREADY_CONSUMED)
	assert_float(run.mana.maximum).is_equal(4.0)
	assert_int(_profile.consumed.size()).is_equal(3)


func test_the_capacity_grows_with_a_full_a_partial_and_an_empty_balance_and_keeps_the_balance() -> void:
	for balance in [3.0, 1.5, 0.0]:
		_profile = PlayerProfile.create_new(11)
		Globals.profile = _profile
		var run := _run()
		run.mana.current = balance
		assert_int(_collect(run, UpgradeCatalog.ARCANE)).is_equal(UpgradeActivation.Result.DONE)
		assert_float(run.mana.maximum).is_equal(4.0)
		assert_float(run.mana.current).is_equal(balance)  # the new sphere starts empty, nothing is granted or taken


func test_the_ceiling_is_never_exceeded_and_a_repeat_gives_no_false_increase() -> void:
	var run := _run()
	for id in UpgradeCatalog.DEMO_LIFE + UpgradeCatalog.DEMO_MANA:
		_collect(run, id)
	assert_int(run.health_max).is_equal(12)
	var before := _profile.to_dict()
	for id in UpgradeCatalog.DEMO_LIFE + UpgradeCatalog.DEMO_MANA:
		assert_int(_collect(run, id)).is_equal(UpgradeActivation.Result.ALREADY_CONSUMED)
	assert_dict(_profile.to_dict()).is_equal(before)
	assert_int(run.health_max).is_equal(12)
	assert_float(run.mana.maximum).is_equal(7.0)
	assert_int(PlayerStats.derive(_profile).max_health).is_equal(12)  # also derived: never above the ceiling


func test_the_hud_draws_capacities_that_are_not_multiples_of_three() -> void:
	for max_life: int in [7, 8, 10, 11]:
		var groups := HudGeometry.life_groups(max_life)
		assert_int(groups).is_equal(ceili(max_life / 3.0))
		var total := 0
		for g in groups:
			total += HudGeometry.life_units_in_group(max_life, g)
		assert_int(total).is_equal(max_life)  # every sphere is one unit, the last triangle is just partial
		assert_int(HudGeometry.life_lit_in_group(max_life, max_life, groups - 1)).is_equal(
			HudGeometry.life_units_in_group(max_life, groups - 1)
		)


# ---- saving ----------------------------------------------------------------------------------------------------------


func test_a_failed_save_grants_nothing_and_the_same_card_can_be_taken_again() -> void:
	var run := _run()
	_store.save(PlayerProfile.create_new())
	_store.fail_step = "replace"
	assert_int(_collect(run, UpgradeCatalog.ARCANE_2)).is_equal(UpgradeActivation.Result.SAVE_FAILED)
	_store.fail_step = ""
	assert_bool(_profile.is_consumed(UpgradeCatalog.ARCANE_2)).is_false()
	assert_bool(_profile.is_found(UpgradeCatalog.ARCANE_2)).is_false()
	assert_float(run.mana.maximum).is_equal(3.0)
	assert_int(_collect(run, UpgradeCatalog.ARCANE_2)).is_equal(UpgradeActivation.Result.DONE)
	assert_float(run.mana.maximum).is_equal(4.0)


func test_the_pedestal_reward_releases_its_claim_when_the_save_fails_and_a_double_callback_pays_once() -> void:
	var run := Globals.current_run()
	var world := run.world
	var bound := auto_free(Health.new()) as Health
	run.bind_health(bound, PlayerBaseStats.max_health())  # the run is bound to a Player's health, as in the game
	var player: Node2D = auto_free(Node2D.new())
	_store.save(PlayerProfile.create_new())
	_store.fail_step = "write_tmp"
	var failed := EncounterRewards.grant(player, EncounterDefinition.Reward.UPGRADE, "upg_vitality_3", "spot:x", world)
	_store.fail_step = ""
	assert_str(failed).is_equal(EncounterRewards.SAVE_FAILED_TEXT)
	assert_bool(world.is_claimed("spot:x")).is_false()  # recoverable
	assert_bool(_profile.is_consumed(UpgradeCatalog.VITALITY_3)).is_false()
	var first := EncounterRewards.grant(player, EncounterDefinition.Reward.UPGRADE, "upg_vitality_3", "spot:x", world)
	var second := EncounterRewards.grant(player, EncounterDefinition.Reward.UPGRADE, "upg_vitality_3", "spot:x", world)
	assert_str(first).is_equal("Vida máxima +1")
	assert_str(second).is_equal("")  # the second callback in the same frame changes nothing
	assert_int(run.health_max).is_equal(7)
	assert_array(_profile.consumed).is_equal(["upg_vitality_3"])


func test_the_acquisitions_survive_closing_and_reopening_the_game() -> void:
	var run := _run()
	_collect(run, UpgradeCatalog.ARCANE)
	_collect(run, UpgradeCatalog.VITALITY_4)
	run.end()  # death / quit
	var reloaded := ProfileStore.new(DIR + "/profile.json").load_profile()
	var stats := PlayerStats.derive(reloaded)
	assert_float(stats.max_mana).is_equal(4.0)
	assert_int(stats.max_health).is_equal(7)
	assert_array(reloaded.consumed).contains_exactly_in_any_order(["upg_arcane_1", "upg_vitality_4"])
	assert_str(reloaded.balance_version).is_equal(PlayerProfile.BALANCE_VERSION)


# ---- migration -------------------------------------------------------------------------------------------------------


func _old_save() -> Dictionary:
	return {
		"profile_version": 1,
		"profile_id": "00aa00bb00cc00dd",
		"balance_version": "m4.1",
		"collection": {"basic": 1, "fire": 1, "water": 1},
		"found": [],
		"consumed": ["upg_vitality_1", "upg_arcane_1"],
		"claimed_spots": ["encounter:r01_despertar", "card:03_descoberta:fire"],
		"seen": ["basic", "fire", "water"],
		"stats": {"runs": 4, "victories": 1},
		"journey": {"deck": [], "hand": []},
		"examined": ["basic", "fire", "water"],
		"keys": ["maingoldkey1", "DUENGON_01_GOLD_KEY"],
	}


func test_an_older_profile_keeps_every_record_and_recomputes_only_the_numbers() -> void:
	var old := PlayerProfile.from_dict(_old_save())
	assert_object(old).is_not_null()
	assert_str(old.loaded_balance_version).is_equal("m4.1")
	assert_str(old.balance_version).is_equal(PlayerProfile.BALANCE_VERSION)
	# the records are untouched
	assert_array(old.consumed).is_equal(["upg_vitality_1", "upg_arcane_1"])
	assert_array(old.claimed_spots).is_equal(["encounter:r01_despertar", "card:03_descoberta:fire"])
	assert_array(old.keys).is_equal(["maingoldkey1", "DUENGON_01_GOLD_KEY"])
	assert_bool(old.has_card(&"fire")).is_true()
	assert_bool(old.has_card(&"water")).is_true()
	# the old +3 card is ONE acquisition worth +1 now: 6 + 1 (it was 9 + 3 = 12), mana 3 + 1
	var stats := PlayerStats.derive(old)
	assert_int(stats.max_health).is_equal(7)
	assert_float(stats.max_mana).is_equal(4.0)
	# the acquired ones are not offered again and the next ones still are
	assert_bool(RegionPedestal.owns(RegionPedestal.Kind.UPGRADE, "upg_vitality_1")).is_false()  # isolated profile
	Globals.profile = old
	assert_bool(RegionPedestal.owns(RegionPedestal.Kind.UPGRADE, "upg_vitality_1")).is_true()
	assert_bool(RegionPedestal.owns(RegionPedestal.Kind.UPGRADE, "upg_arcane_1")).is_true()
	assert_bool(RegionPedestal.owns(RegionPedestal.Kind.UPGRADE, "upg_arcane_2")).is_false()
	assert_bool(RegionPedestal.owns(RegionPedestal.Kind.CARD, "fire")).is_true()


func test_a_saved_older_profile_is_restamped_and_a_run_in_progress_is_clamped_without_dying() -> void:
	var old := PlayerProfile.from_dict(_old_save())
	_profile = old
	Globals.profile = old
	_store.save(old)
	var again := _store.load_profile()
	assert_str(again.loaded_balance_version).is_equal(PlayerProfile.BALANCE_VERSION)  # the file now carries rc12
	assert_array(again.consumed).is_equal(old.consumed)
	# a run that still holds the old maximum (12/12) is limited to the new maximum: no death, no heal
	var run := RunState.new_run([&"basic", &"", &""], [])
	var health := auto_free(Health.new()) as Health
	run.bind_health(health, 12)
	run.health_max = 12
	run.health_current = 12
	health.max_health = 12
	health.current_health = 12
	run.apply_profile_stats(PlayerStats.derive(old))
	assert_int(run.health_max).is_equal(7)
	assert_int(run.health_current).is_equal(7)
	assert_int(health.current_health).is_greater(0)


func test_an_older_profile_with_a_pending_found_life_card_keeps_it_for_the_hold_flow() -> void:
	var data := _old_save()
	data["found"] = ["upg_vitality_2"]
	data["consumed"] = ["upg_vitality_1"]
	var old := PlayerProfile.from_dict(data)
	assert_bool(old.is_found(UpgradeCatalog.VITALITY_2)).is_true()
	assert_int(PlayerStats.derive(old).max_health).is_equal(7)  # found is not used: only the consumed one counts
	var run := _run()
	(
		assert_int(UpgradeActivation.activate(UpgradeCatalog.VITALITY_2, run, old, func() -> Error: return OK))
		. is_equal(UpgradeActivation.Result.DONE)
	)
	assert_int(run.health_max).is_equal(8)


func test_the_mana_ceiling_of_the_full_game_is_not_cut_for_an_older_profile() -> void:
	# the demo only offers 3 -> 7, but nothing in the derivation clamps to 7: the full-game ceiling stays 10
	assert_float(UpgradeCatalog.BONUS_CAP[UpgradeCatalog.Stat.MANA] + PlayerBaseStats.max_mana()).is_equal(10.0)


# ---- the manifest: cards placed in the world ----------------------------------------------------


func _manifest() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in LAYOUTS:
		var layout := RegionLayout.load_file("res://world/layouts/%s.txt" % id)
		for ch: String in layout.upgrades:
			var spec: Dictionary = layout.upgrades[ch]
			var cells := layout.cells_of(ch)
			out.append(
				{
					"region": id,
					"id": spec["id"],
					"mandatory": spec["mandatory"],
					"sealed": spec["sealed"],
					"cell": cells[0],
					"layout": layout
				}
			)
	return out


func test_the_world_holds_exactly_four_mana_and_six_life_acquisitions_each_with_one_unique_spot() -> void:
	var mana := []
	var life := []
	var spots := {}
	for entry in _manifest():
		assert_bool(UpgradeCatalog.has(StringName(entry["id"]))).is_true()
		if UpgradeCatalog.stat_of(StringName(entry["id"])) == UpgradeCatalog.Stat.MANA:
			mana.append(entry["id"])
		else:
			life.append(entry["id"])
		spots[Region.upgrade_spot(entry["region"], entry["id"])] = true
	assert_array(mana).contains_exactly_in_any_order(
		UpgradeCatalog.DEMO_MANA.map(func(i: StringName) -> String: return String(i))
	)
	assert_array(life).contains_exactly_in_any_order(
		UpgradeCatalog.DEMO_LIFE.map(func(i: StringName) -> String: return String(i))
	)
	assert_int(spots.size()).is_equal(10)  # no acquisition shares its spot with another


func test_every_mana_card_is_on_the_obligatory_route_before_the_boss_and_in_order() -> void:
	var by_id := {}
	for entry in _manifest():
		by_id[entry["id"]] = entry
	var route := ["01_despertar", "03_descoberta", "04_travessia", "05_corrupcao"]
	for i in 4:
		var entry: Dictionary = by_id[String(UpgradeCatalog.DEMO_MANA[i])]
		assert_str(entry["region"]).is_equal(route[i])
		assert_bool(entry["mandatory"]).is_true()
		assert_bool(WorldMap.MAIN.has(entry["region"])).is_true()
		assert_int(WorldMap.MAIN.find(entry["region"])).is_less(WorldMap.MAIN.find("06_encontro"))
	# each region with a mandatory card closes its main exit until it is taken (see test_world_bridges)


func test_every_life_card_is_reachable_on_foot_and_in_the_planned_region() -> void:
	var planned := {
		"upg_vitality_1": "02_primeiro_contato",
		"upg_vitality_2": "03_descoberta",
		"upg_vitality_3": "04_travessia",
		"upg_vitality_4": "s_santuario",
		"upg_vitality_5": "d_desafio",
		"upg_vitality_6": "x_segredo",
	}
	for entry in _manifest():
		var layout: RegionLayout = entry["layout"]
		var start: Array = layout.cells_of("J")
		var reach := layout.reachable_from(start[0])
		assert_bool(reach.has(entry["cell"])).is_true()  # a walkable cell connected to the arrival point
		if planned.has(entry["id"]):
			assert_str(entry["region"]).is_equal(planned[entry["id"]])
	assert_array(Array(RegionLayout.load_file("res://world/layouts/d_desafio.txt").problems())).is_empty()


func test_no_region_creates_its_capacity_card_when_an_encounter_ends() -> void:
	for id in EncounterCatalog.ids():
		var def := EncounterCatalog.get_def(id)
		assert_bool(def.reward != EncounterDefinition.Reward.UPGRADE).is_true()  # the wave never produces a capacity card


# ---- the regions ----------------------------------------------------------------------------


func test_region_02_places_its_life_card_from_the_start_and_never_after_it_was_acquired() -> void:
	var fresh := _region("02_primeiro_contato")
	var nodes := _upgrade_nodes(fresh)
	assert_int(nodes.size()).is_equal(1)
	assert_str(nodes[0].value).is_equal("upg_vitality_1")
	assert_object(nodes[0].drop_view).is_not_null()  # the approved card back, visible from the start
	assert_bool(nodes[0].sealed).is_false()
	_profile.find_single_use(UpgradeCatalog.VITALITY, "x")
	_profile.consume(UpgradeCatalog.VITALITY)
	var again := _region("02_primeiro_contato")
	assert_int(_upgrade_nodes(again).size()).is_equal(0)  # not even created
	(
		assert_int(again.get_children().filter(func(n: Node) -> bool: return n.name == "Upgrade_upg_vitality_1").size())
		. is_equal(0)
	)


func test_interacting_with_the_placed_card_grants_it_once_and_updates_the_run() -> void:
	var region := _region("02_primeiro_contato")
	var pedestal := _upgrade_nodes(region)[0]
	var player := region.player
	var run := Globals.current_run()
	var before := run.health_max
	pedestal._on_interact(player)
	pedestal._on_interact(player)  # a second callback in the same frame
	assert_int(run.health_max).is_equal(before + 1)
	assert_bool(_profile.is_consumed(UpgradeCatalog.VITALITY)).is_true()
	assert_bool(_profile.is_spot_claimed(Region.upgrade_spot("02_primeiro_contato", "upg_vitality_1"))).is_true()
	assert_bool(ProfileStore.new(DIR + "/profile.json").load_profile().is_consumed(UpgradeCatalog.VITALITY)).is_true()


func test_an_unlocked_combat_card_is_never_offered_again_and_the_choice_group_still_works() -> void:
	var fresh := _region("03_descoberta")
	var cards := fresh.pedestals.filter(func(p: RegionPedestal) -> bool: return p.kind == RegionPedestal.Kind.CARD)
	assert_int(cards.size()).is_equal(3)  # fire / earth / life
	for card in ["fire", "earth"]:
		_profile.unlock_card(StringName(card), "card:03_descoberta:%s" % card)
	var later := _region("03_descoberta")
	var left := later.pedestals.filter(func(p: RegionPedestal) -> bool: return p.kind == RegionPedestal.Kind.CARD)
	assert_int(left.size()).is_equal(1)
	assert_str((left[0] as RegionPedestal).value).is_equal("life")
	assert_bool(_profile.has_card(&"fire")).is_true()  # still in the collection and usable in the deck
	for card in ["life"]:
		_profile.unlock_card(StringName(card), "x")
	var none := _region("03_descoberta")
	(
		assert_int(
			none.pedestals.filter(func(p: RegionPedestal) -> bool: return p.kind == RegionPedestal.Kind.CARD).size()
		)
		. is_equal(0)
	)
	assert_int(_upgrade_nodes(none).size()).is_equal(2)  # the mana and the life card of the region remain


func test_the_challenge_cards_are_in_the_region_from_the_start_sealed_until_the_encounter_is_cleared() -> void:
	var region := _region("d_desafio")
	var life := _upgrade_nodes(region)
	assert_int(life.size()).is_equal(1)
	assert_bool(life[0].sealed).is_true()
	assert_bool(life[0].interactable.disabled).is_true()
	var reward := region._reward_pedestal
	assert_object(reward).is_not_null()  # the wind card is already there, not created by the end of the wave
	assert_bool(reward.sealed).is_true()
	assert_bool(reward.interactable.disabled).is_true()
	region.encounter.state = WorldState.Encounter.CLEARED
	region.encounter.cleared.emit()
	assert_bool(reward.sealed).is_false()
	assert_bool(reward.interactable.disabled).is_false()


func test_an_encounter_whose_card_is_already_owned_still_clears_and_opens_without_waiting_for_a_reward() -> void:
	_profile.unlock_card(&"wind", "old")
	var region := _region("d_desafio")
	assert_object(region._reward_pedestal).is_null()  # nothing to show, nothing to wait for
	region.encounter.state = WorldState.Encounter.CLEARED
	region.encounter.cleared.emit()
	assert_bool(region.encounter.is_cleared()).is_true()
	for bridge_id: String in region.bridges:
		assert_bool((region.bridges[bridge_id] as RegionBridge).locked).is_false()


func test_the_obligatory_mana_card_opens_the_way_when_it_is_taken() -> void:
	var region := _region("01_despertar")
	var bridge: RegionBridge = region.bridges["01_02"]
	assert_bool(bridge.locked).is_true()
	var pedestal := _upgrade_nodes(region)[0]
	pedestal._on_interact(region.player)
	region._apply_locks()
	assert_bool(bridge.locked).is_false()
	assert_float(Globals.current_run().mana.maximum).is_equal(4.0)


# ---- closing round: bridges, failed writes and the migration seen from the persistent record -------------------------


## The four obligatory mana cards (regions 01, 03, 04, 05): collect it for real, see the benefit and the save, die,
## start another journey from the file, and find neither the card nor a closed bridge (the boss gate still wants its keys).
func test_each_obligatory_mana_card_keeps_its_bridge_open_after_death_and_a_new_journey() -> void:
	var route := [
		["01_despertar", "01_02", 0],
		["03_descoberta", "03_04", 1],
		["04_travessia", "04_05", 2],
		["05_corrupcao", "05_06", 3],
	]
	for entry: Array in route:
		var region_id: String = entry[0]
		var bridge_id: String = entry[1]
		var held: int = entry[2]
		var card: StringName = UpgradeCatalog.DEMO_MANA[held]
		_profile = PlayerProfile.create_new(11)
		Globals.profile = _profile
		for i in held:
			_profile.find_single_use(UpgradeCatalog.DEMO_MANA[i], "test:%d" % i)
			_profile.consume(UpgradeCatalog.DEMO_MANA[i])
		_store.save(_profile)
		var first := _region(region_id)
		var closed_bridge: RegionBridge = first.bridges[bridge_id]
		assert_bool(closed_bridge.locked).override_failure_message("%s starts closed" % bridge_id).is_true()
		var pedestal: RegionPedestal = _upgrade_nodes(first).filter(func(p: RegionPedestal) -> bool: return p.value == String(card))[0]
		pedestal._on_interact(first.player)
		first._apply_locks()
		assert_float(Globals.current_run().mana.maximum).is_equal(4.0 + held)  # the benefit, once
		assert_bool(first._mandatory_pending()).is_false()
		var on_disk := ProfileStore.new(DIR + "/profile.json").load_profile()
		assert_bool(on_disk.is_consumed(card)).is_true()  # the save
		Globals.end_run("death")  # dying costs nothing that was acquired
		_profile = on_disk  # a new journey starts from the file
		Globals.profile = on_disk
		var second := _region(region_id)  # a fresh run: the encounter is back to READY, the card is not
		assert_int(_upgrade_nodes(second).filter(func(p: RegionPedestal) -> bool: return p.value == String(card)).size()).is_equal(0)
		assert_bool(second._mandatory_pending()).is_false()
		assert_float(Globals.current_run().mana.maximum).is_equal(4.0 + held)
		var again: RegionBridge = second.bridges[bridge_id]
		if bridge_id == Region.BOSS_GATE_BRIDGE:  # the independent requirement stays: the five keys
			assert_bool(again.locked).is_true()
			var inventory := second.player.get_node("Inventory") as Inventory
			for k in Region.BOSS_GATE_KEYS:
				var key := InventoryItem.new()
				key.item_type = Enums.ITEM_TYPE.Key_Gold
				key.display_name = "Chave"
				key.item_id = "TEST_KEY_%d_%d" % [held, k]
				inventory.add_item(key)
			second._apply_locks()
		assert_bool(again.locked).override_failure_message("%s opens for good" % bridge_id).is_false()


## A failed write on the REAL pedestal: nothing is granted, the pedestal stays usable, the retry pays exactly once and
## the file (closed and reopened) holds one acquisition, one capacity point and one claimed spot.
func test_a_failed_write_on_the_pedestal_then_a_recovered_one_leaves_exactly_one_acquisition() -> void:
	_store.save(PlayerProfile.create_new(11))
	var region := _region("02_primeiro_contato")
	var pedestal := _upgrade_nodes(region)[0]
	var run := Globals.current_run()
	var before := run.health_max
	_store.fail_step = "replace"
	pedestal._on_interact(region.player)
	_store.fail_step = ""
	assert_bool(_profile.is_consumed(UpgradeCatalog.VITALITY)).is_false()
	assert_int(run.health_max).is_equal(before)
	assert_bool(is_instance_valid(pedestal) and pedestal.is_inside_tree()).is_true()  # still there, still usable
	pedestal._on_interact(region.player)  # recovered
	pedestal._on_interact(region.player)  # and a repeat in the same frame
	assert_int(run.health_max).is_equal(before + 1)
	var reopened := ProfileStore.new(DIR + "/profile.json").load_profile()
	assert_array(reopened.consumed).is_equal(["upg_vitality_1"])
	assert_int(PlayerStats.derive(reopened).max_health).is_equal(7)
	var spot := Region.upgrade_spot("02_primeiro_contato", "upg_vitality_1")
	assert_int(reopened.claimed_spots.count(spot)).is_equal(1)


## Loading the same older save again and again, saving in between, never applies the migration twice.
func test_loading_the_same_older_save_again_does_not_migrate_it_a_second_time() -> void:
	var first := PlayerProfile.from_dict(_old_save())
	assert_int(PlayerStats.derive(first).max_health).is_equal(7)
	_store.save(first)
	var second := _store.load_profile()
	_store.save(second)
	var third := _store.load_profile()
	for reloaded: PlayerProfile in [second, third]:
		assert_array(reloaded.consumed).is_equal(first.consumed)
		assert_array(reloaded.claimed_spots).is_equal(first.claimed_spots)
		assert_array(reloaded.keys).is_equal(first.keys)
		assert_int(PlayerStats.derive(reloaded).max_health).is_equal(7)
		assert_float(PlayerStats.derive(reloaded).max_mana).is_equal(4.0)
		assert_str(reloaded.balance_version).is_equal(PlayerProfile.BALANCE_VERSION)
	assert_str(second.loaded_balance_version).is_equal(PlayerProfile.BALANCE_VERSION)
