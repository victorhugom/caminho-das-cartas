class_name RegionPedestal
extends Node2D
## Ponto de interacao de uso unico da regiao (Sprint 09C): CARD (escolha de uma carta entre varias), HEAL (santuario) ou
## REWARD (recompensa do encontro, aparece quando ele termina). Entrega via EncounterRewards (mecanismos existentes) e
## guarda a escolha em RunState.world: reentrar na regiao nao devolve nem duplica nada. Marcador funcional desenhado em
## codigo (sem arte nova); a arte definitiva de pedestal e um pedido a direcao de arte.

signal claimed(pedestal: RegionPedestal)

enum Kind { CARD, HEAL, REWARD }

var kind: Kind = Kind.CARD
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
var interactable: Interactable
var _age := 0.0
var _taken := false
var _toast: Label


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
	z_index = 1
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
	_sync_marker()
	var light := PointLight2D.new()
	light.texture = preload("res://assets/lights/lbluelight.png")
	light.energy = 0.6
	light.texture_scale = 0.5
	add_child(light)


func _already_taken() -> bool:
	if world == null:
		return false
	return world.is_claimed(claim_key) or (group_key != "" and world.is_claimed(group_key))


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


## Card rewards show the tarot back (once); the encounter reward is only known after `encounter` is assigned.
func _sync_marker() -> void:
	if drop_view == null and is_inside_tree() and kind != Kind.HEAL and _is_card_reward():
		drop_view = CardDropView.attach(self)


## true when what this pedestal pays is a card (so it looks like every card drop); a heal/orb keeps the marker.
func _is_card_reward() -> bool:
	if kind == Kind.CARD:
		return true
	if encounter != null and encounter.definition != null:
		var reward := encounter.definition.reward
		return reward == EncounterDefinition.Reward.CARD or reward == EncounterDefinition.Reward.UPGRADE
	return false


func _draw() -> void:
	if drop_view != null:
		return  # the tarot back (CardDropView) is the marker
	var pulse := 0.5 + 0.5 * sin(_age * 3.0)
	var color := Color(0.62, 0.85, 1.0, 0.55 + 0.35 * pulse)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -12), Vector2(8, 0), Vector2(0, 12), Vector2(-8, 0)]), color)
	draw_arc(Vector2.ZERO, 15.0 + 2.0 * pulse, 0.0, TAU, 20, Color(0.8, 0.95, 1.0, 0.5), 1.0)


func _on_interact(body: Node2D) -> void:
	if _taken or world == null or _already_taken():
		return
	var text := ""
	match kind:
		Kind.CARD:
			text = EncounterRewards.grant(body, EncounterDefinition.Reward.CARD, value, claim_key, world)
		Kind.HEAL:
			text = EncounterRewards.grant(body, EncounterDefinition.Reward.HEAL, value, claim_key, world)
		Kind.REWARD:
			if encounter != null:
				text = encounter.claim_reward()
	if text == "":
		return
	_taken = true
	if group_key != "":
		world.claim(group_key)
	_show(text)
	claimed.emit(self)
	interactable.disabled = true
	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(self):
		queue_free()


func _show(text: String) -> void:
	_toast = Label.new()
	_toast.text = text
	_toast.add_theme_font_size_override("font_size", 8)
	_toast.position = Vector2(-60, -44)
	_toast.size = Vector2(120, 12)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.z_index = 20
	add_child(_toast)
	var tween := create_tween()
	tween.tween_property(_toast, "position:y", -64.0, 1.4)
	tween.parallel().tween_property(_toast, "modulate:a", 0.0, 1.4)
