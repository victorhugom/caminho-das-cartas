# gdlint: disable=max-public-methods
## Sprint 09B: modificadores temporarios (EnemyBuffs) e Xama. Genericos: valem para qualquer apoio futuro.
extends GdUnitTestSuite

var _root: Node2D
var _previous_scene: Node


func before_test() -> void:
	_previous_scene = get_tree().current_scene
	_root = Node2D.new()
	_root.add_child(Node2D.new())
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	Globals.player = null


func after_test() -> void:
	get_tree().current_scene = _previous_scene
	_root.free()
	Globals.player = null


func _spawn(id: StringName, at := Vector2.ZERO) -> Node2D:
	return EnemyCatalog.spawn(id, _root, at)


## mata com o dano EXATO da vida restante (a barra de vida legada nao aceita vida negativa)
func _kill(enemy: Node) -> void:
	var health := enemy.get_node("Health") as Health
	health.apply_damage(float(health.current_health), null)


func _spec() -> EnemyBuffSpec:
	return EnemyCatalog.get_def(&"xama_t1").make_buff_spec()


func _frames() -> SpriteFrames:
	return load("res://assets/enemies/xama/xama_sprite_frames.tres") as SpriteFrames


# ---- modificadores ------------------------------------------------------------------------------------------------


func test_buff_applies_and_original_attributes_are_restored() -> void:
	var ally := _spawn(&"melee_t1")
	var xama := _spawn(&"xama_t1", Vector2(50, 0))
	var base_speed: int = ally.speed
	var melee := ally.get_node("MeleeCollisionBox") as MeleeCollisionBox
	var buffs := EnemyBuffs.ensure(ally)
	assert_bool(buffs.apply(_spec(), xama)).is_true()
	assert_float(buffs.speed_multiplier()).is_equal_approx(1.2, 0.0001)
	assert_float(buffs.damage_multiplier()).is_equal_approx(1.25, 0.0001)
	assert_float(melee.effective_damage()).is_equal_approx(1.25, 0.0001)
	assert_int(ally.speed).is_equal(base_speed)  # o atributo original nunca e alterado
	buffs._process(5.1)
	assert_bool(buffs.is_active()).is_false()
	assert_float(buffs.speed_multiplier()).is_equal(1.0)
	assert_float(melee.effective_damage()).is_equal(1.0)
	assert_int(ally.speed).is_equal(base_speed)


func test_buff_duration_and_renewal_do_not_stack() -> void:
	var ally := _spawn(&"eye_t1")
	var xama := _spawn(&"xama_t1", Vector2(50, 0))
	var buffs := EnemyBuffs.ensure(ally)
	buffs.apply(_spec(), xama)
	buffs._process(3.0)
	assert_float(buffs.remaining(&"xama_enchant")).is_equal_approx(2.0, 0.001)
	assert_bool(buffs.apply(_spec(), xama)).is_false()  # renovacao, nao efeito novo
	assert_float(buffs.remaining(&"xama_enchant")).is_equal_approx(5.0, 0.001)
	assert_float(buffs.damage_multiplier()).is_equal_approx(1.25, 0.0001)  # intensidade igual


func test_two_xamas_do_not_multiply_intensity_and_one_death_keeps_the_effect() -> void:
	var ally := _spawn(&"eye_t1")
	var a := _spawn(&"xama_t1", Vector2(40, 0))
	var b := _spawn(&"xama_t1", Vector2(-40, 0))
	var buffs := EnemyBuffs.ensure(ally)
	buffs.apply(_spec(), a)
	buffs.apply(_spec(), b)
	assert_int(buffs.source_count(&"xama_enchant")).is_equal(2)
	assert_float(buffs.speed_multiplier()).is_equal_approx(1.2, 0.0001)
	buffs.remove_source(a)
	assert_bool(buffs.is_active(&"xama_enchant")).is_true()
	buffs.remove_source(b)
	assert_bool(buffs.is_active()).is_false()


func test_ended_signal_reports_reason() -> void:
	var ally := _spawn(&"eye_t1")
	var xama := _spawn(&"xama_t1", Vector2(40, 0))
	var buffs := EnemyBuffs.ensure(ally)
	var reasons: Array[String] = []
	buffs.ended.connect(func(_s: EnemyBuffSpec, reason: String) -> void: reasons.append(reason))
	buffs.apply(_spec(), xama)
	buffs._process(6.0)
	buffs.apply(_spec(), xama)
	buffs.remove_source(xama)
	assert_array(reasons).is_equal(["expired", "dispelled"])


func test_freed_source_is_cleaned_without_dangling_references() -> void:
	var ally := _spawn(&"eye_t1")
	var xama := _spawn(&"xama_t1", Vector2(40, 0))
	var buffs := EnemyBuffs.ensure(ally)
	buffs.apply(_spec(), xama)
	xama.free()
	buffs._process(0.1)
	assert_bool(buffs.is_active()).is_false()


func test_ally_death_frees_buffs_and_restores_multiplier() -> void:
	var ally := _spawn(&"melee_t1")
	var melee := ally.get_node("MeleeCollisionBox") as MeleeCollisionBox
	var buffs := EnemyBuffs.ensure(ally)
	buffs.apply(_spec(), _spawn(&"xama_t1", Vector2(40, 0)))
	buffs.free()
	assert_float(melee.damage_multiplier).is_equal(1.0)


func test_fractional_damage_stays_fractional_with_buff() -> void:
	var ally := _spawn(&"melee_t2")  # 1.3 PV
	var melee := ally.get_node("MeleeCollisionBox") as MeleeCollisionBox
	assert_float(melee.effective_damage()).is_equal_approx(1.3, 0.0001)
	EnemyBuffs.ensure(ally).apply(_spec(), _spawn(&"xama_t1", Vector2(40, 0)))
	assert_float(melee.effective_damage()).is_equal_approx(1.625, 0.0001)
	var health := Health.new()
	health.max_health = 9
	health.current_health = 9
	_root.add_child(health)
	for i in 4:
		health.apply_damage(melee.effective_damage(), null)
	assert_int(health.current_health).is_equal(9 - 6)  # 6.5 PV acumulados: resto fracionario preservado


func test_originals_without_a_buff_are_untouched() -> void:
	for id in [&"eye_t1", &"melee_t1", &"eye_t3", &"melee_t3"]:
		var enemy := _spawn(id)
		assert_float(EnemyBuffs.of(enemy).damage_multiplier()).is_equal(1.0)
		assert_float(EnemyBuffs.of(enemy).speed_multiplier()).is_equal(1.0)


# ---- Xama: dados, arte, regras ---------------------------------------------------------------------------------------


func test_xama_definition_matches_the_approved_values() -> void:
	var def := EnemyCatalog.get_def(&"xama_t1")
	assert_array(def.problems()).is_empty()
	assert_int(def.max_health).is_equal(7)
	assert_float(def.speed_scale).is_equal(0.75)
	assert_float(def.support_radius).is_equal(128.0)
	assert_float(def.support_damage_bonus).is_equal(0.25)
	assert_float(def.support_speed_bonus).is_equal(0.2)
	assert_float(def.support_duration).is_equal(5.0)
	assert_float(def.support_cooldown).is_equal(8.0)
	assert_int(def.support_cast_frame).is_equal(5)
	var xama := _spawn(&"xama_t1")
	assert_int(xama.speed).is_equal(24)  # 75% da velocidade do Olhinho (32)
	assert_int((xama.get_node("Health") as Health).max_health).is_equal(7)


func test_xama_sprite_frames_follow_the_addendum() -> void:
	var frames := _frames()
	var expected := {
		"idle": [6, 8.0, true], "walk": [6, 10.0, true], "attack": [10, 12.0, false], "hit": [4, 12.0, false]
	}
	for state: String in expected:
		for dir in ["down", "right", "up", "left"]:
			var anim := StringName("%s_%s" % [state, dir])
			assert_bool(frames.has_animation(anim)).is_true()
			assert_int(frames.get_frame_count(anim)).is_equal(expected[state][0])
			assert_float(frames.get_animation_speed(anim)).is_equal(expected[state][1])
			assert_bool(frames.get_animation_loop(anim)).is_equal(expected[state][2])
	assert_int(frames.get_frame_count(&"death")).is_equal(19)
	assert_bool(frames.get_animation_loop(&"death")).is_false()
	var sprite := _spawn(&"xama_t1").get_node("AnimatedSprite2D") as AnimatedSprite2D
	assert_vector(sprite.offset).is_equal(Vector2(0, -25))  # origem (32,57) numa celula 64x64
	assert_int(sprite.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)


func test_xama_never_buffs_xamas_or_itself_and_respects_the_radius() -> void:
	var xama := _spawn(&"xama_t1") as EnemyXama
	var other := _spawn(&"xama_t1", Vector2(30, 0))
	var near := _spawn(&"melee_t1", Vector2(100, 0))
	var far := _spawn(&"eye_t1", Vector2(200, 0))
	var allies := xama._allies()
	assert_bool(allies.has(other)).is_false()
	assert_bool(allies.has(xama)).is_false()
	var eligible := xama._eligible(allies, false)
	assert_bool(eligible.has(near)).is_true()
	assert_bool(eligible.has(far)).is_false()


func test_a_real_physics_tick_starts_the_cast_and_keeps_the_attack_animation() -> void:
	# regressao captada pelo cenario real: o idle do mesmo tick sobrescrevia "attack_*" e a conjuracao nunca terminava
	var xama := _spawn(&"xama_t1") as EnemyXama
	_spawn(&"melee_t1", Vector2(90, 0))
	xama.target = _spawn(&"eye_t1", Vector2(-120, 0))
	xama.cooldown_left = 0.0
	xama._think_left = 0.0
	xama._physics_process(0.016)
	assert_int(xama.state).is_equal(EnemyXama.State.CAST)
	assert_str(String(xama.animated.animation)).starts_with("attack_")
	xama._physics_process(0.016)
	assert_str(String(xama.animated.animation)).starts_with("attack_")


func test_xama_releases_once_per_cast_at_the_configured_frame() -> void:
	var xama := _spawn(&"xama_t1") as EnemyXama
	var ally := _spawn(&"melee_t1", Vector2(90, 0))
	xama._start_cast(xama._eligible(xama._allies(), false))
	xama.animated.pause()
	xama.animated.frame = 4
	assert_bool(EnemyBuffs.of(ally).is_active()).is_false()  # antecipacao: nada aplicado ainda
	xama.animated.frame = 5
	assert_bool(EnemyBuffs.of(ally).is_active()).is_true()
	xama.animated.frame = 6
	xama.animated.frame = 5
	assert_int(xama.cast_count).is_equal(1)  # uma unica vez por conjuracao
	assert_float(xama.cooldown_left).is_equal_approx(8.0, 0.001)
	assert_float(EnemyBuffs.of(ally).remaining(&"xama_enchant")).is_equal_approx(5.0, 0.001)


func test_xama_death_interrupts_the_cast_and_dispels_its_effects() -> void:
	var xama := _spawn(&"xama_t1") as EnemyXama
	var ally := _spawn(&"melee_t1", Vector2(90, 0))
	xama._start_cast(xama._eligible(xama._allies(), false))
	xama.animated.pause()
	xama.animated.frame = 3
	_kill(xama)
	assert_bool(xama.is_dying).is_true()
	xama.animated.frame = 5
	assert_bool(EnemyBuffs.of(ally).is_active()).is_false()  # a conjuracao interrompida nunca libera
	assert_int(xama.cast_count).is_equal(0)
	# efeito ja aplicado por este Xama termina com a morte dele
	var other := _spawn(&"xama_t1", Vector2(0, 60)) as EnemyXama
	EnemyBuffs.ensure(ally).apply(_spec(), other)
	_kill(other)
	assert_bool(EnemyBuffs.of(ally).is_active()).is_false()


func test_xama_is_removed_only_after_the_death_animation() -> void:
	var xama := _spawn(&"xama_t1") as EnemyXama
	_kill(xama)
	assert_str(String(xama.animated.animation)).is_equal("death")
	assert_bool(xama.is_queued_for_deletion()).is_false()
	xama._on_animation_finished()
	assert_bool(xama.is_queued_for_deletion()).is_true()


func test_xama_shared_effect_survives_when_another_xama_still_sustains_it() -> void:
	var ally := _spawn(&"eye_t1", Vector2(90, 0))
	var a := _spawn(&"xama_t1") as EnemyXama
	var b := _spawn(&"xama_t1", Vector2(0, 60)) as EnemyXama
	EnemyBuffs.ensure(ally).apply(_spec(), a)
	EnemyBuffs.ensure(ally).apply(_spec(), b)
	_kill(a)
	assert_bool(EnemyBuffs.of(ally).is_active()).is_true()
	_kill(b)
	assert_bool(EnemyBuffs.of(ally).is_active()).is_false()


# ---- Xama: posicionamento ------------------------------------------------------------------------


func _params() -> Dictionary:
	return {"radius": 128.0, "keep": 150.0, "anchor": Vector2.ZERO, "leash": 96.0}


func test_position_choice_prefers_covering_allies_away_from_the_player() -> void:
	var allies: Array[Vector2] = [Vector2(200, 0), Vector2(230, 30)]
	var player := Vector2(-100, 0)
	var candidates := EnemyXama.candidates_around(Vector2(100, 0), Vector2.ZERO, [24.0, 56.0, 96.0], 12)
	var best := EnemyXama.pick_position(
		candidates, Vector2(100, 0), allies, player, _params(), func(_p: Vector2) -> bool: return true
	)
	assert_float(best.distance_to(allies[0])).is_less(Vector2(100, 0).distance_to(allies[0]))
	assert_float(best.distance_to(player)).is_greater_equal(150.0)


func test_position_choice_rejects_blocked_points() -> void:
	var allies: Array[Vector2] = [Vector2(200, 0)]
	var candidates := EnemyXama.candidates_around(Vector2(100, 0), Vector2.ZERO, [56.0], 12)
	var best := EnemyXama.pick_position(
		candidates, Vector2(100, 0), allies, Vector2(-300, 0), _params(), func(_p: Vector2) -> bool: return false
	)
	assert_vector(best).is_equal(Vector2(100, 0))  # tudo bloqueado: fica onde esta


func test_alone_xama_stays_near_its_anchor_and_close_to_the_player() -> void:
	var player := Vector2(60, 0)  # jogador encostado: nao ha motivo para fugir para longe da ancora
	var candidates := EnemyXama.candidates_around(Vector2(0, 0), Vector2.ZERO, [24.0, 56.0, 96.0, 160.0], 12)
	var none: Array[Vector2] = []
	var best := EnemyXama.pick_position(
		candidates, Vector2.ZERO, none, player, _params(), func(_p: Vector2) -> bool: return true
	)
	assert_float(best.length()).is_less_equal(130.0)  # coleira


func test_retreat_is_bounded_and_ends_in_hold() -> void:
	var xama := _spawn(&"xama_t1") as EnemyXama
	xama.target = _spawn(&"melee_t1", Vector2(-60, 0))
	xama._goal = Vector2(400, 0)
	xama._has_goal = true
	xama._fleeing = true
	xama.state = EnemyXama.State.MOVE
	var left := 4.0
	while left > 0.0 and xama.state == EnemyXama.State.MOVE:
		xama._move(0.25)
		left -= 0.25
	assert_int(xama.state).is_equal(EnemyXama.State.HOLD)  # nao foge para sempre


# ---- Sprint 09B: arte dos tiers (pacote OMDC_Enemy_Tiers_V01) e auras ----------------------------


func test_tier_art_comes_from_the_approved_pack_not_from_the_rejected_recolors() -> void:
	for def in EnemyCatalog.all():
		if def.family == &"xama":
			continue
		assert_object(def.sprite_sheet).is_not_null()
		assert_str(def.sprite_sheet.resource_path).contains("assets/enemies/tiers/")
		assert_str(def.sprite_sheet.resource_path).not_contains("variants")
		var base := load(
			"res://assets/enemies/enemy1-Sheet.png" if def.family == &"eye" else "res://assets/enemies/melee-Sheet.png"
		)
		assert_vector(Vector2(def.sprite_sheet.get_size())).is_equal(Vector2((base as Texture2D).get_size()))  # mesmo atlas
	assert_bool(FileAccess.file_exists("res://assets/enemies/variants/eye_t2.png")).is_false()


func test_only_medium_and_advanced_have_an_aura_and_it_follows_the_body_layering() -> void:
	for def in EnemyCatalog.all():
		var enemy := EnemyCatalog.spawn(def.id, _root, Vector2.ZERO)
		var has_aura := enemy.get_node_or_null("Back") != null
		assert_bool(has_aura).is_equal(def.tier >= 2 and def.family != &"xama")
		if has_aura:
			var back := enemy.get_node("Back") as AnimatedSprite2D
			var front := enemy.get_node("Front") as AnimatedSprite2D
			assert_int(back.sprite_frames.get_frame_count(&"default")).is_equal(12)
			assert_float(back.sprite_frames.get_animation_speed(&"default")).is_equal(10.0)
			assert_float(back.position.y).is_less(front.position.y)  # atras do corpo / a frente do corpo (y-sort)
			assert_int(back.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)


func test_the_aura_is_switched_off_when_the_enemy_dies() -> void:
	var enemy := _spawn(&"eye_t3")
	assert_bool((enemy.get_node("Back") as AnimatedSprite2D).visible).is_true()
	_kill(enemy)
	assert_bool((enemy.get_node("Back") as AnimatedSprite2D).visible).is_false()
	assert_bool((enemy.get_node("Front") as AnimatedSprite2D).visible).is_false()


func test_xama_art_is_the_v02_2_basic_atlas() -> void:
	for state in ["idle", "walk", "attack", "hit", "death"]:
		assert_bool(ResourceLoader.exists("res://assets/enemies/xama/sprites/%s.png" % state)).is_true()
	# arte futura (nao jogavel):
	assert_bool(ResourceLoader.exists("res://assets/enemies/xama/tiers/advanced/idle.png")).is_true()
	for def in EnemyCatalog.all():
		assert_bool(def.id != &"xama_t2" and def.id != &"xama_t3").is_true()


func test_the_green_mark_is_shown_above_an_enchanted_ally_and_hidden_when_it_ends() -> void:
	var ally := _spawn(&"melee_t1", Vector2(100, 100)) as Node2D
	var buffs := EnemyBuffs.ensure(ally)
	var mark := buffs.get_node("EnemyBuffMark") if buffs.has_node("EnemyBuffMark") else buffs.get_child(0)
	assert_bool((mark as Node2D).visible).is_false()  # sem encantamento: nada na tela
	buffs.apply(_spec(), _spawn(&"xama_t1", Vector2(0, 100)))
	assert_bool((mark as Node2D).is_visible_in_tree()).is_true()
	var at := (mark as Node2D).global_position
	assert_float(at.x).is_equal_approx(ally.global_position.x, 1.0)  # sobre o aliado, nao na origem do mundo
	assert_float(at.y).is_between(ally.global_position.y - 70.0, ally.global_position.y - 25.0)  # acima da cabeca
	buffs._process(6.0)
	assert_bool((mark as Node2D).visible).is_false()
