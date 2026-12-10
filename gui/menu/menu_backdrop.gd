class_name MenuBackdrop
extends Control
## Camadas de arte do menu (1-6): fundo, iluminacao, personagens, nevoa, estrelas e cartas flutuantes. So apresentacao:
## nao conhece botoes, saves nem cenas. Cada camada e um no independente com movimento proprio:
##   fundo 0,3x · iluminacao 0,5x · personagens 1x · nevoa 1,5x · estrelas 0,65x (parallax pelo mouse, interpolado;
## unidade
##   = px do desenho de 1280x720). A amplitude e pequena porque o fundo atras dos personagens foi reconstruido: sobre-
## escala
##   de 2% esconde as bordas e `MAX_SHIFT` limita o deslocamento. Reducao de movimento: arte aprovada achatada, sem
## parallax.
## A arte cobre a janela (`cover`) com alinhamento vertical ajustavel, para 16:9, 16:10, 4:3 e ultrawide sem barras.

const ART_SIZE := Vector2(1280, 720)
const OVERSCAN := 0.025
const MAX_SHIFT := 14.0  # px de tela (limite duro: nunca revela mais que a sobre-escala)
const MOUSE_GAIN := 0.011  # = prototipo aprovado: (mouse - centro) * 0.011
const SHIFT := {"bg": 0.3, "light": 0.5, "chars": 1.0, "mist": 1.5, "stars": 0.65}
const ALIGN_Y := 0.3  # em telas mais largas que 16:9 corta mais embaixo (cabecas dos personagens ficam)
const ALIGN_X := 0.5

const BACKGROUND := preload("res://gui/menu/assets/background.png")
const CHARACTERS := preload("res://gui/menu/assets/characters.png")
const MIST := preload("res://gui/menu/assets/mist.png")
const LIGHT := preload("res://gui/menu/assets/light.png")
const APPROVED := preload("res://gui/menu/assets/splash_approved.png")
const MIST_SHADER := preload("res://gui/menu/shaders/menu_mist.gdshader")
const STARS_SHADER := preload("res://gui/menu/shaders/menu_stars.gdshader")

var bg: TextureRect
var light: TextureRect
var chars: TextureRect
var mist: TextureRect
var stars: ColorRect
var flat: TextureRect
var cards: MenuFloatingCards
var light_boost := 0.0  # 0..1: intensifica a luz magica (transicao de novo jogo)
var focus_zoom := 0.0  # 0..1: aproxima os personagens (transicao)
var parallax_input := Vector2.ZERO  # -1..1 (mouse ou direcional); em tela cheia sem mouse fica no centro
var _offset := Vector2.ZERO
var _clock := 0.0
var _mist_mat: ShaderMaterial
var _stars_mat: ShaderMaterial
var _art := Rect2()
var _flat_mode := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	bg = _layer("Background", BACKGROUND)
	light = _layer("Lighting", LIGHT)
	chars = _layer("Characters", CHARACTERS)
	mist = _layer("Mist", MIST)
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = MIST_SHADER
	mist.material = _mist_mat
	stars = ColorRect.new()
	stars.name = "Stars"
	stars.color = Color.WHITE
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars_mat = ShaderMaterial.new()
	_stars_mat.shader = STARS_SHADER
	stars.material = _stars_mat
	add_child(stars)
	cards = MenuFloatingCards.new()
	cards.name = "FloatingCards"
	add_child(cards)
	flat = _layer("ApprovedFlat", APPROVED)
	flat.visible = false
	resized.connect(_layout)


func _ready() -> void:
	_layout()


func _layer(layer_name: String, texture: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = layer_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


## Cobre a janela com a arte 1280x720 e guarda o retangulo base (sem deslocamento).
func _layout() -> void:
	var cover := maxf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	var art_size := ART_SIZE * cover * (1.0 + OVERSCAN * 2.0)
	var overflow := art_size - size
	_art = Rect2(Vector2(-overflow.x * ALIGN_X, -overflow.y * ALIGN_Y), art_size)
	for layer in [bg, light, chars, mist, flat]:
		(layer as Control).size = _art.size
	var margin := 80.0
	stars.size = size + Vector2(margin, margin) * 2.0
	_stars_mat.set_shader_parameter("rect_size", stars.size)
	_stars_mat.set_shader_parameter("cell", 64.0 * maxf(cover, 0.75))
	# as cartas orbitam o bloco do menu (esquerda), em coordenadas do proprio no
	cards.center = Vector2(size.x * 0.235, size.y * 0.585)
	cards.radius = Vector2(size.x * 0.176, size.y * 0.285)
	_apply_positions()


func set_flat(on: bool) -> void:
	_flat_mode = on
	flat.visible = on
	for layer in [bg, light, chars, mist, stars]:
		(layer as CanvasItem).visible = not on
	_apply_positions()


func set_light_boost(value: float) -> void:
	light_boost = value


func set_focus_zoom(value: float) -> void:
	focus_zoom = value
	_apply_positions()


func _process(delta: float) -> void:
	var motion := MenuSettings.motion_on()
	if motion == _flat_mode:
		set_flat(not motion)
	var target := Vector2.ZERO
	if motion:
		_clock += delta
		target = parallax_input * size.x * 0.5 * MOUSE_GAIN * (size.x / ART_SIZE.x)
	_offset = _offset.lerp(target, minf(delta * 3.0, 1.0))
	_mist_mat.set_shader_parameter("clock", _clock)
	_stars_mat.set_shader_parameter("clock", _clock)
	var pulse := 0.65 + 0.15 * sin(_clock * 0.3) + light_boost * 0.3
	light.modulate.a = clampf(pulse, 0.0, 1.0)
	light.modulate.r = 1.0 + light_boost * 0.12
	_apply_positions()


func _apply_positions() -> void:
	var motion := not _flat_mode
	flat.position = _art.position
	for entry: Array in [["bg", bg], ["light", light], ["chars", chars], ["mist", mist]]:
		var layer := entry[1] as Control
		var shift := _clamped(_offset * float(SHIFT[entry[0]])) if motion else Vector2.ZERO
		layer.position = _art.position + shift
		layer.scale = Vector2.ONE
	# aproximacao narrativa: so os personagens crescem a partir do centro deles (limitada, sem revelar bordas)
	var zoom := 1.0 + focus_zoom * 0.06
	chars.pivot_offset = chars.size * Vector2(0.62, 0.5)
	chars.scale = Vector2.ONE * zoom
	stars.position = Vector2(-80, -80) + _clamped(_offset * float(SHIFT["stars"]))


## Limita o deslocamento ao que a sobre-escala permite em cada eixo/sentido: a camada NUNCA deixa uma borda a mostra.
func _clamped(v: Vector2) -> Vector2:
	var limited := v.limit_length(MAX_SHIFT)
	var room_pos := -_art.position  # quanto pode andar para a direita/baixo
	var room_neg := -(_art.end - size)  # (negativo) quanto pode andar para a esquerda/cima
	return Vector2(
		clampf(limited.x, minf(room_neg.x, 0.0), maxf(room_pos.x, 0.0)),
		clampf(limited.y, minf(room_neg.y, 0.0), maxf(room_pos.y, 0.0))
	)


## Posicao do centro dos personagens (para dirigir a atencao na transicao), em coordenadas deste no.
func characters_focus() -> Vector2:
	return _art.position + _art.size * Vector2(0.62, 0.5)
