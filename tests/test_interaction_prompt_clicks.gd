## Bug M1 (playtest, 1st report; a legitimate fix, kept): the "E - Enter" prompt of the InteractionUI appears only
## inside an interactable area, and its RichTextLabel kept the default STOP mouse filter, so a click that landed on
## the prompt (just below the character) was consumed by the label and never reached Player._unhandled_input.
## NOTE: this was NOT the cause of the portal shot bug reported afterwards; see test_projectile_trigger_areas.gd.
## Behavioural proof (real window, real clicks): tests/visual/scenarios/combat_click_over_prompt.json. The headless
## runner does not route clicks through the GUI, so here we check the state that decides it: nothing visible in the
## prompt may use the STOP filter.
extends GdUnitTestSuite

const INTERACTION_UI := preload("res://interactable/InteractionUI.tscn")

var _ui: InteractionUI


func before_test() -> void:
	_ui = INTERACTION_UI.instantiate()
	get_tree().root.add_child(_ui)
	_ui.show_interaction("Entrar")
	await get_tree().process_frame


func after_test() -> void:
	_ui.queue_free()


func test_no_visible_prompt_control_consumes_clicks() -> void:
	var checked := 0
	for node in _ui.canvas_layer.find_children("*", "Control", true, false):
		if not (node as Control).is_visible_in_tree():
			continue  # e.g. the label's own scrollbar, hidden: it cannot take a click
		checked += 1
		(
			assert_int((node as Control).mouse_filter)
			. override_failure_message("%s would swallow clicks meant for the shot" % node.name)
			. is_not_equal(Control.MOUSE_FILTER_STOP)
		)
	assert_int(checked).override_failure_message("the prompt must be visible for this test").is_greater(2)


func test_the_prompt_text_is_still_shown() -> void:
	assert_bool(_ui.canvas_layer.visible).is_true()
	assert_str(_ui.rich_text_label.text).is_equal("Entrar")
