## Menu principal V0.2: comportamento dos sons de interface (cues certos nos momentos certos, sem empilhar vozes).
## Teste TECNICO: prova a ligacao e os limites; a qualidade/mixagem dos sons so se avalia por escuta (playtest humano).
extends GdUnitTestSuite

const MENU_SCENE := "res://gui/menu/main_menu.tscn"
const TEMP_DIR := "user://test_menu_audio"

var _menu: MainMenu
var _saved_profile: PlayerProfile
var _saved_store: ProfileStore


func before_test() -> void:
	_saved_profile = Globals.profile
	_saved_store = Globals.profile_store
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	Globals.profile_store = ProfileStore.new(TEMP_DIR + "/profile.json")
	Globals.profile = PlayerProfile.create_new()


func after_test() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
	Globals.profile = _saved_profile
	Globals.profile_store = _saved_store
	for file in DirAccess.get_files_at(TEMP_DIR):
		DirAccess.remove_absolute("%s/%s" % [TEMP_DIR, file])


func _open_menu() -> MainMenu:
	_menu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	_menu.skip_audio = true
	add_child(_menu)
	_menu.reveal_menu()
	return _menu


func _record_cues(menu: MainMenu) -> Array[StringName]:
	var played: Array[StringName] = []
	menu.skip_audio = false
	GlobalAudio.cue_played.connect(func(id: StringName) -> void: played.append(id))
	return played


func test_every_ui_cue_used_by_the_menu_is_registered_with_a_stream_on_the_ui_bus() -> void:
	for id in [&"ui.navigate", &"ui.confirm", &"ui.cancel", &"ui.unavailable"]:
		var event := GlobalAudio.get_event(id)
		assert_object(event).is_not_null()
		assert_int(event.variants.size()).is_greater(0)
		assert_str(String(event.bus)).is_equal("UI")
		assert_bool(event.plays_when_paused).is_true()


func test_navigation_confirm_back_and_denied_play_their_own_cue() -> void:
	var menu := _open_menu()
	var played := _record_cues(menu)
	await get_tree().create_timer(0.2).timeout  # fora do cooldown de qualquer cue anterior
	menu.buttons[3].grab_focus()
	assert_array(played).contains([&"ui.navigate"])
	await get_tree().create_timer(0.2).timeout
	menu._on_denied()  # clique em "Continuar" desabilitado
	assert_array(played).contains([&"ui.unavailable"])
	await get_tree().create_timer(0.2).timeout
	menu._activate(5)  # Creditos
	assert_array(played).contains([&"ui.confirm"])
	await get_tree().create_timer(0.2).timeout
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	menu.panel._unhandled_input(cancel)  # Esc/Voltar tocam o cue de cancelar (close() em si e silencioso)
	assert_array(played).contains([&"ui.cancel"])


func test_holding_down_the_navigation_key_never_stacks_voices() -> void:
	var menu := _open_menu()
	var navigate_voices := 0
	for i in 40:
		menu._cue(&"navigate")  # 40 pedidos no mesmo quadro
		navigate_voices = maxi(navigate_voices, GlobalAudio.active_voices(&"ui.navigate"))
	assert_int(navigate_voices).is_less_equal(GlobalAudio.get_event(&"ui.navigate").max_voices)
