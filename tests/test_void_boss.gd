extends GdUnitTestSuite
## Sprint 10: o Monstro corrompido (BossDefinition, cerebro, antecipacoes, tentaculos com aviso, derrota), a Ultimate
## (UltimateState + Q + HUD) e o BossEncounter da regiao 06. O brain e movido quadro a quadro pelo
## teste (sem esperar tempo).

const BOSS_SCENE := preload("res://enemies/VoidBoss.tscn")
const PLAYER_SCENE := "res://player/player.tscn"

var _root: Node2D
var _previous_scene: Node
var _dummy: Node2D
var _extra: Array[Node] = []


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null
	_dummy = Node2D.new()
	_dummy.position = Vector2(300, 0)
	_root.add_child(_dummy)


func after_test() -> void:
	for node in _extra:
		if is_instance_valid(node):
			node.free()
	_extra.clear()
	VoidBoss.clear_hostiles(get_tree())
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null


func _boss(def: BossDefinition = null) -> VoidBoss:
	var boss := BOSS_SCENE.instantiate() as VoidBoss
	boss.definition = def if def != null else BossEncounter.load_definition()
	boss.target = _dummy
	_root.add_child(boss)
	return boss


## avanca o cerebro `seconds` em passos de 1/30 s (sem esperar o relogio)
func _step(boss: VoidBoss, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		boss._brain_physics(1.0 / 30.0)
		left -= 1.0 / 30.0


func test_the_saved_definition_is_valid_and_phases_follow_the_thresholds() -> void:
	var def := BossEncounter.load_definition()
	assert_array(Array(def.problems())).is_empty()
	assert_int(def.phase_for(1.0)).is_equal(1)
	assert_int(def.phase_for(0.71)).is_equal(1)
	assert_int(def.phase_for(0.70)).is_equal(2)
	assert_int(def.phase_for(0.36)).is_equal(2)
	assert_int(def.phase_for(0.35)).is_equal(3)
	assert_int(def.phase_for(0.0)).is_equal(3)
	assert_array(def.attacks_for(1)).contains_exactly([&"melee", &"charge"])
	assert_array(def.attacks_for(2)).contains_exactly([&"fan", &"tentacles"])
	assert_int(def.attacks_for(3).size()).is_equal(4)  # a fase 3 combina tudo
	var bad := BossDefinition.new()
	bad.phase2_at = 0.2
	bad.phase3_at = 0.5
	assert_bool(bad.problems().is_empty()).is_false()


func test_the_boss_without_a_definition_stays_the_original_one() -> void:
	var boss := BOSS_SCENE.instantiate() as VoidBoss
	boss.target = _dummy
	_root.add_child(boss)
	assert_object(boss.definition).is_null()
	assert_int(boss.health.max_health).is_equal(50)  # o valor da cena legada
	assert_bool(boss.hurt_box.can_be_hurt).is_true()


func test_with_a_definition_it_uses_the_approved_coral_art_and_waits_inactive_and_invulnerable() -> void:
	var boss := _boss()
	assert_str(boss.sprite_2d.texture.resource_path).contains("salchichaboss_coral_energia")
	assert_int(boss.health.max_health).is_equal(boss.definition.max_health)
	assert_int(boss.brain).is_equal(VoidBoss.Brain.INACTIVE)
	assert_bool(boss.hurt_box.can_be_hurt).is_false()
	boss.activate()
	assert_int(boss.brain).is_equal(VoidBoss.Brain.CHASE)
	assert_bool(boss.hurt_box.can_be_hurt).is_true()


func test_every_attack_has_a_readable_windup_before_anything_hurts() -> void:
	var boss := _boss()
	boss.activate()
	for attack: StringName in [&"melee", &"charge", &"fan", &"tentacles"]:
		boss.brain = VoidBoss.Brain.CHASE
		boss.attack_id = attack
		boss._begin_windup()
		assert_int(boss.brain).is_equal(VoidBoss.Brain.WINDUP)
		assert_float(boss.last_windup_seconds).is_greater_equal(0.5)  # nunca instantaneo: ha tempo de reagir
		assert_bool((boss.get_node("SpinMeleeCollisionBox") as Area2D).monitoring).is_false()
	assert_int(boss.windups_started).is_equal(4)


func test_the_charge_locks_its_direction_and_only_hurts_while_charging() -> void:
	var boss := _boss()
	boss.activate()
	boss.attack_id = &"charge"
	boss._begin_windup()
	var locked := boss._charge_dir
	_dummy.position = Vector2(-300, 300)  # o jogador sai da linha durante a antecipacao
	_step(boss, boss.definition.charge_windup + 0.1)
	assert_int(boss.brain).is_equal(VoidBoss.Brain.ACT)
	assert_vector(boss._charge_dir).is_equal(locked)  # travada: a investida erra quem saiu
	var spin := boss.get_node("SpinMeleeCollisionBox") as Area2D
	assert_bool(spin.monitoring).is_true()
	_step(boss, boss.definition.charge_distance / boss.definition.charge_speed + 0.2)
	await get_tree().process_frame
	assert_bool(spin.monitoring).is_false()
	assert_int(boss.brain).is_equal(VoidBoss.Brain.RECOVER)  # vulneravel e parado depois de errar


func test_a_tentacle_only_exists_after_its_ground_warning_and_starts_safe() -> void:
	var boss := _boss()
	boss.activate()
	var warning := boss.spawn_tentacle_at(Vector2(120, 80))
	assert_object(warning).is_not_null()
	assert_int(get_tree().get_nodes_in_group("boss_hostile").size()).is_equal(1)  # so o aviso: nenhum tentaculo
	assert_int(boss.tentacles_spawned).is_equal(0)
	warning._process(boss.definition.tentacle_warning * 0.5)
	assert_int(boss.tentacles_spawned).is_equal(0)  # ainda avisando
	warning._process(boss.definition.tentacle_warning)  # o aviso acaba: so entao nasce
	assert_int(boss.tentacles_spawned).is_equal(1)
	var tentacle: Node = null
	for node in get_tree().get_nodes_in_group("boss_hostile"):
		if node is VoidTentacles:
			tentacle = node
	assert_object(tentacle).is_not_null()
	var box := tentacle.get_node("Sprite2D/MeleeCollisionBox") as MeleeCollisionBox
	assert_bool(box.monitoring).is_false()  # inicio seguro: a hitbox so liga quando a animacao a liga
	assert_float(box.damage_amount).is_equal(boss.definition.tentacle_damage)


func test_the_cast_pulses_are_thinned_per_phase() -> void:
	var boss := _boss()
	boss.activate()
	boss.brain = VoidBoss.Brain.ACT
	boss.attack_id = &"tentacles"
	boss.phase = 2
	for i in 13:
		boss.create_void_tectacles()  # os 13 pulsos da animacao
	assert_int(get_tree().get_nodes_in_group("boss_hostile").size()).is_equal(13 / boss.definition.nth_for(2))
	VoidBoss.clear_hostiles(get_tree())
	await get_tree().process_frame
	boss.phase = 3
	for i in 13:
		boss.create_void_tectacles()
	assert_int(get_tree().get_nodes_in_group("boss_hostile").size()).is_equal(13)  # fase 3: todos


func test_crossing_the_thresholds_makes_a_phase_transition_with_a_pause_and_no_damage() -> void:
	var boss := _boss()
	boss.activate()
	var seen: Array[int] = []
	boss.phase_changed.connect(func(p: int) -> void: seen.append(p))
	boss.health.current_health = int(boss.health.max_health * 0.69)
	boss.brain = VoidBoss.Brain.RECOVER
	boss._gap = 0.0
	_step(boss, 0.1)
	assert_int(boss.brain).is_equal(VoidBoss.Brain.TRANSITION)
	assert_int(boss.phase).is_equal(2)
	assert_bool(boss.hurt_box.can_be_hurt).is_false()  # o rugido nao leva dano
	_step(boss, boss.definition.transition_seconds + 0.2)
	assert_int(boss.brain).is_equal(VoidBoss.Brain.CHASE)
	boss.health.current_health = int(boss.health.max_health * 0.30)
	boss.brain = VoidBoss.Brain.RECOVER
	boss._gap = 0.0
	_step(boss, 0.1)
	assert_array(seen).is_equal([2, 3])


func test_the_defeat_stops_everything_hostile_and_does_not_free_the_body() -> void:
	var boss := _boss()
	boss.activate()
	boss.spawn_tentacle_at(Vector2(50, 50))
	var started := [0]
	boss.defeat_started.connect(func() -> void: started[0] += 1)
	boss.health.apply_damage(float(boss.health.current_health), null)  # pelo caminho normal de dano
	assert_int(boss.brain).is_equal(VoidBoss.Brain.DEAD)
	assert_int(started[0]).is_equal(1)
	assert_bool(boss.hurt_box.can_be_hurt).is_false()
	await get_tree().process_frame
	assert_int(get_tree().get_nodes_in_group("boss_hostile").size()).is_equal(0)  # avisos e tentaculos sumiram
	boss._brain_animation_finished(&"death")
	assert_bool(is_instance_valid(boss)).is_true()  # o corpo fica para a purificacao


func test_the_ultimate_only_charges_by_kills_after_the_narrative_unlock() -> void:
	var state := UltimateState.new()
	state.add_kill(5.0)
	assert_float(state.kills).is_equal(0.0)  # trancada: nada acumula
	assert_bool(state.consume()).is_false()
	state.unlock()
	assert_bool(state.is_unlocked).is_true()
	assert_bool(state.is_ready()).is_false()
	state.add_kill(AbilityTuning.ULTIMATE_KILLS_TO_CHARGE - 1.0)
	assert_bool(state.is_ready()).is_false()
	state.add_kill()
	assert_bool(state.is_ready()).is_true()
	state.add_kill(5.0)
	assert_float(state.kills).is_equal(AbilityTuning.ULTIMATE_KILLS_TO_CHARGE)  # nunca passa do maximo
	assert_bool(state.consume()).is_true()
	assert_float(state.fraction()).is_equal(0.0)
	assert_int(state.activations).is_equal(1)


func test_the_ultimate_is_independent_from_the_deck_and_the_mana() -> void:
	Globals.start_new_run()
	var run := Globals.current_run()
	var before_cards := run.cards.owned.size()
	run.ultimate.unlock()
	run.ultimate.fill()
	assert_int(run.cards.owned.size()).is_equal(before_cards)  # nao e carta do baralho
	assert_bool(run.ultimate.is_unlocked).is_true()
	Globals.start_new_run()
	assert_bool(Globals.current_run().ultimate.is_unlocked).is_false()  # uma run nova a tranca de novo


func test_q_transforms_only_when_unlocked_and_charged_and_spends_the_whole_charge() -> void:
	Globals.start_new_run()
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_root.add_child(player)
	_extra.append(player)
	assert_bool(player.trigger_ultimate()).is_false()  # trancada
	player.run.ultimate.unlock()
	assert_bool(player.trigger_ultimate()).is_false()  # destrancada, sem carga
	player.run.ultimate.fill()
	assert_bool(player.trigger_ultimate()).is_true()
	assert_bool(player.is_transforming).is_true()
	assert_float(player.run.ultimate.kills).is_equal(0.0)
	assert_bool(player.trigger_ultimate()).is_false()  # a carga foi gasta inteira


func test_a_kill_by_the_player_charges_the_ultimate_but_the_boss_does_not() -> void:
	Globals.start_new_run()
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Player
	_root.add_child(player)
	_extra.append(player)
	player.run.ultimate.unlock()
	var common := Node2D.new()
	common.add_to_group("enemies")
	_root.add_child(common)
	player.on_enemy_killed(common)
	assert_float(player.run.ultimate.kills).is_equal(1.0)
	var boss := _boss()
	player.on_enemy_killed(boss)
	assert_float(player.run.ultimate.kills).is_equal(1.0)  # o chefe nao carrega a Ultimate
	common.free()


func test_region_06_builds_the_boss_encounter_prepared_and_locks_the_arena_only_during_the_fight() -> void:
	Globals.start_new_run()
	var region := (load(WorldMap.REGIONS["06_encontro"]["scene"]) as PackedScene).instantiate() as Region
	_root.add_child(region)
	_extra.append(region)
	assert_object(region.boss_encounter).is_not_null()
	assert_int(region.boss_encounter.stage).is_equal(BossEncounter.Stage.DORMANT)
	var boss := region.boss_encounter.boss
	assert_object(boss).is_not_null()
	assert_object(boss.definition).is_not_null()
	assert_bool((region.bridges["05_06"] as RegionBridge).locked).is_false()  # a volta so tranca durante a luta
	region.boss_encounter.begin_fight()
	assert_int(region.boss_encounter.stage).is_equal(BossEncounter.Stage.FIGHT)
	assert_bool((region.bridges["05_06"] as RegionBridge).locked).is_true()
	assert_int(boss.brain).is_equal(VoidBoss.Brain.CHASE)


func test_a_concluded_run_brings_no_boss_back_and_keeps_the_portal() -> void:
	Globals.start_new_run()
	Globals.current_run().world.claim(BossEncounter.KEY_PURIFIED)
	var region := (load(WorldMap.REGIONS["06_encontro"]["scene"]) as PackedScene).instantiate() as Region
	_root.add_child(region)
	_extra.append(region)
	assert_object(region.boss_encounter.boss).is_null()  # nada reaparece
	assert_object(region.boss_encounter.portal).is_not_null()
	assert_int(region.boss_encounter.stage).is_equal(BossEncounter.Stage.DONE)


func test_the_trial_is_single_use_and_its_encounter_is_finite() -> void:
	Globals.start_new_run()
	Globals.current_run().ultimate.unlock()
	Globals.current_run().world.claim(BossEncounter.KEY_PURIFIED)
	var region := (load(WorldMap.REGIONS["06_encontro"]["scene"]) as PackedScene).instantiate() as Region
	_root.add_child(region)
	_extra.append(region)
	var def := EncounterCatalog.get_def(&"r06_prova")
	assert_object(def).is_not_null()
	assert_array(Array(def.problems())).is_empty()
	assert_int(def.total()).is_equal(10)  # finito: nada de spawn infinito
	assert_bool(region.boss_encounter.start_trial()).is_true()
	assert_bool(Globals.current_run().ultimate.is_ready()).is_true()  # carga cheia uma unica vez
	assert_bool(region.boss_encounter.start_trial()).is_false()  # nao repete
