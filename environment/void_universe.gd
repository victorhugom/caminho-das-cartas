class_name VoidUniverse
extends CanvasLayer
## Universo do Vazio V0.4 (RC10): o abismo infinito sob as ilhas do mundo externo. Pacote OMDC_Universo_V04.
##
## UMA instancia, filha da raiz (nao da cena): sobrevive a todas as trocas de regiao e as telas de carregamento, entao o
## parallax, a cor e a cintilacao nunca reiniciam. As regioes do Mundo do Vazio compartilham coordenadas globais (layouts com
## `origin` global), mas a regiao nova poe o jogador 2 tiles a frente na MESMA ponte (RegionBridge.ARRIVAL_BACK): o centro da
## camera salta ~64 px na costura. O universo absorve esse salto (`_shift`): o parallax continua exatamente de onde estava.
## Sem camera (carregamento) o ultimo valor fica; a cor so muda por suavizacao exponencial.
##
## Quem desenha o que: `Mode.LEGACY` devolve o ceu antigo ao EnvironmentController; qualquer outra cena (lobby, dungeons, menus)
## nao mostra o universo. Nada aqui altera navegacao, colisao ou gameplay.
##
## Camadas (um retangulo opaco; leituras de textura por pixel): distante 0,04 (todos os perfis) · nevoa 0,10 (todos) ·
## estrelas proximas 0,18 (Equilibrado+) · poeira 0,32 + cintilacao (Alto). As quatro texturas ficam carregadas nos tres perfis.
## Metas (validacao, NAO aprovadas por esta classe): ate 1,5 ms de GPU e 12 MB de textura; 30 FPS minimos no Galaxy Tab S9 FE.

enum Mode { ECONOMY, BALANCED, HIGH, LEGACY, OFF }

## perfis do jogador (Configuracoes > Video); LEGACY/OFF so existem em build de depuracao, para comparar no mesmo APK
const NAMES: Array[String] = ["Econômico", "Equilibrado", "Alto"]
const DEBUG_NAMES: Array[String] = ["Céu anterior (depuração)", "Desligado (depuração)"]
const PATH := "user://universe.cfg"
const NODE_NAME := "VoidUniverse"
const SKY_LAYER := -90
const PIXEL_SCALE := 2.0
const TILE := 32.0
const BRIDGE_REACH := 96.0  # px: distancia lateral maxima do eixo da ponte para contar como "sobre a ponte"
const TINT_RATE := 1.2  # suavizacao exponencial da cor (1/s), a do prototipo
const TWINKLE_RATE := 1.4
const WARP_PX := 24.0  # passo da camera acima do qual, logo apos uma costura, e teleporte (andar/dash < 12 px por quadro)
const WARP_WINDOW := 90  # quadros apos a troca de regiao
const JUMP_PX := 48.0  # passo de `travel` num quadro acima do qual a sonda `travel_jump` acusa salto (uma passada tem < 12 px)
const TINT_JUMP := 0.02  # idem para a cor
const LOADING_SCENE := "res://gui/loadingScreen.tscn"
const SHADER := preload("res://environment/shaders/void_universe.gdshader")
const TEX_DISTANT := preload("res://assets/environment/void_sky/far.png")
const TEX_MIST := preload("res://assets/environment/void_sky/mist.png")
const TEX_STARS := preload("res://assets/environment/void_sky/near.png")
const TEX_DUST := preload("res://assets/environment/void_sky/dust.png")

## multiplicador RGB da nevoa por regiao (pontos iniciais do pacote; ajustaveis em jogo)
const TINTS := {
	"01_despertar": Vector3(0.10, 0.24, 0.56),
	"02_primeiro_contato": Vector3(0.14, 0.21, 0.54),
	"03_descoberta": Vector3(0.23, 0.15, 0.51),
	"04_travessia": Vector3(0.30, 0.13, 0.47),
	"05_corrupcao": Vector3(0.38, 0.10, 0.33),
	"06_encontro": Vector3(0.40, 0.08, 0.19),
	"s_santuario": Vector3(0.08, 0.32, 0.38),
	"d_desafio": Vector3(0.28, 0.12, 0.43),
	"x_segredo": Vector3(0.32, 0.22, 0.11),
}

static var mode: int = Mode.BALANCED
static var _loaded := false
static var _pending: VoidUniverse
static var _bridge_points: Dictionary = {}

## sondas (testes, cenarios e relatorios)
var tint := Vector3(0.10, 0.24, 0.56)
var travel := Vector2.ZERO
var region_id := ""
var active := false
var last_travel_step := 0.0
var max_travel_step := 0.0
var travel_jump := false  # neste quadro `travel` saltou mais que JUMP_PX
var tint_jump := false  # neste quadro a cor saltou mais que TINT_JUMP
var swap_count := 0  # trocas de regiao absorvidas (costuras)
var last_swap_cam_delta := 0.0  # salto REAL do centro da camera na ultima costura (px)
var last_swap_sky_delta := 0.0  # o que o fundo andou nesse mesmo quadro (deve ser ~0)
var elapsed := 0.0

var _mat := ShaderMaterial.new()
var _rect: ColorRect
var _scene: Node
var _snap := true
var _has_camera := false
var _center := Vector2.ZERO  # centro REAL da camera no ultimo quadro
var _shift := Vector2.ZERO  # soma dos saltos de camera absorvidos nas costuras: travel = centro + _shift
var _warp_frames := 0  # regiao -> regiao: quadros restantes em que um salto grande da camera e absorvido
var _swap_counted := false
var _tint_hold := Vector2.ZERO  # centro real da camera no instante da troca de regiao


# ---- preferencia do jogador -----------------------------------------------------------------------


static func default_mode() -> int:
	return Mode.BALANCED if MenuSettings.is_mobile() else Mode.HIGH


## Valor aceitavel de `raw`: inteiro dentro dos perfis (LEGACY/OFF so em build de depuracao); senao o padrao da plataforma.
static func sanitize(raw: Variant) -> int:
	if not (raw is int):
		return default_mode()
	var value := int(raw)
	var top: int = Mode.OFF if OS.is_debug_build() else Mode.HIGH
	return value if value >= Mode.ECONOMY and value <= top else default_mode()


static func load_settings(path := PATH) -> void:
	_loaded = true
	var cfg := ConfigFile.new()
	var raw: Variant = default_mode()
	if cfg.load(path) == OK:
		raw = cfg.get_value("video", "universe", raw)
	mode = sanitize(raw)


static func save_settings(path := PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "universe", mode)
	return cfg.save(path)


static func current_mode() -> int:
	if not _loaded:
		load_settings()
	return mode


## Troca o perfil, grava a preferencia (a menos que `persist` seja falso) e aplica na instancia viva.
static func set_mode(value: int, tree: SceneTree, persist := true) -> void:
	_loaded = true
	mode = sanitize(value)
	if persist:
		save_settings()
	var live := instance(tree)
	if live != null:
		live.apply_mode()


static func mode_name(value: int) -> String:
	if value >= 0 and value < NAMES.size():
		return NAMES[value]
	return DEBUG_NAMES[clampi(value - NAMES.size(), 0, DEBUG_NAMES.size() - 1)]


# ---- instancia unica -------------------------------------------------------------------------------


static func instance(tree: SceneTree) -> VoidUniverse:
	var live := tree.root.get_node_or_null(NODE_NAME) as VoidUniverse
	if live != null:
		return live
	return _pending if is_instance_valid(_pending) else null


## Garante a instancia (idempotente). Entra na raiz no fim do quadro: pode ser chamada de dentro de `_ready` de uma cena.
static func ensure(tree: SceneTree) -> VoidUniverse:
	var live := instance(tree)
	if live != null:
		return live
	current_mode()
	_pending = VoidUniverse.new()
	_pending.name = NODE_NAME
	tree.root.add_child.call_deferred(_pending)
	return _pending


# ---- regra de cor -----------------------------------------------------------------------------------


static func tint_of(region: String) -> Vector3:
	return TINTS.get(region, TINTS["01_despertar"])


## Alvo da cor na posicao `pos` (px de mundo) quando o jogador esta na regiao `region`: o tint da regiao e, sobre uma ponte,
## a mistura entre os tints das duas regioes que ela liga, proporcional ao percurso (cabeceira de `a` -> cabeceira de `b`).
static func target_tint(region: String, pos: Vector2) -> Vector3:
	for bridge_id: String in WorldMap.bridges_of(region):
		var progress := bridge_progress(bridge_id, pos)
		if progress >= 0.0:
			var info: Dictionary = WorldMap.BRIDGES[bridge_id]
			return tint_of(info["a"]).lerp(tint_of(info["b"]), smoothstep(0.0, 1.0, progress))
	return tint_of(region)


## Progresso 0..1 de `pos` ao longo do eixo da ponte (geometria global do WorldMap), ou -1 se `pos` esta fora do corredor.
static func bridge_progress(bridge_id: String, pos: Vector2) -> float:
	var points := _points_of(bridge_id)
	if points.size() < 2:
		return -1.0
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	if total <= 0.0:
		return -1.0
	var best := INF
	var best_arc := 0.0
	var run := 0.0
	for i in points.size() - 1:
		var closest := Geometry2D.get_closest_point_to_segment(pos, points[i], points[i + 1])
		var dist := pos.distance_to(closest)
		if dist < best:
			best = dist
			best_arc = run + points[i].distance_to(closest)
		run += points[i].distance_to(points[i + 1])
	return best_arc / total if best <= BRIDGE_REACH else -1.0


static func _points_of(bridge_id: String) -> PackedVector2Array:
	if _bridge_points.has(bridge_id):
		return _bridge_points[bridge_id]
	var points := PackedVector2Array()
	var geometry := WorldMap.bridge_geometry(bridge_id)
	if not geometry.is_empty():
		for tile: Vector2i in geometry["path"]:
			points.append((Vector2(tile) + Vector2(0.5, 0.5)) * TILE)
	_bridge_points[bridge_id] = points
	return points


# ---- no ---------------------------------------------------------------------------------------------


func _ready() -> void:
	layer = SKY_LAYER
	_rect = ColorRect.new()
	_rect.name = "Sky"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # nunca bloqueia mira/cliques
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat.shader = SHADER
	_mat.set_shader_parameter("distant", TEX_DISTANT)
	_mat.set_shader_parameter("mist", TEX_MIST)
	_mat.set_shader_parameter("stars", TEX_STARS)
	_mat.set_shader_parameter("dust", TEX_DUST)
	_mat.set_shader_parameter("scale_px", PIXEL_SCALE)
	_rect.material = _mat
	add_child(_rect)
	visible = false
	apply_mode()


func apply_mode() -> void:
	var value := current_mode()
	_mat.set_shader_parameter("quality", -1 if value == Mode.OFF else clampi(value, 0, 2))
	_refresh_visibility()


## Visivel so numa regiao do mundo, com uma camera real (sem ela `travel` seria zero: um quadro de posicao errada) e fora do
## modo LEGACY (o ceu antigo volta ao EnvironmentController).
func _refresh_visibility() -> void:
	var want := active and _has_camera and current_mode() != Mode.LEGACY
	if visible != want:
		visible = want


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _scene:
		_scene = scene
		_on_scene_changed()
	elif _scene != null and _scene.scene_file_path == WorldMap.OPEN_WORLD_SCENE:
		region_id = _stage_region()  # open world: the "region" follows the island the player is on
	step(delta)


## Um quadro do fundo. Separado de `_process` para os testes guiarem cena e camera sem o laco real.
func step(delta: float) -> void:
	if not active:
		return
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		var center := cam.get_screen_center_position()
		# Janela da costura: a regiao nova cria a camera num ponto provisorio e a leva ao jogador (chegada 2 tiles a frente) em
		# quadros seguintes. Todo salto acima de WARP_PX nessa janela e do mapa, nao do jogador: o fundo o ignora.
		var warp := Vector2.ZERO
		if _warp_frames > 0 and _has_camera:
			_warp_frames -= 1
			var raw := center - _center
			if raw.length() > WARP_PX:
				warp = raw
				_shift -= raw
				if not _swap_counted:
					_swap_counted = true
					swap_count += 1
					last_swap_cam_delta = 0.0
					last_swap_sky_delta = 0.0
				last_swap_cam_delta += raw.length()
		var next := center + _shift
		if _has_camera:
			last_travel_step = next.distance_to(travel)
			max_travel_step = maxf(max_travel_step, last_travel_step)
			travel_jump = last_travel_step > JUMP_PX
			if warp != Vector2.ZERO:
				last_swap_sky_delta = maxf(last_swap_sky_delta, last_travel_step)
		_center = center
		travel = next
		_has_camera = true
	_refresh_visibility()
	if not visible:
		return
	elapsed += delta
	# a cor segue a posicao REAL (o mapa), nao o parallax; na costura, ate a camera real chegar, segura o ponto pre-costura
	# (a camera provisoria da regiao nova cai fora da ponte e daria a cor da ilha de uma vez)
	var holding := _warp_frames > 0 and not _swap_counted
	var target := target_tint(region_id, _tint_hold if holding else _center)
	var before := tint
	tint = target if _snap else tint.lerp(target, 1.0 - exp(-delta * TINT_RATE))
	tint_jump = tint.distance_to(before) > TINT_JUMP and not _snap
	_snap = false
	_mat.set_shader_parameter("travel", travel)
	_mat.set_shader_parameter("tint", tint)
	_mat.set_shader_parameter("rect_size", get_viewport().get_visible_rect().size)
	if current_mode() == Mode.HIGH:
		_mat.set_shader_parameter("twinkle_phase", fposmod(elapsed * TWINKLE_RATE, TAU))


## The island the player is on inside the open-world stage ("" until the stage has one).
func _stage_region() -> String:
	return str(_scene.get("current")) if _scene != null and _scene.get("current") != null else ""


## Regiao do Mundo do Vazio: mostra e segue a regiao. Tela de carregamento e quadro sem cena (troca em curso): mantem tudo como
## esta (sem piscar nem reiniciar).
## Qualquer outra cena (lobby, dungeon, menu): esconde, sem custo de desenho.
func _on_scene_changed() -> void:
	if _scene == null:
		return  # troca de cena em curso (o motor fica sem cena por um quadro): estado de transicao, nada muda
	var path := _scene.scene_file_path
	if path == LOADING_SCENE:
		return
	var was_active := active
	region_id = _stage_region() if path == WorldMap.OPEN_WORLD_SCENE else WorldMap.region_of_scene(path)
	active = region_id != ""
	if active and was_active and _has_camera:  # costura: a camera nova ainda vai teleportar
		_warp_frames = WARP_WINDOW
		_swap_counted = false
		_tint_hold = _center
	if active and not was_active:
		_snap = true  # voltando ao mundo por outro caminho (lobby/morte): comeca na cor da regiao, sem deslizar de longe
	if not active:
		_has_camera = false
	_refresh_visibility()
