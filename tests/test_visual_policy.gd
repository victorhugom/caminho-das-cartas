## Guards the validation infrastructure's own configuration (tests/visual/coverage.json "scenario_policy").
## The full behavioural tests of the policy live in tools/visual/test_policy.mjs (node --test); this suite makes the
## same structural promise visible to the gdUnit4 gate: every exception is classified, justified and never stale.
extends GdUnitTestSuite

const COVERAGE := "res://tests/visual/coverage.json"
const SCENARIOS := "res://tests/visual/scenarios/"
const CATEGORIES := ["expectations_only", "baseline_deferred"]
const LOBBY_DEFERRED := ["combat_crosshair", "combat_shot_in_deck_area", "combat_click_over_prompt"]

var _coverage: Dictionary


func before_test() -> void:
	_coverage = JSON.parse_string(FileAccess.get_file_as_string(COVERAGE))


func _policy() -> Dictionary:
	return _coverage.get("scenario_policy", {})


func test_policy_exists_and_is_not_empty() -> void:
	assert_bool(_policy().is_empty()).is_false()


func test_every_exception_has_a_known_category_and_a_documented_reason() -> void:
	for scenario: String in _policy():
		var entry: Dictionary = _policy()[scenario]
		assert_array(CATEGORIES).override_failure_message("%s: unknown category" % scenario).contains(
			[entry.get("category")]
		)
		(
			assert_int(String(entry.get("reason", "")).strip_edges().length())
			. override_failure_message("%s: reason too short" % scenario)
			. is_greater_equal(20)
		)


func test_every_exception_names_an_existing_scenario() -> void:
	for scenario: String in _policy():
		(
			assert_bool(FileAccess.file_exists(SCENARIOS + scenario + ".json"))
			. override_failure_message("%s: no such scenario file" % scenario)
			. is_true()
		)


func test_every_exception_scenario_declares_expectations() -> void:
	for scenario: String in _policy():
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCENARIOS + scenario + ".json"))
		(
			assert_int((data.get("expect", []) as Array).size())
			. override_failure_message("%s: without explicit expectations nothing would be verified" % scenario)
			. is_greater(0)
		)


func test_deferred_baselines_name_the_milestone_that_owes_them() -> void:
	for scenario: String in _policy():
		var entry: Dictionary = _policy()[scenario]
		if entry["category"] == "baseline_deferred":
			assert_str(String(entry.get("until", ""))).override_failure_message("%s needs until" % scenario).contains(
				"M2"
			)


func test_the_three_lobby_baselines_are_registered_as_m2_pending_items() -> void:
	for scenario in LOBBY_DEFERRED:
		assert_str(String(_policy()[scenario]["category"])).is_equal("baseline_deferred")
