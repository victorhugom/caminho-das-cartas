extends Node
## Audio Polish V0.3 (gate G-E): combate sintetico de ~14 s com a musica do Vazio tocando, em tempo real, com o banco
## pedido (OMDC_AUDIO_BANK). Mede vozes simultaneas, pedidos recusados e o PICO dos buses (AudioServer) por janela.
## Saida: AUDIO_STRESS lines + AUDIO_STRESS_RESULT. Nao e escuta: so numeros. Rodar por tools/diag/audio_stress_probe.ps1.
const DURATION := 14.0
var _t := 0.0
var _next := {}
var _max_voices := 0
var _peaks := {&"Master": -80.0, &"Combat": -80.0, &"Player": -80.0, &"Music": -80.0, &"SFX": -80.0}
var _spike_i := -1
var _spike_t := 0.0
var _meteor_t := -1.0


func _ready() -> void:
	GlobalAudio.play()
	for k in ["cast", "hit", "water", "spikes", "meteor", "death", "hurt"]:
		_next[k] = 1.0 + randf() * 0.2
	print("AUDIO_STRESS bank=%s" % GlobalAudio.get_node("AudioBank").bank)


func _process(delta: float) -> void:
	_t += delta
	_fire("cast", 0.25, func(): GlobalAudio.cue(&"combat.player_cast"))
	_fire("hit", 0.15, func(): GlobalAudio.cue(&"combat.hit_enemy", Vector2.ZERO))
	_fire("water", 0.45, func(): GlobalAudio.cue(&"card.water_hit", Vector2.ZERO))
	_fire("death", 0.9, func(): GlobalAudio.cue_if_defined(&"enemy.death", Vector2.ZERO))
	_fire("hurt", 1.7, func(): GlobalAudio.cue_if_defined(&"player.hurt"))
	_fire("spikes", 1.3, func(): _spike_i = 0; _spike_t = 0.0)
	_fire("meteor", 1.6, func(): _meteor_t = 0.0)
	if _spike_i >= 0:
		_spike_t += delta
		while _spike_i >= 0 and _spike_t >= 0.08 * _spike_i:
			var rise := float(_spike_i) / 4.0
			var last := _spike_i == 4
			GlobalAudio.cue(&"card.earth_hit", Vector2.ZERO, {"volume_db": 0.0, "pitch": 0.88} if last else {"volume_db": -11.0 + 5.0 * rise, "pitch": 0.95 + 0.12 * rise})
			_spike_i = -1 if last else _spike_i + 1
	if _meteor_t >= 0.0:
		_meteor_t += delta
		if _meteor_t >= 0.33 and not _next.has("fell"):
			_next["fell"] = true
			GlobalAudio.cue_if_defined(&"card.fire_fall", Vector2.ZERO)
		if _meteor_t >= 0.58:
			_next.erase("fell"); _meteor_t = -1.0
			GlobalAudio.cue(&"card.fire_hit", Vector2.ZERO)
	_max_voices = maxi(_max_voices, GlobalAudio.active_voices())
	for bus: StringName in _peaks:
		var idx := AudioServer.get_bus_index(bus)
		if idx >= 0:
			_peaks[bus] = maxf(_peaks[bus], maxf(AudioServer.get_bus_peak_volume_left_db(idx, 0), AudioServer.get_bus_peak_volume_right_db(idx, 0)))
	if _t >= DURATION:
		print("AUDIO_STRESS max_voices=%d refused=%s plays=%s" % [_max_voices, GlobalAudio.refused, GlobalAudio.plays])
		print("AUDIO_STRESS peaks_db=%s" % [_peaks])
		print("AUDIO_STRESS_RESULT DONE")
		get_tree().quit(0)


func _fire(key: String, every: float, action: Callable) -> void:
	if _t >= _next[key]:
		_next[key] = _t + every
		action.call()
