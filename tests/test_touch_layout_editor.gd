## V02: the touch layout editor and the customised controls on a REAL Player + AbilityHud (simulated touches).
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const TMP := "user://test_touch_editor.cfg"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _controls: TouchControls
var _editor: TouchLayoutEditor
var _saved_current: TouchLayoutPrefs


func before_test() -> void:
	_saved_current = TouchLayoutPrefs.current()
	TouchLayoutPrefs.set_current(TouchLayoutPrefs.new())
	TouchControls.force_enabled = true
	Globals.run = RunState.new_run()
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_player.position = Vector2(400, 400)
	_holder.add_child(_player)
	_player.debug_deck([&"basic", &"fire", &"water"], [])
	_controls = _player.ability_hud.touch_controls
	_controls.relayout()
	_editor = auto_free(TouchLayoutEditor.new())
	get_tree().root.add_child(_editor)
	_editor.open(_controls)


func after_test() -> void:
	TouchLayoutPrefs.set_current(_saved_current)
	TouchControls.force_enabled = false
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TouchLayoutPrefs.PATH))


func test_dragging_a_control_moves_only_that_control_inside_the_safe_area() -> void:
	var before := _editor.layout().duplicate()
	_editor.select("dodge")
	_editor.move_selected_to(Vector2(-500.0, 5000.0))  # far outside: clamped
	var area: Rect2 = _editor.layout()["area"]
	var dodge: Rect2 = _editor.layout()["dodge"]
	assert_bool(area.encloses(dodge)).is_true()
	for id in ["move", "aim", "action", "ultimate", "interact", "inventory"]:
		assert_vector(TouchLayout.center_of(_editor.layout(), id)).is_equal(TouchLayout.center_of(before, id))


func test_save_persists_applies_and_survives_a_new_game() -> void:
	_editor.select("aim")
	_editor.move_selected_to_normalized(0.30, 0.55)
	_editor.save()
	assert_bool(TouchLayoutPrefs.load_from(TouchLayoutPrefs.PATH).has_position("aim")).is_true()
	var live := _controls.layout["aim_home"] as Vector2
	var area: Rect2 = _controls.layout["area"]
	assert_float((live.x - area.position.x) / area.size.x).is_equal_approx(0.30, 0.02)
	Globals.run = RunState.new_run()  # a new game never touches the control preferences
	assert_bool(TouchLayoutPrefs.load_from(TouchLayoutPrefs.PATH).has_position("aim")).is_true()


func test_cancel_discards_the_edit_and_the_file_is_untouched() -> void:
	var original := _controls.layout["move_home"] as Vector2
	_editor.select("move")
	_editor.move_selected_to_normalized(0.4, 0.4)
	assert_bool((_controls.layout["move_home"] as Vector2).is_equal_approx(original)).is_false()  # live preview
	_editor.cancel()
	assert_vector(_controls.layout["move_home"]).is_equal_approx(original, Vector2(0.01, 0.01))
	assert_bool(FileAccess.file_exists(TouchLayoutPrefs.PATH)).is_false()


func test_restore_default_returns_to_the_approved_layout() -> void:
	var factory := TouchLayout.compute(_controls.get_viewport().get_visible_rect().size, _controls._insets)
	_editor.select("ultimate")
	_editor.move_selected_to_normalized(0.5, 0.2)
	_editor.set_selected_scale(1.4)
	_editor.restore_default()
	assert_that(_editor.layout()["ultimate"]).is_equal(factory["ultimate"])
	assert_that(_editor.layout()["move_home"]).is_equal(factory["move_home"])


func test_overlapping_controls_raise_a_warning() -> void:
	assert_array(_editor.warnings).is_empty()
	_editor.select("dodge")
	_editor.move_selected_to(TouchLayout.center_of(_editor.layout(), "action"))
	assert_bool(_editor.warnings.size() > 0).is_true()


func test_a_finger_picks_the_control_under_it_and_buttons_win_over_sticks() -> void:
	var point := TouchLayout.center_of(_editor.layout(), "action")
	assert_str(_editor.control_at(point)).is_equal("action")
	assert_str(_editor.control_at(Vector2(-10, -10))).is_equal("")


func test_after_customising_the_multitouch_rules_still_hold() -> void:
	_editor.select("move")
	_editor.move_selected_to_normalized(0.88, 0.80)  # swapped sides
	_editor.select("aim")
	_editor.move_selected_to_normalized(0.12, 0.80)
	_editor.save()
	_editor.hide()
	var layout := _controls.layout
	var aim_start := (layout["aim_zone"] as Rect2).get_center()
	var move_start := (layout["move_zone"] as Rect2).get_center()
	_press(1, move_start)
	_press(2, aim_start)
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.MOVE)).is_true()
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.AIM)).is_true()
	assert_int(_controls.router.finger_of(TouchAimRouter.Pad.MOVE)).is_equal(1)
	assert_int(_controls.router.finger_of(TouchAimRouter.Pad.AIM)).is_equal(2)
	_press(2, aim_start, false)
	assert_bool(_controls.router.is_held(TouchAimRouter.Pad.MOVE)).is_true()  # the other finger is untouched


func test_the_dead_zones_and_opacity_reach_the_controls() -> void:
	_editor.working.aim_dead_zone = 0.35
	_editor.working.opacity = 0.5
	_editor.working.move_dead_zone = 0.2
	_editor.save()
	assert_float(_controls.router.aim_dead_zone).is_equal_approx(0.35, 0.001)
	assert_float(_controls.router.move_dead_zone).is_equal_approx(0.2, 0.001)
	assert_float(_controls._canvas.modulate.a).is_equal_approx(0.5, 0.001)


func _press(finger: int, at: Vector2, pressed := true) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = pressed
	_controls._input(e)
