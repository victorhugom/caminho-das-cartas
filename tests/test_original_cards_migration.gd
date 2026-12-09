## Sprint 06 (F5): the six original cards are CardDefinitions in res://cards/defs/; nothing else holds their attributes.
## The golden file (tests/data/original_cards_golden.json) was dumped from the old AbilityTuning tables BEFORE the
## migration: every attribute must be identical (ids, mechanics, damage, range, cooldown, costs, art, modules).
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const GOLDEN := "res://tests/data/original_cards_golden.json"
const FEET := Vector2(6000, 6000)
const ORIGINALS: Array[StringName] = [&"basic", &"fire", &"water", &"wind", &"earth", &"life"]

var _holder: Node2D
var _previous_scene: Node
var _player: Player


func before_test() -> void:
	CardCatalog.reload()
	Globals.run = RunState.new_run()


func after_test() -> void:
	CardCatalog.reload()
	CardAim.deterministic_input = false
	Globals.run = null
	if _holder != null:
		get_tree().current_scene = _previous_scene
		_holder.free()
		_holder = null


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
	await get_tree().physics_frame
	await get_tree().physics_frame
	var aim := _player.card_aim
	aim.set_mouse_view_position(
		aim.get_viewport().get_canvas_transform() * (aim.orbit_center() + Vector2.RIGHT * 120.0)
	)
	await get_tree().process_frame
	_player.mana.maximum = 100.0
	_player.mana.current = 100.0


static func snapshot(def: AbilityDef) -> Dictionary:
	var s := {
		"kind": def.kind,
		"delivery": def.delivery,
		"display_name": def.display_name,
		"description": def.description,
		"element": def.element,
		"damage_mult": def.damage_mult,
		"mana_cost": def.mana_cost,
		"cooldown": def.cooldown,
		"target_range": def.target_range,
		"target_range_min": def.target_range_min,
		"area_radius": def.area_radius,
		"rarity": def.rarity,
		"experimental": def.experimental,
		"placeholder": def.placeholder,
		"orbit_key": String(def.orbit_key),
		"sheet_dir": def.sheet_dir,
		"card_art": def.card_art.resource_path,
		"card_icon": def.card_icon.resource_path,
		"damage_per_projectile": def.damage_per_projectile(),
	}
	var module := def.get_module()
	s["module_kind"] = String(module.kind_name())
	if def.kind == AbilityDef.Kind.SHOT and def.delivery == AbilityDef.Delivery.PROJECTILE:
		s["projectile"] = {
			"count": def.projectiles,
			"interval": def.shoot_interval,
			"speed": def.projectile_speed,
			"scale": def.projectile_scale,
			"behavior": def.behavior,
			"config": def.projectile_config.resource_path if def.projectile_config != null else "",
		}
	else:  # meteor / spikes: the module fields ARE the card's numbers
		var fields := {}
		for p in module.get_property_list():
			var name: String = p["name"]
			if (p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				fields[name] = module.get(name)
		s["module_fields"] = fields
	if def.effect != null:
		s["effect"] = {"class": def.effect.get_script().resource_path, "amount": def.effect.get("amount")}
	return s


func _same(expected: Variant, actual: Variant, path: String) -> void:
	if expected is Dictionary:
		for key: String in expected:
			(
				assert_bool((actual as Dictionary).has(key))
				. override_failure_message("%s: %s missing" % [path, key])
				. is_true()
			)
			_same(expected[key], (actual as Dictionary).get(key), path + "." + key)
	elif expected is float or expected is int:
		assert_float(float(actual)).override_failure_message(path).is_equal_approx(float(expected), 1e-4)
	else:
		assert_that(actual).override_failure_message(path).is_equal(expected)


## The golden file keeps the old dump layout; modules of projectile cards compare through the "projectile" block.
func _golden() -> Dictionary:
	var golden := JSON.parse_string(FileAccess.get_file_as_string(GOLDEN)) as Dictionary
	for id: String in golden:
		var card: Dictionary = golden[id]
		var module: Dictionary = card["module"]
		card.erase("module")
		card["module_kind"] = module["kind"]
		if module["kind"] != "projectile":
			(module["fields"] as Dictionary).erase("resource_local_to_scene")
			card["module_fields"] = module["fields"]
	return golden


func test_the_six_originals_load_from_the_catalog_with_their_golden_attributes() -> void:
	var golden := _golden()
	assert_array(golden.keys()).contains_exactly_in_any_order(ORIGINALS.map(func(i): return String(i)))
	assert_array(CardCatalog.errors()).is_empty()
	for id in ORIGINALS:
		assert_bool(CardCatalog.has(id)).is_true()
		_same(golden[String(id)], snapshot(AbilityTuning.get_def(id)), String(id))


func test_there_is_one_source_of_truth_no_parallel_attribute_tables() -> void:
	var constants := (AbilityTuning as GDScript).get_script_constant_map()
	for gone in ["_TABLE", "_ART", "_TEXT", "_DELIVERY", "_KIND", "_BEHAVIOR", "_CARD_FOR", "HEAL_AMOUNT"]:
		assert_bool(constants.has(gone)).override_failure_message("%s still exists" % gone).is_false()
	for id in ORIGINALS:  # the runtime def IS the catalog's (one instance, built from the CardDefinition)
		assert_object(AbilityTuning.get_def(id)).is_same(CardCatalog.ability_def(id))
	assert_array(ProfileCatalog.collection_ids().slice(0, 6)).is_equal(ORIGINALS)


func test_the_basic_attack_casts_and_pays_its_cost() -> void:
	await _spawn_player()
	_player.debug_equip([&"basic", &"fire", &"water"])
	var def := AbilityTuning.get_def(&"basic")
	assert_bool(_player.cast_slot(0)).is_true()
	assert_float(100.0 - _player.mana.current).is_equal_approx(def.mana_cost, 1e-4)
	assert_float(_player.fire_cooldown_timer).is_equal_approx(def.cooldown, 1e-4)


func test_the_support_card_heals_spends_mana_and_refuses_at_full_health() -> void:
	await _spawn_player()
	_player.debug_equip([&"basic", &"life", &"fire"])
	var def := AbilityTuning.get_def(&"life")
	assert_int(def.kind).is_equal(AbilityDef.Kind.INSTANT)
	assert_bool(_player.cast_slot(1)).is_false()  # full health: refused, nothing spent
	assert_float(_player.mana.current).is_equal(100.0)
	_player.health.current_health = _player.health.max_health - 5
	var hp := _player.health.current_health
	assert_bool(_player.cast_slot(1)).is_true()
	assert_int(_player.health.current_health).is_equal(hp + (def.effect as HealEffect).amount)
	assert_float(100.0 - _player.mana.current).is_equal_approx(def.mana_cost, 1e-4)
	assert_float(_player.cooldowns.remaining(&"life")).is_equal_approx(def.cooldown, 1e-4)


func test_the_experimental_cards_stay_out_of_a_release_and_the_originals_stay_in() -> void:
	assert_bool(CardCatalog.has(&"ember")).is_true()  # a debug build has them
	var release := CardCatalog.scan(true)
	var cards: Dictionary = release["cards"]
	for id in ORIGINALS:
		assert_bool(cards.has(id)).is_true()
	for id: StringName in cards:
		assert_bool((cards[id] as CardDefinition).experimental).override_failure_message("%s ships" % id).is_false()
	assert_bool(cards.has(&"ember") or cards.has(&"water_lance")).is_false()
	assert_array(release["errors"]).is_empty()


func test_saves_keep_working_with_the_original_ids() -> void:
	var profile := PlayerProfile.create_new()
	for id in ORIGINALS:
		profile.unlock_card(id)
	var reloaded := PlayerProfile.from_dict(profile.to_dict())
	for id in ORIGINALS:
		assert_bool(reloaded.has_card(id)).override_failure_message("lost %s" % id).is_true()
		assert_bool(ProfileCatalog.is_collection_card(String(id))).is_true()
	assert_array(reloaded.collection_ids().slice(0, 6)).is_equal(ORIGINALS)  # the same stable order
	# a card id nobody knows any more (removed content) is dropped from a save, never fatal
	var dirty := profile.to_dict()
	(dirty["collection"] as Dictionary)["removed_card_id"] = 1
	assert_bool(PlayerProfile.from_dict(dirty).has_card(&"removed_card_id")).is_false()


func test_the_legacy_pickups_still_map_to_the_original_ids() -> void:
	for path: String in AbilityTuning.LEGACY_CARD_TO_ABILITY:
		var id: StringName = AbilityTuning.LEGACY_CARD_TO_ABILITY[path]
		assert_bool(ORIGINALS.has(id)).is_true()
		assert_bool(AbilityTuning.is_card(id)).is_true()


func test_every_original_registers_in_the_run_inventory_and_builds_its_hud_card() -> void:
	var run := RunState.new_run([&"basic", &"", &""], [])
	for id in ORIGINALS:
		if id != &"basic":  # the free basic card is pinned in the hand, never acquired
			var result := run.cards.acquire(id)
			assert_int(result).override_failure_message("cannot acquire %s" % id).is_equal(RunCardState.Result.OK)
		var view := CardView.build(id)
		assert_object(view).override_failure_message("no HUD card for %s" % id).is_not_null()
		assert_int(view.get_child_count()).is_greater(0)
		view.free()
