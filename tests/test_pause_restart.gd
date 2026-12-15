## "Reiniciar" of the pause menu: it asks first, cancelling loses nothing, and only the confirmation starts a new run
## and restarts the current scene (the scene change is replaced by a recorder: no test may really change the scene).
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const SCENE := "res://levels/_test/playgroundMapPres.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _started: Array[String] = []


func before_test() -> void:
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_RESERVE, 4242)
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = SCENE
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_holder.add_child(_player)
	_started = []
	_player.ritual.scene_changer = func(path: String) -> void: _started.append(path)
	_player.ritual.open()


func after_test() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().current_scene = _previous_scene
	_holder.free()
	Globals.run = null


func _confirm() -> RestartConfirm:
	return _player.ritual.get_node("Root/RestartConfirm") as RestartConfirm


func _restart_button() -> Button:
	return _player.ritual.get_node("Root/PauseOptions/Reiniciar") as Button


func test_the_menu_offers_restart_and_pressing_it_only_asks() -> void:
	var run := Globals.run
	_restart_button().pressed.emit()
	assert_bool(_confirm().visible).is_true()
	assert_bool(_player.ritual.is_open).is_true()
	assert_object(Globals.run).is_same(run)  # nothing was lost yet
	assert_array(_started).is_empty()


func test_cancel_and_escape_dismiss_the_question_without_losing_anything() -> void:
	var run := Globals.run
	_restart_button().pressed.emit()
	(_confirm().get_node("Panel/Cancelar") as Button).pressed.emit()
	assert_bool(_confirm().visible).is_false()
	_restart_button().pressed.emit()
	var esc := InputEventAction.new()
	esc.action = &"ui_pause"
	esc.pressed = true
	_player.ritual._input(esc)
	assert_bool(_confirm().visible).is_false()  # Esc answered "no" ...
	assert_bool(_player.ritual.is_open).is_true()  # ... and did not close the menu
	assert_object(Globals.run).is_same(run)
	assert_array(_started).is_empty()


func test_closing_the_menu_drops_a_pending_question() -> void:
	_restart_button().pressed.emit()
	_player.ritual.close()
	assert_bool(_confirm().visible).is_false()


func test_confirming_starts_a_new_run_and_restarts_the_current_scene() -> void:
	var run := Globals.run
	run.mana.current = 0.0
	_restart_button().pressed.emit()
	(_confirm().get_node("Panel/Reiniciar") as Button).pressed.emit()
	assert_object(Globals.run).is_not_same(run)  # a fresh run: the progress of the old one is gone
	assert_bool(Globals.run.is_active()).is_true()
	assert_array(_started).contains_exactly([SCENE])
	assert_bool(_player.ritual.is_open).is_false()
	assert_bool(get_tree().paused).is_false()
