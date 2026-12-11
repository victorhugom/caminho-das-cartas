extends SceneTree
## Stabilisation V0.4: navigation edge-error diagnosis. For each scene: loads it, lets the navigation server sync and
## reports the tile layers with navigation, the regions on the default map and whether the engine warned.
const SCENES := [
	"res://levels/lobby.tscn",
	"res://levels/world/region_01_despertar.tscn",
	"res://levels/world/region_04_travessia.tscn",
	"res://levels/world/region_06_encontro.tscn",
]
var _scenes: Array = SCENES
var _i := -1
var _wait := 0
var _cur: Node


func _initialize() -> void:
	if OS.get_environment("OMDC_DIAG_SCENE") != "":
		_scenes = [OS.get_environment("OMDC_DIAG_SCENE")]
	_next()


func _next() -> void:
	_i += 1
	if _cur:
		_cur.queue_free()
	if _i >= _scenes.size():
		quit()
		return
	print("DIAG_SCENE ", _scenes[_i])
	_cur = (load(_scenes[_i]) as PackedScene).instantiate()
	for nm in OS.get_environment("OMDC_DIAG_DISABLE").split(",", false):
		var l := _cur.find_child(nm, true, false) as TileMapLayer
		if l:
			l.navigation_enabled = false
	root.add_child(_cur)
	_wait = 90


func _process(_d: float) -> bool:
	if _cur == null:
		return false
	_wait -= 1
	if _wait > 0:
		return false
	_report(_cur)
	_next()
	return false


func _report(n: Node) -> void:
	var layers := 0
	for c in n.find_children("*", "TileMapLayer", true, false):
		var l := c as TileMapLayer
		if l.navigation_enabled and l.get_used_cells().size() > 0:
			layers += 1
			var with_nav := 0
			for cell in l.get_used_cells():
				var td := l.get_cell_tile_data(cell)
				if td != null and td.get_navigation_polygon(0) != null:
					with_nav += 1
			print(
				"  TML ",
				l.get_path(),
				" cells_with_nav_polygon=",
				with_nav,
				" cells=",
				l.get_used_cells().size(),
				" nav=",
				l.navigation_enabled,
				" enabled=",
				l.enabled
			)
	var regs := 0
	for c in n.find_children("*", "NavigationRegion2D", true, false):
		regs += 1
		print("  NAVREGION ", c.get_path())
	var map := n.get_viewport().world_2d.navigation_map
	print(
		"  layers_with_nav=",
		layers,
		" navregions=",
		regs,
		" map_regions=",
		NavigationServer2D.map_get_regions(map).size(),
		" edge_margin=",
		NavigationServer2D.map_get_edge_connection_margin(map),
		" cell=",
		NavigationServer2D.map_get_cell_size(map)
	)
