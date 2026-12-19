class_name WorldStage
extends Level
## Open world (fase 2): ONE scene holds a whole world's islands at their global coordinates. The player walks across the
## bridges: no scene change, no loading screen. Prototype: the islands in `ISLANDS` (01 + 02).
##
## The stage owns what is global: the player, the CanvasModulate, ONE EnvironmentController (driven by position through
## AtmosphereField) and the activation of the islands (IslandActivator). Each island is a Region in `embedded` mode.
## State stays in RunState.world, so freezing/leaving an island loses nothing.

const SCENE := "res://levels/world/world_void.tscn"
const PLAYER_SCENE := preload("res://player/player.tscn")
const ISLANDS: Array[String] = ["01_despertar", "02_primeiro_contato"]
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


func _ready() -> void:
	world = Globals.current_run().world
	var modulate_node := CanvasModulate.new()
	modulate_node.name = "CanvasModulate"
	add_child(modulate_node)
	player = Globals.player as Node2D
	if not is_instance_valid(player):
		player = PLAYER_SCENE.instantiate() as Node2D
	Globals.player = player
	var islands := Node2D.new()
	islands.name = "Islands"
	add_child(islands)
	for id in ISLANDS:
		var scene_path := str(WorldMap.region(id).get("scene", ""))
		var region := (load(scene_path) as PackedScene).instantiate() as Region
		region.embedded = true
		region.player = player
		islands.add_child(region)
		regions[id] = region
		_rects[id] = region.island_rect()
		_profiles[id] = EnvironmentRegistry.load_profile(str(WorldMap.region(id).get("profile", "")))
	var home := _home()
	regions[home].place_player_embedded()
	super._ready()  # camera zoom (no VoidChromatic/EnvironmentController: this scene is not in their tables)
	_build_environment(home)
	_switch_to(home)
	probe = PerfProbe.attach(self)


## The island the run starts on: the one the world state says (coming back from a dungeon), else the first.
func _home() -> String:
	var wanted := world.current_region
	if world.arrival.begins_with("entrance:") and regions.has(wanted):
		return wanted
	return ISLANDS[0]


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
		player.reparent(region, true)
	current = id
	region.enter()
	var alive := IslandActivator.active_set(id, _neighbours)
	for other: String in regions:
		(regions[other] as Region).set_active(alive.has(other))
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
