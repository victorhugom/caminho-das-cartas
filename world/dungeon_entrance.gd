class_name DungeonEntrance
extends Node2D
## Entrada exterior de uma dungeon (Sprint 09D): fachada em pixels nativos 1:1, ancorada pela base (a posicao do no e o
## chao onde a base pousa), com colisao fisica escrita a mao (DungeonIdentity), sem inferir nada do canal alfa.
## y-sort: o no fica na linha da base, entao o jogador passa ATRAS da fachada ao norte e na FRENTE ao sul (degraus).
## E um marco visual e fisico: nao cria conexao nova. `dungeon_scene` fica vazio ate a direcao decidir ligar a entrada
## do mundo a uma dungeon (as portas com chave de levels/main.tscn seguem intactas).

@export var identity := ""
@export_file("*.tscn") var dungeon_scene := ""

var sprite: Sprite2D
var body: StaticBody2D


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
	for poly: Array in data["collision"]:
		var shape := CollisionPolygon2D.new()
		var local := PackedVector2Array()
		for point in poly:
			local.append(point - Vector2(sprite.texture.get_width() / 2.0, base_y))
		shape.polygon = local
		body.add_child(shape)


## Retangulo ocupado pela fachada no mundo (para posicionamento e testes de cobertura).
func facade_rect() -> Rect2:
	var size := sprite.texture.get_size()
	return Rect2(global_position + sprite.position, size)


## Ponto de pouso diante do vao de acesso (sul), no mundo.
func door_front() -> Vector2:
	var door: Rect2 = DungeonIdentity.info(identity)["door"]
	var base_y: float = DungeonIdentity.info(identity)["base_y"]
	return global_position + Vector2(door.get_center().x - sprite.texture.get_width() / 2.0, door.end.y - base_y)
