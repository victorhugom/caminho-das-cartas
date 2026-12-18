extends SceneTree
## Generates res://tools/diag/orphan_probe.tscn (shell scene of the diagnostic) with the engine itself.


func _initialize() -> void:
	var node := Node.new()
	node.name = "OrphanProbe"
	node.set_script(load("res://tools/diag/orphan_probe.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/diag/orphan_probe.tscn"))
	quit(0)
