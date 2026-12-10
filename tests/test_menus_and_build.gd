## M3 menus and interface: the initial build selection, dialogs, the draw menu's time scale and pause interplay.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"
const LOBBY := "res://levels/lobby.tscn"
const DUNGEON_1 := "res://levels/dungeons/dungeon_1.tscn"
const DUNGEON_2 := "res://levels/dungeons/dungeon_2.tscn"

var _holder: Node2D
var _previous_scene: Node


func before_test() -> void:
	Globals.run = null
	Globals.playtest_reserve = true
	_previous_scene = get_tree().current_scene


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_holder):
		_holder.free()
	Globals.run = null


## A Player living in a scene with this path (a stand-in for entering that level).
func _enter(scene_path: String) -> Player:
	if is_instance_valid(_holder):
		_holder.free()  # leaving the previous scene frees its Player, like a real scene change
	_holder = Node2D.new()
	_holder.scene_file_path = scene_path
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = Vector2(400, 400)
	_holder.add_child(player)
	player.card_aim.aim_direction = Vector2.RIGHT
	return player


func test_the_deck_screen_is_asked_in_the_lobby_and_then_the_journey_continues() -> void:
	var lobby := _enter(LOBBY)
	assert_bool(lobby.needs_build_selection()).is_true()
	var done := [false]
	lobby.deck_manager.open(func() -> void: done[0] = true)
	assert_bool(lobby.deck_manager.is_open).is_true()
	assert_bool(get_tree().paused).is_true()
	lobby.deck_manager.drop(lobby.run_cards.reserve_units()[0], 2)  # wind -> slot 3
	lobby.deck_manager._on_confirm_pressed()
	assert_bool(done[0]).is_true()
	assert_bool(get_tree().paused).is_false()
	assert_bool(lobby.needs_build_selection()).is_false()
	assert_array(lobby.loadout.slots).is_equal([&"basic", &"fire", &"wind"])


func test_the_deck_screen_restores_an_existing_pause() -> void:
	var lobby := _enter(LOBBY)
	get_tree().paused = true
	lobby.deck_manager.open()
	lobby.deck_manager._on_confirm_pressed()
	assert_bool(get_tree().paused).is_true()  # it was paused before: it stays paused


func test_escape_closes_the_deck_screen_without_starting_the_journey() -> void:
	var lobby := _enter(LOBBY)
	lobby.deck_manager.open()
	lobby.deck_manager.close(false)
	assert_bool(lobby.needs_build_selection()).is_true()
	assert_bool(get_tree().paused).is_false()


func test_other_scenes_never_ask_for_the_build() -> void:
	var a := _enter(DUNGEON_1)
	assert_bool(a.needs_build_selection()).is_false()


func test_an_active_dialog_blocks_attack_abilities_and_dash() -> void:
	var a := _enter(DUNGEON_1)
	var dialog := Node.new()
	dialog.add_to_group("dialog")
	_holder.add_child(dialog)
	assert_bool(a.is_dialog_active()).is_true()
	assert_bool(a.try_fire()).is_false()
	assert_bool(a.cast_slot(0)).is_false()
	var ev := InputEventAction.new()
	ev.action = "ui_dash"
	ev.pressed = true
	a._input(ev)
	assert_bool(a.is_dashing).is_false()
	assert_float(a.mana.current).is_equal(AbilityTuning.MAX_MANA)
	dialog.free()  # the dialog ends: everything works again
	assert_bool(a.is_dialog_active()).is_false()
	assert_bool(a.try_fire()).is_true()
	a._input(ev)
	assert_bool(a.is_dashing).is_true()


func test_the_draw_menu_does_not_open_during_a_dialog_and_closes_if_one_starts() -> void:
	var a := _enter(DUNGEON_1)
	var dialog := Node.new()
	dialog.add_to_group("dialog")
	_holder.add_child(dialog)
	var ev := InputEventAction.new()
	ev.action = "ui_draw_cards"
	ev.pressed = true
	a._input(ev)
	assert_bool(a.is_menu_open()).is_false()
	dialog.free()
	a.ritual.open()
	assert_bool(a.is_menu_open()).is_true()
	var late := Node.new()
	late.add_to_group("dialog")
	_holder.add_child(late)
	a._physics_process(0.016)
	assert_bool(a.is_menu_open()).is_false()
	assert_float(Engine.time_scale).is_equal(1.0)


func test_closing_the_menu_restores_the_scale_found_and_respects_foreign_changes() -> void:
	var a := _enter(DUNGEON_1)
	a.ritual.open()
	a.ritual.close()
	assert_float(Engine.time_scale).is_equal(1.0)
	a.ritual.open()
	Engine.time_scale = 0.5  # someone else took over the clock while the menu was open
	a.ritual.close()
	assert_float(Engine.time_scale).is_equal(0.5)  # not ours to touch
	Engine.time_scale = 1.0


func test_changing_scene_with_the_menu_open_leaves_a_normal_clock_and_a_closed_menu() -> void:
	var a := _enter(DUNGEON_1)
	a.ritual.open()
	assert_bool(get_tree().paused).is_true()
	var b := _enter(DUNGEON_2)
	assert_float(Engine.time_scale).is_equal(1.0)
	assert_bool(get_tree().paused).is_false()
	assert_bool(b.is_menu_open()).is_false()


func test_slow_motion_scales_mana_and_cooldowns_with_the_game_clock() -> void:
	# The world clock is the physics tick count x delta; at 20 % there are 5x fewer ticks per real second. The
	# state advances only through ticks, so the same game time gives the same mana and cooldowns with or without
	# the menu: simulated here with the tick counts of 1 s of real time at 100 % and at 20 %.
	var a := _enter(DUNGEON_1)
	a.mana.current = 0.0
	a.cooldowns.start(&"wind", 0.85)
	var delta := 1.0 / 60.0
	var normal_ticks := 60
	var slowed_ticks := int(normal_ticks * 0.2)
	for i in slowed_ticks:
		a.mana.tick(delta)
		a.cooldowns.tick(delta)
	var expected := AbilityTuning.MANA_REGEN_PER_SECOND * delta * slowed_ticks  # 0.2 MP, not 1
	assert_float(a.mana.current).is_equal_approx(expected, 1e-4)
	assert_float(a.cooldowns.remaining(&"wind")).is_equal_approx(0.85 - delta * slowed_ticks, 1e-4)
