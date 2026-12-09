# gdlint: disable=max-public-methods
## Sprint 07: reusable UI components (CardWidget, ReserveStack, ShuffleButton, CardCompare, UiTokens) alone and
## against the WHOLE card catalog: a card never needs UI code to show correctly.
extends GdUnitTestSuite

const ORIGINALS: Array[StringName] = [&"basic", &"water", &"earth", &"fire", &"wind", &"life"]

# ---- CardWidget: data ----------------------------------------------------------------------------


func test_every_catalog_card_builds_a_correct_face() -> void:
	CardCatalog.reload(false)
	for id in CardCatalog.ids():
		var def := AbilityTuning.get_def(id)
		var card := CardView.build(id)
		assert_object(card).override_failure_message("no widget for %s" % id).is_not_null()
		assert_str(card.name_text()).override_failure_message("name of %s" % id).is_equal(def.label())
		assert_str(card.cost_text()).override_failure_message("cost of %s" % id).is_equal(str(roundi(def.mana_cost)))
		assert_object(card.art_texture()).override_failure_message("art of %s" % id).is_not_null()
		assert_object(card.frame_texture()).is_same(UiTokens.face_frame(def.rarity))
		var width := UiTokens.font().get_string_size(def.label(), HORIZONTAL_ALIGNMENT_LEFT, -1, card.last_font_size).x
		assert_float(width).override_failure_message("name of %s does not fit" % id).is_less_equal(76.0)
		card.free()


func test_the_five_attack_originals_use_the_v03_face_art_and_life_falls_back_to_legacy() -> void:
	for id: StringName in [&"basic", &"water", &"earth", &"fire", &"wind"]:
		assert_object(AbilityTuning.get_def(id).face_art).override_failure_message("face_art of %s" % id).is_not_null()
	assert_object(AbilityTuning.get_def(&"life").face_art).is_null()
	var life := CardView.build(&"life")
	assert_object(life.art_texture()).is_same(AbilityTuning.get_def(&"life").card_art)  # legacy art in the V03 frame
	life.free()


func test_basic_shows_its_short_name_and_the_full_name_stays_in_the_data() -> void:
	var def := AbilityTuning.get_def(&"basic")
	assert_str(def.short_name).is_equal("Básico")
	assert_str(def.display_name).is_equal("Ataque Básico")
	var card := CardView.build(&"basic")
	assert_str(card.name_text()).is_equal("Básico")
	card.free()


func test_no_card_text_uses_the_old_mp_label() -> void:
	for id in CardCatalog.ids():
		var card := CardView.build(id)
		assert_str(card.cost_text()).is_not_equal("%d MP" % roundi(AbilityTuning.get_def(id).mana_cost))
		assert_bool(card.cost_text().contains("MP")).is_false()
		card.free()


# ---- CardWidget: states (every state is a shape, not only a colour) ------------------------------


func test_the_states_are_distinct_and_prioritised() -> void:
	var card := CardView.build(&"water")
	assert_str(card.state_name()).is_equal("ready")
	card.set_state(0.0, 0.0, 2)  # lacks 2 units of mana
	assert_str(card.state_name()).is_equal("no_mana")
	assert_str(card.tag_text()).is_equal("-2")  # the missing units are written, not only coloured
	card.set_state(0.6, 0.55, 0)
	assert_str(card.state_name()).is_equal("cooldown")
	assert_str(card.seconds_text()).is_equal("0.6")
	card.set_state(0.6, 0.55, 3)  # cooldown beats no mana
	assert_str(card.state_name()).is_equal("cooldown")
	card.set_state(0.0, 0.0, 0, 0)  # exhausted beats everything
	assert_str(card.state_name()).is_equal("exhausted")
	assert_str(card.tag_text()).is_equal("x0")
	card.set_state(0.0, 0.0, 0, -1)
	assert_str(card.state_name()).is_equal("ready")
	assert_bool(card.is_available()).is_true()
	card.free()


func test_the_cooldown_seconds_are_readable_at_any_length() -> void:
	var card := CardView.build(&"life")  # an 8 s card
	card.set_state(8.0, 1.0, 0)
	assert_str(card.seconds_text()).is_equal("8.0")
	card.set_state(12.4, 1.0, 0)
	assert_str(card.seconds_text()).is_equal("13")
	card.free()


func test_selection_is_a_state_independent_of_the_others() -> void:
	var card := CardView.build(&"basic")
	card.set_state(0.0, 0.0, 1, -1, true)
	assert_bool(card.selected).is_true()
	assert_str(card.state_name()).is_equal("no_mana")
	card.set_selected(false)
	assert_bool(card.selected).is_false()
	card.free()


func test_a_power_card_shows_poder_instead_of_a_cost() -> void:
	var def := AbilityDef.new()
	def.id = &"probe_power"
	def.display_name = "Poder"
	def.kind = AbilityDef.Kind.UNLOCK
	def.card_art = load("res://assets/cards/neutral/neutralcardbg.png")
	var card := CardWidget.new()
	card.bind(def)
	assert_str(card.cost_text()).is_equal("poder")
	card.free()


# ---- ReserveStack --------------------------------------------------------------------------------


func test_the_pile_thickness_is_proportional_and_capped() -> void:
	var pile := ReserveStack.new()
	pile.count = 0
	assert_int(pile.layers()).is_equal(0)
	assert_bool(pile.is_empty()).is_true()
	pile.count = 1
	assert_int(pile.layers()).is_equal(1)
	pile.count = 7
	assert_int(pile.layers()).is_equal(7)
	pile.count = ReserveStack.MAX_LAYERS
	assert_int(pile.layers()).is_equal(ReserveStack.MAX_LAYERS)
	pile.count = 400
	assert_int(pile.layers()).is_equal(ReserveStack.MAX_LAYERS)  # never more than MAX_LAYERS textures
	pile.count = -3
	assert_int(pile.count).is_equal(0)
	pile.free()


func test_the_layer_offsets_are_small_and_deterministic() -> void:
	for layer in 40:
		var shift := ReserveStack.jitter(layer)
		assert_int(shift).is_between(-1, 1)
		assert_int(ReserveStack.jitter(layer)).is_equal(shift)
	var seen := {}
	for layer in ReserveStack.MAX_LAYERS:
		seen[ReserveStack.jitter(layer)] = true
	assert_int(seen.size()).is_greater(1)  # the layers really are offset from one another


func test_the_top_of_the_pile_rises_one_pixel_per_card() -> void:
	var pile := ReserveStack.new()
	pile.count = 1
	var one := pile.top_offset().y
	pile.count = 6
	assert_float(one - pile.top_offset().y).is_equal(5.0)
	pile.free()


func test_the_riffle_always_ends_at_rest() -> void:
	var pile := ReserveStack.new()
	pile.count = 8
	pile._set_riffle(0.5)
	assert_float(pile.agitation).is_greater(0.9)
	pile._set_riffle(1.0)
	assert_float(pile.agitation).is_equal(0.0)
	pile.free()


# ---- ShuffleButton -------------------------------------------------------------------------------


func test_the_shuffle_button_is_one_component_with_two_states() -> void:
	var button := ShuffleButton.new()
	button.cost = RunCardState.SHUFFLE_HP_COST
	button.refresh(5, false)
	assert_bool(button.disabled).is_false()
	assert_str(button.title_text()).is_equal("Embaralhar")
	assert_str(button.cost_text()).is_equal("-1")
	assert_bool(button.shows_cross()).is_false()
	button.refresh(1, false)  # the rule: life must stay above the cost
	assert_bool(button.disabled).is_true()
	assert_str(button.title_text()).is_equal("Embaralhar")  # same component, same title
	assert_str(button.note_text()).is_equal("precisa de 2+")
	assert_bool(button.shows_cross()).is_true()
	button.refresh(5, true)  # an animation is running: disabled but without the "blocked" X
	assert_bool(button.disabled).is_true()
	assert_bool(button.shows_cross()).is_false()
	button.free()


func test_the_shuffle_rule_matches_the_run_state_rule() -> void:
	var button := ShuffleButton.new()
	button.cost = RunCardState.SHUFFLE_HP_COST
	for hp in range(0, 6):
		button.refresh(hp, false)
		var run := RunCardState.new_run([&"basic", &"fire", &"water"], [&"earth", &"wind"])
		run.open_draw()
		var allowed: bool = run.shuffle(hp)["result"] == RunCardState.Result.OK
		assert_bool(button.can_shuffle()).override_failure_message("hp %d" % hp).is_equal(allowed)
	button.free()


# ---- CardCompare ---------------------------------------------------------------------------------


func test_the_comparison_rows_carry_signed_deltas() -> void:
	var compare := CardCompare.new()
	compare.show_card(AbilityTuning.get_def(&"earth"), AbilityTuning.get_def(&"fire"), "espaço 3")
	var by_name := {}
	for row in compare.rows:
		by_name[row["name"]] = row
	assert_str(by_name["Dano"]["delta"]).is_equal("+0,5")  # 2,5 -> 3
	assert_int(by_name["Dano"]["better"]).is_equal(1)
	assert_str(by_name["Mana"]["delta"]).is_equal("-1")  # 4 -> 3
	assert_int(by_name["Mana"]["better"]).is_equal(1)  # cheaper is better
	assert_str(by_name["Recarga"]["delta"]).is_equal("+0,2s")  # 0,9 -> 1,1
	assert_int(by_name["Recarga"]["better"]).is_equal(-1)
	assert_str(by_name["Recarga"]["value"]).is_equal("0,9s -> 1,1s")
	assert_str(compare.title_label.text).contains("espaço 3")
	compare.free()


func test_the_comparison_columns_have_fixed_widths_so_values_never_overlap() -> void:
	var compare := CardCompare.new()
	compare.show_card(AbilityTuning.get_def(&"earth"), AbilityTuning.get_def(&"fire"))
	var grid := compare._grid
	var widest := UiTokens.font().get_string_size("0,35s -> 10s", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_BODY).x
	assert_float(widest).is_less(CardCompare.COL_VALUES)  # the longest value still fits its own column
	assert_int(grid.columns).is_equal(4)
	for child in grid.get_children():
		if child is Label:
			assert_bool((child as Label).clip_text).is_true()
	compare.free()


func test_without_a_target_the_panel_shows_plain_numbers() -> void:
	var compare := CardCompare.new()
	compare.show_card(AbilityTuning.get_def(&"water"))
	for row in compare.rows:
		assert_str(row["delta"]).is_equal("")
	assert_str(compare.rows[0]["value"]).is_equal("1,5")
	compare.free()


func test_a_support_card_shows_its_effect_instead_of_damage() -> void:
	var compare := CardCompare.new()
	compare.show_card(AbilityTuning.get_def(&"life"))
	var names: Array = compare.rows.map(func(row: Dictionary) -> String: return row["name"])
	assert_array(names).contains(["Mana", "Recarga", "Efeito"])
	assert_array(names).not_contains(["Dano"])
	compare.free()


func test_every_catalog_card_can_be_compared_with_every_original() -> void:
	CardCatalog.reload(false)
	var compare := CardCompare.new()
	for id in CardCatalog.ids():
		for other in ORIGINALS:
			compare.show_card(AbilityTuning.get_def(id), AbilityTuning.get_def(other))
			assert_int(compare.rows.size()).is_greater_equal(2)
	compare.free()


func test_number_format_uses_comma_decimals_without_trailing_zeros() -> void:
	assert_str(CardCompare.fmt(2.5)).is_equal("2,5")
	assert_str(CardCompare.fmt(3.0)).is_equal("3")
	assert_str(CardCompare.fmt(0.35, "s")).is_equal("0,35s")
	assert_str(CardCompare.fmt(1.1, "s")).is_equal("1,1s")


# ---- tokens --------------------------------------------------------------------------------------


func test_the_icons_and_face_parts_exist_at_their_native_sizes() -> void:
	for icon in ["mana", "vitalidade", "dano", "recarga", "alcance", "area_efeito", "cadencia"]:
		for px in [16, 24]:
			var texture := UiTokens.icon(icon, px)
			assert_object(texture).override_failure_message("%s_%d" % [icon, px]).is_not_null()
			assert_int(texture.get_width()).is_equal(px)
	assert_vector(Vector2(UiTokens.face_base().get_size())).is_equal(UiTokens.CARD)
	assert_vector(Vector2(UiTokens.face_back().get_size())).is_equal(UiTokens.CARD)
	for rarity in UiTokens.RARITY_FRAMES.size():
		assert_vector(Vector2(UiTokens.face_frame(rarity).get_size())).is_equal(UiTokens.CARD)


func test_reduced_motion_collapses_durations() -> void:
	UiTokens.reduce_motion = true
	assert_float(UiTokens.dur(0.45)).is_equal(0.0)
	assert_bool(UiTokens.motion_on()).is_false()
	UiTokens.reduce_motion = false
	assert_float(UiTokens.dur(0.45)).is_equal(0.45)
