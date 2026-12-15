## Sprint 12A: configuracoes de audio no inventario (menu de pausa): 4 sliders ligados aos buses do jogador, persistencia
## e comportamento com a arvore pausada. Teste tecnico: prova a ligacao dos controles, nao a qualidade do som.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _saved := {}


func before_test() -> void:
	for bus in GlobalAudio.USER_BUSES:
		_saved[bus] = GlobalAudio.get_user_volume(bus)
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_RESERVE, 4242)
	Globals.run.build_confirmed = true
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_holder.add_child(_player)


func after_test() -> void:
	get_tree().paused = false
	for bus: StringName in _saved:
		GlobalAudio.set_user_volume(bus, _saved[bus])
	get_tree().current_scene = _previous_scene
	_holder.free()
	Globals.run = null


func _panel() -> AudioSettingsPanel:
	return _player.ritual.get_node("Root/PauseSettings/SettingsPanel").audio as AudioSettingsPanel


func test_the_panel_has_the_four_controls_and_starts_hidden() -> void:
	var panel := _panel()
	assert_bool(panel.visible).is_false()
	assert_array(panel.sliders.keys()).contains_exactly_in_any_order([&"Master", &"Music", &"SFX", &"Ambience"])


func test_the_audio_button_opens_the_panel_inside_the_open_inventory_and_closing_hides_it() -> void:
	_player.ritual.open()
	assert_bool(get_tree().paused).is_true()  # inventario = pausa real
	(_player.ritual.get_node("Root/PauseOptions/Configurações") as Button).pressed.emit()
	assert_bool(_panel().visible).is_true()
	for bus: StringName in _panel().sliders:
		assert_float((_panel().sliders[bus] as HSlider).value).is_equal_approx(GlobalAudio.get_user_volume(bus), 0.001)
	_player.ritual.close()
	assert_bool(_panel().visible).is_false()


func test_moving_a_slider_changes_only_its_bus_and_is_persisted() -> void:
	_player.ritual.open()
	_panel().toggle()
	var others := {}
	for bus in [&"Master", &"SFX", &"Ambience"]:
		others[bus] = GlobalAudio.get_user_volume(bus)
	(_panel().sliders[&"Music"] as HSlider).value = 0.35
	assert_float(GlobalAudio.get_user_volume(&"Music")).is_equal_approx(0.35, 0.001)
	for bus: StringName in others:
		assert_float(GlobalAudio.get_user_volume(bus)).is_equal(others[bus])
	var bus_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))
	assert_float(bus_db).is_less(0.0)
	GlobalAudio.load_settings()  # o que foi gravado volta igual
	assert_float(GlobalAudio.get_user_volume(&"Music")).is_equal_approx(0.35, 0.001)
	_player.ritual.close()


func test_each_slider_drives_its_own_bus() -> void:
	_panel().refresh()
	for bus: StringName in _panel().sliders:
		(_panel().sliders[bus] as HSlider).value = 0.5
		assert_float(GlobalAudio.get_user_volume(bus)).is_equal_approx(0.5, 0.001)


func test_the_mute_switch_uses_the_global_mute_and_the_music_is_not_restarted() -> void:
	GlobalAudio.play()
	var transitions: int = GlobalAudio.music.transitions
	_panel().refresh()
	var master := AudioServer.get_bus_index(&"Master")
	var was_muted := AudioServer.is_bus_mute(master)
	_panel().mute_box.button_pressed = not was_muted
	assert_bool(AudioServer.is_bus_mute(master)).is_equal(not was_muted)
	_panel().mute_box.button_pressed = was_muted
	assert_bool(AudioServer.is_bus_mute(master)).is_equal(was_muted)
	assert_int(GlobalAudio.music.transitions).is_equal(transitions)
