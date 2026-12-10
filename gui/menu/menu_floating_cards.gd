class_name MenuFloatingCards
extends Control
## Cartas flutuantes do menu (camada 6): orbitas organicas (Lissajous), rotacao discreta, rastro luminoso curto e
## reacao a
## selecao de botoes. SO decoracao: `mouse_filter = IGNORE` em tudo, nunca captura input. Sem alocacao por quadro alem
## do
## PackedVector2Array do rastro (anel fixo de TRAIL_POINTS). Reducao de movimento: cartas paradas, sem rastro.

const CARD_TEXTURE := preload("res://gui/menu/assets/card.svg")
const COUNT := 4
const TRAIL_POINTS := 12
const TRAIL_EVERY := 0.045
const MAX_PULL_SPEED := 150.0  # px/s: teto da velocidade com que a carta e atraida/devolvida (movimento organico)

var center := Vector2(300, 420)  # centro das orbitas, em px do espaco do proprio no
var radius := Vector2(225, 205)
var intensity := 1.0  # 0..1 (a transicao de novo jogo pode aumentar o brilho)
var _cards: Array[TextureRect] = []
var _trails: Array[Line2D] = []
var _hist: Array[PackedVector2Array] = []
var _phase: Array[float] = []
var _speed: Array[float] = []
var _bias: Array[Vector2] = []  # deslocamento atual (suavizado) em direcao ao botao selecionado
var _pull: Array[Vector2] = []  # alvo do deslocamento; decai sozinho
var _flash: Array[float] = []
var _clock := 0.0
var _trail_clock := 0.0
var _next_card := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in COUNT:
		var trail := Line2D.new()
		trail.width = 5.0
		trail.width_curve = _taper()
		trail.gradient = _fade()
		trail.antialiased = true
		add_child(trail)
		_trails.append(trail)
		var card := TextureRect.new()
		card.texture = CARD_TEXTURE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.pivot_offset = CARD_TEXTURE.get_size() / 2.0
		card.scale = Vector2.ONE * 0.68
		add_child(card)
		_cards.append(card)
		_phase.append(float(i) * TAU / COUNT + 0.4)
		_speed.append(0.21 + 0.035 * float(i % 3))
		_bias.append(Vector2.ZERO)
		_pull.append(Vector2.ZERO)
		_flash.append(0.0)
		var h := PackedVector2Array()
		h.resize(TRAIL_POINTS)
		_hist.append(h)
	_place(0.0)


## Uma selecao de botao: a proxima carta e atraida em direcao ao botao e brilha por um instante.
func react_to(target_local: Vector2) -> void:
	if not MenuSettings.motion_on():
		return
	var i := _next_card
	_next_card = (_next_card + 1) % COUNT
	var pos := _card_position(i)
	_pull[i] = (target_local - pos) * 0.3
	_flash[i] = 1.0


func set_intensity(value: float) -> void:
	intensity = value


func _process(delta: float) -> void:
	if not visible:
		return
	var motion := MenuSettings.motion_on()
	if motion:
		_clock += delta
		_trail_clock += delta
	var decay := exp(-delta * 1.1)
	var follow := 1.0 - exp(-delta * 4.0)  # o deslocamento ALCANCA o alvo suavemente (sem salto ao selecionar)
	for i in COUNT:
		_pull[i] *= decay
		_bias[i] += ((_pull[i] - _bias[i]) * follow).limit_length(MAX_PULL_SPEED * delta)
		_flash[i] = maxf(_flash[i] - delta * 1.6, 0.0)
	_place(delta)
	for line in _trails:
		line.visible = motion
	if motion and _trail_clock >= TRAIL_EVERY:
		_trail_clock = 0.0
		for i in COUNT:
			var h := _hist[i]
			for k in range(TRAIL_POINTS - 1, 0, -1):
				h[k] = h[k - 1]
			h[0] = _card_position(i)
			_hist[i] = h
			_trails[i].points = h


func _card_position(i: int) -> Vector2:
	var p := _phase[i] + _clock * _speed[i]
	var wobble := Vector2(sin(_clock * 0.37 + float(i)) * 14.0, cos(_clock * 0.29 + float(i) * 2.0) * 10.0)
	return center + Vector2(cos(p) * radius.x, sin(p) * radius.y) + wobble + _bias[i]


func _place(_delta: float) -> void:
	for i in COUNT:
		var p := _phase[i] + _clock * _speed[i]
		var card := _cards[i]
		card.position = _card_position(i) - CARD_TEXTURE.get_size() / 2.0
		card.rotation = sin(p) * 0.23
		var lit := 0.82 + 0.18 * _flash[i]
		card.modulate = Color(lit, lit, lit, (0.82 + 0.18 * _flash[i]) * intensity)
		_trails[i].modulate.a = intensity  # (com `gradient` definido o default_color e ignorado)


static func _taper() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c


static func _fade() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.65, 0.9, 1.0, 0.45), Color(0.4, 0.7, 1.0, 0.0)])
	return g
