class_name RegionPortal
extends Node2D
## Uma ponta de portal (Sprint 09C). Dois tipos: SAIDA (tem `to`: interagir viaja para o portal de destino, aprovado por
## WorldMap) e CHEGADA (so um ponto onde o jogador aparece). O ponto de chegada fica a ARRIVAL_OFFSET da area de
## interacao e o portal ignora interacoes logo apos a chegada (GRACE): nao ha teleporte recursivo.

signal travelled(portal_id: String)

const ARRIVAL_OFFSET := 56.0
const GRACE_SECONDS := 1.0
const PORTAL_SCENE := preload("res://props/redportal.tscn")

var portal_id := ""
var destination := ""  # id do portal de destino ("" = so chegada)
var locked := false:
	set(value):
		locked = value
		_refresh()
var arrival_direction := Vector2.DOWN  # para onde fica o interior da regiao (a chegada e posta nessa direcao)
var interactable: Interactable
var _visual: Node2D
var _grace := GRACE_SECONDS


func setup(id: String, to: String, inward: Vector2) -> void:
	portal_id = id
	destination = to
	arrival_direction = inward.normalized() if inward != Vector2.ZERO else Vector2.DOWN
	name = "Portal_%s" % id


func arrival_position() -> Vector2:
	return global_position + arrival_direction * ARRIVAL_OFFSET


func _ready() -> void:
	z_index = 1
	if destination == "":
		return  # ponto de chegada: sem visual nem interacao
	_visual = PORTAL_SCENE.instantiate() as Node2D
	add_child(_visual)
	interactable = preload("res://interactable/interactable.tscn").instantiate() as Interactable
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36, 36)
	shape.shape = rect
	interactable.add_child(shape)
	interactable.interact_message = "Atravessar"
	interactable.cannot_interact_message = "Selado pela batalha"
	interactable.interact.connect(_on_interact)
	add_child(interactable)
	_refresh()


func _process(delta: float) -> void:
	_grace = maxf(_grace - delta, 0.0)


func _refresh() -> void:
	if interactable != null:
		interactable.disabled = locked
	if _visual != null:
		_visual.modulate = Color(0.35, 0.35, 0.42, 0.85) if locked else Color(1, 1, 1, 1)


func can_travel() -> bool:
	return destination != "" and not locked and _grace <= 0.0


func _on_interact(_body: Node2D) -> void:
	if not can_travel():
		return
	var info: Dictionary = WorldMap.PORTALS.get(destination, {})
	if info.is_empty():
		return
	travelled.emit(portal_id)
	WorldMap.travel_to(destination, get_tree())
