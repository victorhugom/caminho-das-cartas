class_name AudioBank
extends Node
## Audio Polish V0.3: banco A/B para o playtest. NAO e um autoload (vive como filho do GlobalAudio, que o cria): troca, em
## memoria, so o ARQUIVO e o ganho de 5 eventos existentes e liga 1 evento novo (queda do meteoro) pelo mecanismo ja
## existente `GlobalAudio.override_events`. Bus, cooldown, vozes e gatilhos dos eventos continuam os mesmos.
## Padrao: banco ATUAL (nenhum override). `OMDC_AUDIO_BANK=v03`, o argumento `-- --audio-bank=v03` ou a tecla FIM (End; builds de
## debug) ligam o V0.3; FIM de novo volta ao atual (rollback imediato). Nada e gravado em disco.
## Ganhos: igualados ao RMS medio dos takes atuais (tools/audio/measure_levels.py) para a comparacao ser justa; o ajuste
## fino e da escuta de Mateos (painel de audio `--audio-test` regrava em memoria).

const BANK_CURRENT := &"current"
const BANK_V03 := &"v03"
const DIR := "res://assets/audio/sfx/polish_v03/"

## evento -> arquivo V0.3, ganho (dB) e ajustes. "new" = evento que o banco atual nao tem.
const V03 := {
	&"combat.player_cast": {"file": "sfx_basic_cast_polish_01.wav", "volume_db": -6.4},
	&"combat.hit_enemy": {"file": "sfx_basic_hit_polish_01.wav", "volume_db": -11.0},
	## Uma ruptura por conjuracao: o gatilho continua sendo o cue de CADA espinho (earth_spikes.gd), mas o evento aceita 1 voz
	## e tem cooldown de 0,5 s (> 5 espinhos x 0,08 s): so o PRIMEIRO soa, com a cauda natural (1,08 s). O primeiro espinho
	## chega com volume_db -11 e pitch 0,95 (rampa de progressao desenhada para 5 cues): +11 dB aqui compensam.
	&"card.earth_hit": {"file": "sfx_earth_spikes_rupture_01.wav", "volume_db": 9.6, "cooldown": 0.5, "max_voices": 1},
	&"card.water_hit": {"file": "sfx_water_splash_hit_01.wav", "volume_db": -7.0},
	&"card.fire_hit": {"file": "sfx_meteor_impact_01.wav", "volume_db": -7.5},
	## Queda: copia ADAPTADA (0,25 s = FireMeteor.fall_time real; o original de 1,2 s fica intacto no mesmo diretorio).
	&"card.fire_fall":
	{"file": "sfx_meteor_fall_adapted_01.wav", "volume_db": -12.0, "new": true, "base": &"card.fire_hit", "max_voices": 2, "cooldown": 0.0}
}

var bank: StringName = BANK_CURRENT
var _owner_audio: Node
var _label: Label
var _compared := false  # o jogador ja alternou (ou pediu v03): so entao o indicador discreto aparece


static func requested() -> StringName:
	var chosen := OS.get_environment("OMDC_AUDIO_BANK").to_lower()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audio-bank="):
			chosen = arg.substr("--audio-bank=".length()).to_lower()
	return BANK_V03 if chosen == "v03" else BANK_CURRENT


## Liga ao GlobalAudio e aplica o banco pedido. Em builds de debug a tecla FIM (End) alterna; F8 ja e do overlay de audio e dos playtests.
static func install(audio: Node) -> AudioBank:
	var b := AudioBank.new()
	b.name = "AudioBank"
	b._owner_audio = audio
	audio.add_child(b)
	b._compared = requested() == BANK_V03
	b.select(requested())
	b.set_process_unhandled_key_input(OS.is_debug_build())
	return b


func select(which: StringName) -> void:
	for id: StringName in V03:
		_owner_audio.override_events.erase(id)
	bank = BANK_CURRENT
	if which == BANK_V03:
		for id: StringName in V03:
			var event := build(id)
			if event != null:
				_owner_audio.override_events[id] = event
		bank = BANK_V03
	print("[audio-bank] %s" % bank)
	_show_indicator()


## O SoundEvent V0.3 de `id` (copia do evento atual com outro arquivo/ganho) ou null se o recurso faltar.
static func build(id: StringName) -> SoundEvent:
	var spec: Dictionary = V03[id]
	var stream := load(DIR + String(spec["file"])) as AudioStream
	if stream == null:
		push_warning("AudioBank: %s ausente" % spec["file"])
		return null
	var base_id: StringName = spec.get("base", id)
	var base := SoundCatalog.get_event(base_id)
	if base == null:
		return null
	var event := base.duplicate() as SoundEvent
	event.id = id
	event.variants = [stream] as Array[AudioStream]
	event.variant_gain_db = PackedFloat32Array()
	event.volume_db = float(spec["volume_db"])
	if spec.has("cooldown"):
		event.cooldown = float(spec["cooldown"])
	if spec.has("max_voices"):
		event.max_voices = int(spec["max_voices"])
	if spec.get("new", false):
		event.note = "Audio Polish V0.3: queda do meteoro (copia adaptada de 0,25 s); so existe no banco v03."
		event.source = "POL_014"
	return event


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_END:
		_compared = true
		select(BANK_CURRENT if bank == BANK_V03 else BANK_V03)


## Indicador discreto (so com o A/B em uso, so em debug): canto inferior esquerdo, texto pequeno e translucido; destaca por
## 2,5 s ao alternar e fica quase apagado depois. Nao capta cliques e nao existe na build de release.
func _show_indicator() -> void:
	if not _compared or not OS.is_debug_build() or not is_inside_tree():
		return
	if _label == null:
		var layer := CanvasLayer.new()
		layer.layer = 120
		add_child(layer)
		_label = Label.new()
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.add_theme_font_size_override("font_size", 12)
		_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		_label.add_theme_constant_override("outline_size", 3)
		_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_label.position = Vector2(10, -26)
		layer.add_child(_label)
	_label.text = "AUDIO: %s   [End]" % ("V0.3" if bank == BANK_V03 else "ATUAL")
	_label.modulate = Color(1, 1, 1, 0.95)
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(_label, "modulate:a", 0.35, 0.8)
