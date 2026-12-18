class_name RegionPedestal
extends Node2D
## Ponto de interacao de uso unico da regiao (Sprint 09C): CARD (escolha de uma carta entre varias), HEAL (santuario) ou
## REWARD (recompensa do encontro, aparece quando ele termina). Entrega via EncounterRewards (mecanismos existentes) e
## guarda a escolha em RunState.world: reentrar na regiao nao devolve nem duplica nada. A base e o overlay de cura
## reutilizam a arte aprovada; cartas mantem o verso compartilhado e ocultam sua identidade ate a coleta.

signal claimed(pedestal: RegionPedestal)

## UPGRADE (RC12): a capacity card (mana / life) placed in the world from the start; `value` = the upgrade id.
enum Kind { CARD, HEAL, REWARD, UPGRADE }

const PEDESTAL_BASE: Texture2D = preload("res://assets/world/pedestais/pedestal_base_64.png")
const HEAL_OVERLAY: Texture2D = preload("res://assets/world/pedestais/cura_esfera_overlay_64.png")
const MANA_ORB: Texture2D = preload("res://assets/props/pickups_v03/mana_estatico.png")
const ART_POSITION := Vector2(0, -28)  # canvas 64x64, pivo de apoio (32, 60) na origem fisica
const MARKER_POSITION := Vector2(0, -52)  # verso 39,6 px: borda inferior em y=-32, como a cura
const MANA_POSITION := Vector2(0, -45)  # sprite 64x64: alfa termina em y=45, apoio em y=-32

var kind: Kind = Kind.CARD:
	set(value):
		kind = value
		_sync_marker()
var value := ""  # id da carta / vida / (REWARD) vem do encontro
var claim_key := ""
var group_key := ""  # "" = independente; senao so UMA delas pode ser escolhida
var label := ""
var world: WorldState
var encounter: EncounterController:
	set(value):
		encounter = value
		_sync_marker()
var drop_view: CardDropView
## RC12: a card that is already part of the region but whose access waits for the encounter (it is VISIBLE from the
## start, never created when the encounter ends). Opens when the encounter is cleared.
var sealed := false:
	set(value_):
		sealed = value_
		_sync_seal()
var interactable: Interactable
var _age := 0.0
var _taken := false
var _toast: Label
var _base_sprite: Sprite2D
var _heal_sprite: Sprite2D
var _mana_sprite: Sprite2D


func setup(
	pedestal_kind: Kind, pedestal_value: String, key: String, group: String, text: String, run_world: WorldState
) -> void:
	kind = pedestal_kind
	value = pedestal_value
	claim_key = key
	group_key = group
	label = text
	world = run_world
	name = "Pedestal_%s" % key.replace(":", "_").replace("|", "_")


func _ready() -> void:
	if _already_taken():
		queue_free()
		return
	z_index = 0  # mesmo plano do jogador; Region ordena o pedestal pela origem no pe
	y_sort_enabled = false  # a base e seus filhos compartilham esta ancora, sem ordenar pela altura da arte
	interactable = preload("res://interactable/interactable.tscn").instantiate() as Interactable
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 40)
	shape.shape = rect
	interactable.add_child(shape)
	interactable.interact_message = label
	interactable.cannot_interact_message = "Ja recebido"
	interactable.interact.connect(_on_interact)
	add_child(interactable)
	_sync_seal()
	_sync_marker()
	var light := PointLight2D.new()
	light.texture = preload("res://assets/lights/lbluelight.png")
	light.energy = 0.6
	light.texture_scale = 0.5
	add_child(light)


func _already_taken() -> bool:
	if world == null:
		return false
	return world.is_claimed(claim_key) or (group_key != "" and world.is_claimed(group_key)) or owns_reward()


## RC12: the permanent profile already has what this spot gives (an unlocked card / an acquired upgrade). Region
## builds ask this BEFORE creating the node, so an acquired card is never visible, not even for a frame.
func owns_reward() -> bool:
	return RegionPedestal.owns(kind, value, encounter.definition if encounter != null else null)


static func owns(pedestal_kind: Kind, card_value: String, definition: EncounterDefinition = null) -> bool:
	var profile := Globals.current_profile()
	if profile == null:
		return false
	match pedestal_kind:
		Kind.CARD:
			return profile.has_card(StringName(card_value))
		Kind.UPGRADE:
			return profile.is_consumed(StringName(card_value)) or profile.is_found(StringName(card_value))
		Kind.REWARD:
			if definition == null:
				return false
			if definition.reward == EncounterDefinition.Reward.CARD:
				return profile.has_card(StringName(definition.reward_value))
			if definition.reward == EncounterDefinition.Reward.UPGRADE:
				var upgrade := StringName(definition.reward_value)
				return profile.is_consumed(upgrade) or profile.is_found(upgrade)
	return false


func _process(delta: float) -> void:
	if UiTokens.motion_on():
		_age += delta
	queue_redraw()


func _sync_seal() -> void:
	if interactable == null:
		return
	interactable.disabled = sealed or _taken
	interactable.cannot_interact_message = "Vença o desafio para alcançar a carta" if sealed else "Ja recebido"


func unseal() -> void:
	sealed = false


## A arte fica no mesmo apoio; somente o marcador muda quando a recompensa passa a ser conhecida.
func _sync_marker() -> void:
	if not is_inside_tree():
		return
	if _base_sprite == null:
		_base_sprite = Sprite2D.new()
		_base_sprite.name = "PedestalBase"
		_base_sprite.texture = PEDESTAL_BASE
		_base_sprite.offset = ART_POSITION
		_base_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_base_sprite.show_behind_parent = true
		add_child(_base_sprite)
	if _heal_sprite == null:
		_heal_sprite = Sprite2D.new()
		_heal_sprite.name = "HealOverlay"
		_heal_sprite.texture = HEAL_OVERLAY
		_heal_sprite.offset = ART_POSITION
		_heal_sprite.z_index = 1
		_heal_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_heal_sprite)
	if _mana_sprite == null:
		_mana_sprite = Sprite2D.new()
		_mana_sprite.name = "ManaOrb"
		_mana_sprite.texture = MANA_ORB
		_mana_sprite.offset = MANA_POSITION
		_mana_sprite.z_index = 1
		_mana_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_mana_sprite)
	_heal_sprite.visible = _is_heal_reward()
	_mana_sprite.visible = _is_mana_reward()
	if _is_card_reward():
		if drop_view == null:
			drop_view = CardDropView.attach(self, MARKER_POSITION)  # playtest RC12: every drop is an anonymous card, mana cards too
	elif drop_view != null:
		# Remove ja da arvore para uma troca no mesmo quadro nao sobrepor dois marcadores.
		remove_child(drop_view)
		drop_view.queue_free()
		drop_view = null
	queue_redraw()


## CARD/UPGRADE usam o mesmo verso; o eventual orbe alternativo de uma melhoria so se resolve na coleta.
func _is_card_reward() -> bool:
	if kind == Kind.CARD or kind == Kind.UPGRADE:
		return true
	if kind == Kind.REWARD and encounter != null and encounter.definition != null:
		var reward := encounter.definition.reward
		return reward == EncounterDefinition.Reward.CARD or reward == EncounterDefinition.Reward.UPGRADE
	return false


## RC11: the reward is the mana-capacity upgrade (Expansao Arcana): its card shows the mana symbol.
func _is_mana_upgrade_reward() -> bool:
	if kind == Kind.UPGRADE:
		return UpgradeCatalog.has(StringName(value)) and UpgradeCatalog.stat_of(StringName(value)) == UpgradeCatalog.Stat.MANA
	return (
		kind == Kind.REWARD
		and encounter != null
		and encounter.definition != null
		and encounter.definition.reward == EncounterDefinition.Reward.UPGRADE
		and UpgradeCatalog.has(StringName(encounter.definition.reward_value))
		and UpgradeCatalog.stat_of(StringName(encounter.definition.reward_value)) == UpgradeCatalog.Stat.MANA
	)


func _is_heal_reward() -> bool:
	if kind == Kind.HEAL:
		return true
	return (
		kind == Kind.REWARD
		and encounter != null
		and encounter.definition != null
		and encounter.definition.reward == EncounterDefinition.Reward.HEAL
	)


func _is_mana_reward() -> bool:
	return (
		kind == Kind.REWARD
		and encounter != null
		and encounter.definition != null
		and encounter.definition.reward == EncounterDefinition.Reward.MANA_ORB
	)


func _draw() -> void:
	if drop_view != null or _is_heal_reward() or _is_mana_reward():
		return
	# Recompensa ainda desconhecida: marcador discreto, sem antecipar cura, mana ou identidade de carta.
	var pulse: float = 0.5 + 0.5 * sin(_age * 3.0) if UiTokens.motion_on() else 0.5
	var color := Color(0.62, 0.85, 1.0, 0.35 + 0.15 * pulse)
	draw_set_transform(MARKER_POSITION)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -12), Vector2(8, 0), Vector2(0, 12), Vector2(-8, 0)]), color)
	draw_arc(Vector2.ZERO, 15.0 + 2.0 * pulse, 0.0, TAU, 20, Color(0.8, 0.95, 1.0, 0.25), 1.0)


func _on_interact(body: Node2D) -> void:
	if _taken or world == null or _already_taken():
		return
	var text := ""
	match kind:
		Kind.CARD:
			text = EncounterRewards.grant(body, EncounterDefinition.Reward.CARD, value, claim_key, world)
		Kind.HEAL:
			text = EncounterRewards.grant(body, EncounterDefinition.Reward.HEAL, value, claim_key, world)
		Kind.UPGRADE:
			text = EncounterRewards.grant(body, EncounterDefinition.Reward.UPGRADE, value, claim_key, world)
		Kind.REWARD:
			if encounter != null:
				text = encounter.claim_reward()
	if text == "":
		return
	if text == EncounterRewards.SAVE_FAILED_TEXT:
		_show(text)  # nothing was granted and nothing is consumed: the card stays and can be taken again
		return
	_taken = true
	if group_key != "":
		world.claim(group_key)
	_show(text)
	claimed.emit(self)
	_sync_seal()
	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(self):
		queue_free()


func _show(text: String) -> void:
	_toast = Label.new()
	_toast.text = text
	_toast.add_theme_font_size_override("font_size", 8)
	_toast.position = MARKER_POSITION + Vector2(-60, -44)
	_toast.size = Vector2(120, 12)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.z_index = 20
	add_child(_toast)
	if not UiTokens.motion_on():
		return
	var tween := create_tween()
	tween.tween_property(_toast, "position:y", MARKER_POSITION.y - 64.0, 1.4)
	tween.parallel().tween_property(_toast, "modulate:a", 0.0, 1.4)
