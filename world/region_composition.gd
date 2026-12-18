class_name RegionComposition
extends Node2D
## Montagem definitiva (REFERENCIA.png): os objetos FIXOS de cada ilha (arvores, braseiros, discos, estatua, plantas,
## pedras), posicionados a mao por coordenada GLOBAL (px do jogo = px da referencia) e lidos de dado versionado
## (world/layouts/world_art.json, gerado por tools/world_map/build_art.py). Nada e sorteado. Os sprites sao SEMPRE os
## do projeto (nativos, filtro nearest, sem escala); o pe do sprite (`foot`, px da textura) fica na posicao do objeto,
## entao a ordenacao por Y e a oclusao do jogador seguem o pe. Colisao so onde o dado declara `block`.
## Quando a regiao tem composicao, a decoracao procedural e desligada (ela espalhava ruinas fora do piso).
## RC12: os objetos com `anim` (plantas, 4 quadros) e com `light` (braseiros, luz tremulante) sao animados por UM
## PropAnimator da regiao: o mesmo Sprite2D / a mesma luz / a mesma colisao de antes (nada e duplicado); so o recorte do
## quadro (todos com o mesmo pe local) e a energia da luz mudam. Movimento reduzido = tudo parado no quadro inicial.

const DATA_PATH := "res://world/layouts/world_art.json"
const WALL_LAYER := 8
const GLOW := preload("res://assets/environment/atmosphere/luz_radial_128.png")

static var _data: Dictionary = {}
static var _loaded := false

var region_id := ""
var count := 0
var animator: PropAnimator


static func data_for(id: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var text := FileAccess.get_file_as_string(DATA_PATH) if FileAccess.file_exists(DATA_PATH) else ""
		var parsed: Variant = JSON.parse_string(text) if text != "" else {}
		_data = parsed if parsed is Dictionary else {}
	return _data.get(id, {})


func build(id: String, spec: Dictionary) -> void:
	region_id = id
	name = "Composition"
	y_sort_enabled = true
	animator = PropAnimator.new()
	animator.name = "PropAnimator"
	add_child(animator)
	for entry: Dictionary in spec.get("objects", []):
		_add_object(entry)


func _add_object(entry: Dictionary) -> void:
	var texture := load(str(entry["tex"])) as Texture2D
	if texture == null:
		push_error("Composition %s: textura ausente %s" % [region_id, entry["tex"]])
		return
	var root := Node2D.new()
	root.name = str(entry.get("name", "Obj%d" % count))
	root.position = Vector2(float(entry["pos"][0]), float(entry["pos"][1]))
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var foot := Vector2(float(entry["foot"][0]), float(entry["foot"][1]))
	if entry.has("rect"):
		var r: Array = entry["rect"]
		sprite.region_enabled = true
		sprite.region_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		foot -= Vector2(float(r[0]), float(r[1]))
	sprite.offset = -foot
	sprite.flip_h = bool(entry.get("flip", false))
	root.add_child(sprite)
	if entry.has("block"):
		var body := StaticBody2D.new()
		body.collision_layer = WALL_LAYER
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(float(entry["block"][0]), float(entry["block"][1]))
		shape.shape = box
		shape.position = Vector2(0.0, -box.size.y * 0.5)
		body.add_child(shape)
		root.add_child(body)
	var light: PointLight2D
	if entry.has("light"):
		light = PointLight2D.new()
		light.texture = GLOW
		light.color = Color(str(entry["light"].get("color", "#9fd8ff")))
		light.energy = float(entry["light"].get("energy", 0.5))
		light.texture_scale = float(entry["light"].get("scale", 1.2))
		light.shadow_enabled = false
		light.position = Vector2(0.0, -foot.y * 0.5)
		root.add_child(light)
		animator.add_flicker(light, float(count) * 2.399)  # golden-angle spacing: no two flames in step
	if entry.has("anim") and entry.has("rect"):
		var frames: Array[Rect2] = []
		for r: Array in entry["anim"]["rects"]:
			frames.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
		var phase := float(entry["anim"].get("phase", 0)) + float(count) * 1.7  # not every plant in step
		animator.add_region_frames(sprite, frames, phase)
	elif not entry.has("anim"):
		_animate_single_drawing(entry, sprite, texture)
	add_child(root)
	count += 1


## Playtest RC12: props with ONE drawing move too, with frames made from their own pixels (PropFrames): the braziers'
## flame, the flowers, the bushes and the tree crowns. Statues, portals and ritual circles stay still.
func _animate_single_drawing(entry: Dictionary, sprite: Sprite2D, texture: Texture2D) -> void:
	var file := str(entry["tex"]).get_file()
	var kind := -1
	var fps := 3.0
	if entry.has("light") or file == "tocha.png":
		kind = PropFrames.Kind.FLAME
		fps = 8.0
	elif file == "flor_grande.png" or file == "vegetation.png":
		kind = PropFrames.Kind.PLANT
	elif file.begins_with("arvore_"):
		kind = PropFrames.Kind.CROWN
		fps = 2.0
	if kind < 0:
		return
	var rect := sprite.region_rect if sprite.region_enabled else Rect2()
	var frames := PropFrames.build(texture, rect, kind)
	var phase := float(count) * 1.3
	animator.add_textures(sprite, frames, phase, fps)
