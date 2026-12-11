extends SceneTree
## Stabilisation V0.4: navigation audit. Per scene: every walkable cell centre must lie on the navigation mesh;
## paths inside the largest connected component must exist and end on target (islands show up as unreachable).
const SCENES := [
	"res://levels/lobby.tscn",
	"res://levels/world/region_01_despertar.tscn",
	"res://levels/world/region_02_primeiro_contato.tscn",
	"res://levels/world/region_03_descoberta.tscn",
	"res://levels/world/region_04_travessia.tscn",
	"res://levels/world/region_05_corrupcao.tscn",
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
		_cur = null
	if _i >= _scenes.size():
		quit()
		return
	print("AUDIT_SCENE ", _scenes[_i])
	_cur = (load(_scenes[_i]) as PackedScene).instantiate()
	root.add_child(_cur)
	_wait = 90


func _process(_d: float) -> bool:
	if _cur == null:
		return false
	_wait -= 1
	if _wait > 0:
		return false
	_audit(_cur)
	_next()
	return false


func _audit(n: Node) -> void:
	var map := n.get_viewport().world_2d.navigation_map
	var layer := (n.get_node_or_null("Ground") if n.has_node("Ground") else n.get_node_or_null("Grass")) as TileMapLayer
	if layer == null:
		print("  (no ground layer)")
		return
	var floor_layer := n.get_node_or_null("Floor") as TileMapLayer
	var cells := {}
	for c in layer.get_used_cells():
		cells[layer.to_global(layer.map_to_local(c))] = true
	if floor_layer:
		for c in floor_layer.get_used_cells():
			cells[floor_layer.to_global(floor_layer.map_to_local(c))] = true
	var off := 0
	var pts: Array = cells.keys()
	for p: Vector2 in pts:
		if NavigationServer2D.map_get_closest_point(map, p).distance_to(p) > 1.0:
			off += 1
	# connected components of the walkable cells (4-neighbourhood, 32 px grid): paths inside one component MUST exist
	var comp := {}
	var sizes: Array[int] = []
	var tile := 32.0
	for p: Vector2 in pts:
		if comp.has(p):
			continue
		var id := sizes.size()
		sizes.append(0)
		var stack: Array[Vector2] = [p]
		comp[p] = id
		while not stack.is_empty():
			var q: Vector2 = stack.pop_back()
			sizes[id] += 1
			for d: Vector2 in [Vector2(tile, 0), Vector2(-tile, 0), Vector2(0, tile), Vector2(0, -tile)]:
				var r := q + d
				if cells.has(r) and not comp.has(r):
					comp[r] = id
					stack.append(r)
	var best := 0
	for k in sizes.size():
		if sizes[k] > sizes[best]:
			best = k
	var members: Array = []
	for p: Vector2 in pts:
		if comp[p] == best:
			members.append(p)
	var start: Vector2 = members[0]
	var step := maxi(1, members.size() / 40)
	var tested := 0
	var ok := 0
	for k in range(0, members.size(), step):
		var target: Vector2 = members[k]
		var path := NavigationServer2D.map_get_path(map, start, target, true)
		tested += 1
		if path.size() > 0 and path[path.size() - 1].distance_to(target) < 2.0:
			ok += 1
	print(
		"  cells=",
		pts.size(),
		" components=",
		sizes.size(),
		" largest=",
		sizes[best],
		" off_mesh=",
		off,
		" paths_in_largest_component=",
		ok,
		"/",
		tested
	)
