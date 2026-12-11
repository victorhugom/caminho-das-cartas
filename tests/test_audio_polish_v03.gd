## Audio Polish V0.3: banco A/B (AudioBank). Teste TECNICO: arquivos, duracoes, eventos validos, gatilhos e limites; a qualidade
## do som e escuta humana (docs/AUDIO_POLISH_V03_PLAYTEST.md).
extends GdUnitTestSuite

const EXPECTED_SECONDS := {
	"sfx_basic_cast_polish_01.wav": 0.48,
	"sfx_basic_hit_polish_01.wav": 0.48,
	"sfx_earth_spikes_rupture_01.wav": 1.08,
	"sfx_water_splash_hit_01.wav": 0.64,
	"sfx_meteor_descent_01.wav": 1.20,
	"sfx_meteor_impact_01.wav": 1.48,
	"sfx_meteor_fall_adapted_01.wav": 0.25,
}
var _bank: AudioBank


func before_test() -> void:
	GlobalAudio.play_log.clear()
	GlobalAudio.plays.clear()
	GlobalAudio.refused.clear()
	GlobalAudio.override_events.clear()
	GlobalAudio._last_start.clear()
	GlobalAudio._last_variant.clear()
	_bank = GlobalAudio.get_node("AudioBank") as AudioBank
	_bank.select(AudioBank.BANK_CURRENT)


func after_test() -> void:
	_bank.select(AudioBank.BANK_CURRENT)
	GlobalAudio.override_events.clear()


func test_every_candidate_file_loads_with_the_recovered_duration() -> void:
	for file: String in EXPECTED_SECONDS:
		var stream := load(AudioBank.DIR + file) as AudioStream
		assert_object(stream).is_not_null()
		assert_float(stream.get_length()).is_equal_approx(EXPECTED_SECONDS[file], 0.02)


func test_the_default_bank_is_the_current_one_and_has_no_fall_event() -> void:
	assert_str(String(AudioBank.requested())).is_equal("current")
	assert_int(GlobalAudio.override_events.size()).is_equal(0)
	assert_object(GlobalAudio.get_event(&"card.fire_fall")).is_null()
	assert_bool(GlobalAudio.cue_if_defined(&"card.fire_fall")).is_false()  # the meteor cue is silent in the current bank


func test_v03_events_are_valid_and_keep_bus_and_limits_of_the_current_ones() -> void:
	_bank.select(AudioBank.BANK_V03)
	for id: StringName in AudioBank.V03:
		var event := GlobalAudio.get_event(id)
		assert_object(event).is_not_null()
		assert_array(Array(event.problems())).is_empty()
		var base := SoundCatalog.get_event(AudioBank.V03[id].get("base", id))
		assert_str(String(event.bus)).is_equal(String(base.bus))
		assert_bool(event.spatial == base.spatial).is_true()
	assert_str(String(GlobalAudio.get_event(&"combat.player_cast").bus)).is_equal("Player")  # basic shot keeps its bus
	# the original takes of the current bank are untouched (shared resource not mutated)
	assert_int(SoundCatalog.get_event(&"combat.player_cast").variants.size()).is_equal(4)
	_bank.select(AudioBank.BANK_CURRENT)
	assert_int(GlobalAudio.override_events.size()).is_equal(0)  # rollback leaves nothing behind


func test_one_rupture_per_cast_five_spike_cues_play_once() -> void:
	_bank.select(AudioBank.BANK_V03)
	var played := 0
	for i in 5:  # the real cadence: one cue per spike, 0.08 s apart (earth_spikes.gd)
		var opts := {"volume_db": -11.0 + 5.0 * i / 4.0, "pitch": 0.95 + 0.12 * i / 4.0}
		played += 1 if GlobalAudio.cue(&"card.earth_hit", Vector2.ZERO, opts) else 0
		await get_tree().create_timer(0.08).timeout
	assert_int(played).is_equal(1)
	assert_int(GlobalAudio.active_voices(&"card.earth_hit")).is_equal(1)
	# the current bank is unchanged: the spikes still play their own progression
	_bank.select(AudioBank.BANK_CURRENT)
	GlobalAudio._last_start.clear()
	var current := 0
	for i in 5:
		current += 1 if GlobalAudio.cue(&"card.earth_hit", Vector2.ZERO) else 0
		await get_tree().create_timer(0.08).timeout
	assert_int(current).is_greater(1)


func test_fall_copy_matches_the_real_fall_and_the_original_is_kept() -> void:
	var fall_seconds := (AbilityTuning.get_def(&"fire").module as MeteorDelivery).fall
	var adapted := load(AudioBank.DIR + "sfx_meteor_fall_adapted_01.wav") as AudioStream
	assert_float(adapted.get_length()).is_equal_approx(fall_seconds, 0.01)
	assert_float((load(AudioBank.DIR + "sfx_meteor_descent_01.wav") as AudioStream).get_length()).is_equal_approx(1.2, 0.02)


func test_fall_and_impact_are_independent_events_with_one_impact_per_meteor() -> void:
	_bank.select(AudioBank.BANK_V03)
	assert_bool(GlobalAudio.cue(&"card.fire_fall", Vector2.ZERO)).is_true()
	assert_bool(GlobalAudio.cue(&"card.fire_hit", Vector2.ZERO)).is_true()
	assert_int(int(GlobalAudio.plays.get(&"card.fire_fall", 0))).is_equal(1)
	assert_int(int(GlobalAudio.plays.get(&"card.fire_hit", 0))).is_equal(1)
	assert_object(GlobalAudio.get_event(&"card.fire_fall").variants[0]).is_not_same(GlobalAudio.get_event(&"card.fire_hit").variants[0])


func test_indicator_only_appears_once_the_comparison_is_used() -> void:
	assert_object(_bank._label).is_null()  # default bank, no A/B request: nothing on screen
	_bank._compared = true
	_bank.select(AudioBank.BANK_V03)
	assert_object(_bank._label).is_not_null()
	assert_str(_bank._label.text).contains("V0.3")
	assert_int(_bank._label.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	_bank.select(AudioBank.BANK_CURRENT)
	assert_str(_bank._label.text).contains("ATUAL")
	_bank._compared = false
