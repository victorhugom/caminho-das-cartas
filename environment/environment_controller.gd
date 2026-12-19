class_name EnvironmentController
extends Node
## Composicao atmosferica 2D de uma cena (Sprint 08). Cinco pecas, cada uma na sua propria camada, NENHUMA dentro da
## renderizacao do personagem, dos inimigos, dos props ou da HUD:
##   ceu cosmico   CanvasLayer -20 (atras do mundo; so aparece onde o mapa nao pinta)
##   luz local     PointLight2D filha do jogador (mascara radial aprovada; energia baixa)
##   particulas    CPUParticles2D no mundo (poucas, 1-2 px, baixa opacidade)
##   corrupcao     CorruptionDecor (sprites sem colisao)
##   nevoa         CanvasLayer 0 acima do mundo e abaixo da HUD: shader unshaded, sem ler a tela
## Anti-cintilacao: a nevoa nao amostra a tela nem o sprite de ninguem; ruido e mascara vivem no ESPACO DO MUNDO; os
## uniformes (camera, jogador) sao escritos em `frame_pre_draw`, ou seja, depois de toda a logica do quadro e antes
## do desenho, entao nunca ha defasagem de um quadro; a opacidade so muda por interpolacao exponencial (sem saltos).
## Os numeros vem de um `EnvironmentProfile`; trocar de perfil interpola tudo (`transition_seconds`).

signal profile_changed(profile: EnvironmentProfile)

const FOG_SHADER := preload("res://environment/shaders/fog_veil.gdshader")
const SKY_SHADER := preload("res://environment/shaders/cosmic_sky.gdshader")
const NOISE := preload("res://assets/environment/fog/noise.png")
const STARS := preload("res://assets/environment/fog/stars.png")
const LIGHT_TEXTURE := preload("res://assets/environment/atmosphere/luz_radial_128.png")
const PARTICLE_TEXTURE := preload("res://assets/environment/atmosphere/particulas_8px.png")
## no combate (inimigos perto) a nevoa recua para esta fracao da forca: leitura primeiro
const COMBAT_FOG_FACTOR := 0.5
const COMBAT_RANGE := 260.0

@export var transition_seconds := 2.0
## O veu de nevoa foi calibrado para o ceu antigo (escuro): sobre o universo V04 ele cobriria a nebulosa. Nas regioes ele
## recua para esta fracao da forca (so o veu; luz, particulas e decoracao nao mudam). 1.0 = como antes.
@export_range(0.0, 1.0) var universe_fog_scale := 0.35

## chaves do playtest/depuracao (nao mudam regras): liga/desliga e escala de intensidade
var fog_on := true
var light_on := true
var decor_on := true
var particles_on := true
var light_intensity := 1.0
var combat_relief := true

var profile: EnvironmentProfile
var live := EnvironmentProfile.new()  # valor atual (interpolado) que o desenho le

var _from := EnvironmentProfile.new()
var _t := 1.0
var _level: Node2D
var _sky_layer: CanvasLayer
var _sky_mat: ShaderMaterial
var _fog_layer: CanvasLayer
var _fog_mat: ShaderMaterial
var _fog_rect: ColorRect
var _light: PointLight2D
var _particles: CPUParticles2D
var _decor: CorruptionDecor
var _player: Node2D
var _fog_relief := 1.0
var _applied_region := ""
var _applied_corruption := -1.0
var _ambient_original := Color.WHITE
var _modulate: CanvasModulate
var _decor_seed := 1
## Regiao do Mundo do Vazio: o fundo e o universo V04 (instancia unica na raiz, VoidUniverse), nao este ceu por cena.
var _universe_scene := false
## Open world: the controller belongs to a WorldStage (not in WorldMap's scene table). `universe_override` = it still is a
## void-universe scene; `driven` = the profile is not chosen by scene/time but blended every frame by `drive()` from the position.
var universe_override := false
var driven := false


## Liga a atmosfera na cena se ela estiver na tabela `EnvironmentRegistry`. Devolve null para qualquer outra cena.
static func attach(level: Node2D) -> EnvironmentController:
	if OS.get_environment("OMDC_NO_ENVIRONMENT") == "1":
		return null
	var profile_name := EnvironmentRegistry.profile_id_for(level.scene_file_path)
	if profile_name == "":
		return null
	var controller := EnvironmentController.new()
	controller.name = "EnvironmentController"
	level.add_child(controller)
	controller.set_profile(EnvironmentRegistry.load_profile(profile_name), true)
	return controller


func _ready() -> void:
	_level = get_parent() as Node2D
	_decor_seed = absi(hash(_level.scene_file_path)) % 9973 + 1
	_modulate = _level.get_node_or_null("CanvasModulate") as CanvasModulate
	if _modulate != null:
		_ambient_original = _modulate.color
	_universe_scene = universe_override or WorldMap.region_of_scene(_level.scene_file_path) != ""
	_build_layers()
	if _universe_scene:
		VoidUniverse.ensure(get_tree())
	_decor = CorruptionDecor.new()
	_decor.name = "CorruptionDecor"
	_level.add_child.call_deferred(_decor)
	RenderingServer.frame_pre_draw.connect(_push_uniforms)
	if profile != null:
		_apply_discrete()


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_push_uniforms):
		RenderingServer.frame_pre_draw.disconnect(_push_uniforms)


## Troca o perfil. `instant` = sem transicao (entrada de cena).
func set_profile(target: EnvironmentProfile, instant := false) -> void:
	if target == null:
		return
	if instant or profile == null:
		_from = target.duplicate() as EnvironmentProfile
		live = target.duplicate() as EnvironmentProfile
		_t = 1.0
	else:
		EnvironmentProfile.blend_into(_from, live, live, 0.0)  # congela o valor atual como origem
		_t = 0.0
	profile = target
	profile_changed.emit(profile)
	if is_inside_tree():
		_apply_discrete()


## Driven mode: `live` = blend(a, b, t) now. No timed transition (the position IS the transition). Discrete fields (atlas, decor)
## are not reapplied: each island keeps its own art.
func drive(a: EnvironmentProfile, b: EnvironmentProfile, t: float) -> void:
	if a == null or b == null:
		return
	driven = true
	_t = 1.0
	EnvironmentProfile.blend_into(live, a, b, clampf(t, 0.0, 1.0))
	if profile == null:
		profile = b if t >= 0.5 else a


func _process(delta: float) -> void:
	if profile == null:
		return
	if not driven and _t < 1.0:
		_t = minf(_t + delta / maxf(transition_seconds, 0.01), 1.0)
		var eased := _t * _t * (3.0 - 2.0 * _t)
		EnvironmentProfile.blend_into(live, _from, profile, eased)
		if _t >= 1.0:
			EnvironmentProfile.blend_into(live, profile, profile, 1.0)
	_bind_player()
	_update_relief(delta)
	_apply_continuous()
	if live.corruption_region != _applied_region or absf(live.corruption - _applied_corruption) > 0.04:
		_rebuild_decor()


## Ceu antigo (por cena). So existe fora do mundo externo (lobby) ou no modo de depuracao "Ceu anterior": nunca por baixo do
## universo novo.
func _build_sky() -> void:
	_sky_layer = CanvasLayer.new()
	_sky_layer.name = "SkyLayer"
	_sky_layer.layer = -20
	add_child(_sky_layer)
	var sky_rect := _full_rect()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter("noise_tex", NOISE)
	_sky_mat.set_shader_parameter("star_tex", STARS)
	sky_rect.material = _sky_mat
	_sky_layer.add_child(sky_rect)


## Ceu antigo so quando o universo nao o substitui. Liberado (nao apenas escondido) assim que sai de uso.
func _sync_sky(wanted: bool) -> void:
	if wanted and _sky_layer == null:
		_build_sky()
	elif not wanted and _sky_layer != null:
		_sky_layer.queue_free()
		_sky_layer = null
		_sky_mat = null


func _build_layers() -> void:
	if not _universe_scene:
		_build_sky()
	_fog_layer = CanvasLayer.new()
	_fog_layer.name = "FogLayer"
	_fog_layer.layer = 0
	add_child(_fog_layer)
	_fog_rect = _full_rect()
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = FOG_SHADER
	_fog_mat.set_shader_parameter("noise_tex", NOISE)
	_fog_rect.material = _fog_mat
	_fog_layer.add_child(_fog_rect)
	_light = PointLight2D.new()
	_light.name = "AmbientLight"
	_light.texture = LIGHT_TEXTURE
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	_light.shadow_enabled = false
	_light.z_index = 0
	_particles = _make_particles()
	_level.add_child.call_deferred(_particles)


func _full_rect() -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # nunca bloqueia mira/cliques
	return rect


func _make_particles() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = "AtmosphereParticles"
	p.texture = PARTICLE_TEXTURE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material := CanvasItemMaterial.new()
	material.particles_animation = true
	material.particles_anim_h_frames = 4  # 4 sprites 8x8: cada particula sorteia um
	material.particles_anim_v_frames = 1
	material.particles_anim_loop = false
	p.material = material
	p.anim_offset_max = 1.0
	p.local_coords = false
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(300.0, 180.0)
	p.direction = Vector2(0.4, -1.0)
	p.spread = 70.0
	p.gravity = Vector2.ZERO
	p.z_index = 20  # sobre atores, sob a nevoa e a HUD; tao pequenas e transparentes que nao cobrem sinais de combate
	return p


func _bind_player() -> void:
	if not is_instance_valid(_player):
		var candidate: Object = Globals.player
		_player = candidate as Node2D if is_instance_valid(candidate) else null
		if _player == null:
			_player = _level.get_node_or_null("Player") as Node2D
	if _player != null and _light.get_parent() != _player:
		if _light.get_parent() != null:
			_light.get_parent().remove_child(_light)
		_player.add_child(_light)  # a luz anda COM o jogador: sem defasagem nem custo por quadro


func _update_relief(delta: float) -> void:
	var target := 1.0
	if combat_relief and is_instance_valid(_player):
		var range_sq := COMBAT_RANGE * COMBAT_RANGE
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if (enemy as Node2D).global_position.distance_squared_to(_player.global_position) < range_sq:
				target = COMBAT_FOG_FACTOR
				break
	_fog_relief = lerpf(_fog_relief, target, 1.0 - exp(-2.5 * delta))  # suave: nunca muda a opacidade de uma vez


func _apply_continuous() -> void:
	var p := live
	var outdoor := p.outdoor
	if _universe_scene:
		_sync_sky(outdoor and VoidUniverse.current_mode() == VoidUniverse.Mode.LEGACY)
	if _sky_layer != null:
		_sky_layer.visible = outdoor
	if outdoor and _sky_layer != null:
		_sky_mat.set_shader_parameter("space_color", p.sky_space)
		_sky_mat.set_shader_parameter("nebula_color", p.sky_nebula)
		_sky_mat.set_shader_parameter("nebula_high", p.sky_nebula_high)
	var fog_visible := outdoor and p.fog_enabled and fog_on
	_fog_rect.visible = fog_visible
	if fog_visible:
		_fog_mat.set_shader_parameter("strength", p.fog_strength * _fog_relief * _fog_scale())
		_fog_mat.set_shader_parameter("density", p.fog_density)
		_fog_mat.set_shader_parameter("fog_dark", p.fog_dark)
		_fog_mat.set_shader_parameter("fog_light", p.fog_light)
		_fog_mat.set_shader_parameter("clear_radius", p.fog_clear_radius)
		_fog_mat.set_shader_parameter("outer_radius", p.fog_outer_radius)
	_light.visible = light_on
	_light.color = p.light_color
	_light.energy = p.light_energy * light_intensity
	_light.texture_scale = p.light_scale
	_particles.emitting = particles_on and p.particle_count > 0
	_particles.amount = maxi(p.particle_count, 1)
	_particles.color = p.particle_color
	_particles.initial_velocity_min = p.particle_speed_min
	_particles.initial_velocity_max = p.particle_speed_max
	if _particles.is_inside_tree() and get_viewport().get_camera_2d() != null:
		_particles.global_position = get_viewport().get_camera_2d().get_screen_center_position()
	if _modulate != null and p.override_ambient:
		_modulate.color = p.ambient_color


## Campos que NAO se interpolam (regiao de sprites, flags) e a decoracao.
func _apply_discrete() -> void:
	var skin := _level.get_node_or_null("VoidChromatic") as VoidChromatic
	if skin != null and profile != null:
		skin.set_atlas_dir(profile.atlas_dir)
	if _decor != null and _decor.is_inside_tree():
		_rebuild_decor()


func _rebuild_decor() -> void:
	if _decor == null or not _decor.is_inside_tree():
		return
	_applied_region = live.corruption_region
	_applied_corruption = live.corruption
	if not decor_on:
		_decor.clear()
		return
	_decor.build(_level, live, _decor_seed)


## Ganchos de cenarios/playtest (nao mudam regra): perfil por nome, nevoa, luz.
## `which`: nome do perfil ou indice em EnvironmentRegistry.SEQUENCE (o driver de cenarios converte "01_x" em numero).
func debug_profile(which: Variant, instant := true) -> void:
	var profile_name: String = str(which)
	if which is int or which is float:
		profile_name = EnvironmentRegistry.SEQUENCE[clampi(int(which), 0, EnvironmentRegistry.SEQUENCE.size() - 1)]
	set_profile(EnvironmentRegistry.load_profile(profile_name), instant)


func debug_switches(fog: bool, light: float, decor: bool, particles: bool) -> void:
	fog_on = fog
	light_intensity = light
	particles_on = particles
	set_decor_enabled(decor)


func set_decor_enabled(on: bool) -> void:
	decor_on = on
	_rebuild_decor()


## sondas (testes e relatorios)
var decor_near: int:
	get:
		return _decor.count_within(_player.global_position, 320.0) if _decor != null and _player != null else 0
var decor_count: int:
	get:
		return _decor.count if _decor != null else 0


func fog_alpha_factor() -> float:
	return live.fog_strength * _fog_relief * _fog_scale() if (live.outdoor and live.fog_enabled and fog_on) else 0.0


## Fracao do veu em uso: `universe_fog_scale` sobre o universo V04; 1.0 no ceu antigo (lobby, modo "Ceu anterior").
func _fog_scale() -> float:
	if _universe_scene and VoidUniverse.current_mode() != VoidUniverse.Mode.LEGACY:
		return universe_fog_scale
	return 1.0


## Gravado no quadro (frame_pre_draw): a camera e o jogador deste quadro, sem defasagem.
func _push_uniforms() -> void:
	if not is_inside_tree() or _fog_mat == null:
		return
	var vp := get_viewport()
	var inv := vp.get_canvas_transform().affine_inverse()
	var size := vp.get_visible_rect().size
	if _sky_layer != null and _sky_layer.visible:
		_sky_mat.set_shader_parameter("rect_size", size)
		_sky_mat.set_shader_parameter("camera_offset", inv.origin)
	if _fog_rect.visible:
		_fog_mat.set_shader_parameter("rect_size", size)
		_fog_mat.set_shader_parameter("world_origin", inv.origin)
		_fog_mat.set_shader_parameter("world_step_x", inv.x)
		_fog_mat.set_shader_parameter("world_step_y", inv.y)
		if is_instance_valid(_player):
			_fog_mat.set_shader_parameter("player_world", _player.global_position)
