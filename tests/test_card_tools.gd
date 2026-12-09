## Sprint 06: the card tooling (tools/card_editor.gd behind new-card.ps1 / edit-card.ps1) and the simulator data export.
## Everything works on in-memory duplicates: no resource of the project is written.
extends GdUnitTestSuite

const CATALOG_JSON := "res://tools/balance/data/catalog.json"


func _copy(id: StringName) -> CardDefinition:
	return CardCatalog.card(id).duplicate(true) as CardDefinition


func _apply(card: CardDefinition, cfg: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	CardEditor.apply(card, cfg, errors)
	return errors


func before_test() -> void:
	CardCatalog.reload()


func test_editing_changes_only_what_is_named_and_keeps_the_module_values() -> void:
	var card := _copy(&"ember")
	var before := CardEditor.describe(card)
	var errors := _apply(card, {"mana": 3, "cooldown": 0.8, "params": {"impact_scale": 1.8}})
	assert_array(Array(errors)).is_empty()
	var after := CardEditor.describe(card)
	assert_float(after["mana"]).is_equal(3.0)
	assert_float(after["cooldown"]).is_equal(0.8)
	assert_float(after["params"]["impact_scale"]).is_equal(1.8)
	for key: String in before:  # everything else, module values included, is untouched
		if key not in ["mana", "cooldown", "params"]:
			assert_that(after[key]).override_failure_message(key).is_equal(before[key])
	assert_float(after["params"]["conjure"]).is_equal(before["params"]["conjure"])
	assert_array(Array(CardCatalog.validate(card, "ember"))).is_empty()


func test_describe_then_apply_is_a_no_op_for_every_catalog_card() -> void:
	for id in CardCatalog.ids():
		var card := _copy(id)
		var before := JSON.stringify(CardEditor.describe(card))
		assert_array(Array(_apply(card, CardEditor.describe(card)))).override_failure_message(String(id)).is_empty()
		assert_str(JSON.stringify(CardEditor.describe(card))).override_failure_message(String(id)).is_equal(before)


func test_names_generic_paths_assets_and_flags() -> void:
	var card := _copy(&"water_lance")
	var errors := _apply(
		card,
		{
			"rarity": "rare",
			"element": "Air",
			"set": {"delivery.count": 3, "mana_cost": 4, "cooldown": 0.5},
			"art": {"card_icon": "res://assets/cards/water/watershooticon.png", "orbit_key": "agua"},
			"playtest_reserve": true,
		}
	)
	assert_array(Array(errors)).is_empty()
	assert_int(card.rarity).is_equal(CardDefinition.Rarity.RARE)
	assert_int(card.element).is_equal(Enums.ELEMENTS.Air)
	assert_int((card.delivery as ProjectileDelivery).count).is_equal(3)
	assert_float(card.mana_cost).is_equal(4.0)
	assert_str(card.card_icon.resource_path).is_equal("res://assets/cards/water/watershooticon.png")
	assert_str(String(card.orbit_key)).is_equal("agua")
	assert_bool(card.playtest_reserve).is_true()


func test_bad_edits_are_reported_not_applied_silently() -> void:
	var cases := {
		"unknown rarity": {"rarity": "legendary"},
		"unknown params": {"params": {"nope": 1}},
		"unknown property": {"set": {"nope": 1}},
		"bad path": {"set": {"a.b.c": 1}},
		"texture not found": {"art": {"card_icon": "res://missing.png"}},
		"unknown art key": {"art": {"x": "y"}},
		"unknown delivery": {"delivery": "teleport"},
		"unknown sound key": {"sounds": {"boom": ""}},
	}
	for expected: String in cases:
		var errors := _apply(_copy(&"water_lance"), cases[expected])
		assert_str(" | ".join(errors)).override_failure_message(expected).contains(expected.split(" ")[-1])


func test_the_catalog_rules_still_judge_an_edited_card() -> void:
	var card := _copy(&"ember")
	assert_array(Array(_apply(card, {"mana": 11}))).is_empty()  # the editor only applies...
	assert_str(" | ".join(CardCatalog.validate(card, "ember"))).contains("mana_cost")  # ...the catalog refuses
	card = _copy(&"ember")
	_apply(card, {"mana": 2.5})
	assert_str(" | ".join(CardCatalog.validate(card, "ember"))).contains("whole number")


func test_an_instant_card_is_edited_through_its_effect_and_a_shot_has_none() -> void:
	var life := _copy(&"life")
	assert_array(Array(_apply(life, {"effect_params": {"amount": 4}}))).is_empty()
	assert_int((life.effect as HealEffect).amount).is_equal(4)
	assert_str(" | ".join(_apply(_copy(&"water"), {"effect_params": {"amount": 4}}))).contains("no effect")


func test_replacing_the_delivery_starts_from_the_new_module_and_the_same_kind_keeps_values() -> void:
	var card := _copy(&"ember")
	_apply(card, {"delivery": "meteor"})
	assert_float((card.delivery as MeteorDelivery).conjure).is_equal(0.2)  # same kind: values kept
	_apply(card, {"delivery": "area_burst", "range_max": 150})
	assert_str(String(card.delivery.kind_name())).is_equal("area_burst")
	assert_array(Array(CardCatalog.validate(card, "ember"))).is_empty()


func test_the_simulator_data_is_the_live_catalog() -> void:
	var exported := JSON.parse_string(FileAccess.get_file_as_string(CATALOG_JSON)) as Dictionary
	assert_bool(exported.has("cards")).is_true()
	var live := CardCatalog.scan(false)["cards"] as Dictionary
	var entries := {}
	for entry: Dictionary in exported["cards"]:
		entries[entry["id"]] = JSON.stringify(entry, "", true)
	assert_array(entries.keys()).contains_exactly_in_any_order(live.keys().map(func(i): return String(i)))
	for id: StringName in live:
		var now := JSON.stringify(JSON.parse_string(JSON.stringify(CardEditor.describe(live[id]))), "", true)
		(
			assert_str(entries[String(id)])
			. override_failure_message(
				"tools/balance/data/catalog.json is stale for '%s': run tools/export-catalog.ps1" % id
			)
			. is_equal(now)
		)
	var mana := (exported["game"] as Dictionary)["mana"] as Dictionary
	assert_float(mana["start_capacity"]).is_equal(AbilityTuning.MANA_START_CAPACITY)
	assert_float(mana["regen_per_second"]).is_equal(AbilityTuning.MANA_REGEN_PER_SECOND)
