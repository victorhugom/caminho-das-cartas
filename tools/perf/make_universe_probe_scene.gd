extends SceneTree
## Gera res://tools/perf/universe_probe.tscn (cena-casca com o script do probe) pelo proprio motor.


func _initialize() -> void:
	var node := Node.new()
	node.name = "UniverseProbe"
	node.set_script(load("res://tools/perf/universe_probe.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/perf/universe_probe.tscn"))
	quit(0)
