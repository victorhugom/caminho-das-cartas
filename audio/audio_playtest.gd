class_name AudioPlaytest
extends CanvasLayer
## Modo de playtest de audio (Sprint 11, so em debug): `.\tools\playtest.ps1 -Fresh -Audio`. Joga normalmente e compara
## takes/volumes/eventos em combate real: ultimas reproducoes, vozes ativas, estado da musica e teclas
## para tocar/ajustar um evento em memoria (override_events; nada e gravado: para gravar use tools/edit-sound.ps1).
##   [ ]  evento anterior/proximo     \  tocar o evento      - =  volume -/+ 1 dB     ; '  pitch -/+ 0,05
##   F8   liga/desliga o overlay      F9 imprime o ajuste no console (copie para o edit-sound)

var _ids: Array[StringName] = []
var _index := 0
var _label: Label
var _vol_offset := 0.0
var _pitch_offset := 0.0


static func enabled() -> bool:
	return (
		OS.is_debug_build()
		and (OS.get_environment("OMDC_AUDIO_TEST") == "1" or OS.get_cmdline_user_args().has("--audio-test"))
	)


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ids = SoundCatalog.ids()
	_label = Label.new()
	_label.position = Vector2(8, 120)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)


func _process(_delta: float) -> void:
	if not _label.visible or _ids.is_empty():
		return
	var lines: Array[String] = []
	lines.append(
		(
			"AUDIO  vozes %d/%d  musica %s/%s"
			% [
				GlobalAudio.active_voices(),
				GlobalAudio.MAX_VOICES,
				GlobalAudio.music.current_id(),
				GlobalAudio.music.state
			]
		)
	)
	lines.append("[ ] evento: %s   vol %+.0f dB  pitch %+.2f" % [_ids[_index], _vol_offset, _pitch_offset])
	var log: Array = GlobalAudio.play_log
	for i in range(maxi(0, log.size() - 8), log.size()):
		lines.append("  %s v%d" % [log[i]["id"], log[i]["variant"]])
	_label.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo or _ids.is_empty():
		return
	match (event as InputEventKey).keycode:
		KEY_BRACKETLEFT:
			_index = posmod(_index - 1, _ids.size())
			_vol_offset = 0.0
			_pitch_offset = 0.0
		KEY_BRACKETRIGHT:
			_index = posmod(_index + 1, _ids.size())
			_vol_offset = 0.0
			_pitch_offset = 0.0
		KEY_BACKSLASH:
			GlobalAudio.cue(_ids[_index])
		KEY_MINUS:
			_adjust(-1.0, 0.0)
		KEY_EQUAL:
			_adjust(1.0, 0.0)
		KEY_SEMICOLON:
			_adjust(0.0, -0.05)
		KEY_APOSTROPHE:
			_adjust(0.0, 0.05)
		KEY_F8:
			_label.visible = not _label.visible
		KEY_F9:
			print(
				(
					"[audio-test] %s volume_db %+.0f pitch %+.2f (edit-sound.ps1 -Id %s)"
					% [_ids[_index], _vol_offset, _pitch_offset, _ids[_index]]
				)
			)


func _adjust(db: float, pitch: float) -> void:
	_vol_offset += db
	_pitch_offset += pitch
	var base := SoundCatalog.get_event(_ids[_index])
	var tuned := base.duplicate() as SoundEvent
	tuned.volume_db = base.volume_db + _vol_offset
	tuned.pitch_min = clampf(base.pitch_min + _pitch_offset, 0.25, 4.0)
	tuned.pitch_max = clampf(base.pitch_max + _pitch_offset, 0.25, 4.0)
	GlobalAudio.override_events[_ids[_index]] = tuned
	GlobalAudio.cue(_ids[_index])
