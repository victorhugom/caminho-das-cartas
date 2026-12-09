## Sprint 04: the V2.2 art of the cards is wired through data, not per-card code. Generic: every shot card (original or
## catalog) must resolve its orbital layers and, when it flies, its strips; sizes are the pack's native ones.
extends GdUnitTestSuite


func test_every_shot_card_has_orbital_layers_at_native_size() -> void:
	for id in CardCatalog.shot_ids():
		var def := AbilityTuning.get_def(id)
		var layers := OrbitalArt.layers(OrbitalArt.key_for(def), def.rarity)
		assert_int(layers.size()).override_failure_message("card '%s' has no orbital art" % id).is_equal(3)
		for layer in layers:
			assert_vector(Vector2(layer.get_size())).is_equal(Vector2(16, 24))


func test_the_orbiting_card_keeps_its_pre_v03_on_screen_size() -> void:
	# Sprint 09B: the V03 art is 16x24 native but the card is drawn at the approved 12x18 (scale 0.75), as before V03
	var shown: Vector2 = CardAim._CardGlyph.CARD_SIZE
	assert_vector(shown).is_equal(Vector2(12, 18))
	assert_vector(shown / Vector2(16, 24)).is_equal(CardAim._CardGlyph.ORBIT_SCALE)
	assert_vector(CardAim._CardGlyph.ORBIT_SCALE).is_equal(Vector2(0.75, 0.75))


func test_the_original_cards_map_to_their_pack_weapon() -> void:
	var expected := {&"basic": &"basico", &"fire": &"fogo", &"water": &"agua", &"wind": &"ar", &"earth": &"terra"}
	for id: StringName in expected:
		assert_str(String(OrbitalArt.key_for(AbilityTuning.get_def(id)))).is_equal(String(expected[id]))


func test_every_rarity_has_a_border_and_a_tintable_aura() -> void:
	for rarity in OrbitalArt.RARITIES.size():
		assert_int(OrbitalArt.layers(&"fogo", rarity).size()).is_equal(3)
		var aura := OrbitalArt.aura(rarity)
		if rarity == 0:
			assert_object(aura).is_null()  # common has none, by design of the pack
		else:
			assert_vector(Vector2(aura.get_size())).is_equal(Vector2(480, 40))


func test_an_out_of_range_rarity_is_clamped_not_an_error() -> void:
	assert_str(String(OrbitalArt.rarity_name(99))).is_equal("lendaria")
	assert_str(String(OrbitalArt.rarity_name(-3))).is_equal("comum")


func test_projectile_cards_point_at_complete_strips() -> void:
	for id in CardCatalog.shot_ids():
		var def := AbilityTuning.get_def(id)
		if def.get_module().kind_name() != &"projectile" or def.projectile_config.art_dir == "":
			continue
		for sheet in ["conjuracao", "percurso", "impacto"]:
			var tex := def.projectile_config.sheet(sheet)
			assert_object(tex).override_failure_message("%s: missing strip %s" % [id, sheet]).is_not_null()
			assert_vector(Vector2(tex.get_size())).is_equal(Vector2(256, 32))


func test_basic_water_and_wind_use_the_v22_strips() -> void:
	for id in [&"basic", &"water", &"wind"]:
		assert_str(AbilityTuning.get_def(id).projectile_config.art_dir).is_not_empty()


func test_a_strip_projectile_loops_then_plays_its_impact_once_and_frees_itself() -> void:
	var projectile := preload("res://player/projectile.tscn").instantiate() as Projectile
	projectile.set_config(AbilityTuning.get_def(&"water").projectile_config)
	add_child(projectile)
	assert_int(projectile.basic_projectile.hframes).is_equal(8)
	projectile._process(0.5)
	assert_bool(is_instance_valid(projectile)).is_true()
	projectile.show_hit("enemy")
	assert_int(projectile.basic_projectile.frame).is_equal(0)
	projectile._process(0.3)  # 3-4 frames in
	assert_int(projectile.basic_projectile.frame).is_between(3, 4)
	projectile._process(0.5)  # past the 8th frame: gone
	assert_bool(projectile.is_queued_for_deletion()).is_true()


func test_the_muzzle_flash_is_one_shot_and_frees_itself() -> void:
	var fx := SheetFx.play(
		self, AbilityTuning.get_def(&"water").projectile_config.sheet("conjuracao"), Vector2.ZERO, 16.0
	)
	assert_object(fx).is_not_null()
	fx._process(0.1)
	assert_int(fx.frame).is_equal(1)
	fx._process(0.5)
	assert_bool(fx.is_queued_for_deletion()).is_true()
