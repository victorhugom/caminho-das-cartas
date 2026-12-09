class_name VoidChromatic
extends Node
## M2 chromatic adaptation of the Void world (lobby, hub/boss map, 4 dungeons).
##
## Applies, IN MEMORY and per scene, the approved "version D": recolored atlases (assets/world/void_c2/, made by
## tools/m2_chromatic/recolor.py from the official palette package) + a cool CanvasModulate. It never edits a scene or
## resource on disk, so the original assets, `.tscn` and `.tres` stay intact and the whole thing is reversible: only the
## scenes listed in LEVELS are affected (test playgrounds keep the original look) and every swapped
## texture/material/color is
## restored when the scene leaves the tree. The TileSet is one shared resource, hence the restore.
## Colour correspondences: docs/demo-1.0/m2-chromatic-adaptation/color-map.md

const ATLAS_DIR := "res://assets/world/void_c2/"
const ATLASES := ["Tilesets.png", "vegetation.png", "propsandbuildings.png"]
## The one BG tile that carries the animated "void clouds" ShaderMaterial
## (its plum tint is a shader parameter, not a PNG colour).
const BG_TILE := Vector2i(10, 2)
const BG_PARAM := "colour_muiltiplier2"  # (sic) the shader's own spelling

## scene path -> {"modulate": Color, "bg_tint": Color (optional: absent = the cloud shader keeps its original plum)}
## lobby = the approved version D, unchanged. main/dungeons: darker cool ambient (their original
## CanvasModulate was dark too) and
## the void-cloud background tinted deep blue (it was the plum behind cliffs and in the boss arena).
const _DUNGEON := {"modulate": Color(0.28, 0.33, 0.56), "bg_tint": Color(0.16, 0.12, 0.80)}
const LEVELS := {
	"res://levels/lobby.tscn": {"modulate": Color(0.86, 0.87, 0.97)},
	"res://levels/main.tscn": {"modulate": Color(0.72, 0.78, 0.96), "bg_tint": Color(0.16, 0.12, 0.80)},
	"res://levels/dungeons/dungeon_1.tscn": _DUNGEON,
	"res://levels/dungeons/dungeon_2.tscn": _DUNGEON,
	"res://levels/dungeons/dungeon_3.tscn": _DUNGEON,
	"res://levels/dungeons/dungeon_4.tscn": _DUNGEON,
}

var enabled := false
## pasta dos atlas em uso (Sprint 08: um perfil ambiental pode apontar outra, ver EnvironmentProfile.atlas_dir)
var atlas_dir := ATLAS_DIR

var _level: Node
var _modulate: CanvasModulate
var _original_modulate := Color.WHITE
## Sprint 09D: identidade arquitetonica do interior (DungeonIdentity). So o Tilesets.png muda (paredes DGwall + piso
## mesclados sobre o atlas dessaturado); vegetacao/props seguem a pasta de atlas. "" = sem identidade (regioes, lobby).
var identity := ""
## Textura ORIGINAL de cada source do TileSet compartilhado (source -> Texture2D), guardada na primeira troca e nunca
## sobrescrita. Sem isso, dois skins sobrepostos (cena nova entra antes da antiga sair) gravariam a textura ja trocada
## como "original" e ela vazaria entre cenas. Fica em memoria (nunca no .tres: nao e metadado do recurso).
static var _pristine: Dictionary = {}

var _tile_restore: Array = []  # [{source: TileSetAtlasSource, texture: Texture2D}]
var _bg_restore: Array = []  # [{data: TileData, material: Material}]


## Adds the skin to `level` when the level is part of the Void world; returns null for any other scene.
static func attach(level: Node) -> VoidChromatic:
	# Sprint 09C: as regioes do Mundo do Vazio (WorldMap) tambem recebem a pele; o perfil ambiental escolhe o atlas
	if not LEVELS.has(level.scene_file_path) and WorldMap.region_of_scene(level.scene_file_path) == "":
		return null
	var skin := VoidChromatic.new()
	skin.name = "VoidChromatic"
	level.add_child(skin)
	return skin


func _ready() -> void:
	_level = get_parent()
	identity = DungeonIdentity.for_scene(_level.scene_file_path)
	_modulate = _level.get_node_or_null("CanvasModulate") as CanvasModulate
	if _modulate:
		_original_modulate = _modulate.color
	set_enabled(true)


func _exit_tree() -> void:
	_restore()


## Troca a pasta de atlas (terreno/vegetacao/props) e reaplica; "" volta ao padrao do M2. Reversivel como o resto.
func set_atlas_dir(dir: String) -> void:
	var wanted := dir if dir != "" else ATLAS_DIR
	if wanted == atlas_dir:
		return
	atlas_dir = wanted
	if not enabled:
		return
	for r: Dictionary in _tile_restore:  # so troca as texturas (a cor ambiente e o fundo nao sao tocados)
		var file := (r["texture"] as Texture2D).resource_path.get_file()
		var tex := _atlas_for(file)
		if tex != null:
			(r["source"] as TileSetAtlasSource).texture = tex
	_refresh_tilemaps()


## false = the original look of the scene (used by before/after comparisons and tests).
func set_enabled(on: bool) -> void:
	_restore()
	enabled = on
	if not on:
		return
	var cfg: Dictionary = LEVELS.get(_level.scene_file_path, {})
	_swap_tiles()
	if _modulate and cfg.has("modulate"):
		_modulate.color = cfg["modulate"]
	if cfg.has("bg_tint"):
		_tint_background(cfg["bg_tint"])
	_refresh_tilemaps()


func _restore() -> void:
	for r: Dictionary in _tile_restore:
		(r["source"] as TileSetAtlasSource).texture = r["texture"]
	for r: Dictionary in _bg_restore:
		(r["data"] as TileData).material = r["material"]
	var touched := not _tile_restore.is_empty() or not _bg_restore.is_empty()
	_tile_restore.clear()
	_bg_restore.clear()
	if _modulate and is_instance_valid(_modulate):
		_modulate.color = _original_modulate
	if touched and is_instance_valid(_level):
		_refresh_tilemaps()


func _tile_set() -> TileSet:
	for layer in _level.find_children("*", "TileMapLayer", true, false):
		if (layer as TileMapLayer).tile_set:
			return (layer as TileMapLayer).tile_set
	return null


func _swap_tiles() -> void:
	var ts := _tile_set()
	if ts == null:
		return
	for i in ts.get_source_count():
		var src := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		if src == null or src.texture == null:
			continue
		var pristine := _pristine_of(src)
		var file := pristine.resource_path.get_file()
		if file in ATLASES:
			var tex := _atlas_for(file)
			if tex:
				_tile_restore.append({"source": src, "texture": pristine})
				src.texture = tex
			else:
				push_warning(
					"VoidChromatic: missing %s%s (run tools/m2_chromatic/recolor.py --install)" % [atlas_dir, file]
				)


## Textura original do source (a primeira vista, nunca uma ja trocada por um skin).
func _pristine_of(src: TileSetAtlasSource) -> Texture2D:
	if not _pristine.has(src):
		_pristine[src] = src.texture
	return _pristine[src] as Texture2D


## Atlas a aplicar para o arquivo `file`: identidade (so Tilesets.png) ou a pasta de atlas do perfil.
func _atlas_for(file: String) -> Texture2D:
	if identity != "" and file == "Tilesets.png":
		var identity_atlas := load(DungeonIdentity.atlas_path(identity)) as Texture2D
		if identity_atlas != null:
			return identity_atlas
	return load(atlas_dir + file) as Texture2D


func _tint_background(tint: Color) -> void:
	var ts := _tile_set()
	if ts == null:
		return
	for i in ts.get_source_count():
		var src := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		if src == null or not src.has_tile(BG_TILE):
			continue
		var data := src.get_tile_data(BG_TILE, 0)
		var mat := data.material as ShaderMaterial
		if mat == null:
			continue
		var copy := mat.duplicate() as ShaderMaterial
		copy.set_shader_parameter(BG_PARAM, tint)
		_bg_restore.append({"data": data, "material": mat})
		data.material = copy


func _refresh_tilemaps() -> void:
	for layer in _level.find_children("*", "TileMapLayer", true, false):
		(layer as TileMapLayer).update_internals()
