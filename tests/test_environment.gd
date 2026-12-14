# gdlint: disable=max-public-methods
## Sprint 08: perfis ambientais, nevoa/luz/corrupcao. Perfis sao dados: cada regra aqui vale para QUALQUER perfil novo.
extends GdUnitTestSuite

var _level: Node2D


func before_test() -> void:
	_level = null


func after_test() -> void:
	if _level != null and is_instance_valid(_level):
		_level.free()


func _profile(profile_name: String) -> EnvironmentProfile:
	return EnvironmentRegistry.load_profile(profile_name)


## Mapa sintetico: 24x24 de chao, um quadrado de obstaculos ("Props") no meio, um ator perto do canto.
func _make_level(scene_path := "res://levels/main.tscn") -> Node2D:
	_level = Node2D.new()
	_level.scene_file_path = scene_path
	_level.y_sort_enabled = true
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(32, 32)
	var source := TileSetAtlasSource.new()
	source.texture = load("res://assets/world/Tilesets.png")
	source.texture_region_size = Vector2i(32, 32)
	source.create_tile(Vector2i(0, 0))
	tile_set.add_source(source)
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = tile_set
	var props := TileMapLayer.new()
	props.name = "Props"
	props.tile_set = tile_set
	_level.add_child(ground)
	_level.add_child(props)
	for x in 24:
		for y in 24:
			ground.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
	for x in range(10, 14):
		for y in range(10, 14):
			props.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
	var actor := Node2D.new()
	actor.name = "Actor"
	actor.position = Vector2(100, 100)
	_level.add_child(actor)
	add_child(_level)
	return _level


# ---- perfis (dados) ------------------------------------------------------------------------------


func test_every_profile_is_valid() -> void:
	for profile in EnvironmentRegistry.all_profiles():
		assert_array(profile.problems()).override_failure_message("perfil %s" % profile.id).is_empty()
	assert_int(EnvironmentRegistry.all_profiles().size()).is_equal(EnvironmentRegistry.SEQUENCE.size())


func test_every_registered_scene_points_to_an_existing_profile() -> void:
	for scene_path: String in EnvironmentRegistry.SCENES:
		(
			assert_object(_profile(EnvironmentRegistry.profile_id_for(scene_path)))
			. override_failure_message(scene_path)
			. is_not_null()
		)
	assert_str(EnvironmentRegistry.profile_id_for("res://levels/_test/playgroundMapPres.tscn")).is_empty()


func test_the_chromatic_progression_goes_from_cold_to_warm_and_corruption_only_grows() -> void:
	var previous: EnvironmentProfile = null
	for profile_name in [
		"01_despertar", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao", "06_encontro"
	]:
		var profile := _profile(profile_name)
		if previous != null:
			assert_float(profile.corruption).is_greater_equal(previous.corruption)
			var warmth := profile.light_color.r - profile.light_color.b  # azul < 0 < vermelho
			assert_float(warmth).is_greater_equal(previous.light_color.r - previous.light_color.b - 0.01)
			assert_float(profile.fog_strength).is_greater_equal(previous.fog_strength)
		previous = profile
	assert_float(_profile("01_despertar").light_color.b).is_greater(_profile("01_despertar").light_color.r)  # frio
	assert_float(_profile("06_encontro").light_color.r).is_greater(_profile("06_encontro").light_color.b)  # quente


func test_the_dungeon_profile_has_no_sky_or_outdoor_fog() -> void:
	var dungeon := _profile("dungeon")
	assert_bool(dungeon.outdoor).is_false()
	assert_bool(dungeon.fog_enabled).is_false()
	assert_float(dungeon.light_energy).is_greater(0.0)  # a luz local e o que o diferencia do exterior


func test_blending_two_profiles_is_exact_at_the_ends_and_between_in_the_middle() -> void:
	var a := _profile("01_despertar")
	var b := _profile("06_encontro")
	var out := EnvironmentProfile.new()
	EnvironmentProfile.blend_into(out, a, b, 0.0)
	assert_float(out.fog_strength).is_equal(a.fog_strength)
	assert_object(out.light_color).is_equal(a.light_color)
	EnvironmentProfile.blend_into(out, a, b, 1.0)
	assert_float(out.fog_strength).is_equal(b.fog_strength)
	assert_str(out.corruption_region).is_equal(b.corruption_region)
	EnvironmentProfile.blend_into(out, a, b, 0.5)
	assert_float(out.corruption).is_between(a.corruption, b.corruption)
	assert_float(out.light_color.r).is_between(a.light_color.r, b.light_color.r)


func test_a_broken_profile_is_reported() -> void:
	var broken := EnvironmentProfile.new()
	broken.fog_outer_radius = 10.0
	broken.fog_clear_radius = 100.0
	broken.props = [&"nao_existe"]
	var problems := broken.problems()
	assert_int(problems.size()).is_greater_equal(3)  # id vazio, raios, prop desconhecido


func test_the_region_atlases_keep_the_original_dimensions() -> void:
	for region in ["02", "03", "04", "05", "06"]:
		for file in ["Tilesets.png", "vegetation.png", "propsandbuildings.png"]:
			var original := load("res://assets/world/" + file) as Texture2D
			var variant := load("res://assets/world/regions/%s/%s" % [region, file]) as Texture2D
			assert_object(variant).override_failure_message("%s/%s" % [region, file]).is_not_null()
			assert_vector(Vector2(variant.get_size())).is_equal(Vector2(original.get_size()))


# ---- controlador ---------------------------------------------------------------------------------


func test_the_atmosphere_layers_sit_between_the_world_and_the_hud() -> void:
	var level := _make_level("res://levels/lobby.tscn")
	var controller := EnvironmentController.attach(level)
	assert_object(controller).is_not_null()
	assert_int(controller._sky_layer.layer).is_less(0)  # atras do mundo
	assert_int(controller._fog_layer.layer).is_less(1)  # abaixo da HUD (CanvasLayer padrao = 1)
	assert_int(controller._fog_rect.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)  # nunca bloqueia a mira
	assert_bool(controller._light.shadow_enabled).is_false()  # sem sombras: custo baixo e sem cintilacao


func test_scenes_outside_the_registry_get_no_atmosphere() -> void:
	var level := _make_level("res://levels/_test/playgroundMapPres.tscn")
	assert_object(EnvironmentController.attach(level)).is_null()


func test_the_fog_changes_opacity_smoothly_and_never_jumps() -> void:
	var level := _make_level()
	var controller := EnvironmentController.attach(level)
	controller.transition_seconds = 1.0
	var player := Node2D.new()
	level.add_child(player)
	player.position = Vector2(400, 400)
	controller._player = player
	var enemy := Node2D.new()
	enemy.add_to_group("enemies")
	level.add_child(enemy)
	enemy.position = Vector2(2000, 2000)  # longe: sem alivio
	var last := controller.fog_alpha_factor()
	var worst := 0.0
	controller.set_profile(_profile("06_encontro"))  # transicao de perfil
	for i in 90:
		controller._process(1.0 / 60.0)
		worst = maxf(worst, absf(controller.fog_alpha_factor() - last))
		last = controller.fog_alpha_factor()
		if i == 40:
			enemy.position = Vector2(450, 400)  # inimigo entra no alcance: o alivio e gradual
	for i in 120:
		controller._process(1.0 / 60.0)
		worst = maxf(worst, absf(controller.fog_alpha_factor() - last))
		last = controller.fog_alpha_factor()
	assert_float(worst).override_failure_message("salto de opacidade da nevoa por quadro: %f" % worst).is_less(0.02)
	assert_float(last).is_less(_profile("06_encontro").fog_strength * 0.75)  # alivio de combate atuou


func test_fog_off_and_dungeon_profile_hide_the_fog_layer() -> void:
	var level := _make_level()
	var controller := EnvironmentController.attach(level)
	controller._process(0.016)
	assert_bool(controller._fog_rect.visible).is_true()
	controller.fog_on = false
	controller._process(0.016)
	assert_bool(controller._fog_rect.visible).is_false()
	controller.fog_on = true
	controller.set_profile(_profile("dungeon"), true)
	controller._process(0.016)
	assert_bool(controller._fog_rect.visible).is_false()
	assert_bool(controller._sky_layer.visible).is_false()


func test_the_light_follows_the_player_as_a_child_and_uses_the_approved_texture() -> void:
	var level := _make_level()
	var controller := EnvironmentController.attach(level)
	var player := Node2D.new()
	level.add_child(player)
	controller._player = player
	controller._process(0.016)
	assert_object(controller._light.get_parent()).is_same(player)
	assert_str(controller._light.texture.resource_path).contains("luz_radial_128")


func test_particles_stay_few_and_small() -> void:
	var level := _make_level()
	var controller := EnvironmentController.attach(level)
	controller._process(0.016)
	for profile in EnvironmentRegistry.all_profiles():
		assert_int(profile.particle_count).is_less_equal(30)
		assert_float(profile.particle_color.a).is_less_equal(0.7)
	assert_vector(Vector2(controller._particles.texture.get_size())).is_equal(Vector2(32, 8))


# ---- corrupcao (decoracao) -----------------------------------------------------------------------


func _decor_for(profile: EnvironmentProfile, level: Node2D, seed_value := 7) -> CorruptionDecor:
	var decor := CorruptionDecor.new()
	level.add_child(decor)
	decor.build(level, profile, seed_value)
	return decor


func test_corruption_zero_keeps_the_natural_decoration_and_more_corruption_places_more() -> void:
	# V0.4: corruption 0 is a region WITHOUT corrupted manifestations, not a region without vegetation
	var level := _make_level()
	var none := _decor_for(_profile("01_despertar"), level)
	assert_int(none.count).is_greater(0)
	assert_int(none.count_kind(false)).is_equal(0)  # nothing corrupted
	assert_int(none.count_kind(true)).is_equal(none.count)
	var mid := _decor_for(_profile("03_descoberta"), level)
	var high := _decor_for(_profile("06_encontro"), level)
	assert_int(mid.count).is_greater(0)
	assert_int(high.count).is_greater(mid.count)
	assert_int(high.count).is_less_equal(CorruptionDecor.MAX_DECOR)


func test_natural_decoration_does_not_depend_on_corruption_but_corrupted_decoration_does() -> void:
	var level := _make_level()
	var profile := _profile("04_travessia").duplicate() as EnvironmentProfile
	profile.natural_density = 0.6
	profile.corruption = 0.0
	var clean := _decor_for(profile, level)
	profile.corruption = 0.9
	var sick := _decor_for(profile, level)
	assert_int(clean.count_kind(false)).is_equal(0)
	assert_int(clean.count_kind(true)).is_greater(0)
	assert_int(sick.count_kind(true)).is_equal(clean.count_kind(true))  # same natural composition
	assert_int(sick.count_kind(false)).is_greater(0)  # plus the corrupted manifestations


func test_a_legacy_profile_without_natural_density_still_scales_everything_with_corruption() -> void:
	var level := _make_level()
	var profile := _profile("04_travessia").duplicate() as EnvironmentProfile
	assert_float(profile.natural_density).is_less(0.0)
	profile.corruption = 0.0
	assert_int(_decor_for(profile, level).count).is_equal(0)


func test_every_outdoor_profile_without_corruption_declares_its_natural_decoration() -> void:
	for profile_name in ["01_despertar", "01_ilha"]:
		var profile := _profile(profile_name)
		assert_float(profile.corruption).is_equal(0.0)
		assert_float(profile.natural_density).is_greater(0.0)
		var has_natural := profile.props.any(func(k: StringName) -> bool: return CorruptionDecor._is_natural(k))
		assert_bool(has_natural).is_true()


func test_the_decoration_is_deterministic_and_varies_with_the_seed() -> void:
	var level := _make_level()
	var profile := _profile("05_corrupcao")
	var first := _decor_for(profile, level, 11)
	var first_positions := first._all().map(func(n: Node) -> Vector2: return (n as Node2D).global_position)
	first.clear()
	var again := _decor_for(profile, level, 11)
	var again_positions := again._all().map(func(n: Node) -> Vector2: return (n as Node2D).global_position)
	assert_array(again_positions).is_equal(first_positions)
	again.clear()
	var other := _decor_for(profile, level, 12)
	var other_positions := other._all().map(func(n: Node) -> Vector2: return (n as Node2D).global_position)
	assert_array(other_positions).is_not_equal(first_positions)


func test_the_decoration_never_touches_obstacles_actors_or_collision() -> void:
	var level := _make_level()
	var decor := _decor_for(_profile("06_encontro"), level)
	var actor := level.get_node("Actor") as Node2D
	var ground := level.get_node("Ground") as TileMapLayer
	var props := level.get_node("Props") as TileMapLayer
	assert_int(decor.count).is_greater(0)
	for sprite: Node in decor._all():
		assert_bool(sprite is Sprite2D).is_true()  # so sprites: nenhum corpo, area ou colisao
		var cell := ground.local_to_map(ground.to_local((sprite as Node2D).global_position))
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				assert_int(props.get_cell_source_id(cell + Vector2i(dx, dy))).is_equal(-1)
		assert_float((sprite as Node2D).global_position.distance_to(actor.global_position)).is_greater(
			CorruptionDecor.CLEAR_RADIUS - 20.0  # a decoracao tem ate 12 px de variacao dentro da celula
		)
	assert_int(level.find_children("*", "CollisionObject2D", true, false).size()).is_equal(0)


func test_flat_decoration_goes_below_the_actors_and_standing_decoration_is_y_sorted() -> void:
	var level := _make_level()
	var decor := _decor_for(_profile("06_encontro"), level)
	assert_int((level.get_node("Ground") as CanvasItem).z_index).is_less(decor._flat.z_index)
	assert_int(decor._flat.z_index).is_less(0)  # abaixo de atores e props (z 0)
	for sprite: Node in decor._standing:
		assert_bool((sprite as Node2D).y_sort_enabled).is_true()
		assert_object(sprite.get_parent()).is_same(level)  # no y-sort da raiz da cena


func test_every_decoration_kind_has_its_sprite_in_every_region() -> void:
	for region in ["01", "02", "03", "04", "05", "06"]:
		for kind: StringName in CorruptionDecor.KINDS:
			for file: String in CorruptionDecor.KINDS[kind]["files"]:
				var texture := load(CorruptionDecor.DIR % [region, file]) as Texture2D
				assert_object(texture).override_failure_message("%s/%s" % [region, file]).is_not_null()


# --- Acabamento das bordas das ilhas (Mapa Vazio V03) -----------------------------------------------------------------


func _rim_sprites(decor: CorruptionDecor) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for node: Node in decor._all():
		if node is Sprite2D and bool(node.get_meta(&"decor_rim", false)):
			out.append(node as Sprite2D)
	return out


func test_the_island_rim_is_visual_only_and_does_not_change_the_corruption_or_natural_counts() -> void:
	var level := _make_level()
	var with_rim := _decor_for(_profile("05_corrupcao"), level)
	var without := _profile("05_corrupcao").duplicate() as EnvironmentProfile
	without.rim_density = 0.0
	var legacy := _decor_for(without, level)
	assert_int(with_rim.rim_count).is_greater(0)
	assert_int(legacy.rim_count).is_equal(0)  # rim_density 0 = comportamento legado
	assert_int(with_rim.count).is_equal(legacy.count)  # a borda nao entra na conta da corrupcao/vegetacao
	assert_int(with_rim.count_kind(false)).is_equal(legacy.count_kind(false))
	assert_int(with_rim.count_kind(true)).is_equal(legacy.count_kind(true))


func test_rim_ruins_stay_outside_the_floor_and_the_center_of_the_island_stays_clean() -> void:
	var level := _make_level()
	var ground := level.get_node("Ground") as TileMapLayer
	var floor_cells := {}
	for cell in ground.get_used_cells():
		floor_cells[cell] = true
	var decor := _decor_for(_profile("06_encontro"), level)
	var sprites := _rim_sprites(decor)
	assert_int(sprites.size()).is_equal(decor.rim_count)
	var center := Vector2(24 * 32 / 2.0, 24 * 32 / 2.0)
	for sprite in sprites:
		assert_float(sprite.global_position.distance_to(center)).is_greater(330.0)  # so a faixa da borda
		if CorruptionDecor.RIM_KINDS.has(sprite.get_meta(&"decor_kind")):
			var cell := ground.local_to_map(ground.to_local(sprite.global_position))
			assert_bool(floor_cells.has(cell)).override_failure_message("fragmento sobre o piso: %s" % cell).is_false()


func test_rim_never_adds_collision_or_navigation() -> void:
	var level := _make_level()
	var decor := _decor_for(_profile("05_corrupcao"), level)
	for sprite in _rim_sprites(decor):
		assert_int(sprite.get_child_count()).is_equal(0)  # Sprite2D puro: sem corpo, area nem navegacao


func test_every_shipped_profile_with_a_rim_is_valid_and_its_style_has_the_props() -> void:
	for profile_name in ["01_ilha", "02_primeiro_contato", "03_descoberta", "04_travessia", "05_corrupcao",
			"06_encontro", "s_santuario"]:
		var profile := _profile(profile_name)
		assert_array(profile.problems()).override_failure_message(profile_name).is_empty()
		assert_float(profile.rim_density).is_greater(0.0)
		for kind: StringName in profile.rim_props:
			if CorruptionDecor.RIM_KINDS.has(kind):
				for file: String in CorruptionDecor.RIM_KINDS[kind]["files"]:
					var path := (CorruptionDecor.RIM_KINDS[kind]["dir"] as String) % profile.rim_style + file
					assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()
