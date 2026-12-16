extends SceneTree
## Gera res://tools/world_map/inspect_world.tscn (cena-casca com o script de inspecao) pelo proprio motor.


func _initialize() -> void:
	var node := Node.new()
	node.name = "InspectWorld"
	node.set_script(load("res://tools/world_map/inspect_world.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/world_map/inspect_world.tscn"))
	quit(0)
