extends SceneTree
## Gera res://tools/perf/universe_seams.tscn (cena-casca com o script do runner de costuras) pelo proprio motor.


func _initialize() -> void:
	var node := Node.new()
	node.name = "UniverseSeams"
	node.set_script(load("res://tools/perf/universe_seams.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/perf/universe_seams.tscn"))
	quit(0)
