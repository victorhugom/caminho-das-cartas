## Guards the validation infrastructure's own configuration (tests/visual/coverage.json "scenario_policy").
## The full behavioural tests of the policy live in tools/visual/test_policy.mjs (node --test); this suite makes the
## same structural promise visible to the gdUnit4 gate: every exception is classified, justified and never stale.
extends GdUnitTestSuite

const COVERAGE := "res://tests/visual/coverage.json"
const SCENARIOS := "res://tests/visual/scenarios/"
const CATEGORIES := ["expectations_only", "baseline_deferred"]
const LOBBY_DEFERRED := ["combat_crosshair", "combat_shot_in_deck_area", "combat_click_over_prompt"]
## Deferred in M3 and approved by the user at the M3 close-out (2026-12-06).
const M3_APPROVED := [
	"deck_fan_screen",
	"drag_real_mouse",
	"card_select_fire",
	"ability_mana_cooldown",
	"ritual_draw_flow",
]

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
			var until := String(entry.get("until", ""))
			var names_a_milestone := RegEx.create_from_string("M[0-9]+").search(until) != null
			(
				assert_bool(names_a_milestone)
				. override_failure_message("%s: until must name a milestone (M<n>)" % scenario)
				. is_true()
			)


func test_the_three_lobby_baselines_owed_by_m2_now_exist_and_are_no_longer_deferred() -> void:
	for scenario in LOBBY_DEFERRED:
		(
			assert_bool(_policy().has(scenario))
			. override_failure_message("%s must not stay in the policy" % scenario)
			. is_false()
		)
		var baseline := "res://tests/visual/baselines/%s/baseline.json" % scenario
		(
			assert_bool(FileAccess.file_exists(baseline))
			. override_failure_message("%s: approved baseline missing" % scenario)
			. is_true()
		)


func test_the_five_m3_baselines_were_approved_and_are_no_longer_deferred() -> void:
	for scenario: String in M3_APPROVED:
		(
			assert_bool(_policy().has(scenario))
			. override_failure_message("%s must not stay in the policy" % scenario)
			. is_false()
		)
		var baseline := "res://tests/visual/baselines/%s/baseline.json" % scenario
		(
			assert_bool(FileAccess.file_exists(baseline))
			. override_failure_message("%s: approved baseline missing" % scenario)
			. is_true()
		)
