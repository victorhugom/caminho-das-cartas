extends Node
## RC11: connectivity of the baked mesh AFTER props/tile colliders are carved. Every on-mesh walkable cell must be
## reachable from the player's spawn (no island created by a carve), and so must every bridge gate, pedestal, entrance
## return point and spawn position. Run with tools/diag/run_nav_reach.ps1. Prints one line per region; REACH_DONE islands=<n> unreachable_points=<n>.
const SCENES := [
	"res://levels/world/region_01_despertar.tscn",
	"res://levels/world/region_02_primeiro_contato.tscn",
	"res://levels/world/region_03_descoberta.tscn",
	"res://levels/world/region_04_travessia.tscn",
	"res://levels/world/region_05_corrupcao.tscn",
	"res://levels/world/region_06_encontro.tscn",
]
var _i := -1
var _wait := 0
var _cur: Node
var _islands := 0
var _bad_points := 0
var _build_ms := 0.0


func _ready() -> void:
	_next.call_deferred()


func _next() -> void:
	_i += 1
	if _cur:
		_cur.queue_free()
		_cur = null
	if _i >= SCENES.size():
		print("REACH_DONE islands=", _islands, " unreachable_points=", _bad_points)
		get_tree().quit()
		return
	var packed := load(SCENES[_i]) as PackedScene
	var t0 := Time.get_ticks_usec()
	_cur = packed.instantiate()
	get_tree().root.add_child(_cur)  # Region._ready builds the tiles, the props and bakes the navigation
	_build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	_wait = 90


func _process(_d: float) -> void:
	if _cur == null:
		return
	_wait -= 1
	if _wait > 0:
		return
	_check(_cur as Region)
	_next()


func _reach(map: RID, from: Vector2, to: Vector2) -> bool:
	var path := NavigationServer2D.map_get_path(map, from, to, true)
	return path.size() > 0 and path[path.size() - 1].distance_to(to) < 2.0


func _check(region: Region) -> void:
	var map := region.get_viewport().world_2d.navigation_map
	var start := Vector2.ZERO
	if not region.spawn_positions.is_empty():
		start = NavigationServer2D.map_get_closest_point(map, region.spawn_positions[0])
	else:
		start = NavigationServer2D.map_get_closest_point(map, region.ground.get_used_rect().get_center() * 32.0)
	var cells := 0
	var islands := 0
	for c in region.ground.get_used_cells():
		var p := region.ground.to_global(region.ground.map_to_local(c))
		var on := NavigationServer2D.map_get_closest_point(map, p)
		if on.distance_to(p) > 1.0:
			continue  # carved (prop / wall): not walkable by design
		cells += 1
		if not _reach(map, start, p):
			islands += 1
	var points: Array[Vector2] = []
	for id: String in region.bridges:
		points.append((region.bridges[id] as Node2D).global_position)
	for ped in region.pedestals:
		points.append(ped.global_position)
	for ent in region.entrances:
		points.append(ent.return_point() if ent.has_method("return_point") else ent.global_position)
	for sp in region.spawn_positions:
		points.append(sp)
	var bad := 0
	for pt in points:
		var on := NavigationServer2D.map_get_closest_point(map, pt)
		# a gate/pedestal may stand on a prop base or the island edge: the nearest walkable spot must be close and reachable
		if on.distance_to(pt) > 48.0 or not _reach(map, start, on):
			bad += 1
			print("  UNREACHABLE ", pt, " nearest=", on)
	_islands += islands
	_bad_points += bad
	print(SCENES[_i], " walkable_cells=", cells, " unreachable_cells=", islands, " points=", points.size(), " bad_points=", bad, " build_ms=", snappedf(_build_ms, 0.1))
