class_name Door extends Node2D

@onready var marker_2d: Marker2D = $Marker2D
@onready var interactable: Interactable = $Interactable

@export_file("*.tscn") var target_scene_path: String
@export var only_exit:= false

@export_category("Requires Key")
@export var requires_key:= false
@export var required_quantity:= 1

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	
	interactable.requires_item = requires_key
	interactable.required_item_quantity = required_quantity
	
	if only_exit: 
		return
	if has_meta("world_entrance"):
		return  # entrada do mundo: a Region poe o jogador diante da fachada (DungeonEntrance.return_point)
	
	if _is_return_target() && Globals.player:
		
		var current_scene = get_tree().current_scene
		var first_node = current_scene.get_child(0)
		
		if not (current_scene.get_path() as String).to_lower().contains("lobby"):
			(first_node as Node2D).add_sibling.call_deferred(Globals.player)
			Globals.player.global_position = marker_2d.global_position
		
## A porta de partida da dungeon aponta para o mapa antigo (levels/main.tscn). Com o mundo novo o jogador veio de uma
## regiao (WorldMap), nao dessa cena: conta como retorno tambem quando o alvo e o mapa antigo e a origem e uma regiao.
func _is_return_target() -> bool:
	var previous := Globals.previous_scence_path
	if target_scene_path == previous:
		return true
	var from_world := WorldMap.region_of_scene(previous) != "" or previous == WorldMap.OPEN_WORLD_SCENE
	return target_scene_path == WorldMap.LOBBY_DOOR_TARGET and from_world


func _on_interactable_interact(_body:Node2D) -> void:
	# M3: the journey starts only after the initial 3-card build was chosen (asked once per run, in the lobby)
	var player := Globals.player as Player
	if player != null and player.needs_build_selection():
		player.deck_manager.open(_leave_scene)
		return
	_leave_scene()

func _leave_scene() -> void:
	# Sprint 09C: a porta do Lobby aponta para o mapa antigo; a rota do mundo a leva para a regiao 01
	var world := Globals.current_run().world
	world.arrival = ""
	Globals.next_scence_path = WorldMap.redirect(target_scene_path)
	if has_meta("world_entrance"):
		# entrada exterior do mundo: lembra de onde saiu para a volta cair diante da mesma fachada
		world.dungeon_return = {"region": world.current_region, "entrance": str(get_meta("world_entrance"))}
	elif DungeonIdentity.has_scene(get_tree().current_scene.scene_file_path) and not world.dungeon_return.is_empty():
		var back: Dictionary = world.dungeon_return
		world.arrival = "entrance:%s" % back["entrance"]
		Globals.next_scence_path = WorldMap.scene_for_region(str(back["region"]))
		world.dungeon_return = {}
	Globals.previous_scence_path = get_tree().current_scene.scene_file_path
	
	Globals.player.get_parent().remove_child(Globals.player)		
	get_tree().change_scene_to_packed(Globals.loading_screen)
