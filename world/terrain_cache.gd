class_name TerrainCache
extends RefCounted
## Remembers the tiles that the terrain solver produced for a region, so the next visit replays them.
##
## `TileMapLayer.set_cells_terrain_connect` costs ~280 ms for the ~1100 tiles of a region (more than half of a region's
## load time, measured in tools/perf-game.ps1) and its result is a pure function of the painted tiles. The first visit
## in a session still runs the solver and stores its output here; every later visit (the player crosses bridges and
## comes back through the lobby all the time) replays the stored cells with `set_cell`, which is identical data.
## In-memory only: nothing is written to disk, a layout edit is picked up on the next launch.

static var hits := 0
static var misses := 0
static var _store: Dictionary = {}


static func key_for(region_id: String, painted: Array) -> String:
	return "%s:%d" % [region_id, hash(painted)]


## Replays the cells stored under `key` into `ground` and `walls`. false = nothing stored (the caller runs the solver).
static func apply(key: String, ground: TileMapLayer, walls: TileMapLayer) -> bool:
	if not _store.has(key):
		misses += 1
		return false
	hits += 1
	var entry: Dictionary = _store[key]
	_replay(entry["ground"], ground)
	_replay(entry["walls"], walls)
	return true


static func store(key: String, ground: TileMapLayer, walls: TileMapLayer) -> void:
	_store[key] = {"ground": _capture(ground), "walls": _capture(walls)}


static func clear() -> void:
	_store.clear()
	hits = 0
	misses = 0


static func size() -> int:
	return _store.size()


static func _capture(layer: TileMapLayer) -> Array:
	var cells: Array = []
	for cell in layer.get_used_cells():
		cells.append(
			[
				cell,
				layer.get_cell_source_id(cell),
				layer.get_cell_atlas_coords(cell),
				layer.get_cell_alternative_tile(cell)
			]
		)
	return cells


static func _replay(cells: Array, layer: TileMapLayer) -> void:
	for entry: Array in cells:
		layer.set_cell(entry[0], entry[1], entry[2], entry[3])
