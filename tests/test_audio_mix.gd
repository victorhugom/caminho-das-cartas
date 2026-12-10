extends GdUnitTestSuite
## Sprint 11: orcamento de vozes em combate denso e regras de roteamento (pontes sem som de portal, sem
## caminhos de arquivo nos scripts de gameplay). Teste tecnico: nao julga a qualidade do som.


func before_test() -> void:
	GlobalAudio.play_log.clear()
	GlobalAudio.plays.clear()
	GlobalAudio.refused.clear()
	GlobalAudio.override_events.clear()
	GlobalAudio._last_start.clear()
	GlobalAudio._last_variant.clear()


func test_intense_combat_burst_stays_inside_the_voice_budget() -> void:
	var mix := [
		&"combat.player_cast",
		&"combat.hit_enemy",
		&"combat.hit_wall",
		&"enemy.cast",
		&"enemy.death",
		&"mana.pickup",
		&"player.footstep",
		&"card.earth_hit",
		&"boss.slam",
	]
	var peak := 0
	for i in 240:  # ~4 s de combate denso, varios inimigos e rajadas
		GlobalAudio.cue(mix[i % mix.size()])
		peak = maxi(peak, GlobalAudio.active_voices())
	assert_int(peak).is_less_equal(GlobalAudio.MAX_VOICES)
	var total := 0
	for id in GlobalAudio.plays:
		total += int(GlobalAudio.plays[id])
	assert_int(total).is_less(240)  # cooldowns/limites cortaram o excesso


func test_physical_bridges_never_use_the_portal_traverse_sound() -> void:
	for path in ["res://world/region_bridge.gd", "res://world/region.gd"]:
		if FileAccess.file_exists(path):
			assert_bool(FileAccess.get_file_as_string(path).contains("portal_traverse")).is_false()


func test_gameplay_scripts_carry_event_ids_not_file_paths() -> void:
	for path in [
		"res://player/player.gd",
		"res://enemies/enemy_eye.gd",
		"res://enemies/void_boss.gd",
		"res://world/boss_encounter.gd"
	]:
		assert_bool(FileAccess.get_file_as_string(path).contains("res://assets/audio")).is_false()
