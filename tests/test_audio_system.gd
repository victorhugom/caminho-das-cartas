extends GdUnitTestSuite
## Sprint 11: catalogo de eventos, reproducao unica por acao, variantes, limites de vozes, pausa,
## volumes e a trilha continua.
## Teste TECNICO: prova gatilhos e limites, nao a qualidade do som (isso e escuta humana: docs/audio.md).

const EXPECTED_FILES := 111  # 107 SFX/takes de runtime + ambiente + 3 masters (3 takes fracos ficam so nos originais)


func before_test() -> void:
	GlobalAudio.play_log.clear()
	GlobalAudio.plays.clear()
	GlobalAudio.refused.clear()
	GlobalAudio.override_events.clear()
	GlobalAudio._last_start.clear()
	GlobalAudio._last_variant.clear()


func after_test() -> void:
	GlobalAudio.override_events.clear()
	get_tree().paused = false


func test_the_catalog_is_whole_and_every_stream_loads() -> void:
	assert_array(Array(SoundCatalog.problems())).is_empty()
	assert_int(SoundCatalog.ids().size()).is_greater_equal(56)
	var files := {}
	for id in SoundCatalog.ids():
		for stream in SoundCatalog.get_event(id).variants:
			files[stream.resource_path] = true
	for theme_id in [&"void_echoes", &"main_theme", &"ending_beyond", &"void_ambience"]:
		var theme := GlobalAudio.music.get_theme_resource(theme_id)
		assert_object(theme).is_not_null()
		assert_array(Array(theme.problems())).is_empty()
		files[theme.layers[0].resource_path] = true
	assert_int(files.size()).is_equal(EXPECTED_FILES)


func test_valid_buses_match_the_real_bus_layout() -> void:
	for bus: StringName in SoundEvent.VALID_BUSES:
		assert_bool(bus == &"SFX" or GlobalAudio.BUS_LAYOUT[bus] == &"SFX").is_true()
		assert_bool(AudioServer.get_bus_index(bus) >= 0).is_true()
	for bus: StringName in GlobalAudio.BUS_LAYOUT:
		var idx := AudioServer.get_bus_index(bus)
		assert_str(String(AudioServer.get_bus_send(idx))).is_equal(String(GlobalAudio.BUS_LAYOUT[bus]))
	assert_bool(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Legacy"))).is_true()  # sons antigos silenciados


func test_a_cue_plays_exactly_once_and_unknown_ids_play_nothing() -> void:
	assert_bool(GlobalAudio.cue(&"combat.player_cast")).is_true()
	assert_int(int(GlobalAudio.plays[&"combat.player_cast"])).is_equal(1)
	assert_bool(GlobalAudio.cue(&"nao.existe")).is_false()
	assert_int(GlobalAudio.play_log.size()).is_equal(1)


func test_cooldown_refuses_the_same_event_inside_its_window_and_counts_the_refusal() -> void:
	var event := SoundCatalog.get_event(&"player.hurt").duplicate() as SoundEvent
	event.cooldown = 5.0
	GlobalAudio.override_events[&"player.hurt"] = event
	assert_bool(GlobalAudio.cue(&"player.hurt")).is_true()
	assert_bool(GlobalAudio.cue(&"player.hurt")).is_false()
	assert_int(int(GlobalAudio.refused[&"player.hurt"])).is_equal(1)
	assert_int(int(GlobalAudio.plays[&"player.hurt"])).is_equal(1)


func test_variants_never_repeat_back_to_back_and_pitch_stays_in_range() -> void:
	var event := SoundCatalog.get_event(&"combat.player_cast").duplicate() as SoundEvent
	event.cooldown = 0.0
	event.max_voices = 16
	GlobalAudio.override_events[&"combat.player_cast"] = event
	var last := -1
	for i in 40:
		assert_bool(GlobalAudio.cue(&"combat.player_cast")).is_true()
		var variant: int = GlobalAudio.play_log[-1]["variant"]
		assert_int(variant).is_not_equal(last)
		last = variant
	for voice in GlobalAudio._voices:
		if voice["id"] != &"combat.player_cast":  # vozes de outros testes tem os proprios limites
			continue
		var pitch: float = (voice["node"] as Node).get("pitch_scale")
		assert_float(pitch).is_between(event.pitch_min, event.pitch_max)


func test_voice_limit_per_event_stops_the_oldest_voice() -> void:
	var event := SoundCatalog.get_event(&"enemy.cast").duplicate() as SoundEvent
	event.cooldown = 0.0
	event.max_voices = 2
	GlobalAudio.override_events[&"enemy.cast"] = event
	for i in 6:
		GlobalAudio.cue(&"enemy.cast")
	assert_int(GlobalAudio.active_voices(&"enemy.cast")).is_less_equal(2)
	assert_int(int(GlobalAudio.plays[&"enemy.cast"])).is_equal(6)


func test_global_voice_cap_protects_important_sounds() -> void:
	var filler := SoundCatalog.get_event(&"player.footstep").duplicate() as SoundEvent
	filler.cooldown = 0.0
	filler.max_voices = 16
	filler.priority = 1
	GlobalAudio.override_events[&"player.footstep"] = filler
	for i in GlobalAudio.MAX_VOICES + 6:
		GlobalAudio.cue(&"player.footstep")
	assert_int(GlobalAudio.active_voices()).is_less_equal(GlobalAudio.MAX_VOICES)
	assert_bool(GlobalAudio.cue(&"player.hurt")).is_true()  # prioridade 10: cede a de menor prioridade
	var weak := SoundCatalog.get_event(&"player.footstep").duplicate() as SoundEvent
	weak.priority = 0
	weak.cooldown = 0.0
	GlobalAudio.override_events[&"player.footstep"] = weak


func test_pausable_world_sounds_freeze_but_interface_sounds_keep_playing() -> void:
	GlobalAudio.cue(&"combat.hit_enemy")
	GlobalAudio.cue(&"ui.inventory_open")
	var modes := {}
	for voice in GlobalAudio._voices:
		modes[voice["id"]] = (voice["node"] as Node).process_mode
	assert_int(modes[&"combat.hit_enemy"]).is_equal(Node.PROCESS_MODE_PAUSABLE)
	assert_int(modes[&"ui.inventory_open"]).is_equal(Node.PROCESS_MODE_ALWAYS)
	assert_int(GlobalAudio.process_mode).is_equal(Node.PROCESS_MODE_ALWAYS)


func test_pausing_ducks_music_and_ambience_but_never_restarts_the_music() -> void:
	GlobalAudio.play()
	var transitions: int = GlobalAudio.music.transitions
	var bus := AudioServer.get_bus_index(&"Music")
	var before := AudioServer.get_bus_volume_db(bus)
	get_tree().paused = true
	for i in 120:  # a transicao leva ~0,18 s de relogio; espera ate 2 s
		await get_tree().process_frame
		if AudioServer.get_bus_volume_db(bus) < before - 5.5:
			break
	assert_float(AudioServer.get_bus_volume_db(bus)).is_less(before - 3.0)
	get_tree().paused = false
	for i in 120:
		await get_tree().process_frame
		if AudioServer.get_bus_volume_db(bus) > before - 0.2:
			break
	assert_float(AudioServer.get_bus_volume_db(bus)).is_equal_approx(before, 0.5)
	assert_int(GlobalAudio.music.transitions).is_equal(transitions)  # a trilha NAO reiniciou
	assert_bool(GlobalAudio.music.is_playing()).is_true()


func test_playing_the_same_theme_again_does_not_restart_it() -> void:
	GlobalAudio.play()
	var transitions: int = GlobalAudio.music.transitions
	GlobalAudio.play()
	GlobalAudio.play()
	assert_int(GlobalAudio.music.transitions).is_equal(transitions)
	assert_str(String(GlobalAudio.music.current_id())).is_equal("void_echoes")


func test_music_state_is_the_highest_request_and_descends_only_after_the_hold() -> void:
	var music := GlobalAudio.music
	music.request(&"a", &"COMBAT")
	music.request(&"b", &"ALERT")
	assert_str(String(music.effective_state())).is_equal("COMBAT")
	music.request(&"c", &"BOSS")
	assert_str(String(music.state)).is_equal("BOSS")
	music.release(&"c")
	music.release(&"a")
	assert_str(String(music.state)).is_equal("BOSS")  # histerese: nao desce de imediato
	assert_float(music._hold).is_greater(0.0)
	music._hold = 0.0001
	music._process(0.01)
	assert_str(String(music.state)).is_equal("ALERT")
	music.release(&"b")
	music._hold = 0.0001
	music._process(0.01)
	assert_str(String(music.state)).is_equal("EXPLORATION")


func test_state_gain_is_conservative_and_the_loop_points_are_wired() -> void:
	var theme := GlobalAudio.music.get_theme_resource(&"void_echoes")
	for key: String in theme.state_db:
		assert_float(absf(float(theme.state_db[key]))).is_less_equal(6.0)
	assert_float(theme.loop_offset).is_between(6.0, 7.5)  # introducao de 2 compassos a 70 BPM
	var built := GlobalAudio.music._build_stream(theme) as AudioStreamOggVorbis
	assert_bool(built.loop).is_true()
	assert_float(built.loop_offset).is_equal_approx(theme.loop_offset, 0.001)
	var ending := GlobalAudio.music.get_theme_resource(&"ending_beyond")
	assert_bool(ending.loop).is_false()  # MUS_003: reproducao unica


func test_a_theme_with_several_layers_builds_a_synchronized_stream() -> void:
	var base := GlobalAudio.music.get_theme_resource(&"void_echoes")
	var theme := base.duplicate() as MusicTheme
	theme.layers = [base.layers[0], base.layers[0]]
	theme.layer_state_db = [{"EXPLORATION": 0.0, "COMBAT": 0.0}, {"COMBAT": 0.0}]
	assert_array(Array(theme.problems())).is_empty()
	var stream := GlobalAudio.music._build_stream(theme)
	assert_bool(stream is AudioStreamSynchronized).is_true()
	assert_int((stream as AudioStreamSynchronized).stream_count).is_equal(2)
	theme.layer_state_db = [{}]
	assert_bool(theme.problems().is_empty()).is_false()


func test_user_volumes_are_clamped_persisted_and_only_for_the_player_buses() -> void:
	await _wait_ducks_settled()  # a previous test's pause duck may still be easing back (not measured here)
	var saved := GlobalAudio.get_user_volume(&"Music")
	GlobalAudio.set_user_volume(&"Music", 0.3)
	assert_float(GlobalAudio.get_user_volume(&"Music")).is_equal(0.3)
	assert_float(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))).is_equal_approx(
		linear_to_db(0.3), 0.05
	)
	GlobalAudio.set_user_volume(&"Music", 7.0)
	assert_float(GlobalAudio.get_user_volume(&"Music")).is_equal(1.0)
	GlobalAudio.set_user_volume(&"Combat", 0.1)  # bus de projeto: o jogador nao o controla
	assert_float(GlobalAudio.get_user_volume(&"Combat")).is_equal(1.0)
	GlobalAudio.load_settings()
	assert_float(GlobalAudio.get_user_volume(&"Music")).is_equal(1.0)
	GlobalAudio.set_user_volume(&"Music", saved)


func test_scene_players_with_the_default_bus_are_routed_not_left_on_master() -> void:
	var silenced := AudioStreamPlayer2D.new()
	var owner_node := Node.new()
	owner_node.scene_file_path = "res://enemies/enemyEye.tscn"
	owner_node.add_child(silenced)  # como PackedScene.instantiate: o dono ja esta definido quando a arvore recebe os nos
	silenced.owner = owner_node
	add_child(owner_node)
	assert_str(String(silenced.bus)).is_equal("Legacy")
	var kept := AudioStreamPlayer2D.new()
	add_child(kept)
	assert_str(String(kept.bus)).is_equal("SFX")
	owner_node.queue_free()
	kept.queue_free()


func test_events_are_edited_as_data_without_touching_code() -> void:
	var event := SoundCatalog.get_event(&"combat.hit_enemy").duplicate() as SoundEvent
	event.volume_db = -20.0
	GlobalAudio.override_events[&"combat.hit_enemy"] = event
	GlobalAudio.cue(&"combat.hit_enemy")
	assert_float((GlobalAudio._voices[-1]["node"] as Node).get("volume_db")).is_less_equal(-19.0)


## Pause/narrative ducks ease in 0.18 s; a test that ran right after a paused one would see a residual -0.2 dB.
func _wait_ducks_settled() -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 1500:
		var settled := true
		for key: String in GlobalAudio._duck:
			if absf(float(GlobalAudio._duck[key])) > 0.001:
				settled = false
		if settled:
			return
		await get_tree().process_frame


func test_no_player_starts_by_itself_at_boot() -> void:
	# the old forest ambience + music.mp3 were autoplay children of GlobalAudio: they sounded for a moment at start-up
	# (until queue_free), loaded ~13 MB, and fought the MusicDirector. The scene now holds no player at all.
	for child in GlobalAudio.get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer2D:
			assert_bool(child.autoplay).is_false()
	assert_object(GlobalAudio.get_node_or_null("AudioStreamPlayer2D_MUSIC")).is_null()
	assert_object(GlobalAudio.get_node_or_null("AudioStreamPlayer2D_AMIBENT")).is_null()
