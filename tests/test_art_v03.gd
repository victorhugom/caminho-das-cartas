## Art V03 (2026-12-12, OMDC_Artes_Complementares_V03): the delivered SpriteFrames keep their contract (frames, FPS,
## loop, duration) and are wired to the REAL events, without touching any rule: the heal aura plays with the life,
## the meteor anticipation matches the real 0.58 s, the cards carry their V03 faces.
## Presentation only: no damage/cost/rarity here.
extends GdUnitTestSuite

const PLAYER_SCENE := "res://player/player.tscn"

## resource -> [animation, frames, fps, loops, seconds]
const CONTRACT := {
	"res://assets/props/projectile/fire_v04/telegrafia_spriteframes.tres": [&"antecipacao", 29, 50.0, false, 0.58],
	"res://assets/vfx/cura_v01/cura_spriteframes.tres": [&"cura", 8, 16.0, false, 0.5],
	"res://assets/props/pickups_v03/vida_spriteframes.tres": [&"vida_idle", 12, 12.0, true, 1.0],
	"res://assets/props/pickups_v03/mana_spriteframes.tres": [&"mana_idle", 12, 12.0, true, 1.0],
	"res://assets/gui/mana_v03/mana_desbloqueio_spriteframes.tres": [&"desbloqueio", 9, 20.0, false, 0.45],
}

var _holder: Node2D
var _previous_scene: Node


func before_test() -> void:
	Globals.run = RunState.new_run()
	_previous_scene = get_tree().current_scene
	_holder = Node2D.new()
	_holder.scene_file_path = "res://levels/_test/playgroundMapPres.tscn"
	_holder.add_child(Node2D.new())
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder


func after_test() -> void:
	Globals.run = null
	get_tree().paused = false
	get_tree().current_scene = _previous_scene
	_holder.free()


# ---- the delivered resources keep their contract ----


func test_every_spriteframes_resource_keeps_frames_fps_loop_and_duration() -> void:
	for path: String in CONTRACT:
		var frames := load(path) as SpriteFrames
		assert_object(frames).is_not_null()
		var spec: Array = CONTRACT[path]
		var anim: StringName = spec[0]
		assert_bool(frames.has_animation(anim)).is_true()
		assert_int(frames.get_frame_count(anim)).is_equal(spec[1])
		assert_float(frames.get_animation_speed(anim)).is_equal(spec[2])
		assert_bool(frames.get_animation_loop(anim)).is_equal(spec[3])
		assert_float(float(spec[1]) / float(spec[2])).is_equal_approx(spec[4], 0.001)


func test_the_ember_resource_has_cast_travel_and_impact_with_only_the_travel_looping() -> void:
	var frames := load("res://assets/props/projectile/ember_v01/brasa_spriteframes.tres") as SpriteFrames
	for anim: StringName in [&"conjuracao", &"percurso", &"impacto"]:
		assert_bool(frames.has_animation(anim)).is_true()
		assert_int(frames.get_frame_count(anim)).is_equal(8)
		assert_float(frames.get_animation_speed(anim)).is_equal(12.0)
		assert_bool(frames.get_animation_loop(anim)).is_equal(anim == &"percurso")


# ---- cards: V03 faces ------------------------------------------------------------------------------------------------


func test_the_cards_carry_their_v03_face_and_keep_their_flags() -> void:
	var expected := {
		&"life": ["vida", &"vida", false],
		&"ember": ["brasa", &"brasa", true],
		&"water_lance": ["lanca_agua", &"lanca_agua", true],
	}
	for id: StringName in expected:
		var card := CardCatalog.card(id)
		assert_object(card).is_not_null()
		var spec: Array = expected[id]
		assert_str(card.face_art.resource_path).ends_with("/%s.png" % spec[0])
		assert_vector(card.face_art.get_size()).is_equal(Vector2(76, 76))
		assert_str(String(card.orbit_key)).is_equal(String(spec[1]))
		assert_bool(card.experimental).is_equal(spec[2])  # art never changes availability
		assert_bool(card.in_collection).is_equal(not spec[2])
		assert_int(card.rarity).is_equal(0)  # rarity is a design decision: still the registered one
		assert_bool(OrbitalArt.layers(card.orbit_key, card.rarity).size() == 3).is_true()
	assert_bool(CardCatalog.card(&"ember").placeholder).is_false()


# ---- anticipation of the meteor -------------------------------------------------------------------------------------


func test_the_telegraph_art_only_fits_the_32_px_of_the_fire_card_and_follows_the_real_time() -> void:
	assert_bool(FireMeteor.telegraph_art_fits_radius(32.0)).is_true()
	assert_bool(FireMeteor.telegraph_art_fits_radius(24.0)).is_false()  # Brasa: procedural ring, no blurred scale
	assert_float(FireMeteor.telegraph_speed_for(0.58)).is_equal_approx(1.0, 0.0001)
	assert_float(FireMeteor.telegraph_speed_for(0.4)).is_equal_approx(1.45, 0.0001)


func test_the_fire_cast_shows_the_art_counting_exactly_its_real_anticipation() -> void:
	await get_tree().physics_frame
	var def := AbilityTuning.get_def(AbilityTuning.FIRE)
	var meteor := FireMeteor.cast(_holder, null, Vector2(4000, 4000), def, null, 268)
	meteor.set_process(false)
	var count := meteor.find_child("TelegraphCount", true, false) as AnimatedSprite2D
	assert_object(count).is_not_null()
	assert_object(meteor.find_child("TelegraphLimit", true, false)).is_not_null()
	# 29 frames / 50 FPS * speed = the real conjuration + fall of the card (0.58 s): impact time and area are the code's
	var seconds := 29.0 / 50.0 / count.speed_scale
	assert_float(seconds).is_equal_approx(meteor.total_time(), 0.0001)
	assert_float(meteor.radius).is_equal(32.0)  # the damage area is untouched by the art
	meteor._process(0.33)  # conjuration ends, the fall starts
	meteor._process(0.26)  # the fall ends: impact
	assert_bool(meteor.has_impacted).is_true()
	assert_bool(count.get_parent().is_queued_for_deletion()).is_true()  # marker and art leave at impact


func test_a_cast_that_does_not_fit_the_art_keeps_the_procedural_ring() -> void:
	await get_tree().physics_frame
	var def := AbilityTuning.get_def(&"ember")
	assert_float(def.area_radius).is_equal(24.0)  # Brasa: smaller than the 32 px of the art
	var meteor := FireMeteor.cast(_holder, null, Vector2(4000, 4000), def, null, 268)
	meteor.set_process(false)
	assert_object(meteor.find_child("TelegraphCount", true, false)).is_null()
	meteor.free()


# ---- heal aura -------------------------------------------------------------------------------------------------------


func test_play_returns_null_without_the_animation_and_frees_a_finished_one() -> void:
	assert_object(AnimFx.spawn(_holder, null, &"cura", Vector2.ZERO)).is_null()
	var frames := load("res://assets/vfx/cura_v01/cura_spriteframes.tres") as SpriteFrames
	assert_object(AnimFx.spawn(_holder, frames, &"nao_existe", Vector2.ZERO)).is_null()
	var fx := AnimFx.spawn(_holder, frames, &"cura", Vector2(10, 20))
	assert_object(fx).is_not_null()
	assert_vector(fx.global_position).is_equal(Vector2(10, 20))
	assert_int(fx.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)
	await await_millis(900)  # 0.5 s of animation: the node frees itself
	assert_bool(is_instance_valid(fx)).is_false()


func test_the_heal_card_plays_the_aura_once_with_the_life_and_never_at_full_health() -> void:
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.position = Vector2(400, 400)
	_holder.add_child(player)
	Globals.run.mana.set_capacity(10.0)  # this test is about the aura, not about capacity: the card is affordable
	Globals.run.mana.current = 10.0
	player.debug_deck([&"life", &"", &""], [])
	assert_int(_auras()).is_equal(0)
	player.press_slot(0)  # full health: refused, nothing is spent and nothing plays
	assert_int(_auras()).is_equal(0)
	player.health.current_health = player.health.max_health - 2  # no hurt cue (keeps audio free)
	var before := player.health.current_health
	assert_bool(player.press_slot(0)).is_true()
	assert_int(player.health.current_health).is_greater(before)  # the grant is the same as before the art
	assert_int(_auras()).is_equal(1)
	assert_float(_aura().global_position.distance_to(player.global_position + Vector2(0, -16))).is_less(0.01)


func _auras() -> int:
	var n := 0
	for child in _holder.get_children():
		if child is AnimFx:
			n += 1
	return n


func _aura() -> AnimFx:
	for child in _holder.get_children():
		if child is AnimFx:
			return child
	return null


# ---- portal and final screen ----


func test_the_portal_and_the_final_screen_use_the_delivered_art_at_its_native_scale() -> void:
	assert_int(BossEncounter.PORTAL_ART.size()).is_equal(3)
	for tex: Texture2D in BossEncounter.PORTAL_ART:
		assert_vector(tex.get_size()).is_equal(Vector2(96, 96))
	var end_art: Texture2D = DemoEnd.ART
	assert_vector(end_art.get_size()).is_equal(Vector2(1152, 648))  # exactly 3x the 384x216 source: no resampling
