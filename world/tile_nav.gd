class_name TileNav extends RefCounted
## Navigation helper for scenes that paint the same cell on more than one TileMapLayer.
##
## Every TileMapLayer with `navigation_enabled` registers ONE navigation region per cell. When two layers paint the same
## cell (a floor drawn over grass) the server gets two identical polygons on top of each other, their edges cannot be
## merged and the engine reports "Navigation map synchronization had N edge error(s)" (572 in the lobby: 153 stacked
## cells). `dedupe` turns the lower layer's navigation off and bakes its remaining cells (those the upper layer does not
## cover) into ONE region of 1-tile quads with shared vertices, the same construction `Region._bake_navigation` uses.
## Walkable area = the union of both layers, unchanged; only the duplicated polygons disappear.


## Returns the baked region (child of `lower`), or null when there was nothing to do.
static func dedupe(lower: TileMapLayer, upper: TileMapLayer) -> NavigationRegion2D:
	if lower == null or upper == null or not lower.navigation_enabled:
		return null
	var tile := Vector2(lower.tile_set.tile_size)
	var vertices := PackedVector2Array()
	var rings: Array[PackedInt32Array] = []
	var index := {}
	var covered := 0
	for cell in lower.get_used_cells():
		var data := lower.get_cell_tile_data(cell)
		if data == null or data.get_navigation_polygon(0) == null:
			continue
		if upper.navigation_enabled and upper.get_cell_source_id(cell) != -1:
			covered += 1
			continue
		var origin := lower.map_to_local(cell) - tile / 2.0
		var ring := PackedInt32Array()
		for corner in PackedVector2Array(
			[origin, origin + Vector2(tile.x, 0), origin + tile, origin + Vector2(0, tile.y)]
		):
			if not index.has(corner):
				index[corner] = vertices.size()
				vertices.append(corner)
			ring.append(index[corner])
		rings.append(ring)
	if covered == 0:
		return null
	lower.navigation_enabled = false
	var polygon := NavigationPolygon.new()
	polygon.vertices = vertices
	for ring in rings:
		polygon.add_polygon(ring)
	var region := NavigationRegion2D.new()
	region.name = "NavigationDeduped"
	region.navigation_polygon = polygon
	lower.add_child(region)
	return region
