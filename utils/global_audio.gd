extends Node2D
## Diretor de audio (autoload `GlobalAudio`, Sprint 11): buses, vozes dos SFX orientados a dados
## (`SoundEvent`), pausa, volumes
## do jogador e as duas camadas continuas (musica e ambiente, `MusicDirector`).
##
## O gameplay so conhece IDs:   GlobalAudio.cue(&"combat.hit_enemy", global_position)
## Quais arquivos/bus/volume/pitch/limites tocam = `audio/events/<id>.tres` (docs/audio.md). A API
## antiga (`play()`/`stop()`)
## continua: `play()` inicia a musica e o ambiente do Vazio (lobby), `stop()` os encerra.

signal cue_played(id: StringName)

## Hierarquia (filho -> pai). Master > {Music, Ambience, SFX}; SFX > {Combat, Player, UI, Legacy}.
## Combat = inimigos/impactos/boss, Player = o Maguinho e a mao de cartas, UI = interface, SFX = progressao/mundo.
## Legacy = sons antigos das cenas (silenciado: ver LEGACY_SILENCED_SCENES). So
## Master/Music/Ambience/SFX sao do jogador.
const BUS_LAYOUT := {
	&"Music": &"Master",
	&"Ambience": &"Master",
	&"SFX": &"Master",
	&"Combat": &"SFX",
	&"Player": &"SFX",
	&"UI": &"SFX",
	&"Legacy": &"SFX",
}
const USER_BUSES: Array[StringName] = [&"Master", &"Music", &"Ambience", &"SFX"]
const DEFAULT_USER_VOLUME := {&"Master": 1.0, &"Music": 0.8, &"Ambience": 0.8, &"SFX": 1.0}
## Cenas cujos AudioStreamPlayer(2D) (tocados por trilhas de animacao com os sons antigos) foram
## SUBSTITUIDOS por eventos.
const LEGACY_SILENCED_SCENES: Array[String] = [
	"res://player/player.tscn",
	"res://player/sausage_monster.tscn",
	"res://enemies/enemyEye.tscn",
	"res://enemies/enemyTriEye.tscn",
	"res://enemies/enemyXama.tscn",
	"res://enemies/VoidBoss.tscn",
	"res://enemies/voidTentacles.tscn",
]
const SETTINGS_PATH := "user://audio_settings.cfg"
const MAX_VOICES := 28
const LOG_SIZE := 240
## Ao pausar (inventario/menu): continuidade da musica, mais baixa; o ambiente recua mais. A UI nao muda.
const PAUSE_DUCK_DB := {&"Music": -6.0, &"Ambience": -12.0}

var legacy_scene_audio := false  # true = reativa os sons antigos das cenas (comparacao em playtest)
var music: MusicDirector
var ambience: MusicDirector
var play_log: Array[Dictionary] = []
var plays: Dictionary = {}  # id -> quantas vezes tocou (so o que realmente saiu)
var refused: Dictionary = {}  # id -> recusas (cooldown/prioridade)
var override_events: Dictionary = {}  # id -> SoundEvent editado em memoria (playtest de audio); nunca grava

var _rng := RandomNumberGenerator.new()
var _voices: Array[Dictionary] = []  # {node, id, priority, started}
var _last_start: Dictionary = {}  # id -> segundos (Time) do ultimo disparo
var _last_variant: Dictionary = {}  # id -> indice da ultima variante
var _free_flat: Array[AudioStreamPlayer] = []
var _free_2d: Array[AudioStreamPlayer2D] = []
var _duck: Dictionary = {}  # bus -> dB de reducao atual (pausa + ducks pontuais)
var _duck_tweens: Dictionary = {}
var _was_paused := false
var _pulse_token: Dictionary = {}
var _muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if AudioPlaytest.enabled():
		add_child(AudioPlaytest.new())  # debug-only: playtest.ps1 -Fresh -Audio
	for legacy_child in ["AudioStreamPlayer2D_AMIBENT", "AudioStreamPlayer2D_MUSIC"]:
		var old := get_node_or_null(legacy_child)
		if old != null:  # a musica/ambiente antigos (floresta) deram lugar aos masters do Vazio (MusicDirector)
			old.queue_free()
	_setup_buses()
	load_settings()
	music = MusicDirector.new()
	music.name = "Music"
	music.bus = &"Music"
	add_child(music)
	ambience = MusicDirector.new()
	ambience.name = "Ambience"
	ambience.bus = &"Ambience"
	add_child(ambience)
	get_tree().node_added.connect(_on_node_added)


func _process(_delta: float) -> void:
	var paused := get_tree().paused
	if paused != _was_paused:
		_was_paused = paused
		for bus: StringName in PAUSE_DUCK_DB:
			duck(bus, PAUSE_DUCK_DB[bus] if paused else 0.0, 0.18, &"pause")


# ---- API do jogo ---------------------------------------------------------------------------------------------------


## Musica + ambiente do Vazio (lobby/mundo). Idempotente: chamar de novo (outra regiao) NAO reinicia a faixa.
func play() -> void:
	music.play_theme(&"void_echoes", 1.5)
	ambience.play_theme(&"void_ambience", 2.5)


## Silencia musica e ambiente (a tela inicial toca o tema do menu em seguida).
func stop(fade := 0.6) -> void:
	music.stop(fade)
	ambience.stop(fade)


## Tema do menu inicial (MUS_002); o jogo (`play()`) cruza para o Vazio sem reiniciar nada.
func play_menu() -> void:
	ambience.stop(0.6)
	music.play_theme(&"main_theme", 1.0)


## Toca o evento `id`. `at`: Node2D / Vector2 (posicao do mundo, so para eventos espaciais) ou null.
## opts: volume_db (somado), pitch (multiplicador), variant (indice fixo, para comparar takes). true = saiu som.
func cue(id: StringName, at: Variant = null, opts: Dictionary = {}) -> bool:
	var event := get_event(id)
	if event == null:
		push_warning("GlobalAudio: evento desconhecido '%s'" % id)
		return false
	return _play_event(event, at, opts)


## Like `cue`, for an event whose FILES may not have been delivered yet: a missing event is silent (no warning, no
## placeholder sound) and the call starts working the moment `audio/events/<id>.tres` exists. false = nothing played.
func cue_if_defined(id: StringName, at: Variant = null, opts: Dictionary = {}) -> bool:
	if get_event(id) == null:
		return false
	return cue(id, at, opts)


func get_event(id: StringName) -> SoundEvent:
	return (override_events.get(id) as SoundEvent) if override_events.has(id) else SoundCatalog.get_event(id)


func active_voices(id: StringName = &"") -> int:
	_purge()
	if id == &"":
		return _voices.size()
	var n := 0
	for voice in _voices:
		n += 1 if voice["id"] == id else 0
	return n


## Pede um estado de musica por `seconds` (ex.: alerta de 6 s); novo pedido da mesma fonte renova o prazo.
func music_pulse(source: StringName, wanted: StringName, seconds: float) -> void:
	var token := Time.get_ticks_msec()
	_pulse_token[source] = token
	music.request(source, wanted)
	await get_tree().create_timer(seconds, true, false, true).timeout
	if _pulse_token.get(source) == token:
		music.release(source)


## Toca `id` so na primeira vez da run (chave persistida em RunState.world); false = ja tinha tocado nesta run.
func cue_once(key: String, id: StringName, at: Variant = null) -> bool:
	var run := Globals.current_run()
	if run != null and not run.world.claim("audio:" + key):
		return false
	return cue(id, at)


## Reduz um bus por `db` (negativo) durante `seconds` de transicao; db = 0 devolve. `who` separa ducks independentes
## (a pausa e um duck narrativo nao se atropelam: vale o mais forte).
func duck(bus: StringName, db: float, seconds: float, who: StringName = &"misc") -> void:
	var key := "%s/%s" % [bus, who]
	if _duck_tweens.has(key) and (_duck_tweens[key] as Tween).is_valid():
		(_duck_tweens[key] as Tween).kill()
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_duck_tweens[key] = tween
	var from := float(_duck.get(key, 0.0))
	tween.tween_method(func(v: float) -> void: _set_duck(bus, key, v), from, db, maxf(seconds, 0.01))


## Volume do jogador (linear 0..1) de Master/Music/Ambience/SFX; persistido em user://audio_settings.cfg.
func set_user_volume(bus: StringName, linear: float, save := true) -> void:
	if not USER_BUSES.has(bus):
		return
	_user_volume[bus] = clampf(linear, 0.0, 1.0)
	_apply_bus(bus)
	if save:
		save_settings()


func get_user_volume(bus: StringName) -> float:
	return float(_user_volume.get(bus, 1.0))


## Passo de menu (+-0,1) em um dos buses do jogador; devolve o novo valor.
func step_user_volume(bus: StringName, delta: float) -> float:
	set_user_volume(bus, snappedf(get_user_volume(bus) + delta, 0.1))
	return get_user_volume(bus)


func toggle_mute() -> bool:
	_muted = not _muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), _muted)
	return _muted


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for bus in USER_BUSES:
		cfg.set_value("volume", String(bus), get_user_volume(bus))
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var ok := cfg.load(SETTINGS_PATH) == OK
	for bus in USER_BUSES:
		_user_volume[bus] = clampf(
			float(cfg.get_value("volume", String(bus), DEFAULT_USER_VOLUME[bus])) if ok else DEFAULT_USER_VOLUME[bus],
			0.0,
			1.0
		)
		_apply_bus(bus)


# ---- buses ---------------------------------------------------------------------------------------------------------

var _user_volume: Dictionary = {}


func _setup_buses() -> void:
	for bus: StringName in BUS_LAYOUT:
		var idx := AudioServer.get_bus_index(bus)
		if idx < 0:
			AudioServer.add_bus()
			idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
		AudioServer.set_bus_send(idx, BUS_LAYOUT[bus])
	var master := AudioServer.get_bus_index(&"Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		# rede de seguranca contra clipping na soma de muitas vozes (teto -1 dB); o material nao e comprimido
		var limiter: AudioEffect = (
			ClassDB.instantiate("AudioEffectHardLimiter")
			if ClassDB.class_exists("AudioEffectHardLimiter")
			else AudioEffectLimiter.new()
		)
		if limiter.get("ceiling_db") != null:
			limiter.set("ceiling_db", -1.0)
		AudioServer.add_bus_effect(master, limiter)
	var legacy := AudioServer.get_bus_index(&"Legacy")
	AudioServer.set_bus_mute(legacy, not legacy_scene_audio)


func set_legacy_scene_audio(on: bool) -> void:
	legacy_scene_audio = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Legacy"), not on)


func _set_duck(bus: StringName, key: String, value: float) -> void:
	_duck[key] = value
	_apply_bus(bus)


func _apply_bus(bus: StringName) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	var db := linear_to_db(maxf(get_user_volume(bus), 0.0001)) if get_user_volume(bus) > 0.0 else -80.0
	var strongest := 0.0
	for key: String in _duck:
		if key.begins_with(String(bus) + "/"):
			strongest = minf(strongest, float(_duck[key]))
	AudioServer.set_bus_volume_db(idx, db + strongest)


func _on_node_added(node: Node) -> void:
	if not (node is AudioStreamPlayer or node is AudioStreamPlayer2D) or node.get_parent() == self:
		return
	var player_bus: StringName = node.get("bus")
	if player_bus != &"Master":
		return
	var owner_scene := node.owner.scene_file_path if node.owner != null else ""
	if LEGACY_SILENCED_SCENES.has(owner_scene):
		node.set("bus", &"Legacy")  # som antigo substituido por evento
	else:
		node.set("bus", &"SFX")  # som antigo que fica (portas, chaves, voz da Lilia): sob o volume de efeitos


# ---- vozes ---------------------------------------------------------------------------------------------------------


func _play_event(event: SoundEvent, at: Variant, opts: Dictionary) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if event.cooldown > 0.0 and now - float(_last_start.get(event.id, -1000.0)) < event.cooldown:
		refused[event.id] = int(refused.get(event.id, 0)) + 1
		return false
	_purge()
	# limite por evento: a voz mais antiga cede (rajadas nunca empilham sem fim)
	var mine: Array[Dictionary] = []
	for voice in _voices:
		if voice["id"] == event.id:
			mine.append(voice)
	if mine.size() >= event.max_voices:
		_stop_voice(mine[0])
	# limite global: cede a de menor prioridade, se for menor ou igual a deste evento
	if _voices.size() >= MAX_VOICES:
		var lowest: Dictionary = _voices[0]
		for voice in _voices:
			if int(voice["priority"]) < int(lowest["priority"]):
				lowest = voice
		if int(lowest["priority"]) > event.priority:
			refused[event.id] = int(refused.get(event.id, 0)) + 1
			return false
		_stop_voice(lowest)
	var index: int = (
		int(opts["variant"]) if opts.has("variant") else event.pick(_rng, int(_last_variant.get(event.id, -1)))
	)
	index = clampi(index, 0, event.variants.size() - 1)
	var node: Node = _make_voice(event, at)
	node.set("stream", event.variants[index])
	node.set("volume_db", event.volume_db + event.variant_gain(index) + float(opts.get("volume_db", 0.0)))
	node.set("pitch_scale", event.pitch(_rng) * float(opts.get("pitch", 1.0)))
	node.set("bus", event.bus)
	node.process_mode = Node.PROCESS_MODE_ALWAYS if event.plays_when_paused else Node.PROCESS_MODE_PAUSABLE
	node.call("play")
	_voices.append({"node": node, "id": event.id, "priority": event.priority, "started": now})
	_last_start[event.id] = now
	_last_variant[event.id] = index
	plays[event.id] = int(plays.get(event.id, 0)) + 1
	play_log.append(
		{"t": snappedf(now, 0.001), "id": event.id, "variant": index, "bus": event.bus, "voices": _voices.size()}
	)
	if play_log.size() > LOG_SIZE:
		play_log.pop_front()
	cue_played.emit(event.id)
	return true


func _make_voice(event: SoundEvent, at: Variant) -> Node:
	var position_known := at is Node2D or at is Vector2
	if event.spatial and position_known:
		var p2: AudioStreamPlayer2D = _free_2d.pop_back() if not _free_2d.is_empty() else null
		if p2 == null:
			p2 = AudioStreamPlayer2D.new()
			add_child(p2)
			p2.finished.connect(_on_voice_finished.bind(p2))
		p2.max_distance = event.max_distance
		p2.attenuation = 1.4
		p2.global_position = (at as Node2D).global_position if at is Node2D else at as Vector2
		return p2
	var p: AudioStreamPlayer = _free_flat.pop_back() if not _free_flat.is_empty() else null
	if p == null:
		p = AudioStreamPlayer.new()
		add_child(p)
		p.finished.connect(_on_voice_finished.bind(p))
	return p


func _on_voice_finished(node: Node) -> void:
	for i in range(_voices.size() - 1, -1, -1):
		if _voices[i]["node"] == node:
			_voices.remove_at(i)
	_recycle(node)


func _recycle(node: Node) -> void:
	if node is AudioStreamPlayer2D and not _free_2d.has(node):
		_free_2d.append(node)
	elif node is AudioStreamPlayer and not _free_flat.has(node):
		_free_flat.append(node)


func _stop_voice(voice: Dictionary) -> void:
	var node: Node = voice["node"]
	_voices.erase(voice)
	node.call("stop")
	_recycle(node)


func _purge() -> void:
	for i in range(_voices.size() - 1, -1, -1):
		var node: Node = _voices[i]["node"]
		if not is_instance_valid(node) or not bool(node.call("is_playing")) and not get_tree().paused:
			if is_instance_valid(node):
				_recycle(node)
			_voices.remove_at(i)
