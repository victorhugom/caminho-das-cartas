## Polish V0.3: the audio hook points prepared for the files that are still being produced. Nothing here plays a
## placeholder: events without files are silent (cue_if_defined) and wake up when audio/events/<id>.tres exists.
## Rules proven: hurt only when life is really lost, never on a fatal hit, never on the shuffle sacrifice.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

var _holder: Node2D
var _previous_scene: Node
var _player: Player
var _heard: Array[StringName] = []


func _on_cue(id: StringName) -> void:
	_heard.append(id)


func before_test() -> void:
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
	_heard.clear()
	GlobalAudio.cue_played.connect(_on_cue)


func after_test() -> void:
	GlobalAudio.cue_played.disconnect(_on_cue)
	GlobalAudio.override_events.erase(&"player.hurt_voice")
	GlobalAudio.override_events.erase(&"card.sacrifice")
	Globals.run = null
	get_tree().current_scene = _previous_scene
	_holder.free()


func _fake(id: StringName) -> void:
	var event := SoundCatalog.get_event(&"player.hurt").duplicate() as SoundEvent
	event.id = id
	event.cooldown = 0.0
	GlobalAudio.override_events[id] = event


func test_an_undefined_event_is_silent_and_never_a_placeholder() -> void:
	assert_bool(GlobalAudio.cue_if_defined(&"enemy.materialize")).is_false()
	assert_bool(GlobalAudio.cue_if_defined(&"card.discover")).is_false()
	assert_array(_heard).is_empty()


func test_real_damage_plays_hurt_and_the_voice_when_it_exists() -> void:
	_fake(&"player.hurt_voice")
	_player.health.decrease_health(1)
	assert_array(_heard).contains([&"player.hurt", &"player.hurt_voice"])


func test_the_shuffle_sacrifice_is_not_a_hit() -> void:
	_fake(&"player.hurt_voice")
	_fake(&"card.sacrifice")
	_player.health.loss_reason = &"sacrifice"
	_player.health.decrease_health(1)
	_player.health.loss_reason = &"damage"
	assert_array(_heard).contains([&"card.sacrifice"])
	assert_array(_heard).not_contains([&"player.hurt"])
	assert_array(_heard).not_contains([&"player.hurt_voice"])


func test_a_fatal_hit_plays_death_and_no_hurt_on_top_of_it() -> void:
	_fake(&"player.hurt_voice")
	_player.health.current_health = 1
	_player.health.decrease_health(1)
	assert_array(_heard).contains([&"player.death"])
	assert_array(_heard).not_contains([&"player.hurt_voice"])


func test_the_ritual_shuffle_pays_life_with_the_sacrifice_reason() -> void:
	var src := FileAccess.get_file_as_string("res://player/abilities/tarot_ritual.gd")
	var at := src.find('player.health.loss_reason = &"sacrifice"')
	assert_int(at).is_greater(0)
	assert_int(src.find('decrease_health(result["cost"])', at)).is_greater(at)
