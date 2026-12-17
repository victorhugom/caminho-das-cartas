## M3 run state: what survives scene changes (dungeon -> dungeon) and what a new run / death / restart resets;
## upgrades and the initial build rules. Real Players in throw-away scenes.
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
	Globals.run = RunState.new_run(AbilityTuning.DEFAULT_LOADOUT, AbilityTuning.PLAYTEST_DECK)
	_previous_scene = get_tree().current_scene


func after_test() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	if is_instance_valid(_holder):
		_holder.free()
	Globals.profile = null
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


func test_a_run_survives_the_transition_between_dungeons() -> void:
	var a := _enter(DUNGEON_1)
	var run_id := Globals.run.id
	Globals.run.mana.set_capacity(10.0)
	Globals.run.mana.current = 10.0
	assert_bool(a.cast_slot(0)).is_true()  # fire: 4 mana, cooldown 0.90
	a.health.decrease_health(2)
	a.ritual.open()  # free draw
	var options := a.options_key
	a.ritual.close()
	var mana := a.mana.current
	var remaining := a.cooldowns.remaining(&"fire")
	var b := _enter(DUNGEON_2)  # the next dungeon: a brand-new Player node
	assert_int(Globals.run.id).is_equal(run_id)
	assert_float(b.mana.current).is_equal(mana)
	assert_float(b.cooldowns.remaining(&"fire")).is_equal(remaining)
	assert_int(b.health.current_health).is_equal(4)  # RC12: 6 spheres - 2
	assert_int(b.health.max_health).is_equal(6)
	assert_str(b.options_key).is_equal(options)
	assert_bool(b.run_cards.draw.free_used).is_true()
	assert_array(b.loadout.slots).is_equal([&"fire", &"water", &"wind"])
	assert_int(b.run_cards.owned.size()).is_equal(8)


func test_after_a_transition_the_free_draw_stays_used_and_options_do_not_renew() -> void:
	var a := _enter(DUNGEON_1)
	a.ritual.open()
	var options := a.options_key
	var draw_id := a.draw_id_now
	a.ritual.close()
	var b := _enter(DUNGEON_2)
	b.ritual.open()
	assert_str(b.options_key).is_equal(options)
	assert_int(b.draw_id_now).is_equal(draw_id)
	assert_int(b.ritual.plays).is_equal(0)  # no ritual animation: nothing was drawn
	assert_int(b.health.current_health).is_equal(6)  # and nothing was paid


func test_the_lobby_starts_a_new_run_with_full_resources() -> void:
	var a := _enter(DUNGEON_1)
	a.cast_slot(0)
	a.health.decrease_health(4)
	var old_id := Globals.run.id
	var lobby := _enter(LOBBY)
	assert_int(Globals.run.id).is_not_equal(old_id)
	assert_float(lobby.mana.current).is_equal(AbilityTuning.MAX_MANA)
	assert_bool(lobby.cooldowns.is_ready(&"fire")).is_true()
	assert_int(lobby.health.current_health).is_equal(6)
	assert_bool(Globals.run.build_confirmed).is_false()


func test_death_ends_the_run_and_the_next_dungeon_opens_a_fresh_one() -> void:
	var a := _enter(DUNGEON_1)
	var old := Globals.run
	a.cast_slot(1)
	a._on_health_empty()
	assert_bool(old.is_active()).is_false()
	assert_bool(a.is_dying).is_true()
	var b := _enter(DUNGEON_2)  # e.g. a dungeon opened directly after dying
	assert_int(Globals.run.id).is_not_equal(old.id)
	assert_bool(Globals.run.is_active()).is_true()
	assert_float(b.mana.current).is_equal(AbilityTuning.MAX_MANA)
	assert_int(b.health.current_health).is_equal(6)


func test_restarting_through_the_lobby_after_death_resets_everything() -> void:
	var a := _enter(DUNGEON_1)
	a.cast_slot(2)
	a.ritual.open()
	a._on_health_empty()
	var lobby := _enter(LOBBY)  # death screen / pause menu restart both load the lobby
	assert_bool(Globals.run.is_active()).is_true()
	assert_bool(lobby.run_cards.draw.free_used).is_false()  # the free draw is available again
	assert_float(lobby.mana.current).is_equal(AbilityTuning.MAX_MANA)
	assert_str(lobby.cooling_slots).is_equal("000")


func test_ending_a_run_is_idempotent_and_current_run_replaces_it() -> void:
	Globals.start_new_run()
	var first := Globals.run
	Globals.end_run()
	Globals.end_run()
	assert_bool(first.is_active()).is_false()
	assert_object(Globals.current_run()).is_not_same(first)
	Globals.run = null
	Globals.end_run()  # no run: nothing happens


func test_health_changes_are_remembered_by_the_run() -> void:
	var a := _enter(DUNGEON_1)
	a.health.decrease_health(2)
	assert_int(Globals.run.health_current).is_equal(4)
	a.health.increase_health(1)
	assert_int(Globals.run.health_current).is_equal(5)
	assert_int(Globals.run.health_max).is_equal(6)


func test_upgrades_are_kept_and_applied() -> void:
	_enter(DUNGEON_1)
	Globals.run.add_upgrade(&"capacity", 3)
	Globals.run.add_upgrade(&"max_health", 2)
	var b := _enter(DUNGEON_2)
	assert_int(Globals.run.upgrades["capacity"]).is_equal(3)
	assert_int(b.run_cards.capacity).is_equal(15)
	assert_int(b.health.max_health).is_equal(8)
	assert_int(Globals.run.health_current).is_equal(8)


func test_a_new_run_clears_upgrades_and_the_reserved_extensions() -> void:
	Globals.start_new_run()
	Globals.run.add_upgrade(&"capacity", 3)
	Globals.run.extensions["score"] = 10  # reserved for a later milestone
	Globals.start_new_run()
	assert_dict(Globals.run.upgrades).is_empty()
	assert_dict(Globals.run.extensions).is_empty()
	assert_int(Globals.run.cards.capacity).is_equal(12)


func test_production_runs_start_without_the_test_reserve() -> void:
	assert_array(AbilityTuning.STARTING_RESERVE).is_empty()
	Globals.profile = PlayerProfile.create_new()  # a new profile: only the basic card (never the machine's real one)
	Globals.playtest_reserve = false
	Globals.start_new_run()
	assert_array(Globals.run.cards.owned).is_equal([&"basic"])  # only the free basic card
	assert_array(Globals.run.cards.equipped_ids()).is_equal([&"basic", &"", &""])
	Globals.playtest_reserve = true
	Globals.start_new_run()
	assert_int(Globals.run.cards.owned.size()).is_equal(8)  # basic + fire + water equipped, 5 in the reserve
	assert_array(Globals.run.cards.equipped_ids()).is_equal([&"basic", &"fire", &"water"])


func test_the_deck_is_confirmed_once_with_any_number_of_cards() -> void:
	Globals.start_new_run()
	var run := Globals.run
	assert_bool(run.build_confirmed).is_false()
	assert_bool(run.confirm_build()).is_true()
	assert_bool(run.confirm_build()).is_false()  # only once
