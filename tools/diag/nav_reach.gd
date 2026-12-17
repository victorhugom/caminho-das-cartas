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
		_report_archetypes()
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
	var points: Array = []  # [label, position]
	for id: String in region.bridges:
		var br := region.bridges[id] as RegionBridge
		# the bridge NODE sits at (0,0) by construction (its geometry is in `path`, in world px): measuring the node was the
		# RC11 first-pass artifact. The access point is the head of the deck, next to the island edge.
		points.append(["bridge_node:%s" % id, br.global_position])
		points.append(["bridge_head:%s" % id, br.axis_point(0.0)])
	for ped in region.pedestals:
		points.append(["pedestal", ped.global_position])
	for ent in region.entrances:
		points.append(["entrance", ent.return_point() if ent.has_method("return_point") else ent.global_position])
	for sp in region.spawn_positions:
		points.append(["spawn", sp])
	var bad := 0
	var space := region.get_world_2d().direct_space_state
	for entry in points:
		var label: String = entry[0]
		var pt: Vector2 = entry[1]
		var on := NavigationServer2D.map_get_closest_point(map, pt)
		var d := on.distance_to(pt)
		var reach := _reach(map, start, on)
		var wall := PhysicsPointQueryParameters2D.new()
		wall.position = pt
		wall.collision_mask = 28 | 4096  # the encounter controller's WALL_MASK
		var in_wall := not space.intersect_point(wall, 1).is_empty()
		# a real encounter spawn is accepted only if it is not in a wall and within 24 px of the mesh (_is_clear)
		var accepted := (not in_wall) and d < 24.0
		print("  POINT %s %s dist_mesh=%.1f reach=%s in_wall=%s spawn_accepted=%s" % [label, pt, d, reach, in_wall, accepted])
		if label.begins_with("bridge_node"):
			continue  # the node is not a place to stand: listed only to show the (0,0) artifact
		# a gate/pedestal may stand on a prop base or the island edge: the nearest walkable spot must be close and reachable
		if d > 48.0 or not reach:
			bad += 1
			print("  UNREACHABLE ", label, " ", pt, " nearest=", on)
	_islands += islands
	_bad_points += bad
	print(SCENES[_i], " walkable_cells=", cells, " unreachable_cells=", islands, " points=", points.size(), " bad_points=", bad, " build_ms=", snappedf(_build_ms, 0.1))


## Physical body of every enemy archetype (the direct CollisionShape2D of the body, not hit/hurt boxes) against the 14 px
## carve margin: the margin must cover the body half-extent at the feet, or the mesh lets a body clip a prop.
func _report_archetypes() -> void:
	for id in EnemyCatalog.ids():
		var def := EnemyCatalog.get_def(id)
		if def == null or def.scene_path == "":
			continue
		var inst := (load(def.scene_path) as PackedScene).instantiate() as CharacterBody2D
		if inst == null:
			continue
		var line := "ARCH %s mask=%d" % [id, inst.collision_mask]
		for c in inst.get_children():
			if c is CollisionShape2D and c.shape != null:
				var ext := Vector2.ZERO
				if c.shape is CapsuleShape2D:
					ext = Vector2(c.shape.radius, maxf(c.shape.height * 0.5, c.shape.radius))
				elif c.shape is RectangleShape2D:
					ext = c.shape.size * 0.5
				elif c.shape is CircleShape2D:
					ext = Vector2(c.shape.radius, c.shape.radius)
				if absf(c.rotation) > 0.1:
					ext = Vector2(ext.y, ext.x)  # rotated 90 degrees
				line += " | %s %s ext=(%.1f,%.1f) pos=%s" % [c.name, c.shape.get_class(), ext.x, ext.y, c.position]
		print(line)
		inst.free()
