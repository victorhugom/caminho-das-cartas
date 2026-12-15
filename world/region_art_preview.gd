@tool
class_name RegionArtPreview
extends Node2D
## RC2: EDITOR-ONLY preview of the logic of a region, so you can compose the art on top of it. At runtime this node
##   does
## nothing. Everything it builds is a child WITHOUT owner and is locked: it is never saved into the .tscn, never
## duplicated in the game, and nothing here can be selected by accident. Shows the floor/trail/walls exactly as the
##   layout
## generates them, and coloured markers: green = player start, red = enemy spawn (`s`), blue = bridge head, orange =
## dungeon entrance, yellow = key, white = reward pedestal. Change the layout .txt and press "Reload" (toggle
##   `refresh`).

const TILE := 32
const TILESET := preload("res://assets/mainTileAsset.tres")
const MARKER_COLORS := {
	"J": Color("#4cff7a"),
	"s": Color("#ff4c4c"),
	"R": Color("#ffffff"),
	"t": Color("#ff9bff"),
	"B": Color("#a050ff"),
	"U": Color("#a050ff"),
}

@export var region_id := "":
	set(value):
		region_id = value
		if is_inside_tree():
			rebuild()
@export var show_markers := true:
	set(value):
		show_markers = value
		queue_redraw()
@export var refresh := false:
	set(value):
		refresh = false
		if is_inside_tree():
			rebuild()

var layout: RegionLayout
var ground: TileMapLayer
var walls: TileMapLayer


func _ready() -> void:
	if Engine.is_editor_hint():
		rebuild()


## Builds (or rebuilds) the preview. Public so a test can run it outside the editor.
func rebuild(force := false) -> void:
	if not Engine.is_editor_hint() and not force:
		return
	for child in get_children():
		child.free()
	layout = RegionLayout.load_file("res://world/layouts/%s.txt" % region_id)
	if layout == null:
		queue_redraw()
		return
	ground = _layer("PreviewGround", -3)
	walls = _layer("PreviewWalls", -2)
	var floor_tiles: Array[Vector2i] = []
	var trail_tiles: Array[Vector2i] = []
	var wall_tiles: Array[Vector2i] = []
	for cell in layout.floor_cells():
		var ch := layout.char_at(cell)
		for dy in layout.scale:
			for dx in layout.scale:
				var tile := Vector2i(cell.x * layout.scale + dx, cell.y * layout.scale + dy)
				floor_tiles.append(tile)
				if ch == ",":
					trail_tiles.append(tile)
				elif ch == "#":
					wall_tiles.append(tile)
	if not floor_tiles.is_empty():
		ground.set_cells_terrain_connect(floor_tiles, 0, 0, true)
	if not trail_tiles.is_empty():
		ground.set_cells_terrain_connect(trail_tiles, 0, 1, true)
	if not wall_tiles.is_empty():
		walls.set_cells_terrain_connect(wall_tiles, 1, 0, true)
	queue_redraw()


func _layer(layer_name: String, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = TILESET
	layer.z_index = z
	layer.set_meta("_edit_lock_", true)  # not selectable: the preview is a reference, not something to edit
	add_child(layer)  # no owner: never saved
	return layer


func cell_to_world(cell: Vector2i) -> Vector2:
	var side := float(layout.scale * TILE)
	return (Vector2(cell) + Vector2(0.5, 0.5)) * side


func _draw() -> void:
	if layout == null or not show_markers:
		return
	var font := ThemeDB.fallback_font
	for ch: String in MARKER_COLORS:
		for cell: Vector2i in layout.cells_of(ch):
			draw_circle(cell_to_world(cell), 10.0, Color(MARKER_COLORS[ch], 0.55))
	for ch: String in layout.bridges:
		for cell: Vector2i in layout.cells_of(ch):
			draw_circle(cell_to_world(cell), 12.0, Color("#4c9cff", 0.6))
			draw_string(font, cell_to_world(cell) + Vector2(-16, -16), "ponte " + layout.bridges[ch], 0, -1, 12)
	for ch: String in layout.entrances:
		for cell: Vector2i in layout.cells_of(ch):
			draw_circle(cell_to_world(cell), 12.0, Color("#ff9c3c", 0.6))
			draw_string(font, cell_to_world(cell) + Vector2(-16, -16), "entrada", 0, -1, 12)
	for ch: String in layout.keys:
		for cell: Vector2i in layout.cells_of(ch):
			draw_circle(cell_to_world(cell), 9.0, Color("#ffe14c", 0.8))
