extends GdUnitTestSuite
## RC10 / Universo V04: o fundo unico e persistente do Mundo do Vazio. Cobre: tabela de cores (9 regioes), cor por ponte e
## continuidade na costura, perfis e preferencia do jogador, instancia unica, regra "um fundo so", continuidade da camera e o shader.

const TMP := "user://universe_test.cfg"
const REGION_04 := "res://levels/world/region_04_travessia.tscn"

var _level: Node2D
var _controller: EnvironmentController


func after_test() -> void:
	DirAccess.remove_absolute(TMP)
	var live := VoidUniverse.instance(get_tree())
	if live != null:
		if live.get_parent() != null:
			live.get_parent().remove_child(live)  # fora da raiz agora: o proximo teste nao reencontra um no "a liberar"
		live.free()
	VoidUniverse._pending = null
	VoidUniverse.mode = VoidUniverse.default_mode()
	VoidUniverse._loaded = false
	if is_instance_valid(_level):
		if _level.get_parent() != null:
			_level.get_parent().remove_child(_level)  # fora da arvore agora: o controlador nao processa mais um quadro com no morto
		if is_instance_valid(_controller) and is_instance_valid(_controller._light) and _controller._light.get_parent() == null:
			_controller._light.free()  # sem jogador a luz nao tem pai: nao vira no orfao
		_level.free()
	_controller = null
	_level = null


func _region_level(scene_path := REGION_04) -> Node2D:
	_level = Node2D.new()
	_level.scene_file_path = scene_path
	add_child(_level)
	return _level


func _attach(level: Node2D) -> EnvironmentController:
	_controller = EnvironmentController.attach(level)
	return _controller


func _universe_ready() -> VoidUniverse:
	var universe := VoidUniverse.ensure(get_tree())
	await get_tree().process_frame  # entra na raiz no fim do quadro
	universe.set_process(false)  # os testes guiam cena e camera por `step()`; o laco real nao interfere
	return universe


# ---- tabela de cores -------------------------------------------------------------------------------


func test_every_region_has_a_tint_and_nothing_else_does() -> void:
	var regions := WorldMap.REGIONS.keys()
	assert_int(VoidUniverse.TINTS.size()).is_equal(regions.size())
	for id: String in regions:
		assert_bool(VoidUniverse.TINTS.has(id)).override_failure_message("sem tint: %s" % id).is_true()
		var tint: Vector3 = VoidUniverse.TINTS[id]
		for c in [tint.x, tint.y, tint.z]:
			assert_float(c).is_between(0.0, 1.0)


func test_the_main_route_goes_from_blue_to_red() -> void:
	# a progressao cromatica do pacote: o azul some e o vermelho cresce de 01 ate 06
	var first := VoidUniverse.tint_of("01_despertar")
	var last := VoidUniverse.tint_of("06_encontro")
	assert_float(first.z).is_greater(last.z)
	assert_float(last.x).is_greater(first.x)


# ---- cor por ponte ---------------------------------------------------------------------------------


func test_on_an_island_the_target_is_the_region_tint() -> void:
	var far := Vector2(-4000.0, -4000.0)  # longe de qualquer ponte
	for id: String in VoidUniverse.TINTS:
		assert_float(VoidUniverse.target_tint(id, far).distance_to(VoidUniverse.tint_of(id))).is_less(0.0001)


func test_each_bridge_runs_from_one_region_tint_to_the_other() -> void:
	for bridge_id: String in WorldMap.BRIDGES:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		var points := VoidUniverse._points_of(bridge_id)
		assert_int(points.size()).override_failure_message("ponte sem geometria: %s" % bridge_id).is_greater(1)
		var start := VoidUniverse.target_tint(info["a"], points[0])
		var end := VoidUniverse.target_tint(info["b"], points[points.size() - 1])
		assert_float(start.distance_to(VoidUniverse.tint_of(info["a"]))).override_failure_message(bridge_id).is_less(0.001)
		assert_float(end.distance_to(VoidUniverse.tint_of(info["b"]))).override_failure_message(bridge_id).is_less(0.001)


func test_the_two_regions_agree_on_the_tint_at_every_point_of_a_bridge() -> void:
	# a costura: vista de a ou de b, a mesma posicao pede exatamente a mesma cor (sem salto ao trocar de cena)
	for bridge_id: String in WorldMap.BRIDGES:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		var points := VoidUniverse._points_of(bridge_id)
		for i in points.size() - 1:
			for step in 8:
				var pos := points[i].lerp(points[i + 1], step / 8.0)
				var from_a := VoidUniverse.target_tint(info["a"], pos)
				var from_b := VoidUniverse.target_tint(info["b"], pos)
				assert_float(from_a.distance_to(from_b)).override_failure_message("%s em %s" % [bridge_id, pos]).is_less(0.0001)


func test_walking_a_bridge_never_jumps_the_target_colour() -> void:
	for bridge_id: String in WorldMap.BRIDGES:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		var points := VoidUniverse._points_of(bridge_id)
		var last := VoidUniverse.target_tint(info["a"], points[0])
		var worst := 0.0
		for i in points.size() - 1:
			var length := points[i].distance_to(points[i + 1])
			var n := int(length / 2.0)  # passos de 2 px: bem abaixo de uma passada
			for step in n + 1:
				var now := VoidUniverse.target_tint(info["a"], points[i].lerp(points[i + 1], float(step) / maxf(n, 1)))
				worst = maxf(worst, now.distance_to(last))
				last = now
		assert_float(worst).override_failure_message("%s: salto de cor %f em 2 px" % [bridge_id, worst]).is_less(0.01)


# ---- perfis e preferencia --------------------------------------------------------------------------


func test_the_default_follows_the_platform() -> void:
	var expected: int = VoidUniverse.Mode.BALANCED if MenuSettings.is_mobile() else VoidUniverse.Mode.HIGH
	assert_int(VoidUniverse.default_mode()).is_equal(expected)


func test_the_choice_round_trips_through_its_own_file() -> void:
	VoidUniverse.mode = VoidUniverse.Mode.ECONOMY
	assert_int(VoidUniverse.save_settings(TMP)).is_equal(OK)
	VoidUniverse.mode = VoidUniverse.Mode.HIGH
	VoidUniverse.load_settings(TMP)
	assert_int(VoidUniverse.mode).is_equal(VoidUniverse.Mode.ECONOMY)


func test_a_missing_or_bad_file_gives_the_platform_default() -> void:
	VoidUniverse.load_settings("user://does_not_exist.cfg")
	assert_int(VoidUniverse.mode).is_equal(VoidUniverse.default_mode())
	for bad: Variant in [99, -1, "alto", 1.5, null]:
		assert_int(VoidUniverse.sanitize(bad)).override_failure_message("valor %s" % str(bad)).is_equal(VoidUniverse.default_mode())


func test_the_player_profiles_are_exactly_three_and_the_extras_are_debug_only() -> void:
	assert_array(VoidUniverse.NAMES).contains_exactly(["Econômico", "Equilibrado", "Alto"])
	assert_int(VoidUniverse.sanitize(VoidUniverse.Mode.HIGH)).is_equal(VoidUniverse.Mode.HIGH)
	# LEGACY/OFF (comparacao no aparelho) so valem em build de depuracao; em release caem no padrao
	var legacy := VoidUniverse.sanitize(VoidUniverse.Mode.LEGACY)
	assert_int(legacy).is_equal(VoidUniverse.Mode.LEGACY if OS.is_debug_build() else VoidUniverse.default_mode())


func test_set_mode_persists_unless_told_not_to() -> void:
	DirAccess.remove_absolute(VoidUniverse.PATH)
	VoidUniverse.set_mode(VoidUniverse.Mode.ECONOMY, get_tree(), false)
	assert_int(VoidUniverse.mode).is_equal(VoidUniverse.Mode.ECONOMY)
	assert_bool(FileAccess.file_exists(VoidUniverse.PATH)).is_false()
	VoidUniverse.set_mode(VoidUniverse.Mode.BALANCED, get_tree())
	assert_bool(FileAccess.file_exists(VoidUniverse.PATH)).is_true()
	VoidUniverse.mode = VoidUniverse.Mode.HIGH
	VoidUniverse.load_settings()
	assert_int(VoidUniverse.mode).is_equal(VoidUniverse.Mode.BALANCED)
	DirAccess.remove_absolute(VoidUniverse.PATH)


# ---- instancia unica e regra "um fundo so" --------------------------------------------------------


func test_the_universe_is_one_node_under_the_root_behind_the_world() -> void:
	var a := await _universe_ready()
	var b := VoidUniverse.ensure(get_tree())
	assert_object(b).is_same(a)
	assert_object(a.get_parent()).is_same(get_tree().root)
	assert_int(a.layer).is_equal(-90)
	var rects := a.find_children("*", "ColorRect", true, false)
	assert_int(rects.size()).is_equal(1)
	assert_int((rects[0] as ColorRect).mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)  # nunca bloqueia a mira


func test_all_four_textures_stay_loaded_in_every_profile() -> void:
	var universe := await _universe_ready()
	for mode_value in [VoidUniverse.Mode.ECONOMY, VoidUniverse.Mode.BALANCED, VoidUniverse.Mode.HIGH]:
		VoidUniverse.set_mode(mode_value, get_tree(), false)
		for uniform in ["distant", "mist", "stars", "dust"]:
			assert_object(universe._mat.get_shader_parameter(uniform)).override_failure_message("%s no perfil %d" % [uniform, mode_value]).is_not_null()
		assert_int(universe._mat.get_shader_parameter("quality")).is_equal(mode_value)


func test_a_region_gets_the_universe_and_no_old_sky_underneath() -> void:
	var level := _region_level()
	var controller := _attach(level)
	await get_tree().process_frame
	controller._process(0.016)
	assert_object(controller).is_not_null()
	assert_object(controller._sky_layer).is_null()  # nada de dois fundos
	assert_object(VoidUniverse.instance(get_tree())).is_not_null()
	for child in level.find_children("*", "CanvasLayer", true, false):
		assert_int((child as CanvasLayer).layer).override_failure_message("camada atras do mundo: %s" % child.name).is_greater_equal(0)


func test_the_lobby_keeps_its_old_sky_and_creates_no_universe() -> void:
	var level := _region_level("res://levels/lobby.tscn")
	var controller := _attach(level)
	await get_tree().process_frame
	assert_object(controller._sky_layer).is_not_null()
	assert_object(VoidUniverse.instance(get_tree())).is_null()


func test_legacy_mode_hands_the_old_sky_back_and_leaving_it_frees_it() -> void:
	var level := _region_level()
	var controller := _attach(level)
	await get_tree().process_frame
	VoidUniverse.set_mode(VoidUniverse.Mode.LEGACY, get_tree(), false)
	controller._process(0.016)
	assert_object(controller._sky_layer).is_not_null()
	VoidUniverse.set_mode(VoidUniverse.Mode.HIGH, get_tree(), false)
	controller._process(0.016)
	assert_object(controller._sky_layer).is_null()


func test_the_fog_veil_recedes_over_the_universe_but_not_over_the_old_sky() -> void:
	var universe_level := _region_level()
	var controller := _attach(universe_level)
	await get_tree().process_frame
	controller._process(0.016)
	var over_universe := controller.fog_alpha_factor()
	VoidUniverse.set_mode(VoidUniverse.Mode.LEGACY, get_tree(), false)
	var over_old_sky := controller.fog_alpha_factor()
	assert_float(over_universe).is_less(over_old_sky)
	assert_float(over_universe / over_old_sky).is_equal_approx(controller.universe_fog_scale, 0.001)


# ---- visibilidade por cena e continuidade ---------------------------------------------------------


func test_it_shows_only_in_world_regions_and_holds_still_during_loading() -> void:
	var universe := await _universe_ready()
	var cam := auto_free(Camera2D.new()) as Camera2D
	add_child(cam)
	cam.make_current()
	var scene := Node.new()
	add_child(scene)
	scene.scene_file_path = REGION_04
	universe._scene = scene
	universe._on_scene_changed()
	universe.step(0.016)
	assert_bool(universe.visible).is_true()
	assert_str(universe.region_id).is_equal("04_travessia")
	# tela de carregamento: nada muda (sem piscar, sem reiniciar)
	var loading := Node.new()
	add_child(loading)
	loading.scene_file_path = VoidUniverse.LOADING_SCENE
	universe._scene = loading
	universe._on_scene_changed()
	assert_bool(universe.visible).is_true()
	assert_str(universe.region_id).is_equal("04_travessia")
	# lobby / menu / dungeon: some
	var lobby := Node.new()
	add_child(lobby)
	lobby.scene_file_path = "res://levels/lobby.tscn"
	universe._scene = lobby
	universe._on_scene_changed()
	assert_bool(universe.visible).is_false()
	for n in [scene, loading, lobby]:
		n.queue_free()


func test_travel_holds_without_a_camera_and_resumes_without_a_jump() -> void:
	var universe := await _universe_ready()
	var scene := Node.new()
	add_child(scene)
	scene.scene_file_path = REGION_04
	universe._scene = scene
	universe._on_scene_changed()
	var cam_a := auto_free(Camera2D.new()) as Camera2D
	add_child(cam_a)
	cam_a.global_position = Vector2(1500.0, 900.0)
	cam_a.make_current()
	universe.step(0.016)
	assert_vector(universe.travel).is_equal(Vector2(1500.0, 900.0))
	# a troca de cena: a camera some por alguns quadros (carregamento) e `travel` fica onde estava
	cam_a.queue_free()
	await get_tree().process_frame
	for i in 5:
		universe.step(0.016)
	assert_vector(universe.travel).is_equal(Vector2(1500.0, 900.0))
	# a camera da regiao nova nasce no mesmo ponto GLOBAL (as regioes dividem coordenadas): sem passo
	var cam_b := auto_free(Camera2D.new()) as Camera2D
	add_child(cam_b)
	cam_b.global_position = Vector2(1500.0, 900.0)
	cam_b.make_current()
	universe.step(0.016)
	assert_float(universe.last_travel_step).is_less(0.001)
	scene.queue_free()


func test_the_frame_without_a_scene_during_a_swap_does_not_hide_or_reset_it() -> void:
	# o motor fica sem cena por um quadro ao trocar: isso nao e "sair do mundo" (era a piscada de 3 quadros nas costuras)
	var universe := await _universe_ready()
	var region := Node.new()
	add_child(region)
	region.scene_file_path = REGION_04
	universe._scene = region
	universe._on_scene_changed()
	var cam := Camera2D.new()
	add_child(cam)
	cam.global_position = Vector2(300.0, 300.0)
	cam.make_current()
	universe.step(0.016)
	assert_bool(universe.visible).is_true()
	cam.free()
	universe._scene = null
	universe._on_scene_changed()
	universe.step(0.016)
	assert_bool(universe.visible).is_true()
	assert_bool(universe.active).is_true()
	assert_str(universe.region_id).is_equal("04_travessia")
	region.queue_free()


func test_the_camera_jump_at_a_seam_is_absorbed_so_the_sky_does_not_hop() -> void:
	# a regiao nova poe o jogador 2 tiles (64 px) a frente na mesma ponte: o centro da camera salta, o fundo nao
	var universe := await _universe_ready()
	var region_a := Node.new()
	add_child(region_a)
	region_a.scene_file_path = "res://levels/world/region_01_despertar.tscn"
	universe._scene = region_a
	universe._on_scene_changed()
	var cam_a := Camera2D.new()
	add_child(cam_a)
	cam_a.global_position = Vector2(1000.0, 500.0)
	cam_a.make_current()
	universe.step(0.016)
	assert_vector(universe.travel).is_equal(Vector2(1000.0, 500.0))
	cam_a.free()
	# carregamento: sem camera, nada muda
	var loading := Node.new()
	add_child(loading)
	loading.scene_file_path = VoidUniverse.LOADING_SCENE
	universe._scene = loading
	universe._on_scene_changed()
	universe.step(0.016)
	# regiao 02: camera nova 64 px a frente
	var region_b := Node.new()
	add_child(region_b)
	region_b.scene_file_path = "res://levels/world/region_02_primeiro_contato.tscn"
	universe._scene = region_b
	universe._on_scene_changed()
	var cam_b := auto_free(Camera2D.new()) as Camera2D
	add_child(cam_b)
	cam_b.global_position = Vector2(1064.0, 500.0)
	cam_b.make_current()
	universe.step(0.016)
	assert_vector(universe.travel).is_equal(Vector2(1000.0, 500.0))  # o fundo ficou onde estava
	assert_float(universe.last_swap_cam_delta).is_equal_approx(64.0, 0.001)
	assert_float(universe.last_swap_sky_delta).is_less(0.001)
	assert_int(universe.swap_count).is_equal(1)
	assert_bool(universe.travel_jump).is_false()
	cam_b.global_position = Vector2(1074.0, 500.0)  # andar 10 px depois da costura: o fundo anda 10 px de camera
	await get_tree().process_frame  # a Camera2D so atualiza o centro no quadro seguinte
	universe.step(0.016)
	assert_vector(universe.travel).is_equal(Vector2(1010.0, 500.0))
	# a cor segue o mapa real: a regiao nova ja e a 02
	assert_str(universe.region_id).is_equal("02_primeiro_contato")
	for n in [region_a, region_b, loading]:
		n.queue_free()


func test_the_colour_glides_and_the_first_entry_starts_on_the_region_colour() -> void:
	var universe := await _universe_ready()
	var cam := auto_free(Camera2D.new()) as Camera2D
	add_child(cam)
	cam.global_position = Vector2(-4000.0, -4000.0)
	cam.make_current()
	var scene := Node.new()
	add_child(scene)
	scene.scene_file_path = "res://levels/world/region_01_despertar.tscn"
	universe._scene = scene
	universe._on_scene_changed()
	universe.step(0.016)
	assert_float(universe.tint.distance_to(VoidUniverse.tint_of("01_despertar"))).is_less(0.0001)  # sem deslizar de longe
	scene.scene_file_path = REGION_04
	universe._on_scene_changed()
	var worst := 0.0
	var last := universe.tint
	for i in 600:
		universe.step(1.0 / 60.0)
		worst = maxf(worst, universe.tint.distance_to(last))
		last = universe.tint
	assert_float(worst).override_failure_message("passo de cor por quadro: %f" % worst).is_less(0.01)
	assert_float(last.distance_to(VoidUniverse.tint_of("04_travessia"))).is_less(0.01)
	scene.queue_free()


# ---- recursos ---------------------------------------------------------------------------------------


func test_the_shader_compiles_and_exposes_the_package_contract() -> void:
	var shader := VoidUniverse.SHADER
	assert_int(shader.get_mode()).is_equal(Shader.MODE_CANVAS_ITEM)
	var names: Array[String] = []
	for u: Dictionary in shader.get_shader_uniform_list():
		names.append(u["name"])
	for needed in ["distant", "mist", "stars", "dust", "rect_size", "travel", "tint", "quality", "twinkle_phase", "scale_px"]:
		assert_array(names).override_failure_message("uniform ausente: %s" % needed).contains([needed])


func test_the_textures_are_the_package_ones_and_fit_the_memory_budget() -> void:
	var total := 0
	for texture: Texture2D in [VoidUniverse.TEX_DISTANT, VoidUniverse.TEX_MIST, VoidUniverse.TEX_STARS, VoidUniverse.TEX_DUST]:
		assert_object(texture).is_not_null()
		total += texture.get_width() * texture.get_height() * 4  # teto: RGBA8 sem mipmaps
	assert_int(total).is_less_equal(12 * 1024 * 1024)  # meta do pacote; o uso real e medido no aparelho
