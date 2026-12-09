## Sprint 03 (D-113): generic checks driven by the CardCatalog. Every card in `res://cards/defs/` is validated and cast
## through a real Player here, so a new card needs NO test code of its own (new-card.ps1 runs this suite). The six
## original cards are cast through the same module path (regression of Player._cast).
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const FEET := Vector2(6000, 6000)
const ORIGINAL_SHOTS: Array[StringName] = [&"fire", &"water", &"wind", &"earth"]
const ORIGINALS: Array[StringName] = [&"basic", &"fire", &"water", &"wind", &"earth", &"life"]

var _holder: Node2D
var _previous_scene: Node
var _player: Player


func before_test() -> void:
	CardCatalog.reload()
	Globals.run = RunState.new_run()


func after_test() -> void:
	CardAim.deterministic_input = false
	Globals.run = null
	get_tree().paused = false
	if _holder != null:
		get_tree().current_scene = _previous_scene
		_holder.free()
		_holder = null
	CardCatalog.reload()


func _spawn_player() -> void:
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = FEET
	_holder.add_child(_player)
	_player.card_aim.aim_override = Vector2.RIGHT
	CardAim.deterministic_input = true
	var aim := _player.card_aim
	aim.set_mouse_view_position(
		aim.get_viewport().get_canvas_transform() * (aim.orbit_center() + Vector2.RIGHT * 120.0)
	)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _bad_card() -> CardDefinition:
	var card := CardDefinition.new()
	card.id = &"zz_probe"
	card.display_name = "Probe"
	card.experimental = true
	card.placeholder = true
	card.mana_cost = 2.0
	card.delivery = MeteorDelivery.new()
	card.range_min = 48.0
	card.range_max = 160.0
	return card


func _errors_of(card: CardDefinition) -> String:
	return " | ".join(CardCatalog.validate(card, String(card.id)))


# ---- data integrity of every card in the catalog -------------------------------------------------------------------


func test_the_catalog_loads_without_errors() -> void:
	assert_array(CardCatalog.errors()).is_empty()


func test_every_card_is_valid_and_its_id_is_stable_and_unique() -> void:
	var seen := {}
	for id in CardCatalog.ids():
		var card := CardCatalog.card(id)
		assert_array(Array(CardCatalog.validate(card, String(id)))).is_empty()
		assert_bool(seen.has(id)).is_false()
		seen[id] = true
		assert_bool(AbilityTuning.is_legacy_id(id)).is_false()  # never a persistent id of an original card


func test_every_card_references_assets_that_exist() -> void:
	for id in CardCatalog.ids():
		var card := CardCatalog.card(id)
		var def := CardCatalog.ability_def(id)
		assert_object(def.card_art).is_not_null()
		assert_object(def.card_icon).is_not_null()
		if card.card_bg == null or card.card_icon == null:
			assert_bool(card.placeholder and card.experimental).is_true()  # missing art is only allowed on placeholders
		var module := def.get_module()
		var dir := def.sheet_dir if def.sheet_dir != "" else module.default_sheet_dir()
		for sheet in module.required_sheets():
			assert_bool(ResourceLoader.exists("%s/%s.png" % [dir.trim_suffix("/"), sheet])).is_true()


func test_every_delivery_module_is_registered_and_compatible() -> void:
	for id in CardCatalog.ids():
		var module := CardCatalog.card(id).delivery
		if module == null:  # a support (INSTANT) card carries an effect instead
			assert_object(CardCatalog.card(id).effect).is_not_null()
			continue
		assert_bool(DeliveryModule.KINDS.has(module.kind_name())).is_true()
		assert_array(Array(module.validate(CardCatalog.ability_def(id)))).is_empty()
		assert_int(CardCatalog.ability_def(id).delivery).is_equal(module.legacy_delivery())


# ---- registration without side effects on progression ------------------------------------------------------------


func test_catalog_cards_reach_the_consumers_and_only_through_their_flags() -> void:
	for id in CardCatalog.ids():
		var card := CardCatalog.card(id)
		if ORIGINALS.has(id):
			continue  # the six originals are in progression on purpose (checked below)
		assert_object(AbilityTuning.get_def(id)).is_same(CardCatalog.ability_def(id))
		assert_bool(AbilityTuning.is_card(id)).is_true()
		assert_bool(ProfileCatalog.is_collection_card(String(id))).is_equal(card.in_collection)
		assert_bool(AbilityTuning.playtest_deck().has(id)).is_equal(card.playtest_reserve)
		# a card in the catalog is never in progression, loot or the starting reserve by itself
		assert_bool(AbilityTuning.CARD_IDS.has(id)).is_false()
		assert_bool(AbilityTuning.STARTING_RESERVE.has(id)).is_false()
		assert_bool(AbilityTuning.PRODUCTION_LOADOUT.has(id)).is_false()
		assert_bool(AbilityTuning.LEGACY_CARD_TO_ABILITY.values().has(id)).is_false()
		if card.experimental:
			assert_bool(card.in_collection).is_false()


func test_the_original_cards_are_ordinary_catalog_cards_that_keep_their_ids_and_progression() -> void:
	for i in ORIGINALS.size():
		var id := ORIGINALS[i]
		var card := CardCatalog.card(id)
		assert_object(card).is_not_null()
		assert_bool(AbilityTuning.is_card(id)).is_true()
		assert_bool(card.experimental or card.placeholder).is_false()  # they ship in the release
		assert_bool(card.in_collection).is_true()
		assert_int(card.sort_order).is_equal(i)  # the stable collection / UI order
	assert_array(CardCatalog.collection_ids().slice(0, 6)).is_equal(ORIGINALS)
	assert_array(AbilityTuning.CARD_IDS).is_equal([&"fire", &"water", &"wind", &"earth", &"life"])


# ---- the validation catches bad configurations ---------------------------------------------------------------------


func test_a_valid_probe_card_passes() -> void:
	assert_str(_errors_of(_bad_card())).is_empty()


func test_mana_costs_must_be_whole_units_from_1_to_10() -> void:
	for bad in [0.0, -1.0, 0.5, 1.5, 10.5, 11.0, 99.0]:
		var card := _bad_card()
		card.mana_cost = bad
		assert_str("|".join(CardCatalog.validate(card, "zz_probe"))).override_failure_message("cost %s" % bad).contains(
			"mana_cost"
		)
	for good in range(1, 11):
		var card := _bad_card()
		card.mana_cost = float(good)
		assert_array(CardCatalog.validate(card, "zz_probe")).is_empty()


func test_invalid_configurations_are_detected() -> void:
	var cases := {
		"must match": func(c: CardDefinition): c.id = &"Bad Id",
		"persistent identifiers": func(c: CardDefinition): c.id = &"upg_vitality_1",
		"must equal the id": func(c: CardDefinition): c.display_name = "ok",  # file name check below
		"display_name is empty": func(c: CardDefinition): c.display_name = "",
		"damage_mult": func(c: CardDefinition): c.damage_mult = 99.0,
		"cooldown": func(c: CardDefinition): c.cooldown = 0.0,
		"range_min": func(c: CardDefinition): c.range_min = 300.0,
		"area_radius": func(c: CardDefinition): c.area_radius = 999.0,
		"only allowed on experimental": func(c: CardDefinition): c.experimental = false,
		"cannot join the permanent collection": func(c: CardDefinition): c.in_collection = true,
		"card art missing": func(c: CardDefinition): c.placeholder = false,
		"sheet_dir": func(c: CardDefinition): c.sheet_dir = "res://nowhere/",
		"delivery module missing": func(c: CardDefinition): c.delivery = null,
		"missing sprite sheet": func(c: CardDefinition): c.sheet_dir = "res://assets/props/projectile/earth_v04/",
		"range_max > range_min": func(c: CardDefinition): c.range_min = 160.0,
	}
	for expected: String in cases:
		var card := _bad_card()
		cases[expected].call(card)
		var file_id := "other_file" if expected == "must equal the id" else String(card.id)
		var problems := " | ".join(CardCatalog.validate(card, file_id))
		assert_str(problems).contains(expected)


func test_a_projectile_card_needs_a_projectile_config() -> void:
	var card := _bad_card()
	card.delivery = ProjectileDelivery.new()
	assert_str(_errors_of(card)).contains("projectile_config")


func test_a_duplicate_id_is_refused() -> void:
	var first := _bad_card()
	var second := _bad_card()
	assert_array(Array(CardCatalog.try_add(first, "zz_probe"))).is_empty()
	assert_str(" | ".join(CardCatalog.try_add(second, "zz_probe"))).contains("duplicate id")


# ---- real casts through the Player: resources, cooldown, execution -------------------------------------------------


func _cast_and_check(id: StringName) -> void:
	var def := AbilityTuning.get_def(id)
	_player.mana.maximum = 100.0
	_player.mana.current = 100.0
	_player.debug_equip([&"basic", id, &"water"])
	assert_bool(_player.cast_slot(1)).is_true()
	assert_float(100.0 - _player.mana.current).is_equal_approx(def.mana_cost, 1e-4)
	assert_float(_player.cooldowns.remaining(id)).is_equal_approx(def.cooldown, 1e-4)
	assert_int(_player.abilities_cast).is_equal(1)
	if def.get_module() is ProjectileDelivery:
		assert_object(_player.shooter.last_projectile).is_not_null()
	else:
		assert_object(_player.last_delivery).is_not_null()
	# the cooldown blocks an immediate second cast and costs nothing
	assert_bool(_player.cast_slot(1)).is_false()
	assert_float(100.0 - _player.mana.current).is_equal_approx(def.mana_cost, 1e-4)


func test_every_catalog_shot_casts_through_the_player_and_costs_what_it_says() -> void:
	for id in CardCatalog.shot_ids():
		if id == AbilityTuning.BASIC:
			continue  # the free-slot basic attack has its own cooldown path (test_original_cards_migration)
		await _spawn_player()
		_cast_and_check(id)
		get_tree().current_scene = _previous_scene
		_holder.free()
		_holder = null


func test_the_original_cards_still_cast_through_the_module_path() -> void:
	await _spawn_player()
	_player.mana.maximum = 100.0
	for id in ORIGINAL_SHOTS:
		_player.debug_equip([&"basic", id, &"life"])
		_player.mana.current = 100.0
		_player.cooldowns.tick(10.0)
		var def := AbilityTuning.get_def(id)
		var before := _player.mana.current
		assert_bool(_player.cast_slot(1)).is_true()
		assert_float(before - _player.mana.current).is_equal_approx(def.mana_cost, 1e-4)
		assert_float(_player.cooldowns.remaining(id)).is_equal_approx(def.cooldown, 1e-4)
		if def.delivery == AbilityDef.Delivery.PROJECTILE:
			assert_object(_player.shooter.last_projectile).is_not_null()
		else:
			assert_object(_player.last_delivery).is_not_null()
	# Earth and Fire keep their approved delivery objects and numbers
	assert_object(AbilityTuning.get_def(&"earth").get_module()).is_instanceof(SequentialDelivery)
	assert_object(AbilityTuning.get_def(&"fire").get_module()).is_instanceof(MeteorDelivery)
