class_name PlayerAudio
extends Node
## Ponte entre o ESTADO REAL do Maguinho e os eventos sonoros (Sprint 11), para nao espalhar chamadas
## de som pelo `Player`.
## Cada som nasce de uma transicao confirmada (passo com deslocamento, esquiva executada, dano efetivo,
## mana adicionada...),
## nunca de uma tecla ou de um quadro. Os numeros (cooldown, vozes, pitch) vivem nos `SoundEvent`; aqui so ha condicoes.

const STEP_DISTANCE := 30.0  # px percorridos entre dois passos (a 160 px/s = ~0,19 s)
const LOW_HP_FRACTION := 0.34

## Evento de lancamento por elemento (Enums.ELEMENTS); o basico (Neutral) usa o disparo do Vazio.
const CAST_EVENT := {
	Enums.ELEMENTS.Neutral: &"combat.player_cast",
	Enums.ELEMENTS.Earth: &"card.earth_cast",
	Enums.ELEMENTS.Water: &"card.water_cast",
	Enums.ELEMENTS.Fire: &"card.fire_cast",
	Enums.ELEMENTS.Air: &"card.air_cast",
}

var body: CharacterBody2D
var player: Player  # null quando o corpo e a forma monstruosa (SausageMonster)
var footstep_event: StringName = &"player.footstep"
var footstep_opts: Dictionary = {}
## probes
var last_cast_event: StringName = &""
var cast_cues := 0

var _walked := 0.0
var _last_pos := Vector2.ZERO
var _last_hp := -1
var _was_dashing := false
var _was_full := true
var _last_selected: StringName = &""
var _last_denied := 0
var _low := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_last_pos = body.global_position
	if player == null:
		return
	player.health.health_changed.connect(_on_health_changed)
	player.health.health_empty.connect(_on_health_empty)
	_last_hp = player.health.current_health
	player.mana.gained.connect(_on_mana_gained)
	player.mana.changed.connect(_on_mana_changed)
	_was_full = player.mana.current >= player.mana.maximum
	player.pickup_reported.connect(_on_pickup_reported)
	_last_selected = player.selected_shot
	_last_denied = player.denied_serial


func _physics_process(_delta: float) -> void:
	if body == null or not is_instance_valid(body):
		return
	var moved := body.global_position.distance_to(_last_pos)
	_last_pos = body.global_position
	var walking := moved > 0.2 and body.velocity.length() > 8.0 and not _blocked()
	if walking:
		_walked += moved
		if _walked >= STEP_DISTANCE:
			_walked = 0.0
			GlobalAudio.cue(footstep_event, body, footstep_opts)
	else:
		_walked = minf(_walked, STEP_DISTANCE * 0.5)  # parar e voltar a andar: o proximo passo nao e imediato
	if player == null:
		return
	if player.is_dashing and not _was_dashing:
		GlobalAudio.cue(&"player.dash")
	_was_dashing = player.is_dashing
	if player.selected_shot != _last_selected:
		if _last_selected != &"" and player.abilities_enabled():
			GlobalAudio.cue(&"card.select")
		_last_selected = player.selected_shot
	if player.denied_serial != _last_denied:
		_last_denied = player.denied_serial
		GlobalAudio.cue(&"card.depleted")  # recusado por falta de mana/recarga: NUNCA o som de disparo


func _blocked() -> bool:
	if player == null:
		return false
	return player.is_dying or player.is_being_hit or player.is_dashing or player.is_transforming


## Chamado pelo Player quando um tiro/carta realmente sai. true = o som saiu (sonda de uma-vez-por-disparo).
func cast(def: AbilityDef) -> bool:
	var id: StringName = CAST_EVENT.get(def.element, &"combat.player_cast")
	last_cast_event = id
	var played: bool = GlobalAudio.cue(id, body)
	cast_cues += 1 if played else 0
	return played


func _on_health_changed(current: int) -> void:
	var before := _last_hp
	_last_hp = current
	if before < 0 or current == before:
		return
	if current < before:
		if player.health.loss_reason == &"sacrifice":
			GlobalAudio.cue_if_defined(&"card.sacrifice")  # paying life at the table is not being hit: no hurt voice
		elif current > 0:  # a fatal hit plays only the death cue (no hurt on top of it)
			GlobalAudio.cue(&"player.hurt")
			GlobalAudio.cue_if_defined(&"player.hurt_voice")
	else:
		GlobalAudio.cue(&"player.heal")
	var low := float(current) <= float(player.health.max_health) * LOW_HP_FRACTION and current > 0
	if low and not _low:
		GlobalAudio.cue(&"player.low_hp")
	_low = low


func _on_health_empty() -> void:
	GlobalAudio.cue(&"player.death")


func _on_mana_gained(amount: float, source: StringName) -> void:
	if source == &"orb" and amount > 0.0:
		GlobalAudio.cue(&"mana.pickup")


func _on_mana_changed(current: float, maximum: float) -> void:
	var full := current >= maximum - 0.001
	if full and not _was_full:
		GlobalAudio.cue(&"mana.full")
	_was_full = full


func _on_pickup_reported(outcome: PickupResolver.Outcome, item: InventoryItem) -> void:
	var is_card := item != null and item.item_type == Enums.ITEM_TYPE.Card
	var found := (
		outcome
		in [PickupResolver.Outcome.GRANTED, PickupResolver.Outcome.RESERVED, PickupResolver.Outcome.UPGRADE_FOUND]
	)
	if is_card and found:
		# RC2: o tick de aquisicao toca sempre (agora tambem com o jogo pausado); o brilho magico da descoberta inedita
		# (primeira vez no perfil, inclusive a primeira carta) vem do CardDiscoveryOverlay (`card.discover`), sincronizado
		# com o instante do flash. Antes a narrativa tocava no pickup e o reveal pausava a arvore: silencio.
		GlobalAudio.cue(&"card.acquire")
