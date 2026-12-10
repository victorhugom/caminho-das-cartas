# gdlint: disable=max-public-methods
## Sprint 07 on a real Player: the gameplay HUD (mana under the hearts, the 3-card hand with its states, the inventory
## badge, critical life) and the tarot draw (reserve pile, exact count, comparison panel, single shuffle button).
## Rules are untouched: these tests read what the player sees, they do not change what the game does.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player


func before_test() -> void:
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_RESERVE, 4242)
	Globals.run.mana.set_capacity(10.0)
	Globals.run.mana.current = 10.0
	Globals.run.build_confirmed = true
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = Vector2(400, 400)
	_holder.add_child(_player)
	_player.card_aim.aim_direction = Vector2.RIGHT


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()
	Globals.run = null


# ---- HUD -----------------------------------------------------------------------------------------


func test_the_hand_shows_the_three_cards_from_their_definitions() -> void:
	var hud := _player.ability_hud
	hud._refresh()
	assert_int(hud.cards.size()).is_equal(3)
	var expected := [&"fire", &"water", &"wind"]
	for i in 3:
		var def := AbilityTuning.get_def(expected[i])
		assert_str(hud.cards[i].name_text()).is_equal(def.label())
		assert_str(hud.cards[i].cost_text()).is_equal(str(roundi(def.mana_cost)))
		assert_object(hud.cards[i].frame_texture()).is_same(UiTokens.face_frame(def.rarity))


func test_a_new_catalog_card_appears_in_the_hand_with_no_ui_code() -> void:
	CardCatalog.reload(false)
	_player.debug_equip([&"basic", &"ember", &"water_lance"])  # experimental demo cards: data only
	_player.ability_hud._refresh()
	var ember := AbilityTuning.get_def(&"ember")
	assert_str(_player.ability_hud.cards[1].name_text()).is_equal(ember.label())
	assert_str(_player.ability_hud.cards[1].cost_text()).is_equal(str(roundi(ember.mana_cost)))
	assert_str(_player.ability_hud.cards[2].name_text()).is_equal(AbilityTuning.get_def(&"water_lance").label())


func test_mana_shortage_is_written_on_the_card_not_only_coloured() -> void:
	var hud := _player.ability_hud
	_player.mana.current = 1.0
	hud._refresh()
	assert_str(hud.cards[0].state_name()).is_equal("no_mana")  # fire costs 4
	assert_str(hud.cards[0].tag_text()).is_equal("-3")
	assert_str(hud.cards[1].tag_text()).is_equal("-1")  # water costs 2
	assert_str(hud.cards[2].tag_text()).is_equal("-4")  # wind costs 5
	assert_bool(hud.slot_unavailable(0)).is_true()
	_player.mana.current = 10.0
	hud._refresh()
	for card in hud.cards:
		assert_str(card.state_name()).is_equal("ready")
		assert_str(card.tag_text()).is_equal("")


func test_cooldown_shows_seconds_and_differs_from_the_mana_shortage() -> void:
	var hud := _player.ability_hud
	_player.cooldowns.start(&"water", 2.0)
	hud._refresh()
	assert_str(hud.cards[1].state_name()).is_equal("cooldown")
	assert_str(hud.cards[1].seconds_text()).is_equal("2.0")
	assert_bool(hud.slot_unavailable(1)).is_true()
	_player.mana.current = 0.0
	hud._refresh()
	assert_str(hud.cards[1].state_name()).is_equal("cooldown")  # cooldown is shown first; the shortage stays on the tag
	assert_str(hud.cards[0].state_name()).is_equal("no_mana")


func test_the_selected_shot_is_marked() -> void:
	var hud := _player.ability_hud
	hud._refresh()
	assert_bool(hud.cards[0].selected).is_equal(_player.selected_shot == &"fire")
	assert_bool(hud.cards[1].selected).is_equal(_player.selected_shot == &"water")


func test_the_hud_has_no_permanent_noise_and_the_badge_shows_the_inventory() -> void:
	var hud := _player.ability_hud
	hud._refresh()
	assert_str(hud.capacity_label.text).is_equal(
		"Inventário %d/%d" % [_player.run_cards.owned.size(), _player.run_cards.capacity]
	)
	assert_bool("mana_label" in hud).is_false()  # Sprint 10: no numeric mana count, only the animated gems
	assert_int(hud.mana_orbs.count).is_equal(10)
	assert_bool("basic_label" in hud).is_false()  # "Tiro: ..." line is gone
	for card in hud.cards:
		assert_bool(card.cost_text().contains("MP")).is_false()


func test_the_mana_units_are_the_24_px_art_and_only_the_unlocked_ones() -> void:
	var hud := _player.ability_hud
	hud._refresh()
	assert_int(hud.mana_orbs.count).is_equal(10)
	assert_float(hud.mana_orbs.custom_minimum_size.y).is_equal(24.0)
	_player.mana.set_capacity(3.0)
	hud.mana_orbs._process(0.0)
	assert_int(hud.mana_orbs.count).is_equal(3)  # no locks, no placeholders


func test_a_refused_cast_shakes_the_card_and_blinks_the_units() -> void:
	var hud := _player.ability_hud
	hud._refresh()
	var before := hud.mana_orbs.denied_flashes
	_player.last_denied_id = &"fire"
	_player.denied_serial += 1
	hud._refresh()
	assert_int(hud.mana_orbs.denied_flashes).is_equal(before + 1)


func test_critical_life_turns_the_vignette_on_and_healing_turns_it_off() -> void:
	var hud := _player.ability_hud
	hud._refresh()
	assert_bool(hud.critical).is_false()
	_player.health.decrease_health(_player.health.current_health - 2)
	hud._refresh()
	assert_bool(hud.critical).is_true()
	assert_bool(hud.get_node("Root/CriticalVignette").visible).is_true()
	_player.health.increase_health(5)
	hud._refresh()
	assert_bool(hud.critical).is_false()


func test_the_control_legend_fades_after_the_first_minute() -> void:
	var hud_scene := Hud
	hud_scene.hint_left = 0.0
	hud_scene._process(0.016)
	if OS.get_name() not in ["Android", "iOS"]:
		assert_bool(hud_scene.commands.visible).is_false()
	hud_scene.hint_left = Hud.HINT_SECONDS


# ---- tarot draw ----------------------------------------------------------------------------------


func test_the_pile_and_its_exact_count_follow_the_reserve() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._update_state_text()
	var reserve := _player.run_cards.reserve_units().size()
	assert_int(ritual._deck.count).is_equal(reserve)
	assert_int(ritual._deck.layers()).is_equal(mini(reserve, ReserveStack.MAX_LAYERS))
	assert_str(ritual._deck_count.text).contains(str(reserve))
	assert_str(ritual._deck_count.text).contains("na reserva")


func test_an_empty_reserve_is_shown_as_empty() -> void:
	_player.debug_deck([&"fire", &"water", &"wind"], [])
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._update_state_text()
	assert_bool(ritual._deck.is_empty()).is_true()
	assert_str(ritual._deck_count.text).is_equal("Reserva vazia")


func test_one_card_in_the_reserve_reads_in_the_singular() -> void:
	_player.debug_deck([&"fire", &"water", &"wind"], [&"earth"])
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._update_state_text()
	assert_str(ritual._deck_count.text).contains("1 carta")
	assert_str(ritual._deck_count.text).not_contains("cartas")


func test_cards_are_dealt_from_the_top_of_the_pile() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._update_state_text()
	var from := ritual.deck_position()
	assert_float(from.x).is_between(ritual._deck.position.x, ritual._deck.position.x + ReserveStack.MAX_LAYERS)
	assert_float(from.y).is_equal(ritual._deck.position.y + ritual._deck.top_offset().y)


func test_the_shuffle_button_follows_life_and_blocks_at_one_hp() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._update_state_text()
	assert_bool(ritual._shuffle_button.disabled).is_false()
	_player.health.decrease_health(_player.health.current_health - 1)
	ritual._update_state_text()
	assert_bool(ritual._shuffle_button.disabled).is_true()
	assert_bool(ritual._shuffle_button.shows_cross()).is_true()
	assert_int(_player.health.current_health).is_equal(1)  # nothing was spent by looking at it


func test_every_shuffle_button_line_fits_inside_the_button_in_both_states() -> void:
	var button := ShuffleButton.new()
	add_child(button)
	for current_life: int in [5, 1]:
		button.refresh(current_life, false)
		for node_name: String in ["Title", "Note", "Cost"]:
			var label := button.get_node(node_name) as Label
			var font := label.get_theme_font("font")
			var px := label.get_theme_font_size("font_size")
			var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			assert_bool(width <= label.size.x).override_failure_message(
				"%s (%s) mede %.0f px > %.0f" % [node_name, label.text, width, label.size.x]
			).is_true()
	button.free()


func test_the_comparison_panel_shows_the_hovered_card_against_the_target_space() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._update_state_text()
	assert_bool(ritual._compare.visible).is_false()
	ritual.selected_option = 0
	ritual._hot_slot = 2
	ritual._update_compare()
	assert_bool(ritual._compare.visible).is_true()
	var option := AbilityTuning.get_def(_player.run_cards.option_ids()[0])
	var target := AbilityTuning.get_def(_player.run_cards.equipped_ids()[2])
	assert_str(ritual._compare.title_label.text).contains(option.display_name)
	assert_str(ritual._compare.title_label.text).contains("espaço 3")
	assert_str(ritual._drop_note.text).contains(target.display_name)  # "<card> volta à reserva"
	ritual.selected_option = -1
	ritual._hot_slot = -1
	ritual._update_compare()
	assert_bool(ritual._compare.visible).is_false()


func test_a_drop_target_is_a_dashed_frame() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._highlight_slot(1)
	assert_bool(ritual._slot_frames[1].hot).is_true()
	assert_bool(ritual._slot_frames[0].hot).is_false()
	ritual._highlight_slot(-1)
	assert_bool(ritual._slot_frames[1].hot).is_false()


func test_hand_cards_on_the_table_carry_their_position_key() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	ritual._refresh_hand()
	for i in ritual._hand_nodes.size():
		assert_str((ritual._hand_nodes[i] as CardWidget).key_text).is_not_empty()


func test_the_layout_fits_the_native_ui_space() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	var space := Rect2(Vector2.ZERO, get_tree().root.get_visible_rect().size)
	for i in 3:
		assert_bool(space.encloses(Rect2(ritual.option_position(i), UiTokens.CARD))).is_true()
		assert_bool(space.encloses(Rect2(ritual.hand_position(i), UiTokens.CARD))).is_true()
	assert_bool(space.encloses(Rect2(ritual._shuffle_button.position, ShuffleButton.SIZE))).is_true()


func test_the_unified_playtest_resizes_the_reserve_without_touching_the_hand() -> void:
	var probe := UiPlaytest.new()
	probe.player = _player
	for step in UiPlaytest.RESERVE_STEPS.size():
		probe._reserve_step = step
		probe._apply_reserve()
		var want: int = UiPlaytest.RESERVE_STEPS[step]
		if want >= 0:
			assert_int(_player.run_cards.reserve_units().size()).is_equal(want)
		assert_array(_player.run_cards.equipped_ids()).is_equal([&"fire", &"water", &"wind"])
	probe.free()


## Sprint 09B: the three revealed cards are the visual centre of the screen (feedback of the director).
func test_the_revealed_cards_are_centred_on_the_whole_screen_with_uniform_gaps() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	var width := get_tree().root.get_visible_rect().size.x
	var w := UiTokens.CARD.x
	var left := ritual.option_position(0).x
	var right := ritual.option_position(2).x + w
	assert_float((left + right) / 2.0).is_equal_approx(width / 2.0, 0.5)  # centred on the screen, not on the pile
	var gap_a := ritual.option_position(1).x - (ritual.option_position(0).x + w)
	var gap_b := ritual.option_position(2).x - (ritual.option_position(1).x + w)
	assert_float(gap_a).is_equal_approx(gap_b, 0.01)
	for i in 3:  # the combat hand has the same centring and spacing, right under the revealed row
		assert_float(ritual.hand_position(i).x).is_equal_approx(ritual.option_position(i).x, 0.01)
		assert_float(ritual.hand_position(i).y).is_greater(ritual.option_position(i).y + UiTokens.CARD.y)


func test_pile_left_panel_right_and_opening_the_panel_does_not_move_the_row() -> void:
	var ritual := _player.ritual
	ritual.open()
	ritual.busy = false
	var before: Array[Vector2] = [ritual.option_position(0), ritual.option_position(1), ritual.option_position(2)]
	ritual._compare.visible = true
	ritual._layout()
	for i in 3:
		assert_vector(ritual.option_position(i)).is_equal(before[i])
	var row := Rect2(before[0], Vector2(before[2].x + UiTokens.CARD.x - before[0].x, UiTokens.CARD.y))
	assert_float(ritual._deck.position.x + ReserveStack.FACE.x).is_less(row.position.x)  # the pile is left of the row
	assert_float(ritual._compare.position.x).is_greater(row.end.x)  # the panel is right of the row
	var screen := get_tree().root.get_visible_rect().size
	assert_float(ritual._compare.position.x + TarotRitual.PANEL_WIDTH).is_less_equal(screen.x)
	# the shuffle button belongs to the pile column: clear of the row and inside the screen
	var button := Rect2(ritual._shuffle_button.position, ShuffleButton.SIZE)
	assert_bool(button.intersects(row)).is_false()
	assert_float(button.position.x).is_greater_equal(0.0)
	assert_float(ritual._title.position.x + ritual._title.size.x / 2.0).is_equal_approx(screen.x / 2.0, 0.5)
