class_name MusicDirector
extends Node
## Toca UMA faixa continua por vez num bus (Music ou Ambience), com troca suave (crossfade) entre temas e um estado de
## intensidade EXPLORATION -> ALERT -> COMBAT -> BOSS -> RESOLUTION (Sprint 11).
##
## - Mesmo tema pedido de novo = nada acontece (a musica NUNCA reinicia ao trocar de regiao ou fechar o inventario).
## - O estado efetivo e o MAIOR entre as fontes que o pedem (`request`): encontro, chefe, alerta,
## narrativa. Descer exige
##   `HOLD_SECONDS` de calma (histerese), subir e imediato.
## - Hoje a intensidade e mixagem conservadora de UM master (MusicTheme.state_db). Com stems
## sincronizados (`layers`) o mesmo
##   estado passa a ligar/desligar camadas (AudioStreamSynchronized): ver MusicTheme.

signal state_changed(state: StringName)
signal theme_changed(id: StringName)

const STATES: Array[StringName] = [&"EXPLORATION", &"ALERT", &"COMBAT", &"BOSS", &"RESOLUTION"]
const HOLD_SECONDS := 4.0
const THEME_DIR := "res://audio/themes/"

var bus: StringName = &"Music"
var theme: MusicTheme
var state: StringName = &"EXPLORATION"
var transitions := 0  # quantas trocas de tema reais (sondas de teste)

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _front: AudioStreamPlayer
var _requests: Dictionary = {}  # fonte -> estado
var _hold := 0.0
var _gain_tween: Tween
var _state_db := 0.0  # dB do estado atual (aplicado ao player da frente)
var _fade_tween: Tween
var _themes: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # a musica continua com o jogo pausado (o bus recua; nunca reinicia)
	for name in ["A", "B"]:
		var p := AudioStreamPlayer.new()
		p.name = name
		p.bus = bus
		p.volume_db = -80.0
		add_child(p)
		if name == "A":
			_a = p
		else:
			_b = p
	_front = _a


func _process(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			_apply_state()


func get_theme_resource(id: StringName) -> MusicTheme:
	if not _themes.has(id):
		var path := THEME_DIR + String(id) + ".tres"
		_themes[id] = load(path) as MusicTheme if ResourceLoader.exists(path) else null
	return _themes[id] as MusicTheme


func current_id() -> StringName:
	return theme.id if theme != null else &""


func is_playing() -> bool:
	return _front != null and _front.playing and theme != null


## Comeca (ou cruza para) o tema `id`. Ja tocando = continua de onde esta. false = tema desconhecido.
func play_theme(id: StringName, fade := 1.5) -> bool:
	if theme != null and theme.id == id and is_playing():
		return true
	var next := get_theme_resource(id)
	if next == null or not next.problems().is_empty():
		push_warning("MusicDirector: tema invalido '%s'" % id)
		return false
	theme = next
	transitions += 1
	var old := _front
	_front = _b if _front == _a else _a
	_front.stream = _build_stream(next)
	_front.bus = next.bus
	_front.volume_db = -80.0 if next.fade_in else _target_db(next)
	_front.play()
	_fade(old, _front, _target_db(next), fade)
	theme_changed.emit(id)
	_apply_state(0.01)
	return true


func stop(fade := 0.6) -> void:
	if _front == null or not _front.playing:
		return
	theme = null
	_fade(_front, null, 0.0, fade)


## Uma fonte (encontro, chefe, alerta...) pede um estado minimo; `release` retira. O estado efetivo e o maior ativo.
func request(source: StringName, wanted: StringName) -> void:
	if STATES.has(wanted):
		_requests[source] = wanted
		_apply_state()


func release(source: StringName) -> void:
	if _requests.erase(source):
		_hold = HOLD_SECONDS  # sai da intensidade devagar (nunca de um corte)


func effective_state() -> StringName:
	var best := 0
	for source: StringName in _requests:
		best = maxi(best, STATES.find(_requests[source]))
	return STATES[best]


func _apply_state(seconds := 1.8) -> void:
	var wanted := effective_state()
	if STATES.find(wanted) < STATES.find(state) and _hold > 0.0:
		return  # ainda na histerese de descida
	if wanted != state:
		state = wanted
		state_changed.emit(state)
	if theme == null or _front == null:
		return
	_state_db = float(theme.state_db.get(String(state), 0.0))
	if theme.layers.size() > 1:
		_apply_layers(seconds)
		return
	if _gain_tween != null and _gain_tween.is_valid():
		_gain_tween.kill()
	_gain_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_gain_tween.tween_property(_front, "volume_db", _target_db(theme), seconds)


func _target_db(t: MusicTheme) -> float:
	return t.volume_db + (_state_db if t.layers.size() <= 1 else 0.0)


func _build_stream(t: MusicTheme) -> AudioStream:
	var base := t.layers[0].duplicate() as AudioStream
	_set_loop(base, t)
	if t.layers.size() <= 1:
		return base
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = t.layers.size()
	for i in t.layers.size():
		var layer := t.layers[i].duplicate() as AudioStream
		_set_loop(layer, t)
		sync.set_sync_stream(i, layer)
		sync.set_sync_stream_volume(i, -80.0)
	return sync


func _apply_layers(_seconds: float) -> void:
	var sync := _front.stream as AudioStreamSynchronized
	if sync == null:
		return
	for i in theme.layers.size():
		var per_state: Dictionary = theme.layer_state_db[i] if i < theme.layer_state_db.size() else {}
		sync.set_sync_stream_volume(i, float(per_state.get(String(state), -80.0)))


func _set_loop(stream: AudioStream, t: MusicTheme) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = t.loop
		(stream as AudioStreamOggVorbis).loop_offset = t.loop_offset
	elif stream is AudioStreamWAV and t.loop:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(stream as AudioStreamWAV).loop_begin = int(t.loop_offset * (stream as AudioStreamWAV).mix_rate)
		(stream as AudioStreamWAV).loop_end = -1


func _fade(old: AudioStreamPlayer, fresh: AudioStreamPlayer, to_db: float, seconds: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	if fresh != null:
		_fade_tween.tween_property(fresh, "volume_db", to_db, maxf(seconds, 0.01))
	if old != null and old != fresh and old.playing:
		_fade_tween.tween_property(old, "volume_db", -80.0, maxf(seconds, 0.01))
		_fade_tween.chain().tween_callback(old.stop)
