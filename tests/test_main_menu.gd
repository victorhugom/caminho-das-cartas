## Menu principal V0.2: regras de integracao (continuar/novo jogo/sobrescrita), navegacao e foco, paineis, configuracoes
## persistentes, ranking sem dados falsos, parallax limitado e reducao de movimento. Teste TECNICO: prova comportamento,
## nao a fidelidade visual (essa e dos cenarios menu_* e da aprovacao humana).
extends GdUnitTestSuite

const MENU_SCENE := "res://gui/menu/main_menu.tscn"
const TEMP_DIR := "user://test_menu"

var _menu: MainMenu
var _saved_profile: PlayerProfile
var _saved_store: ProfileStore
var _saved_motion := false
var _saved_volumes := {}


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	_saved_motion = MenuSettings.reduce_motion
	for bus in GlobalAudio.USER_BUSES:
		_saved_volumes[bus] = GlobalAudio.get_user_volume(bus)
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	Globals.profile_store = ProfileStore.new(TEMP_DIR + "/profile.json")
	Globals.profile = PlayerProfile.create_new()


func after_test() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
	Globals.profile = _saved_profile
	Globals.profile_store = _saved_store
	MenuSettings.set_reduce_motion(_saved_motion)
	MenuSettings.apply()
	for bus: StringName in _saved_volumes:
		GlobalAudio.set_user_volume(bus, _saved_volumes[bus], false)
	for file in DirAccess.get_files_at(TEMP_DIR):
		DirAccess.remove_absolute("%s/%s" % [TEMP_DIR, file])


func _open_menu(reveal := true) -> MainMenu:
	_menu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	_menu.skip_audio = true
	add_child(_menu)
	if reveal:
		_menu.reveal_menu()
	return _menu


func _progressed_profile() -> PlayerProfile:
	var p := PlayerProfile.create_new()
	p.stats["runs"] = 2  # progresso real: ja jogou
	return p


# ---------------------------------------------------------------- integracao com o perfil


func test_continue_needs_real_progress() -> void:
	assert_bool(MenuFlow.can_continue(PlayerProfile.create_new())).is_false()
	assert_bool(MenuFlow.can_continue(null)).is_false()
	assert_bool(MenuFlow.can_continue(_progressed_profile())).is_true()


func test_new_game_only_asks_confirmation_when_it_would_overwrite() -> void:
	assert_bool(MenuFlow.needs_overwrite_confirmation(PlayerProfile.create_new())).is_false()
	assert_bool(MenuFlow.needs_overwrite_confirmation(_progressed_profile())).is_true()


func test_begin_new_profile_keeps_a_copy_and_starts_empty() -> void:
	var progressed := _progressed_profile()
	assert_int(Globals.profile_store.save(progressed)).is_equal(OK)
	Globals.profile = progressed
	assert_bool(MenuFlow.begin_new_profile()).is_true()
	assert_bool(Globals.profile.has_progression()).is_false()
	var copies := 0
	for file in DirAccess.get_files_at(TEMP_DIR):
		copies += 1 if file.begins_with("profile.reset-") else 0
	assert_int(copies).is_equal(1)


func test_a_future_version_profile_is_never_overwritten() -> void:
	Globals.profile_store.read_only = true
	var before := Globals.profile
	assert_bool(MenuFlow.begin_new_profile()).is_false()
	assert_object(Globals.profile).is_same(before)


# ---------------------------------------------------------------- fases e navegacao


func test_splash_hides_the_menu_until_the_player_confirms() -> void:
	var menu := _open_menu(false)
	assert_int(menu.phase).is_equal(MainMenu.Phase.SPLASH)
	assert_bool(menu.button_box.visible).is_false()
	assert_bool(menu.prompt.visible).is_true()
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	menu._input(accept)
	assert_int(menu.phase).is_equal(MainMenu.Phase.MENU)
	assert_bool(menu.button_box.visible).is_true()


func test_continue_is_disabled_without_progress_and_focus_starts_on_new_game() -> void:
	var menu := _open_menu()
	assert_int(menu.buttons.size()).is_equal(7)
	assert_bool(menu.buttons[0].disabled).is_true()
	assert_int(menu.buttons[0].focus_mode).is_equal(Control.FOCUS_NONE)
	assert_str(menu.get_viewport().gui_get_focus_owner().name).is_equal("Btn_new_game")


func test_continue_is_enabled_and_first_with_progress() -> void:
	Globals.profile = _progressed_profile()
	var menu := _open_menu()
	assert_bool(menu.buttons[0].disabled).is_false()
	assert_str(menu.get_viewport().gui_get_focus_owner().name).is_equal("Btn_continue")


func test_focus_neighbors_wrap_and_skip_the_disabled_continue() -> void:
	var menu := _open_menu()
	var first := menu.buttons[1]
	var last := menu.buttons[6]
	assert_object(first.get_node(first.focus_neighbor_top)).is_same(last)
	assert_object(last.get_node(last.focus_neighbor_bottom)).is_same(first)


func test_a_disabled_continue_reports_denied_instead_of_acting() -> void:
	var menu := _open_menu()
	var denied := [0]
	menu.buttons[0].denied.connect(func() -> void: denied[0] += 1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	menu.buttons[0]._gui_input(click)
	assert_int(denied[0]).is_equal(1)
	assert_int(menu.phase).is_equal(MainMenu.Phase.MENU)


# ---------------------------------------------------------------- paineis


func test_panels_trap_focus_and_cancel_returns_it_to_the_opener() -> void:
	var menu := _open_menu()
	menu._activate(4)  # Opcoes
	assert_int(menu.phase).is_equal(MainMenu.Phase.PANEL)
	assert_object(menu.panel).is_instanceof(MenuPanelOptions)
	for b in menu.buttons:
		assert_int(b.focus_mode).is_equal(Control.FOCUS_NONE)
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	menu.panel._unhandled_input(cancel)
	await get_tree().process_frame
	assert_int(menu.phase).is_equal(MainMenu.Phase.MENU)
	assert_object(menu.panel).is_null()
	assert_str(menu.get_viewport().gui_get_focus_owner().name).is_equal("Btn_options")


func test_new_game_with_progress_asks_first_and_focuses_the_safe_button() -> void:
	Globals.profile = _progressed_profile()
	var menu := _open_menu()
	menu._activate(1)
	assert_object(menu.panel).is_instanceof(MenuPanelConfirm)
	assert_str(menu.get_viewport().gui_get_focus_owner().name).is_equal("Back")
	assert_int(menu.phase).is_equal(MainMenu.Phase.PANEL)  # nada foi iniciado


func test_quit_asks_for_confirmation_and_back_does_not_quit() -> void:
	var menu := _open_menu()
	menu._activate(6)
	assert_object(menu.panel).is_instanceof(MenuPanelConfirm)
	menu.panel.close()
	await get_tree().process_frame
	assert_int(menu.phase).is_equal(MainMenu.Phase.MENU)


func test_new_game_without_progress_starts_the_transition_and_blocks_input() -> void:
	var menu := _open_menu()
	var entered := [0]
	menu.enter_override = func() -> void: entered[0] += 1
	menu._activate(1)
	assert_int(menu.phase).is_equal(MainMenu.Phase.TRANSITION)
	assert_int(menu.fade.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	menu._activate(2)  # entrada durante a transicao: ignorada
	assert_object(menu.panel).is_null()
	menu.transition.finished.emit()
	assert_int(entered[0]).is_equal(1)


func test_collection_lists_the_real_catalog_and_hides_unowned_cards() -> void:
	var panel := MenuPanelCollection.new(Globals.profile)
	add_child(panel)
	var all := CardCatalog.collection_ids()
	assert_int(panel.tiles.size()).is_equal(all.size())
	var owned := Globals.profile.collection_ids()
	for tile in panel.tiles:
		assert_bool(bool(tile.get_meta("owned"))).is_equal(owned.has(StringName(tile.get_meta("card_id"))))
	assert_int(panel.owned_count).is_equal(owned.size())
	panel.queue_free()


func test_collection_describes_an_owned_card_with_real_data() -> void:
	var panel := MenuPanelCollection.new(Globals.profile)
	add_child(panel)
	var basic := CardCatalog.card(&"basic")
	assert_str(panel.detail.text).contains(basic.display_name)
	panel.queue_free()


func test_ranking_never_shows_invented_scores() -> void:
	var panel := MenuPanelRanking.new()
	add_child(panel)
	await get_tree().process_frame
	assert_int(panel.service.state).is_equal(RankingService.State.UNAVAILABLE)
	assert_bool(panel.service.is_configured()).is_false()
	assert_int(panel.service.entries.size()).is_equal(0)
	assert_int(panel.list.get_child_count()).is_equal(0)
	assert_str(panel.status.text).contains("disponível")
	panel.queue_free()


func test_ranking_error_and_empty_states_have_their_own_message() -> void:
	var panel := MenuPanelRanking.new()
	add_child(panel)
	var service := RankingService.new()
	service.state = RankingService.State.ERROR
	panel._on_fetched(service)
	assert_str(panel.status.text).contains("conectar")
	service.state = RankingService.State.EMPTY
	panel._on_fetched(service)
	assert_str(panel.status.text).contains("Ainda não")
	panel.queue_free()


func test_credits_are_real_and_not_empty() -> void:
	var text := MenuCreditsData.as_text()
	assert_str(text).contains("Mateos Prestes")
	assert_str(text).contains("Victor Hugo Marques")
	assert_int(MenuCreditsData.SECTIONS.size()).is_greater(2)
