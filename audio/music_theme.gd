class_name MusicTheme
extends Resource
## Uma faixa continua (musica de um mundo ou ambiente), orientada a dados (Sprint 11). Hoje cada tema
## tem UMA camada: o master
## aprovado. `layers` ja aceita camadas sincronizadas futuras (base, pulso, combate, climax): quando
## existirem stems alinhados,
## basta preencher `layers` e `layer_state_db` no .tres; o MusicDirector monta um
## AudioStreamSynchronized e mistura por estado.

@export var id: StringName = &""
@export_multiline var note := ""
@export var bus: StringName = &"Music"
## Camada 0 = base (o master). Camadas extras = stems sincronizados (mesma duracao, BPM e pontos de laco).
@export var layers: Array[AudioStream] = []
## true = repete a partir de `loop_offset` (s) ate o fim do arquivo (emenda ja construida em assets/audio).
@export var loop := true
@export var loop_offset := 0.0
@export_range(-40.0, 6.0, 0.1) var volume_db := -6.0
## Ganho por estado (dB, relativo a volume_db) quando ha UMA camada: mixagem conservadora, NAO e musica por camadas.
## Chaves: EXPLORATION, ALERT, COMBAT, BOSS, RESOLUTION.
@export var state_db := {"EXPLORATION": 0.0, "ALERT": 0.0, "COMBAT": 1.0, "BOSS": 2.0, "RESOLUTION": -4.0}
## Com varias camadas: por camada (indice = camada), dB por estado; omitido = camada muda naquele estado.
@export var layer_state_db: Array[Dictionary] = []
## true = comeca em silencio e sobe (entrada de faixa); false = entra direto.
@export var fade_in := true


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if String(id).is_empty():
		out.append("tema sem id")
	if layers.is_empty():
		out.append("%s: sem camadas" % id)
	for layer in layers:
		if layer == null:
			out.append("%s: camada nula" % id)
	if layers.size() > 1 and layer_state_db.size() != layers.size():
		out.append("%s: %d camadas exigem layer_state_db do mesmo tamanho" % [id, layers.size()])
	return out
