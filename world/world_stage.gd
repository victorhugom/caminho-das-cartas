class_name WorldStage
extends Level
## Open world (fase 2): ONE scene holds a whole world's islands at their global coordinates. The player walks across the
## bridges: no scene change, no loading screen. Every region of the WorldMap is an island of this world (fase 3).
##
## The stage owns what is global: the player, the CanvasModulate, ONE EnvironmentController (driven by position through
## AtmosphereField) and the activation of the islands (IslandActivator). Each island is a Region in `embedded` mode.
## State stays in RunState.world, so freezing/leaving an island loses nothing.

const SCENE := "res://levels/world/world_void.tscn"
const PLAYER_SCENE := preload("res://player/player.tscn")
const JUMP_ARRIVAL := "jump"  # debug jumps (playtest): start on `world.current_region`, at its arrival cell
const NAV_SNAP := 0.25  # same snapping as Region._bake_navigation: shared corners are the same vertex
const OWNER_MARGIN := 24.0

signal island_changed(region_id: String)

var regions: Dictionary = {}  # id -> Region
var player: Node2D
var current := ""
var environment: EnvironmentController
var probe: PerfProbe
var _rects: Dictionary = {}  # id -> Rect2
var _profiles: Dictionary = {}  # id -> EnvironmentProfile
var world: WorldState
var islands: Array[String] = []  # the ids of this world's islands (default: every region of the WorldMap)


func _ready() -> void:
	world = Globals.current_run().world
	var modulate_node := CanvasModulate.new()
	modulate_node.name = "CanvasModulate"
	add_child(modulate_node)
	player = Globals.player as Node2D
	if not is_instance_valid(player):
		player = PLAYER_SCENE.instantiate() as Node2D
	Globals.player = player
	if islands.is_empty():
		for key: String in WorldMap.REGIONS:
			islands.append(key)
	var island_root := Node2D.new()
	island_root.name = "Islands"
	add_child(island_root)
	for id in islands:
		var scene_path := str(WorldMap.region(id).get("scene", ""))
		var region := (load(scene_path) as PackedScene).instantiate() as Region
		region.embedded = true
		region.player = player
		island_root.add_child(region)
		regions[id] = region
		_rects[id] = region.island_rect()
		_profiles[id] = EnvironmentRegistry.load_profile(str(WorldMap.region(id).get("profile", "")))
	_build_bridge_navigation()
	var world_rect := Rect2()
	for rect: Rect2 in _rects.values():
		world_rect = rect if world_rect.size == Vector2.ZERO else world_rect.merge(rect)
	for id in islands:  # enemies may cross the bridges: only leaving the whole world sends them back (D1)
		var enc := (regions[id] as Region).encounter
		if enc != null:
			enc.arena_rect = world_rect
	var home := _home()
	regions[home].place_player_embedded()
	super._ready()  # camera zoom (no VoidChromatic/EnvironmentController: this scene is not in their tables)
	_build_environment(home)
	_switch_to(home)
	probe = PerfProbe.attach(self)


## The island the run starts on: the one the world state says (coming back from a dungeon), else the first.
func _home() -> String:
	var wanted := world.current_region
	if (world.arrival.begins_with("entrance:") or world.arrival == JUMP_ARRIVAL) and regions.has(wanted):
		return wanted
	return islands[0]


func _build_environment(home: String) -> void:
	if OS.get_environment("OMDC_NO_ENVIRONMENT") == "1":
		return
	environment = EnvironmentController.new()
	environment.name = "EnvironmentController"
	environment.universe_override = true
	environment.decor_on = false  # every island is hand-made (composition): no generated vegetation
	add_child(environment)
	environment.drive(_profiles[home], _profiles[home], 0.0)


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var owner_id := IslandActivator.owner_of(player.global_position, current, _rects, OWNER_MARGIN)
	if owner_id != current:
		_switch_to(owner_id)
	if environment != null:
		var sample := AtmosphereField.sample(player.global_position, _rects)
		if sample["a"] != "":
			environment.drive(_profiles[sample["a"]], _profiles[sample["b"]], sample["t"])


## The player now belongs to `id`: re-parent (y-sort against that island's props), announce it, wake its neighbours and
## freeze the rest.
func _switch_to(id: String) -> void:
	var region := regions[id] as Region
	if player.get_parent() != region and player.get_parent() != null:
		Player.reparenting = true  # the player's own cleanups (touch stick release, ...) are for real exits only
		player.reparent(region, true)
		Player.reparenting = false
	current = id
	region.enter()
	var alive := IslandActivator.active_set(id, _neighbours)
	for other: String in regions:
		(regions[other] as Region).set_active(alive.has(other), other == id)
	if probe != null:
		probe.mark("island:%s" % id)
	island_changed.emit(id)


func _neighbours(id: String) -> Array:
	var out: Array = []
	for bridge_id: String in WorldMap.bridges_of(id):
		var other := WorldMap.across(bridge_id, id)
		if regions.has(other):
			out.append(other)
	return out


## Scenario/playtest hook (changes no rule): puts the player on bridge `bridge_id` at `fraction` (0 = from the first island of the
## pair ... 1 = the other), measured on the bridge's own axis.
func debug_on_bridge(bridge_arg: String, fraction: float) -> void:
	var bridge_id := bridge_arg.trim_prefix("b:")  # the scenario driver turns "01_02" into a number: it sends "b:01_02"
	for id: String in regions:
		var bridge := (regions[id] as Region).bridges.get(bridge_id) as RegionBridge
		if bridge != null:
			player.global_position = bridge.axis_point(bridge.path_length() * clampf(fraction, 0.0, 1.0))
			return


## Enemies may cross the bridges (decision D1): each island bakes its own navigation, so the bridge deck gets a walkable mesh of its
## own, built from the same 32 px tiles. Its edge tiles share corners with the island's edge tiles, which is what joins the meshes
## in the (single) navigation map. One mesh per bridge; the two islands draw the same deck, so it is built once, here.
func _build_bridge_navigation() -> void:
	var root := Node2D.new()
	root.name = "BridgeNavigation"
	add_child(root)
	for bridge_id: String in WorldMap.BRIDGES:
		var info: Dictionary = WorldMap.BRIDGES[bridge_id]
		var geometry := WorldMap.bridge_geometry(bridge_id)
		if geometry.is_empty() or not regions.has(info["a"]) or not regions.has(info["b"]):
			continue
		var nav_region := NavigationRegion2D.new()
		nav_region.name = "Deck_%s" % bridge_id
		nav_region.navigation_polygon = bridge_deck_mesh(geometry["path"])
		root.add_child(nav_region)


## Walkable mesh of a bridge deck: one quad per floor tile, corners shared between neighbouring tiles.
static func bridge_deck_mesh(axis_path: Array[Vector2i]) -> NavigationPolygon:
	var polygon := NavigationPolygon.new()
	var vertices := PackedVector2Array()
	var corner_index := {}
	var rings: Array[PackedInt32Array] = []
	for tile: Vector2i in RegionBridge.tiles_of_path(axis_path):
		var origin := Vector2(tile) * RegionBridge.TILE
		var ring := PackedInt32Array()
		for corner: Vector2 in [
			origin, origin + Vector2(RegionBridge.TILE, 0), origin + Vector2(RegionBridge.TILE, RegionBridge.TILE), origin + Vector2(0, RegionBridge.TILE)
		]:
			var key := Vector2(snappedf(corner.x, NAV_SNAP), snappedf(corner.y, NAV_SNAP))
			if not corner_index.has(key):
				corner_index[key] = vertices.size()
				vertices.append(key)
			ring.append(corner_index[key])
		rings.append(ring)
	polygon.vertices = vertices
	for ring in rings:
		polygon.add_polygon(ring)
	return polygon


## The Region the player is on, whether `scene` is a region scene (old route) or the stage (open world). Null otherwise.
static func region_in(scene: Node) -> Region:
	if scene is Region:
		return scene as Region
	if scene is WorldStage:
		var stage := scene as WorldStage
		return stage.regions.get(stage.current) as Region
	return null
