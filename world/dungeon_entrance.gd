class_name DungeonEntrance
extends Node2D
## Entrada exterior de uma dungeon (Sprint 09D): fachada em pixels nativos 1:1, ancorada pela base (a posicao do no e o
## chao onde a base pousa), com colisao fisica escrita a mao (DungeonIdentity), sem inferir nada do canal alfa.
## y-sort: o no fica na linha da base, entao o jogador passa ATRAS da fachada ao norte e na FRENTE ao sul (degraus).
## Sprint 09E: com `dungeon_scene` a entrada vira o acesso real (a mesma `Door` das portas de levels/main.tscn, com a
## mesma chave/quantidade de DungeonIdentity.ACCESS); sem ele continua sendo so um marco. Ao sair da dungeon o jogador
## volta ao ponto seguro `return_point()` diante da fachada.

@export var identity := ""
@export_file("*.tscn") var dungeon_scene := ""
## Montagem definitiva: a referencia nao desenha fachada na D2. Sem sprite e sem colisao da base; porta, brilho,
## condicao de entrada e retorno seguro continuam (o acesso segue descobrivel pelo brilho).
@export var facade_hidden := false

const DOOR_SCENE := preload("res://props/door.tscn")
const RETURN_DROP := 44.0  # px ao sul da soleira: fora da base e dos degraus, em piso livre
const GLOW_TEXTURE := preload("res://assets/environment/atmosphere/luz_radial_128.png")
## brilho da porta por identidade (so visual; destaca a entrada na nevoa sem mudar colisao nem acesso)
const GLOW_COLOR := {
	"castelinho": Color("#8fc4ff"),
	"alcapao": Color("#d27ad8"),
	"fortaleza": Color("#e0806f"),
}

var sprite: Sprite2D
var body: StaticBody2D
var door: Door


func setup(identity_id: String) -> void:
	identity = identity_id


func _ready() -> void:
	var data := DungeonIdentity.info(identity)
	if data.is_empty():
		push_error("DungeonEntrance: identidade '%s' desconhecida" % identity)
		return
	name = "Entrance_%s" % identity
	y_sort_enabled = true
	var base_y: float = data["base_y"]
	sprite = Sprite2D.new()
	sprite.name = "Facade"
	sprite.texture = load(DungeonIdentity.entrance_path(identity)) as Texture2D
	sprite.centered = false
	sprite.position = Vector2(-sprite.texture.get_width() / 2.0, -base_y)  # origem = meio da base
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	body = StaticBody2D.new()
	body.name = "Base"
	body.collision_layer = 8  # camada 4 "wall" (project.godot): bloqueia jogador, inimigos e projeteis como as paredes
	body.collision_mask = 0
	add_child(body)
	sprite.visible = not facade_hidden
	for poly: Array in [] if facade_hidden else data["collision"]:
		var shape := CollisionPolygon2D.new()
		var local := PackedVector2Array()
		for point in poly:
			local.append(point - Vector2(sprite.texture.get_width() / 2.0, base_y))
		shape.polygon = local
		body.add_child(shape)
	if dungeon_scene != "":
		_build_door()
	_build_glow(data)


## Luz local discreta no vao de acesso (Mapa Vazio V03: a entrada tem de ser lida a distancia, dentro da nevoa).
func _build_glow(data: Dictionary) -> void:
	var door_rect: Rect2 = data["door"]
	var glow := PointLight2D.new()
	glow.name = "EntranceGlow"
	glow.texture = GLOW_TEXTURE
	glow.color = GLOW_COLOR.get(identity, Color("#8fc4ff"))
	glow.energy = 0.45
	glow.texture_scale = 2.6
	glow.shadow_enabled = false
	var base_y: float = data["base_y"]
	glow.position = Vector2(
		door_rect.get_center().x - sprite.texture.get_width() / 2.0, door_rect.end.y - base_y - 10.0
	)
	add_child(glow)


func _build_door() -> void:
	var access: Dictionary = DungeonIdentity.ACCESS.get(dungeon_scene, {})
	door = DOOR_SCENE.instantiate() as Door
	door.name = "Door"
	door.target_scene_path = dungeon_scene
	door.requires_key = bool(access.get("requires_key", false))
	door.required_quantity = int(access.get("quantity", 1))
	door.set_meta("world_entrance", name)  # a Door grava de onde saiu (WorldState.dungeon_return)
	add_child(door)
	if door.requires_key:  # RC2 playtest: a locked door must say what it wants (the player thought it was a bug)
		var need := door.required_quantity
		door.interactable.cannot_interact_message = (
			"Trancada: precisa de %d chave%s de ouro" % [need, "s" if need > 1 else ""]
		)
	door.global_position = door_front() - Vector2(0, 12)


## Retangulo ocupado pela fachada no mundo (para posicionamento e testes de cobertura).
func facade_rect() -> Rect2:
	var size := sprite.texture.get_size()
	return Rect2(global_position + sprite.position, size)


## Ponto de pouso diante do vao de acesso (sul), no mundo.
func door_front() -> Vector2:
	var door: Rect2 = DungeonIdentity.info(identity)["door"]
	var base_y: float = DungeonIdentity.info(identity)["base_y"]
	return global_position + Vector2(door.get_center().x - sprite.texture.get_width() / 2.0, door.end.y - base_y)


## Ponto seguro de retorno ao sair da dungeon: ao sul da soleira, longe da colisao da base.
func return_point() -> Vector2:
	return door_front() + Vector2(0, RETURN_DROP)
