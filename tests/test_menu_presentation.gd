## Menu principal V0.2 (apresentacao): configuracoes persistentes, parallax em camadas e limitado, reducao de movimento,
## camadas decorativas sem captura de input e cobertura de arte em varias proporcoes. Teste TECNICO (a fidelidade visual
## e dos cenarios menu_* e da aprovacao humana).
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


# ---------------------------------------------------------------- configuracoes


func test_video_and_motion_settings_persist_and_fall_back() -> void:
	var path := TEMP_DIR + "/settings.cfg"
	MenuSettings.window_managed = true
	MenuSettings.fullscreen = true
	MenuSettings.resolution = Vector2i(1920, 1080)
	MenuSettings.reduce_motion = true
	assert_int(MenuSettings.save(path)).is_equal(OK)
	MenuSettings.fullscreen = false
	MenuSettings.resolution = Vector2i(1152, 648)
	MenuSettings.reduce_motion = false
	MenuSettings.load_and_apply(path)
	assert_bool(MenuSettings.fullscreen).is_true()
	assert_object(MenuSettings.resolution).is_equal(Vector2i(1920, 1080))
	assert_bool(MenuSettings.reduce_motion).is_true()
	assert_bool(UiTokens.reduce_motion).is_true()  # o resto da UI respeita a mesma opcao
	MenuSettings.load_and_apply(TEMP_DIR + "/ausente.cfg")  # arquivo ausente = padroes
	assert_bool(MenuSettings.fullscreen).is_false()
	assert_bool(MenuSettings.reduce_motion).is_false()
	var cfg := ConfigFile.new()
	cfg.set_value("video", "resolution", Vector2i(7, 7))  # invalida: volta ao padrao
	cfg.save(path)
	MenuSettings.load_and_apply(path)
	assert_object(MenuSettings.resolution).is_equal(Vector2i(1152, 648))
	MenuSettings.fullscreen = false


func test_changing_only_motion_never_takes_over_the_window_size() -> void:
	var path := TEMP_DIR + "/motion_only.cfg"
	MenuSettings.window_managed = false
	MenuSettings.reduce_motion = true
	assert_int(MenuSettings.save(path)).is_equal(OK)
	var cfg := ConfigFile.new()
	cfg.load(path)
	assert_bool(cfg.has_section("video")).is_false()
	MenuSettings.load_and_apply(path)
	assert_bool(MenuSettings.window_managed).is_false()  # a janela segue como foi aberta (maximizada, --resolution)
	assert_bool(MenuSettings.reduce_motion).is_true()


func test_options_panel_reads_the_real_state_and_sliders_drive_the_audio_buses() -> void:
	GlobalAudio.set_user_volume(&"Music", 0.4, false)
	var panel := MenuPanelOptions.new()
	add_child(panel)
	assert_float((panel.sliders[&"Music"] as HSlider).value).is_equal(0.4)
	(panel.sliders[&"Music"] as HSlider).value = 0.65
	assert_float(GlobalAudio.get_user_volume(&"Music")).is_equal_approx(0.65, 0.001)
	(panel.sliders[&"SFX"] as HSlider).value = 0.3
	assert_float(GlobalAudio.get_user_volume(&"Music")).is_equal_approx(0.65, 0.001)  # independentes
	assert_float(GlobalAudio.get_user_volume(&"SFX")).is_equal_approx(0.3, 0.001)
	panel.queue_free()


# ---------------------------------------------------------------- arte, parallax e movimento


func test_parallax_is_layered_and_bounded() -> void:
	var menu := _open_menu()
	menu.parallax_debug = Vector2(1, 1)
	for i in 240:
		menu._process(0.033)
		menu.backdrop._process(0.033)
	var base := menu.backdrop._art.position
	var bg := (menu.backdrop.bg.position - base).length()
	var chars := (menu.backdrop.chars.position - base).length()
	var mist := (menu.backdrop.mist.position - base).length()
	assert_float(bg).is_less(chars)
	assert_float(chars).is_less(mist)
	assert_float(mist).is_less_equal(MenuBackdrop.MAX_SHIFT + 0.01)
	assert_float(bg).is_greater(0.0)


func test_reduced_motion_flattens_the_art_and_freezes_the_parallax() -> void:
	MenuSettings.set_reduce_motion(true)  # grava: o menu RELE o arquivo ao abrir (como no jogo)
	var menu := _open_menu()
	menu.parallax_debug = Vector2(1, 1)
	for i in 30:
		menu._process(0.033)
		menu.backdrop._process(0.033)
	assert_bool(menu.backdrop.flat.visible).is_true()
	assert_bool(menu.backdrop.chars.visible).is_false()
	assert_bool(menu.buttons[1].scale.is_equal_approx(Vector2.ONE)).is_true()


func test_decorative_layers_never_intercept_input() -> void:
	var menu := _open_menu()
	var offenders: Array[String] = []
	var stack: Array[Node] = [menu.backdrop]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if node is Control and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			offenders.append(String(node.name))
	assert_array(offenders).is_empty()


func test_art_covers_every_aspect_ratio_even_at_maximum_parallax() -> void:
	var menu := _open_menu()
	for window in [Vector2(1280, 720), Vector2(1280, 800), Vector2(1024, 768), Vector2(2560, 1080), Vector2(960, 540)]:
		menu.backdrop.size = window
		menu.backdrop._layout()
		for input in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
			menu.backdrop.parallax_input = input
			for i in 200:
				menu.backdrop._process(0.033)
			for layer in [menu.backdrop.bg, menu.backdrop.light, menu.backdrop.chars, menu.backdrop.mist]:
				var rect := Rect2(layer.position, layer.size)
				assert_bool(rect.position.x <= 0.01 and rect.position.y <= 0.01).is_true()
				assert_bool(rect.end.x >= window.x - 0.01 and rect.end.y >= window.y - 0.01).is_true()


func test_floating_cards_move_smoothly_even_when_reacting_to_a_selection() -> void:
	MenuSettings.set_reduce_motion(false)
	var cards := MenuFloatingCards.new()
	add_child(cards)
	var last: Array[Vector2] = []
	for card in cards._cards:
		last.append(card.position)
	var worst := 0.0
	var worst_rotation := 0.0
	for frame in 900:
		if frame == 120 or frame == 400:
			cards.react_to(Vector2(40.0, 40.0))  # botao distante: o pior caso da atracao
		cards._process(1.0 / 60.0)
		for i in cards._cards.size():
			worst = maxf(worst, cards._cards[i].position.distance_to(last[i]))
			last[i] = cards._cards[i].position
			worst_rotation = maxf(worst_rotation, absf(cards._cards[i].rotation))
	cards.queue_free()
	assert_float(worst).is_less(4.0)  # px por quadro a 60 fps (= 240 px/s); sem "teleporte" ao reagir
	assert_float(worst_rotation).is_less(0.3)  # rotacao discreta (~17 graus)
