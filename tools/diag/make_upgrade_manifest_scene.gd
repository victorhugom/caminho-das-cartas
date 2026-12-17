extends SceneTree
## Generates res://tools/diag/upgrade_manifest.tscn (shell scene of the diagnostic) with the engine itself.


func _initialize() -> void:
	var node := Node.new()
	node.name = "UpgradeManifest"
	node.set_script(load("res://tools/diag/upgrade_manifest.gd"))
	var packed := PackedScene.new()
	packed.pack(node)
	print("save=", ResourceSaver.save(packed, "res://tools/diag/upgrade_manifest.tscn"))
	quit(0)
