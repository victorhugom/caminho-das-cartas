class_name SoundEvent
extends Resource
## Um evento sonoro do jogo (Sprint 11). DADO, nao codigo: o gameplay pede
## `GlobalAudio.cue(&"combat.hit_enemy", onde)` e tudo o mais
## (quais arquivos, bus, volume, pitch, cooldown, vozes, prioridade, espacializacao) vive no `audio/events/<id>.tres`.
## Trocar/adicionar/ajustar um som = editar o .tres (`.\tools\edit-sound.ps1`), nunca uma mecanica.

## Identificador persistente "<grupo>.<nome>" (os scripts de jogo referenciam este texto: nao renomeie).
## Buses aceitos (os filhos de SFX; GlobalAudio.BUS_LAYOUT e a fonte; tests/test_audio_system.gd garante a igualdade).
const VALID_BUSES: Array[StringName] = [&"SFX", &"Combat", &"Player", &"UI"]

@export var id: StringName = &""
## Descricao curta para quem edita (qual momento do jogo dispara o evento).
@export_multiline var note := ""
## Codigo do handoff de origem (ex.: SFX_001), so rastreabilidade.
@export var source := ""
## Takes sorteados (sem repetir o anterior quando ha mais de um).
@export var variants: Array[AudioStream] = []
## Ajuste fino por take, em dB (opcional; vazio = 0). Mesmo tamanho de `variants`.
@export var variant_gain_db := PackedFloat32Array()
## Bus de destino: Combat, Player, UI, SFX (ver GlobalAudio.BUS_LAYOUT).
@export var bus: StringName = &"SFX"
@export_range(-40.0, 12.0, 0.1) var volume_db := 0.0
## Variacao de pitch (multiplicador): sorteio em [pitch_min, pitch_max].
@export_range(0.5, 2.0, 0.01) var pitch_min := 1.0
@export_range(0.5, 2.0, 0.01) var pitch_max := 1.0
## Tempo minimo entre duas execucoes do MESMO evento (s). 0 = livre.
@export_range(0.0, 10.0, 0.01) var cooldown := 0.0
## Vozes simultaneas deste evento; ao estourar, a mais antiga cede (ou o pedido e recusado se tiver prioridade menor).
@export_range(1, 16) var max_voices := 2
## 0..10: maior prioridade vence quando o limite global de vozes estoura (dano/ameaca > impacto de parede).
@export_range(0, 10) var priority := 5
## true = AudioStreamPlayer2D na posicao do evento (mundo); false = sem posicao (jogador, HUD, UI).
@export var spatial := false
@export_range(100.0, 4000.0, 10.0) var max_distance := 900.0
## true = continua tocando com a arvore pausada (UI do inventario/pausa); false = congela junto com o mundo.
@export var plays_when_paused := false


func is_valid() -> bool:
	return problems().is_empty()


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if String(id).is_empty():
		out.append("id vazio")
	if variants.is_empty():
		out.append("%s: sem variantes" % id)
	for i in variants.size():
		if variants[i] == null:
			out.append("%s: variante %d nula" % [id, i])
	if not variant_gain_db.is_empty() and variant_gain_db.size() != variants.size():
		out.append("%s: variant_gain_db com tamanho diferente de variants" % id)
	if pitch_min > pitch_max:
		out.append("%s: pitch_min > pitch_max" % id)
	if not VALID_BUSES.has(bus):
		out.append("%s: bus '%s' desconhecido" % [id, bus])
	return out


## Indice da variante a tocar, sem repetir `last` quando existe alternativa.
func pick(rng: RandomNumberGenerator, last: int) -> int:
	var n := variants.size()
	if n <= 1:
		return 0
	var i := rng.randi_range(0, n - 1)
	if i == last:
		i = (i + 1 + rng.randi_range(0, n - 2)) % n
	return i


func pitch(rng: RandomNumberGenerator) -> float:
	return pitch_min if is_equal_approx(pitch_min, pitch_max) else rng.randf_range(pitch_min, pitch_max)


func variant_gain(index: int) -> float:
	return variant_gain_db[index] if index < variant_gain_db.size() else 0.0
